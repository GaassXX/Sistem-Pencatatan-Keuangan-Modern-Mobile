import time
from unittest.mock import AsyncMock, patch

import pytest
from fastapi.testclient import TestClient

from app.core.database import Base, SessionLocal, engine
from app.main import app
from app.models.models import EmailOTP, Expense, Income, User
from app.services.receipt_ocr_service import (
    MAX_RECEIPT_SIZE_BYTES,
    ReceiptUnreadableError,
    detect_suggested_wallet,
    extract_merchant_or_recipient,
    extract_receipt_total,
    group_ocr_items_to_lines,
    parse_ocr_lines_to_draft,
)

client = TestClient(app)

SAMPLE_WALLETS = [
    {"id": 1, "name": "Uang Tunai", "type": "cash"},
    {"id": 2, "name": "BCA Utama", "type": "bank"},
    {"id": 3, "name": "Mandiri Livin", "type": "bank"},
    {"id": 4, "name": "GoPay", "type": "emoney"},
    {"id": 5, "name": "DANA", "type": "emoney"},
]

SAMPLE_CATEGORIES = [
    {"id": 10, "name": "Makanan & Minuman", "type": "expense"},
    {"id": 11, "name": "Belanja Bulanan", "type": "expense"},
    {"id": 12, "name": "Transportasi", "type": "expense"},
    {"id": 13, "name": "Tagihan & Utilitas", "type": "expense"},
    {"id": 14, "name": "Lain-lain", "type": "expense"},
]

# PNG 1x1 valid header + bytes
VALID_PNG_BYTES = (
    b"\x89PNG\r\n\x1a\n"
    b"\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x02\x00\x00\x00\x90wS\xde"
    b"\x00\x00\x00\x0cIDATx\x9cc\xf8\xcf\xc0\x00\x00\x03\x01\x01\x00\x18\xdd\x8d\xb0"
    b"\x00\x00\x00\x00IEND\xaeB`\x82"
)


def test_group_ocr_items_combines_same_row():
    items = [
        ([[10, 10], [100, 10], [100, 30], [10, 30]], "INDOMARET", 0.99),
        ([[10, 80], [90, 80], [90, 100], [10, 100]], "TOTAL", 0.98),
        ([[200, 82], [290, 82], [290, 102], [200, 102]], "Rp 47.500", 0.97),
    ]
    lines = group_ocr_items_to_lines(items)
    assert lines == ["INDOMARET", "TOTAL Rp 47.500"]


def test_parse_paper_receipt_ignores_cash_change_discount_subtotal_ppn():
    lines = [
        "INDOMARET MARGONDA",
        "JL. MARGONDA RAYA NO 10",
        "08/12/2026 14:25:10",
        "INDOMIE GORENG 2 7.000",
        "AQUA 600ML 1 4.000",
        "SUBTOTAL 11.000",
        "DISKON 1.000",
        "PPN 1.100",
        "GRAND TOTAL Rp 11.100",
        "TUNAI 50.000",
        "KEMBALI 38.900",
    ]
    draft = parse_ocr_lines_to_draft(lines, SAMPLE_WALLETS, SAMPLE_CATEGORIES)
    assert draft["is_draft"] is True
    assert draft["type"] == "expense"
    assert draft["amount"] == 11100.0
    assert "INDOMARET" in draft["description"].upper()
    assert draft["category_id"] == 11
    assert draft["suggested_wallet_id"] == 1
    assert draft["suggested_wallet_name"] == "Uang Tunai"


def test_parse_mbanking_bca_screenshot_ignores_admin_fee_and_detects_sender_wallet():
    lines = [
        "m-Transfer",
        "BERHASIL",
        "08/12/2026 18:10:02",
        "Penerima",
        "WARUNG KOPI NUSANTARA",
        "Bank Tujuan: MANDIRI",
        "Nominal",
        "Rp 65.000,00",
        "Biaya Admin Rp 2.500,00",
        "Total Bayar",
        "Rp 67.500,00",
    ]
    draft = parse_ocr_lines_to_draft(lines, SAMPLE_WALLETS, SAMPLE_CATEGORIES)
    assert draft["amount"] == 67500.0
    assert draft["description"] == "WARUNG KOPI NUSANTARA"
    assert draft["category_id"] == 10  # Makanan & Minuman (KOPI / WARUNG)
    assert draft["suggested_wallet_id"] == 2  # BCA Utama (bukan Mandiri penerima)
    assert draft["suggested_wallet_name"] == "BCA Utama"


def test_parse_debit_receipt_with_zero_change_does_not_pick_cash():
    lines = [
        "STARBUCKS COFFEE",
        "LATTE GRANDE 59.000",
        "TOTAL BAYAR 59.000",
        "DEBIT BCA 59.000",
        "KEMBALI 0",
    ]
    wallet_id, wallet_name, hint = detect_suggested_wallet(lines, SAMPLE_WALLETS)
    assert wallet_id == 2
    assert wallet_name == "BCA Utama"
    assert hint == "BCA"


def test_parse_pln_indomaret_cash_receipt_overrides_header_bank_and_sets_pln_category():
    lines = [
        "INDOMARET",
        "MITRA BANK MANDIRI",
        "STRUK PEMBELIAN LISTRIK PRABAYAR",
        "STROOM/TOKEN : 1234-5678-9012-3456-7890",
        "RP STROOM/TOKEN : 100,000",
        "BIAYA ADMIN : 2,500",
        "TOTAL BAYAR : 102,500",
        "TUNAI : 200,000",
        "KEMBALI : 97,500",
    ]
    draft = parse_ocr_lines_to_draft(lines, SAMPLE_WALLETS, SAMPLE_CATEGORIES)
    assert draft["amount"] == 102500.0
    assert draft["description"] == "Token Listrik PLN"
    assert draft["category_id"] == 13  # Tagihan & Utilitas (bukan Belanja Bulanan)
    assert draft["suggested_wallet_id"] == 1  # Uang Tunai (mengalahkan BANK MANDIRI di header)
    assert draft["suggested_wallet_name"] == "Uang Tunai"
    assert draft["detected_payment_hint"] == "Tunai"


def test_no_payment_clue_returns_null_wallet():
    lines = [
        "TOKO BUKU SEJAHTERA",
        "BUKU CATATAN 25.000",
        "TOTAL 25.000",
    ]
    draft = parse_ocr_lines_to_draft(lines, SAMPLE_WALLETS, SAMPLE_CATEGORIES)
    assert draft["amount"] == 25000.0
    assert draft["suggested_wallet_id"] is None
    assert draft["suggested_wallet_name"] is None


def test_unreadable_receipt_raises_friendly_error():
    with pytest.raises(ReceiptUnreadableError):
        parse_ocr_lines_to_draft(["BURAM TIDAK TERBACA"], SAMPLE_WALLETS, SAMPLE_CATEGORIES)


def test_fallback_largest_reasonable_amount():
    lines = [
        "WARUNG SOTO LAMONGAN",
        "SOTO AYAM 18.000",
        "ES TEH 5.000",
        "Rp 23.000",
    ]
    assert extract_receipt_total(lines) == 23000.0
    assert "WARUNG SOTO" in extract_merchant_or_recipient(lines).upper()


@pytest.fixture(scope="module")
def auth_headers():
    Base.metadata.create_all(bind=engine)
    email = f"ocr_test_{time.time_ns()}@example.com"
    password = "Password123!"
    with patch("app.routers.auth.send_otp_email", new_callable=AsyncMock, return_value=True):
        reg = client.post(
            "/api/auth/register",
            json={
                "name": "OCR Tester",
                "email": email,
                "password": password,
                "password_confirmation": password,
                "account_type": "independent",
            },
        )
    assert reg.status_code == 201

    db = SessionLocal()
    try:
        otp = (
            db.query(EmailOTP)
            .filter(
                EmailOTP.email == email.lower(),
                EmailOTP.purpose == "register_verify",
                EmailOTP.is_used == False,
            )
            .order_by(EmailOTP.id.desc())
            .first()
        )
        assert otp is not None
        code = otp.code
    finally:
        db.close()

    ver = client.post(
        "/api/auth/verify-email",
        json={"email": email, "code": code},
    )
    assert ver.status_code == 200
    token = ver.json()["data"]["token"]
    headers = {"Authorization": f"Bearer {token}"}

    # Buat dompet Tunai dan BCA
    client.post(
        "/api/wallets",
        headers=headers,
        json={"name": "Uang Tunai", "type": "cash", "initial_balance": 100000},
    )
    client.post(
        "/api/wallets",
        headers=headers,
        json={"name": "BCA Mobile", "type": "bank", "initial_balance": 500000},
    )
    return headers, email


def test_scan_receipt_endpoint_returns_draft_without_saving_db(auth_headers):
    headers, email = auth_headers

    mock_ocr_items = [
        ([[10, 10], [180, 10], [180, 30], [10, 30]], "ALFAMART DEPOK", 0.99),
        ([[10, 60], [100, 60], [100, 80], [10, 80]], "TOTAL BAYAR", 0.98),
        ([[180, 60], [280, 60], [280, 80], [180, 80]], "Rp 34.500", 0.98),
        ([[10, 100], [140, 100], [140, 120], [10, 120]], "DEBIT BCA", 0.97),
    ]

    db = SessionLocal()
    try:
        user = db.query(User).filter(User.email == email).first()
        before_exp = db.query(Expense).filter(Expense.user_id == user.id).count()
        before_inc = db.query(Income).filter(Income.user_id == user.id).count()
    finally:
        db.close()

    with patch(
        "app.services.receipt_ocr_service.run_ocr_on_bytes",
        return_value=mock_ocr_items,
    ):
        res = client.post(
            "/api/chat-bot/scan-receipt",
            headers=headers,
            files={"file": ("struk.png", VALID_PNG_BYTES, "image/png")},
        )

    assert res.status_code == 200
    body = res.json()
    assert body["success"] is True
    draft = body["data"]
    assert draft["is_draft"] is True
    assert draft["amount"] == 34500.0
    assert "ALFAMART" in draft["description"].upper()
    assert draft["suggested_wallet_name"] == "BCA Mobile"
    assert draft["suggested_wallet_id"] is not None

    # Pastikan TIDAK ada transaksi yang langsung tersimpan ke database
    db = SessionLocal()
    try:
        user = db.query(User).filter(User.email == email).first()
        after_exp = db.query(Expense).filter(Expense.user_id == user.id).count()
        after_inc = db.query(Income).filter(Income.user_id == user.id).count()
    finally:
        db.close()
    assert after_exp == before_exp
    assert after_inc == before_inc


def test_scan_receipt_validation_and_hidden_alias(auth_headers):
    headers, _ = auth_headers

    # Ekstensi tidak didukung -> 422
    bad_ext = client.post(
        "/api/chat-bot/scan-receipt",
        headers=headers,
        files={"file": ("struk.txt", b"hello world", "text/plain")},
    )
    assert bad_ext.status_code == 422

    # Header bukan gambar valid -> 422
    fake_img = client.post(
        "/api/chat-bot/scan-receipt",
        headers=headers,
        files={"file": ("struk.png", b"not-a-real-png-header-bytes", "image/png")},
    )
    assert fake_img.status_code == 422

    # Melebihi 5 MB -> 413
    oversized = client.post(
        "/api/chat-bot/scan-receipt",
        headers=headers,
        files={
            "file": (
                "big.png",
                VALID_PNG_BYTES + (b"\x00" * (MAX_RECEIPT_SIZE_BYTES + 1024)),
                "image/png",
            )
        },
    )
    assert oversized.status_code == 413

    # Alias /api/chatbot/scan-receipt aktif tetapi tersembunyi dari OpenAPI schema
    schema = client.get("/openapi.json").json()
    assert "/api/chat-bot/scan-receipt" in schema["paths"]
    assert "/api/chatbot/scan-receipt" not in schema["paths"]

    with patch(
        "app.services.receipt_ocr_service.run_ocr_on_bytes",
        return_value=[([[10, 10], [100, 10], [100, 30], [10, 30]], "TOTAL 15.000", 0.99)],
    ):
        alias_res = client.post(
            "/api/chatbot/scan-receipt",
            headers=headers,
            files={"file": ("struk.png", VALID_PNG_BYTES, "image/png")},
        )
    assert alias_res.status_code == 200
    assert alias_res.json()["data"]["amount"] == 15000.0
