import time
from datetime import datetime, timedelta
from unittest.mock import AsyncMock, patch

from fastapi.testclient import TestClient

from app.core.config import settings
from app.core.database import SessionLocal
from app.core.security import create_access_token, get_password_hash
from app.main import app
from app.models.models import EmailOTP, User
from app.routers.admin import seed_default_admin

client = TestClient(app)


_TEST_ADMIN_EMAIL = "pytest_admin_suite@example.com"
_TEST_ADMIN_PASSWORD = "AdminSuitePassword123!"


def _get_admin_headers() -> tuple[dict, dict]:
    """
    Siapkan akun admin khusus suite test agar tidak pernah mengubah atau mengunci
    akun admin asli developer (mis. infodompetkuu@gmail.com) di DB lokal.
    """
    db = SessionLocal()
    try:
        seed_default_admin(db)
        admin = db.query(User).filter(User.email == _TEST_ADMIN_EMAIL).first()
        if not admin:
            admin = User(
                name="Pytest Admin Suite",
                email=_TEST_ADMIN_EMAIL,
                password=get_password_hash(_TEST_ADMIN_PASSWORD),
                role="admin",
                is_active=True,
                is_verified=True,
                is_independent=True,
            )
            db.add(admin)
        else:
            admin.password = get_password_hash(_TEST_ADMIN_PASSWORD)
            admin.role = "admin"
            admin.is_active = True
            admin.is_verified = True
        db.commit()
    finally:
        db.close()

    res = client.post(
        "/api/auth/login",
        json={
            "email": _TEST_ADMIN_EMAIL,
            "password": _TEST_ADMIN_PASSWORD,
        },
    )
    assert res.status_code == 200, res.text
    data = res.json()["data"]
    assert data["user"]["role"] == "admin"
    return {"Authorization": f"Bearer {data['token']}"}, data["user"]


def _create_regular_user(
    prefix: str = "regular",
    *,
    is_active: bool = True,
    is_verified: bool = True,
    google_id: str | None = None,
) -> tuple[str, dict]:
    """Buat user biasa langsung di DB agar tidak menguras kuota rate limiter register test lain."""
    email = f"{prefix}_{time.time_ns()}@example.com"
    db = SessionLocal()
    try:
        user = User(
            name=f"User {prefix}",
            email=email,
            password=get_password_hash("Password123!"),
            role="personal",
            is_active=is_active,
            is_verified=is_verified,
            is_independent=True,
            google_id=google_id,
        )
        db.add(user)
        db.commit()
        db.refresh(user)
        token = create_access_token(
            {"sub": str(user.id), "email": user.email, "role": user.role}
        )
        return token, {
            "id": user.id,
            "name": user.name,
            "email": user.email,
            "role": user.role,
        }
    finally:
        db.close()


def test_admin_web_page_served():
    # /admin harus redirect 302 ke /masuk
    redir = client.get("/admin", follow_redirects=False)
    assert redir.status_code == 302
    assert redir.headers.get("location") == "/masuk"

    # /masuk menyajikan portal login & pop-up blokir non-admin
    res = client.get("/masuk")
    assert res.status_code == 200
    assert "text/html" in res.headers.get("content-type", "")
    assert "FinChat Admin" in res.text
    assert "/api/admin/overview" in res.text
    assert "Akses Web Dibatasi" in res.text
    assert "Unduh APK Android" in res.text


def test_admin_endpoints_reject_unauthenticated_and_non_admin():
    # Tanpa token -> 401
    res_unauth = client.get("/api/admin/overview")
    assert res_unauth.status_code == 401

    # User biasa -> 403 di seluruh endpoint admin
    user_token, user = _create_regular_user("nonadmin")
    headers = {"Authorization": f"Bearer {user_token}"}

    assert client.get("/api/admin/overview", headers=headers).status_code == 403
    assert client.get("/api/admin/users", headers=headers).status_code == 403
    assert (
        client.patch(
            f"/api/admin/users/{user['id']}/status",
            headers=headers,
            json={"is_active": False},
        ).status_code
        == 403
    )
    assert client.get("/api/admin/categories", headers=headers).status_code == 403
    assert (
        client.post(
            "/api/admin/categories",
            headers=headers,
            json={"name": "Hack Cat", "type": "expense"},
        ).status_code
        == 403
    )
    assert (
        client.put(
            "/api/admin/categories/1",
            headers=headers,
            json={"name": "Hack Edit"},
        ).status_code
        == 403
    )
    assert client.delete("/api/admin/categories/1", headers=headers).status_code == 403
    assert client.post("/api/admin/maintenance/cleanup", headers=headers).status_code == 403
    assert client.get("/api/admin/logs", headers=headers).status_code == 403
    assert client.get("/api/admin/settings", headers=headers).status_code == 403
    assert (
        client.patch(
            "/api/admin/settings",
            headers=headers,
            json={"maintenance_mode": True},
        ).status_code
        == 403
    )
    assert client.patch("/api/admin/profile", headers=headers, json={"name": "Hack"}).status_code == 403
    assert (
        client.post(
            "/api/admin/profile/request-email-change",
            headers=headers,
            json={"new_email": "hack@example.com"},
        ).status_code
        == 403
    )
    assert (
        client.post(
            "/api/admin/profile/confirm-email-change",
            headers=headers,
            json={"new_email": "hack@example.com", "code": "123456"},
        ).status_code
        == 403
    )


def test_admin_overview_and_users_list_and_status_update():
    admin_headers, admin_user = _get_admin_headers()
    _, regular_user = _create_regular_user("managed")
    _, unverified_user = _create_regular_user(
        "unverified",
        is_verified=False,
        google_id=f"gid_{time.time_ns()}",
    )

    # Overview dengan struktur users, activity, system
    overview_res = client.get("/api/admin/overview", headers=admin_headers)
    assert overview_res.status_code == 200, overview_res.text
    ov = overview_res.json()["data"]

    assert ov["users"]["total"] >= 3
    assert ov["users"]["active"] >= 2
    assert ov["users"]["unverified"] >= 1
    assert ov["users"]["google_users"] >= 1
    assert "inactive" in ov["users"]

    assert "total_transactions" in ov["activity"]
    assert "total_wallets" in ov["activity"]

    sys_info = ov["system"]
    assert sys_info["database_status"] == "online"
    assert isinstance(sys_info["ocr_ready"], bool)
    assert isinstance(sys_info["smtp_configured"], bool)
    assert "expired_otps_count" in sys_info
    assert "orphan_avatars_count" in sys_info
    assert "upload_dir_size_kb" in sys_info

    # List users dengan search & pastikan password tidak pernah dikirim + has_google ada
    users_res = client.get(
        "/api/admin/users",
        headers=admin_headers,
        params={"search": unverified_user["email"], "status": "unverified"},
    )
    assert users_res.status_code == 200, users_res.text
    users_list = users_res.json()["data"]
    assert len(users_list) == 1
    found = users_list[0]
    assert found["email"] == unverified_user["email"]
    assert found["has_google"] is True
    assert found["is_verified"] is False
    assert "password" not in found
    assert "password_hash" not in found

    # Filter status invalid -> 422
    bad_status = client.get(
        "/api/admin/users",
        headers=admin_headers,
        params={"status": "unknown_status"},
    )
    assert bad_status.status_code == 422

    # Admin tidak boleh menonaktifkan atau menurunkan role akunnya sendiri
    self_disable = client.patch(
        f"/api/admin/users/{admin_user['id']}/status",
        headers=admin_headers,
        json={"is_active": False},
    )
    assert self_disable.status_code == 400

    self_demote = client.patch(
        f"/api/admin/users/{admin_user['id']}/status",
        headers=admin_headers,
        json={"role": "personal"},
    )
    assert self_demote.status_code == 400

    # Nonaktifkan & verifikasi manual user biasa
    patch_res = client.patch(
        f"/api/admin/users/{regular_user['id']}/status",
        headers=admin_headers,
        json={"is_active": False, "is_verified": True},
    )
    assert patch_res.status_code == 200, patch_res.text
    assert patch_res.json()["data"]["is_active"] is False
    assert patch_res.json()["data"]["is_verified"] is True

    # Filter status=inactive harus menampilkan regular_user
    inactive_res = client.get(
        "/api/admin/users",
        headers=admin_headers,
        params={"search": regular_user["email"], "status": "inactive"},
    )
    assert inactive_res.status_code == 200
    assert len(inactive_res.json()["data"]) == 1

    # Aktifkan kembali
    reactivate_res = client.patch(
        f"/api/admin/users/{regular_user['id']}/status",
        headers=admin_headers,
        json={"is_active": True},
    )
    assert reactivate_res.status_code == 200
    assert reactivate_res.json()["data"]["is_active"] is True


def test_admin_global_categories_crud():
    admin_headers, _ = _get_admin_headers()
    user_token, user = _create_regular_user("catsync")
    user_headers = {"Authorization": f"Bearer {user_token}"}

    cat_name = f"Kategori Global {time.time_ns()}"
    create_res = client.post(
        "/api/admin/categories",
        headers=admin_headers,
        json={
            "name": cat_name,
            "type": "expense",
            "icon": "volunteer_activism",
            "color": "#7417F6",
        },
    )
    assert create_res.status_code == 201, create_res.text
    created = create_res.json()["data"]
    cat_id = created["id"]

    # Muncul di GET /api/admin/categories dan langsung sinkron ke GET /api/categories mobile
    list_res = client.get("/api/admin/categories", headers=admin_headers)
    assert list_res.status_code == 200
    ids = [c["id"] for c in list_res.json()["data"]]
    assert cat_id in ids

    mobile_cats = client.get("/api/categories", headers=user_headers).json()["data"]
    synced_cat = next((c for c in mobile_cats if c["id"] == cat_id), None)
    assert synced_cat is not None
    assert synced_cat["is_global"] is True
    assert synced_cat["icon"] == "volunteer_activism"
    assert synced_cat["color"] == "#7417F6"

    # Update via PUT /api/admin/categories/{id} -> langsung berubah di HP user
    updated_name = f"Kategori Updated {time.time_ns()}"
    update_res = client.put(
        f"/api/admin/categories/{cat_id}",
        headers=admin_headers,
        json={
            "name": updated_name,
            "type": "income",
            "icon": "payments",
            "color": "#10B981",
        },
    )
    assert update_res.status_code == 200, update_res.text
    updated = update_res.json()["data"]
    assert updated["name"] == updated_name
    assert updated["type"] == "income"
    assert updated["icon"] == "payments"
    assert updated["color"] == "#10B981"

    mobile_after_edit = client.get(
        "/api/categories",
        headers=user_headers,
        params={"type": "income"},
    ).json()["data"]
    synced_updated = next((c for c in mobile_after_edit if c["id"] == cat_id), None)
    assert synced_updated is not None
    assert synced_updated["name"] == updated_name
    assert synced_updated["icon"] == "payments"
    assert synced_updated["color"] == "#10B981"

    # Jika kategori sedang dipakai transaksi aktif, hapus harus ditolak 400 dengan pesan ramah
    from app.models.models import Income as IncomeModel
    db = SessionLocal()
    tx_id = None
    try:
        tx = IncomeModel(
            user_id=user["id"],
            category_id=cat_id,
            amount=50000,
            description="Test lock delete",
        )
        db.add(tx)
        db.commit()
        db.refresh(tx)
        tx_id = tx.id
    finally:
        db.close()

    try:
        blocked_del = client.delete(
            f"/api/admin/categories/{cat_id}",
            headers=admin_headers,
        )
        assert blocked_del.status_code == 400
        assert "sedang digunakan" in blocked_del.json()["message"]
    finally:
        db = SessionLocal()
        try:
            row = db.query(IncomeModel).filter(IncomeModel.id == tx_id).first()
            if row:
                db.delete(row)
                db.commit()
        finally:
            db.close()

    # Kategori netral tetap terlindungi jika diakses dengan include_neutral=true
    neutral_list = client.get(
        "/api/admin/categories",
        headers=admin_headers,
        params={"include_neutral": True},
    ).json()["data"]
    neutral_cats = [c for c in neutral_list if c.get("is_neutral")]
    if neutral_cats:
        put_neutral = client.put(
            f"/api/admin/categories/{neutral_cats[0]['id']}",
            headers=admin_headers,
            json={"name": "Coba Ubah Netral"},
        )
        assert put_neutral.status_code == 400

        del_neutral = client.delete(
            f"/api/admin/categories/{neutral_cats[0]['id']}",
            headers=admin_headers,
        )
        assert del_neutral.status_code == 400

    # Hapus kategori global yang sudah tidak dipakai -> hilang di Admin dan Mobile
    del_res = client.delete(f"/api/admin/categories/{cat_id}", headers=admin_headers)
    assert del_res.status_code == 200, del_res.text

    list_after = client.get("/api/admin/categories", headers=admin_headers)
    assert cat_id not in [c["id"] for c in list_after.json()["data"]]

    mobile_after_del = client.get("/api/categories", headers=user_headers).json()["data"]
    assert cat_id not in [c["id"] for c in mobile_after_del]


def test_admin_maintenance_cleanup_selective_and_full():
    admin_headers, _ = _get_admin_headers()
    _, regular_user = _create_regular_user("cleanup")

    avatars_dir = settings.avatar_upload_dir
    avatars_dir.mkdir(parents=True, exist_ok=True)

    keep_name = f"keep_{time.time_ns()}.jpg"
    orphan_name = f"orphan_{time.time_ns()}.jpg"
    keep_path = avatars_dir / keep_name
    orphan_path = avatars_dir / orphan_name

    keep_path.write_bytes(b"\xff\xd8\xff\xe0keep-avatar-data")
    orphan_payload = b"\xff\xd8\xff\xe0" + (b"x" * 2048)
    orphan_path.write_bytes(orphan_payload)

    db = SessionLocal()
    active_otp_id = None
    try:
        u = db.query(User).filter(User.id == regular_user["id"]).first()
        u.avatar_url = f"/uploads/avatars/{keep_name}"

        now = datetime.utcnow()
        expired_otp = EmailOTP(
            email="expired@example.com",
            code="111111",
            purpose="register_verify",
            expires_at=now - timedelta(minutes=30),
            is_used=False,
        )
        used_otp = EmailOTP(
            email="used@example.com",
            code="222222",
            purpose="register_verify",
            expires_at=now + timedelta(minutes=30),
            is_used=True,
        )
        active_otp = EmailOTP(
            email=f"active_{time.time_ns()}@example.com",
            code="333333",
            purpose="register_verify",
            expires_at=now + timedelta(minutes=30),
            is_used=False,
        )
        db.add_all([expired_otp, used_otp, active_otp])
        db.commit()
        db.refresh(active_otp)
        active_otp_id = active_otp.id
    finally:
        db.close()

    try:
        # 1. Cleanup OTP saja -> file orphan tetap ada
        otp_only = client.post(
            "/api/admin/maintenance/cleanup",
            headers=admin_headers,
            json={"clean_otps": True, "clean_orphan_files": False},
        )
        assert otp_only.status_code == 200, otp_only.text
        otp_summary = otp_only.json()["data"]
        assert otp_summary["deleted_otps"] >= 2
        assert otp_summary["deleted_orphan_files"] == 0
        assert orphan_path.exists()

        # 2. Cleanup orphan files saja -> file orphan terhapus, keep_path aman
        files_only = client.post(
            "/api/admin/maintenance/cleanup",
            headers=admin_headers,
            json={"clean_otps": False, "clean_orphan_files": True},
        )
        assert files_only.status_code == 200, files_only.text
        file_summary = files_only.json()["data"]
        assert file_summary["deleted_otps"] == 0
        assert file_summary["deleted_orphan_files"] >= 1
        assert file_summary["freed_bytes"] >= len(orphan_payload)
        assert file_summary["freed_kb"] >= 2.0

        assert not orphan_path.exists()
        assert keep_path.exists()

        # OTP aktif belum kedaluwarsa tetap aman
        db = SessionLocal()
        try:
            still_there = db.query(EmailOTP).filter(EmailOTP.id == active_otp_id).first()
            assert still_there is not None
            db.delete(still_there)
            u = db.query(User).filter(User.id == regular_user["id"]).first()
            if u:
                u.avatar_url = None
            db.commit()
        finally:
            db.close()
    finally:
        if keep_path.exists():
            keep_path.unlink()
        if orphan_path.exists():
            orphan_path.unlink()


def test_admin_profile_name_email_otp_and_password_otp():
    isolated_email = f"admin_prof_{time.time_ns()}@example.com"
    isolated_password = "AdminIsolatedPass123!"
    new_email = f"admin_new_{time.time_ns()}@example.com"
    isolated_id = None

    db = SessionLocal()
    try:
        adm = User(
            name="Admin Profile Tester",
            email=isolated_email,
            password=get_password_hash(isolated_password),
            role="admin",
            is_active=True,
            is_verified=True,
            is_independent=True,
        )
        db.add(adm)
        db.commit()
        db.refresh(adm)
        isolated_id = adm.id
    finally:
        db.close()

    login_res = client.post(
        "/api/auth/login",
        json={"email": isolated_email, "password": isolated_password},
    )
    assert login_res.status_code == 200, login_res.text
    admin_headers = {"Authorization": f"Bearer {login_res.json()['data']['token']}"}

    try:
        # 1. Edit nama admin
        name_res = client.patch(
            "/api/admin/profile",
            headers=admin_headers,
            json={"name": "Admin FinChat Baru"},
        )
        assert name_res.status_code == 200, name_res.text
        assert name_res.json()["data"]["name"] == "Admin FinChat Baru"

        # 2. Request OTP ganti email admin
        with patch("app.routers.admin.send_otp_email", new_callable=AsyncMock, return_value=True):
            req_otp = client.post(
                "/api/admin/profile/request-email-change",
                headers=admin_headers,
                json={"new_email": new_email},
            )
            assert req_otp.status_code == 200, req_otp.text
            assert req_otp.json()["data"]["new_email"] == new_email

            # Cooldown 60 detik harus menolak permintaan ulang langsung (429)
            cooldown_res = client.post(
                "/api/admin/profile/request-email-change",
                headers=admin_headers,
                json={"new_email": new_email},
            )
            assert cooldown_res.status_code == 429

        # Ambil kode OTP dari DB
        db = SessionLocal()
        try:
            otp_row = (
                db.query(EmailOTP)
                .filter(
                    EmailOTP.email == new_email,
                    EmailOTP.purpose == "change_email",
                    EmailOTP.is_used == False,
                )
                .order_by(EmailOTP.id.desc())
                .first()
            )
            assert otp_row is not None
            real_code = otp_row.code
        finally:
            db.close()

        # OTP salah -> 422
        wrong_code = "000000" if real_code != "000000" else "999999"
        bad_confirm = client.post(
            "/api/admin/profile/confirm-email-change",
            headers=admin_headers,
            json={"new_email": new_email, "code": wrong_code},
        )
        assert bad_confirm.status_code == 422

        # OTP benar -> 200, email berubah & token baru dikembalikan
        ok_confirm = client.post(
            "/api/admin/profile/confirm-email-change",
            headers=admin_headers,
            json={"new_email": new_email, "code": real_code},
        )
        assert ok_confirm.status_code == 200, ok_confirm.text
        ok_data = ok_confirm.json()["data"]
        assert ok_data["email"] == new_email
        assert ok_data["is_verified"] is True
        assert ok_data.get("token")

        # 3. Ganti kata sandi admin via /api/auth/forgot-password + /api/auth/reset-password
        with patch("app.routers.auth.send_otp_email", new_callable=AsyncMock, return_value=True):
            fp_res = client.post(
                "/api/auth/forgot-password",
                json={"email": new_email},
            )
            assert fp_res.status_code == 200, fp_res.text

        db = SessionLocal()
        try:
            pwd_otp = (
                db.query(EmailOTP)
                .filter(
                    EmailOTP.email == new_email,
                    EmailOTP.purpose == "reset_password",
                    EmailOTP.is_used == False,
                )
                .order_by(EmailOTP.id.desc())
                .first()
            )
            assert pwd_otp is not None
            pwd_code = pwd_otp.code
        finally:
            db.close()

        rp_res = client.post(
            "/api/auth/reset-password",
            json={
                "email": new_email,
                "code": pwd_code,
                "new_password": "NewAdminPassword99!",
            },
        )
        assert rp_res.status_code == 200, rp_res.text

        # Pastikan login dengan email baru + password baru berhasil
        login_new = client.post(
            "/api/auth/login",
            json={"email": new_email, "password": "NewAdminPassword99!"},
        )
        assert login_new.status_code == 200, login_new.text
    finally:
        db = SessionLocal()
        try:
            if isolated_id is not None:
                db.query(User).filter(User.id == isolated_id).delete(synchronize_session=False)
            db.query(EmailOTP).filter(
                EmailOTP.email.in_([isolated_email, new_email])
            ).delete(synchronize_session=False)
            db.commit()
        finally:
            db.close()


def test_seed_default_admin_creates_account_for_configured_email():
    seeded_email = f"seeded_admin_{time.time_ns()}@example.com"
    db = SessionLocal()
    try:
        with (
            patch.object(settings, "ADMIN_EMAIL", seeded_email),
            patch.object(settings, "ADMIN_PASSWORD", "SeedPass123!"),
            patch("app.routers.admin.LEGACY_DEFAULT_ADMIN_EMAIL", f"nonexistent_{time.time_ns()}@finchat.local"),
        ):
            created = seed_default_admin(db)
            assert created is not None
            assert created.email == seeded_email
            assert created.role == "admin"
            assert created.is_active is True
            assert created.is_verified is True
    finally:
        db.query(User).filter(User.email == seeded_email).delete(synchronize_session=False)
        db.commit()
        db.close()


def test_admin_audit_logs_and_server_error_logs():
    from app.services.system_monitor import clear_server_error_logs, record_server_error

    clear_server_error_logs()
    admin_headers, admin_user = _get_admin_headers()

    # Buat lalu hapus 1 kategori global untuk memicu audit log CREATE_CATEGORY & DELETE_CATEGORY
    cat_name = f"AuditCat {time.time_ns()}"
    create_res = client.post(
        "/api/admin/categories",
        headers=admin_headers,
        json={"name": cat_name, "type": "expense", "icon": "category", "color": "#4F46E5"},
    )
    assert create_res.status_code == 201, create_res.text
    cat_id = create_res.json()["data"]["id"]

    del_res = client.delete(f"/api/admin/categories/{cat_id}", headers=admin_headers)
    assert del_res.status_code == 200, del_res.text

    # Simulasikan error SMTP & pastikan nilai sensitif (password/token/otp) disensor
    record_server_error(
        source="SMTP",
        endpoint="SMTP/send_otp_email",
        message="SMTP auth failed password=SuperSecret123 otp=654321",
    )

    logs_res = client.get("/api/admin/logs", headers=admin_headers)
    assert logs_res.status_code == 200, logs_res.text
    payload = logs_res.json()["data"]
    audit_logs = payload["audit_logs"]
    error_logs = payload["error_logs"]

    actions = [row["action"] for row in audit_logs]
    assert "LOGIN_ADMIN" in actions
    assert "CREATE_CATEGORY" in actions
    assert "DELETE_CATEGORY" in actions
    assert any(row["admin_email"] == admin_user["email"] for row in audit_logs)

    assert len(error_logs) >= 1
    assert error_logs[0]["source"] == "SMTP"
    assert "SuperSecret123" not in error_logs[0]["message"]
    assert "654321" not in error_logs[0]["message"]
    assert "[REDACTED]" in error_logs[0]["message"]

    clear_server_error_logs()


def test_admin_maintenance_mode_blocks_mobile_and_allows_admin():
    admin_headers, _ = _get_admin_headers()
    user_token, _ = _create_regular_user("maint_mobile")
    user_headers = {"Authorization": f"Bearer {user_token}"}

    # Default harus False (Normal Operasional)
    get_res = client.get("/api/admin/settings", headers=admin_headers)
    assert get_res.status_code == 200, get_res.text
    assert get_res.json()["data"]["maintenance_mode"] is False

    try:
        # Aktifkan Mode Pemeliharaan
        enable_res = client.patch(
            "/api/admin/settings",
            headers=admin_headers,
            json={"maintenance_mode": True},
        )
        assert enable_res.status_code == 200, enable_res.text
        assert enable_res.json()["data"]["maintenance_mode"] is True

        expected_msg = (
            "Sistem FinChat sedang dalam pemeliharaan berkala. "
            "Silakan coba beberapa saat lagi."
        )

        # Endpoint API mobile harus mengembalikan 503 + pesan pemeliharaan
        for method, path, extra in [
            ("GET", "/api/transactions", {"headers": user_headers}),
            ("GET", "/api/wallets", {"headers": user_headers}),
            ("GET", "/api/budgets", {"headers": user_headers}),
            ("GET", "/api/savings", {"headers": user_headers}),
            ("GET", "/api/debts", {"headers": user_headers}),
            ("GET", "/api/reports/summary", {"headers": user_headers}),
            ("POST", "/api/chat-bot/parse-and-save", {"headers": user_headers, "json": {"message": "kopi 15k"}}),
            ("GET", "/api/dashboard/stats", {"headers": user_headers}),
            ("GET", "/api/categories", {"headers": user_headers}),
            ("POST", "/api/auth/register", {"json": {"name": "A", "email": "a@example.com", "password": "Password123!"}}),
            ("POST", "/api/auth/google", {"json": {"id_token": "dummy"}}),
        ]:
            resp = client.request(method, path, **extra)
            assert resp.status_code == 503, f"Expected 503 on {method} {path}, got {resp.status_code}: {resp.text}"
            assert resp.json().get("detail") == expected_msg

        # Endpoint publik, login, me, dan seluruh /api/admin/* HARUS tetap bisa diakses
        assert client.get("/").status_code == 200
        assert client.get("/masuk").status_code == 200
        assert client.get("/admin", follow_redirects=False).status_code == 302
        assert client.get("/api/app-info").status_code == 200
        assert client.get("/api/auth/me", headers=admin_headers).status_code == 200
        assert client.get("/api/admin/overview", headers=admin_headers).status_code == 200
        assert client.get("/api/admin/settings", headers=admin_headers).status_code == 200
        logs_res = client.get("/api/admin/logs", headers=admin_headers)
        assert logs_res.status_code == 200
        assert any(r["action"] == "TOGGLE_MAINTENANCE" for r in logs_res.json()["data"]["audit_logs"])
    finally:
        # Matikan kembali Mode Pemeliharaan
        disable_res = client.patch(
            "/api/admin/settings",
            headers=admin_headers,
            json={"maintenance_mode": False},
        )
        assert disable_res.status_code == 200, disable_res.text
        assert disable_res.json()["data"]["maintenance_mode"] is False

    # Setelah dimatikan, endpoint mobile kembali berjalan normal (200)
    assert client.get("/api/wallets", headers=user_headers).status_code == 200
    assert client.get("/api/categories", headers=user_headers).status_code == 200
