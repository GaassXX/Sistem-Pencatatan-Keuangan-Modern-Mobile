import pytest
import time
from datetime import date
from unittest.mock import AsyncMock, patch
from fastapi.testclient import TestClient
from app.main import app
from app.core.database import Base, engine, SessionLocal
from app.models.models import User, Wallet, Category, Debt, Saving, EmailOTP

client = TestClient(app)
TEST_EMAIL = f"test_{time.time_ns()}@example.com"
TEST_PASSWORD = "Password123!"

@pytest.fixture(scope="module", autouse=True)
def setup_test_db():
    Base.metadata.create_all(bind=engine)
    if engine.dialect.name == "sqlite":
        from sqlalchemy import text
        with engine.connect() as conn:
            try:
                conn.execute(text("ALTER TABLE categories ADD COLUMN is_neutral BOOLEAN DEFAULT 0"))
                conn.commit()
            except Exception:
                pass
    yield

def _register_and_verify_user(email: str, password: str, name: str = "User Pengujian") -> str:
    """Helper mendaftar + verifikasi OTP (mock SMTP agar tidak mengirim email sungguhan)."""
    with patch("app.routers.auth.send_otp_email", new_callable=AsyncMock, return_value=True):
        res = client.post("/api/auth/register", json={
            "name": name,
            "email": email,
            "password": password,
            "password_confirmation": password,
            "account_type": "independent"
        })
    assert res.status_code == 201, res.text
    data = res.json()
    assert data["success"] is True
    assert data["data"]["requires_verification"] is True
    assert "token" not in data["data"]

    db = SessionLocal()
    try:
        otp = (
            db.query(EmailOTP)
            .filter(EmailOTP.email == email.lower(), EmailOTP.purpose == "register_verify", EmailOTP.is_used == False)
            .order_by(EmailOTP.id.desc())
            .first()
        )
        assert otp is not None
        code = otp.code
    finally:
        db.close()

    ver = client.post("/api/auth/verify-email", json={"email": email, "code": code})
    assert ver.status_code == 200, ver.text
    return ver.json()["data"]["token"]


def test_01_register_returns_201():
    payload = {
        "name": "User Pengujian",
        "email": TEST_EMAIL,
        "password": TEST_PASSWORD,
        "password_confirmation": TEST_PASSWORD,
        "account_type": "independent"
    }
    with patch("app.routers.auth.send_otp_email", new_callable=AsyncMock, return_value=True):
        res = client.post("/api/auth/register", json=payload)
    # Harus 201 Created dengan requires_verification=True (tanpa JWT aktif sebelum OTP)
    assert res.status_code == 201
    data = res.json()
    assert data["success"] is True
    assert data["data"]["requires_verification"] is True
    assert "token" not in data["data"]
    assert data["data"]["user"]["email"] == TEST_EMAIL

    # Login sebelum verifikasi OTP harus ditolak 403
    unverified_login = client.post("/api/auth/login", json={
        "email": TEST_EMAIL,
        "password": TEST_PASSWORD
    })
    assert unverified_login.status_code == 403
    assert unverified_login.json()["error_code"] == "EMAIL_NOT_VERIFIED"

    # Verifikasi OTP 6 digit -> mendapatkan JWT aktif
    db = SessionLocal()
    try:
        otp = (
            db.query(EmailOTP)
            .filter(EmailOTP.email == TEST_EMAIL.lower(), EmailOTP.purpose == "register_verify", EmailOTP.is_used == False)
            .order_by(EmailOTP.id.desc())
            .first()
        )
        assert otp is not None
        otp_code = otp.code
    finally:
        db.close()

    ver_res = client.post("/api/auth/verify-email", json={"email": TEST_EMAIL, "code": otp_code})
    assert ver_res.status_code == 200
    assert "token" in ver_res.json()["data"]
    assert ver_res.json()["data"]["user"]["is_verified"] is True

def test_02_login_and_auth():
    # Login dengan user pengujian
    res = client.post("/api/auth/login", json={
        "email": TEST_EMAIL,
        "password": TEST_PASSWORD
    })
    assert res.status_code == 200
    token = res.json()["data"]["token"]
    headers = {"Authorization": f"Bearer {token}"}

    # Cek profile me
    me_res = client.get("/api/auth/me", headers=headers)
    assert me_res.status_code == 200
    assert me_res.json()["data"]["email"] == TEST_EMAIL

def test_03_create_wallet_returns_201():
    # Login
    login_res = client.post("/api/auth/login", json={
        "email": TEST_EMAIL,
        "password": TEST_PASSWORD
    })
    token = login_res.json()["data"]["token"]
    headers = {"Authorization": f"Bearer {token}"}

    # Buat dompet bank baru
    res = client.post("/api/wallets", headers=headers, json={
        "name": "BCA Utama",
        "type": "bank",
        "initial_balance": 500000.0,
        "color": "#3B82F6",
        "icon": "account_balance"
    })
    # Kontrak Flutter: harus 201 Created
    assert res.status_code == 201
    assert res.json()["success"] is True
    assert res.json()["data"]["name"] == "BCA Utama"

def test_04_create_transaction_returns_201_and_checks_category():
    login_res = client.post("/api/auth/login", json={
        "email": TEST_EMAIL,
        "password": TEST_PASSWORD
    })
    token = login_res.json()["data"]["token"]
    headers = {"Authorization": f"Bearer {token}"}

    # Ambil dompet & kategori
    wallets = client.get("/api/wallets", headers=headers).json()["data"]["wallets"]
    w_id = wallets[0]["id"]

    categories = client.get("/api/categories", headers=headers).json()["data"]
    exp_cat = next(c for c in categories if c["type"] == "expense" and not c.get("is_neutral"))
    inc_cat = next(c for c in categories if c["type"] == "income" and not c.get("is_neutral"))

    # Transaksi Pengeluaran Valid -> Harus 201 Created
    res = client.post("/api/transactions", headers=headers, json={
        "type": "expense",
        "amount": 25000.0,
        "category_id": exp_cat["id"],
        "wallet_id": w_id,
        "description": "Makan siang"
    })
    assert res.status_code == 201
    assert res.json()["success"] is True

    # Transaksi Salah Kategori (Expense tapi pakai kategori Income) -> Harus 422
    invalid_res = client.post("/api/transactions", headers=headers, json={
        "type": "expense",
        "amount": 25000.0,
        "category_id": inc_cat["id"],
        "wallet_id": w_id,
        "description": "Makan siang salah kategori"
    })
    assert invalid_res.status_code == 422
    assert "tidak cocok" in invalid_res.json()["message"]

def test_05_transfer_wallet_and_negative_balance_support():
    login_res = client.post("/api/auth/login", json={
        "email": TEST_EMAIL,
        "password": TEST_PASSWORD
    })
    token = login_res.json()["data"]["token"]
    headers = {"Authorization": f"Bearer {token}"}

    # Buat dompet tujuan
    w2 = client.post("/api/wallets", headers=headers, json={
        "name": "Dompet E-Wallet",
        "type": "emoney",
        "initial_balance": 10000.0
    }).json()["data"]

    wallets = client.get("/api/wallets", headers=headers).json()["data"]["wallets"]
    # Pilih dompet asal yang memiliki saldo cukup (BCA Utama dari test_03)
    w1 = next(w for w in wallets if w["current_balance"] >= 100000.0)

    # Transfer sukses saldo cukup -> Harus 201
    tx_res = client.post("/api/wallets/transfer", headers=headers, json={
        "from_wallet_id": w1["id"],
        "to_wallet_id": w2["id"],
        "amount": 50000.0,
        "admin_fee": 2500.0,
        "notes": "Topup e-wallet"
    })
    assert tx_res.status_code == 201
    assert tx_res.json()["success"] is True

    # Transfer melebihi saldo tanpa allow_negative -> Harus 422
    fail_res = client.post("/api/wallets/transfer", headers=headers, json={
        "from_wallet_id": w1["id"],
        "to_wallet_id": w2["id"],
        "amount": 99999999.0,
        "allow_negative": False
    })
    assert fail_res.status_code == 422
    assert "Saldo tidak cukup" in fail_res.json()["message"]

    # Transfer melebihi saldo dengan allow_negative=True -> Harus 201 dengan peringatan
    neg_res = client.post("/api/wallets/transfer", headers=headers, json={
        "from_wallet_id": w1["id"],
        "to_wallet_id": w2["id"],
        "amount": 99999999.0,
        "allow_negative": True
    })
    assert neg_res.status_code == 201
    assert "warning" in neg_res.json()["data"]

def test_06_debt_locking_and_overpayment_prevention():
    login_res = client.post("/api/auth/login", json={
        "email": TEST_EMAIL,
        "password": TEST_PASSWORD
    })
    token = login_res.json()["data"]["token"]
    headers = {"Authorization": f"Bearer {token}"}

    # Buat utang baru -> Harus 201
    debt_res = client.post("/api/debts", headers=headers, json={
        "type": "debt",
        "person_name": "Budi Santoso",
        "amount": 100000.0,
        "description": "Pinjaman buku"
    })
    assert debt_res.status_code == 201
    debt_id = debt_res.json()["data"]["id"]

    # Bayar melebihi sisa (bayar 150.000 dari utang 100.000) -> Harus 422
    over_res = client.post(f"/api/debts/{debt_id}/pay", headers=headers, json={
        "amount": 150000.0
    })
    assert over_res.status_code == 422
    assert "melebihi sisa" in over_res.json()["message"]

    # Bayar pas 100.000 -> Harus 201 dan status otomatis 'paid'
    pay_res = client.post(f"/api/debts/{debt_id}/pay", headers=headers, json={
        "amount": 100000.0
    })
    assert pay_res.status_code == 201
    assert pay_res.json()["data"]["status"] == "paid"

    # Bayar lagi setelah lunas -> Harus ditolak 422
    again_res = client.post(f"/api/debts/{debt_id}/pay", headers=headers, json={
        "amount": 10000.0
    })
    assert again_res.status_code == 422
    assert "sudah lunas" in again_res.json()["message"]

def test_07_savings_locking_and_limit():
    login_res = client.post("/api/auth/login", json={
        "email": TEST_EMAIL,
        "password": TEST_PASSWORD
    })
    token = login_res.json()["data"]["token"]
    headers = {"Authorization": f"Bearer {token}"}

    # Buat target tabungan -> Harus 201
    sav_res = client.post("/api/savings", headers=headers, json={
        "name": "Beli Laptop",
        "target_amount": 200000.0,
        "category": "Elektronik"
    })
    assert sav_res.status_code == 201
    sav_id = sav_res.json()["data"]["id"]

    # Setor melebihi target -> Harus ditolak 422
    over_dep = client.post(f"/api/savings/{sav_id}/deposits", headers=headers, json={
        "amount": 300000.0
    })
    assert over_dep.status_code == 422
    assert "melebihi sisa target" in over_dep.json()["message"]

    # Setor pas 200.000 -> Harus 201 dan status otomatis 'completed'
    dep_res = client.post(f"/api/savings/{sav_id}/deposits", headers=headers, json={
        "amount": 200000.0
    })
    assert dep_res.status_code == 201
    assert dep_res.json()["data"]["saving"]["status"] == "completed"

    # Setor lagi setelah selesai -> Harus ditolak 422
    again_dep = client.post(f"/api/savings/{sav_id}/deposits", headers=headers, json={
        "amount": 50000.0
    })
    assert again_dep.status_code == 422
    assert "sudah tercapai" in again_dep.json()["message"]

def test_08_wallet_archive_with_balance_transfer():
    login_res = client.post("/api/auth/login", json={
        "email": TEST_EMAIL,
        "password": TEST_PASSWORD
    })
    token = login_res.json()["data"]["token"]
    headers = {"Authorization": f"Bearer {token}"}

    # Buat dompet yang mau diarsip dengan saldo
    old_w = client.post("/api/wallets", headers=headers, json={
        "name": "Dompet Lama Mau Tutup",
        "type": "cash",
        "initial_balance": 75000.0
    }).json()["data"]

    # Buat dompet penampung
    target_w = client.post("/api/wallets", headers=headers, json={
        "name": "Dompet Penampung",
        "type": "bank",
        "initial_balance": 0.0
    }).json()["data"]

    # Arsip dompet lama dengan transfer_to_wallet_id
    arch_res = client.post(f"/api/wallets/{old_w['id']}/archive", headers=headers, json={
        "transfer_to_wallet_id": target_w["id"]
    })
    assert arch_res.status_code == 200
    assert arch_res.json()["data"]["is_archived"] is True

    # Cek saldo dompet lama harusnya sudah 0, dompet baru bertambah 75.000
    old_detail = client.get(f"/api/wallets/{old_w['id']}", headers=headers).json()["data"]
    target_detail = client.get(f"/api/wallets/{target_w['id']}", headers=headers).json()["data"]
    assert old_detail["current_balance"] == 0.0
    assert target_detail["current_balance"] == 75000.0


def test_09_otp_bruteforce_lockout_after_5_attempts():
    bf_email = f"bf_{time.time_ns()}@example.com"
    with patch("app.routers.auth.send_otp_email", new_callable=AsyncMock, return_value=True):
        reg = client.post("/api/auth/register", json={
            "name": "Brute Force Target",
            "email": bf_email,
            "password": TEST_PASSWORD,
            "password_confirmation": TEST_PASSWORD,
            "account_type": "independent",
        })
    assert reg.status_code == 201

    db = SessionLocal()
    try:
        otp = (
            db.query(EmailOTP)
            .filter(EmailOTP.email == bf_email.lower(), EmailOTP.purpose == "register_verify", EmailOTP.is_used == False)
            .order_by(EmailOTP.id.desc())
            .first()
        )
        real_code = otp.code
    finally:
        db.close()

    wrong_code = "000000" if real_code != "000000" else "999999"
    for _ in range(4):
        bad = client.post("/api/auth/verify-email", json={"email": bf_email, "code": wrong_code})
        assert bad.status_code == 422

    # Percobaan salah ke-5 harus menghanguskan OTP (429)
    locked = client.post("/api/auth/verify-email", json={"email": bf_email, "code": wrong_code})
    assert locked.status_code == 429

    # Kode asli sekalipun tidak boleh lagi diterima setelah OTP hangus
    after_lock = client.post("/api/auth/verify-email", json={"email": bf_email, "code": real_code})
    assert after_lock.status_code == 422


def test_10_idor_and_financial_validation_protection():
    # User A (TEST_EMAIL) vs User B
    login_a = client.post("/api/auth/login", json={"email": TEST_EMAIL, "password": TEST_PASSWORD})
    headers_a = {"Authorization": f"Bearer {login_a.json()['data']['token']}"}

    email_b = f"user_b_{time.time_ns()}@example.com"
    token_b = _register_and_verify_user(email_b, TEST_PASSWORD, name="User B")
    headers_b = {"Authorization": f"Bearer {token_b}"}

    # User A buat kategori kustom & dompet
    cat_a = client.post("/api/categories", headers=headers_a, json={
        "name": f"Kustom A {time.time_ns()}",
        "type": "expense",
    })
    assert cat_a.status_code == 201
    cat_a_id = cat_a.json()["data"]["id"]

    wallets_a = client.get("/api/wallets", headers=headers_a).json()["data"]["wallets"]
    wallet_a_id = wallets_a[0]["id"]

    # User B tidak boleh mengedit/menghapus kategori kustom milik User A (IDOR)
    assert client.put(f"/api/categories/{cat_a_id}", headers=headers_b, json={"name": "Hack"}).status_code == 404
    assert client.delete(f"/api/categories/{cat_a_id}", headers=headers_b).status_code == 404

    # User B tidak boleh mengedit/menghapus kategori bawaan sistem
    cats_b = client.get("/api/categories", headers=headers_b).json()["data"]
    default_cat = next(c for c in cats_b if c["name"] == "Makanan & Minuman")
    assert client.delete(f"/api/categories/{default_cat['id']}", headers=headers_b).status_code == 403

    # User B tidak boleh mengakses dompet milik User A (IDOR)
    assert client.get(f"/api/wallets/{wallet_a_id}", headers=headers_b).status_code == 404

    # Validasi nominal negatif / biaya admin negatif / overflow ekstrem harus ditolak 422
    wallets_b = client.get("/api/wallets", headers=headers_b).json()["data"]["wallets"]
    w_b1 = wallets_b[0]["id"]
    w_b2 = client.post("/api/wallets", headers=headers_b, json={"name": "B2", "type": "bank"}).json()["data"]["id"]
    neg_fee = client.post("/api/wallets/transfer", headers=headers_b, json={
        "from_wallet_id": w_b1,
        "to_wallet_id": w_b2,
        "amount": 10000.0,
        "admin_fee": -5000.0,
    })
    assert neg_fee.status_code == 422

    overflow_tx = client.post("/api/transactions", headers=headers_b, json={
        "type": "expense",
        "amount": 1e16,
        "wallet_id": w_b1,
        "description": "Overflow test",
    })
    assert overflow_tx.status_code == 422


def test_11_default_categories_self_heal_when_inactive():
    login_res = client.post("/api/auth/login", json={
        "email": TEST_EMAIL,
        "password": TEST_PASSWORD,
    })
    headers = {"Authorization": f"Bearer {login_res.json()['data']['token']}"}

    # Simulasikan baris kategori default yang pernah ter-soft-delete di DB lama
    db = SessionLocal()
    try:
        target = db.query(Category).filter(Category.name == "Makanan & Minuman").first()
        assert target is not None
        target.is_active = False
        db.commit()
    finally:
        db.close()

    # GET /api/categories harus otomatis memulihkan kategori default agar kembali aktif
    cats = client.get("/api/categories", headers=headers).json()["data"]
    restored = next((c for c in cats if c["name"] == "Makanan & Minuman"), None)
    assert restored is not None
    assert restored["is_active"] is True

