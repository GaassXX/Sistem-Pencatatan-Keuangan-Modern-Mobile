import pytest
import time
from datetime import date, datetime, timedelta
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


def test_12_profile_email_change_otp_and_change_password():
    email_orig = f"profile_test_{time.time_ns()}@example.com"
    email_new = f"profile_new_{time.time_ns()}@example.com"
    token = _register_and_verify_user(email_orig, TEST_PASSWORD, name="Profile Tester")
    headers = {"Authorization": f"Bearer {token}"}

    # 1. Ganti nama saja (email sama) tidak butuh OTP
    res_name = client.put("/api/auth/me", headers=headers, json={
        "name": "Profile Tester Baru",
        "email": email_orig,
    })
    assert res_name.status_code == 200
    assert res_name.json()["data"]["name"] == "Profile Tester Baru"
    assert res_name.json()["data"]["email"] == email_orig

    # 2. Ganti email tanpa OTP harus ditolak 422
    res_no_otp = client.put("/api/auth/me", headers=headers, json={
        "name": "Profile Tester Baru",
        "email": email_new,
    })
    assert res_no_otp.status_code == 422

    # 3. Minta OTP ganti email ke email baru
    req_otp = client.post("/api/auth/me/request-email-change", headers=headers, json={
        "new_email": email_new,
    })
    assert req_otp.status_code == 200
    assert req_otp.json()["data"]["cooldown_seconds"] == 60

    # Ambil OTP terbaru dari DB
    db = SessionLocal()
    try:
        otp_row = (
            db.query(EmailOTP)
            .filter(EmailOTP.email == email_new, EmailOTP.purpose == "change_email", EmailOTP.is_used == False)
            .order_by(EmailOTP.id.desc())
            .first()
        )
        assert otp_row is not None
        otp_code = otp_row.code
    finally:
        db.close()

    # 4. Konfirmasi perubahan email dengan OTP 6 digit
    res_email = client.put("/api/auth/me", headers=headers, json={
        "name": "Profile Verified",
        "email": email_new,
        "email_otp": otp_code,
    })
    assert res_email.status_code == 200
    assert res_email.json()["data"]["email"] == email_new
    assert res_email.json()["data"]["is_verified"] is True

    # 5. Ubah kata sandi Mode 1 (sandi lama salah -> 422, benar -> 200)
    res_wrong = client.post("/api/auth/change-password", headers=headers, json={
        "current_password": "salah_password",
        "new_password": "newpass123",
        "new_password_confirmation": "newpass123",
    })
    assert res_wrong.status_code == 422

    res_change = client.post("/api/auth/change-password", headers=headers, json={
        "current_password": TEST_PASSWORD,
        "new_password": "newpass123",
        "new_password_confirmation": "newpass123",
    })
    assert res_change.status_code == 200

    # Login dengan email baru + password baru harus sukses
    login_new = client.post("/api/auth/login", json={
        "email": email_new,
        "password": "newpass123",
    })
    assert login_new.status_code == 200

    # 6. Ubah kata sandi Mode 2 (OTP forgot-password -> reset-password)
    res_forgot = client.post("/api/auth/forgot-password", json={"email": email_new})
    assert res_forgot.status_code == 200

    db = SessionLocal()
    try:
        reset_otp = (
            db.query(EmailOTP)
            .filter(EmailOTP.email == email_new, EmailOTP.purpose == "reset_password", EmailOTP.is_used == False)
            .order_by(EmailOTP.id.desc())
            .first()
        )
        assert reset_otp is not None
        reset_code = reset_otp.code
    finally:
        db.close()

    res_reset = client.post("/api/auth/reset-password", json={
        "email": email_new,
        "code": reset_code,
        "new_password": "otpnewpass456",
    })
    assert res_reset.status_code == 200

    login_after_reset = client.post("/api/auth/login", json={
        "email": email_new,
        "password": "otpnewpass456",
    })
    assert login_after_reset.status_code == 200


def test_13_delete_account_permanently_and_release_email():
    """
    Pengujian penghapusan akun permanen (DELETE /api/auth/me):
    - Menolak jika confirm_text bukan HAPUS (422) atau kata sandi salah (422).
    - Menghapus akun, transaksi, dompet, transfer, tabungan, utang, anggaran,
      kategori pribadi, OTP, serta file avatar; mencabut token JWT; dan membebaskan
      email agar dapat digunakan mendaftar ulang.
    - Mendukung penghapusan akun Google (tanpa password) & menolak penghapusan akun admin (403).
    """
    from app.core.config import settings
    from app.core.security import create_access_token, get_password_hash
    from app.models.models import (
        Budget,
        Category,
        Debt,
        Expense,
        Income,
        Saving,
        SavingDeposit,
        Wallet,
        WalletTransfer,
    )

    ts = time.time_ns()
    email = f"delete_me_{ts}@example.com"
    raw_password = "DeletePass123!"
    avatar_name = f"user_del_test_{ts}.png"
    avatar_dir = settings.avatar_upload_dir
    avatar_dir.mkdir(parents=True, exist_ok=True)
    avatar_path = avatar_dir / avatar_name
    avatar_path.write_bytes(b"\x89PNG\r\n\x1a\n" + b"0" * 32)

    # Buat user lengkap beserta seluruh entitas relasional
    db = SessionLocal()
    try:
        user = User(
            name="User Akan Dihapus",
            email=email,
            password=get_password_hash(raw_password),
            role="personal",
            is_active=True,
            is_verified=True,
            is_independent=True,
            avatar_url=f"/uploads/avatars/{avatar_name}",
        )
        db.add(user)
        db.commit()
        db.refresh(user)
        uid = user.id

        w1 = Wallet(user_id=uid, name="Tunai Hapus", type="cash", initial_balance=50000)
        w2 = Wallet(user_id=uid, name="Bank Hapus", type="bank", initial_balance=100000)
        db.add_all([w1, w2])
        db.commit()
        db.refresh(w1)
        db.refresh(w2)

        private_cat = Category(name=f"PrivCat_{ts}", type="expense", created_by=uid, is_active=True)
        db.add(private_cat)
        db.commit()
        db.refresh(private_cat)

        debt = Debt(user_id=uid, type="debt", person_name="Budi", amount=20000, status="unpaid")
        saving = Saving(user_id=uid, name="Dana Darurat", target_amount=500000, current_amount=50000)
        db.add_all([debt, saving])
        db.commit()
        db.refresh(debt)
        db.refresh(saving)

        db.add_all([
            SavingDeposit(saving_id=saving.id, user_id=uid, wallet_id=w1.id, amount=50000),
            Income(user_id=uid, category_id=private_cat.id, wallet_id=w1.id, debt_id=debt.id, amount=10000, description="Inc"),
            Expense(user_id=uid, category_id=private_cat.id, wallet_id=w1.id, debt_id=debt.id, amount=5000, description="Exp"),
            Budget(user_id=uid, category_id=private_cat.id, limit_amount=200000, period="monthly"),
            WalletTransfer(user_id=uid, from_wallet_id=w1.id, to_wallet_id=w2.id, amount=10000),
            EmailOTP(email=email, code="123456", purpose="register_verify", expires_at=datetime.utcnow() + timedelta(minutes=10)),
        ])
        db.commit()
        global_cat_count_before = db.query(Category).filter(Category.created_by.is_(None)).count()
    finally:
        db.close()

    token = create_access_token({"sub": str(uid), "email": email, "role": "personal"})
    headers = {"Authorization": f"Bearer {token}"}

    # 1. Confirm text salah -> 422
    bad_confirm = client.request("DELETE", "/api/auth/me", headers=headers, json={
        "password": raw_password,
        "confirm_text": "BATAL",
    })
    assert bad_confirm.status_code == 422

    # 2. Password salah -> 422
    bad_pwd = client.request("DELETE", "/api/auth/me", headers=headers, json={
        "password": "WrongPassword99!",
        "confirm_text": "HAPUS",
    })
    assert bad_pwd.status_code == 422

    # 3. Valid delete -> 200
    ok_del = client.request("DELETE", "/api/auth/me", headers=headers, json={
        "password": raw_password,
        "confirm_text": "HAPUS",
    })
    assert ok_del.status_code == 200, ok_del.text
    assert ok_del.json()["success"] is True

    # 4. Token lama langsung ditolak (401)
    me_after = client.get("/api/auth/me", headers=headers)
    assert me_after.status_code == 401

    # 5. Login dengan email lama gagal (401)
    login_after = client.post("/api/auth/login", json={"email": email, "password": raw_password})
    assert login_after.status_code == 401

    # 6. Verifikasi DB bersih total & file avatar terhapus & kategori global tetap utuh
    assert not avatar_path.exists()
    db = SessionLocal()
    try:
        assert db.query(User).filter(User.id == uid).first() is None
        assert db.query(User).filter(User.email == email).first() is None
        assert db.query(Wallet).filter(Wallet.user_id == uid).count() == 0
        assert db.query(WalletTransfer).filter(WalletTransfer.user_id == uid).count() == 0
        assert db.query(Income).filter(Income.user_id == uid).count() == 0
        assert db.query(Expense).filter(Expense.user_id == uid).count() == 0
        assert db.query(Budget).filter(Budget.user_id == uid).count() == 0
        assert db.query(Debt).filter(Debt.user_id == uid).count() == 0
        assert db.query(Saving).filter(Saving.user_id == uid).count() == 0
        assert db.query(SavingDeposit).filter(SavingDeposit.user_id == uid).count() == 0
        assert db.query(Category).filter(Category.created_by == uid).count() == 0
        assert db.query(EmailOTP).filter(EmailOTP.email == email).count() == 0
        assert db.query(Category).filter(Category.created_by.is_(None)).count() == global_cat_count_before
    finally:
        db.close()

    # 7. Email yang sudah dicabut bisa dipakai mendaftar ulang secara normal
    from app.core.rate_limit import register_rate_limiter
    register_rate_limiter.reset("register:ip:testclient")
    with patch("app.routers.auth.send_otp_email", new_callable=AsyncMock, return_value=True):
        rereg = client.post("/api/auth/register", json={
            "name": "User Daftar Ulang",
            "email": email,
            "password": raw_password,
            "password_confirmation": raw_password,
        })
    assert rereg.status_code == 201, rereg.text
    register_rate_limiter.reset("register:ip:testclient")
    # Bersihkan user hasil daftar ulang
    db = SessionLocal()
    try:
        rereg_user = db.query(User).filter(User.email == email).first()
        if rereg_user:
            db.query(Wallet).filter(Wallet.user_id == rereg_user.id).delete(synchronize_session=False)
            db.query(EmailOTP).filter(EmailOTP.email == email).delete(synchronize_session=False)
            db.delete(rereg_user)
            db.commit()
    finally:
        db.close()

    # 8. Akun Google bisa dihapus dengan confirm_text="HAPUS" tanpa password
    google_email = f"delete_google_{ts}@example.com"
    db = SessionLocal()
    try:
        g_user = User(
            name="Google User",
            email=google_email,
            password=get_password_hash("random_secret_xyz"),
            google_id=f"google_sub_{ts}",
            role="personal",
            is_active=True,
            is_verified=True,
            is_independent=True,
        )
        db.add(g_user)
        db.commit()
        db.refresh(g_user)
        g_uid = g_user.id
    finally:
        db.close()

    g_token = create_access_token({"sub": str(g_uid), "email": google_email, "role": "personal"})
    g_headers = {"Authorization": f"Bearer {g_token}"}
    me_g = client.get("/api/auth/me", headers=g_headers)
    assert me_g.status_code == 200
    assert me_g.json()["data"]["has_google"] is True

    g_del = client.request("DELETE", "/api/auth/me", headers=g_headers, json={"confirm_text": "HAPUS"})
    assert g_del.status_code == 200, g_del.text

    # 9. Akun admin ditolak menghapus diri lewat endpoint mobile (403)
    adm_email = f"admin_nodel_{ts}@example.com"
    db = SessionLocal()
    try:
        a_user = User(
            name="Admin Guard",
            email=adm_email,
            password=get_password_hash("AdminPass123!"),
            role="admin",
            is_active=True,
            is_verified=True,
            is_independent=True,
        )
        db.add(a_user)
        db.commit()
        db.refresh(a_user)
        a_uid = a_user.id
    finally:
        db.close()

    try:
        a_token = create_access_token({"sub": str(a_uid), "email": adm_email, "role": "admin"})
        a_del = client.request(
            "DELETE",
            "/api/auth/me",
            headers={"Authorization": f"Bearer {a_token}"},
            json={"password": "AdminPass123!", "confirm_text": "HAPUS"},
        )
        assert a_del.status_code == 403
    finally:
        db = SessionLocal()
        try:
            db.query(User).filter(User.id == a_uid).delete(synchronize_session=False)
            db.commit()
        finally:
            db.close()



