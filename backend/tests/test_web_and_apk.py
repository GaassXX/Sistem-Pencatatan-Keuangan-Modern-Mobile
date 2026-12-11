import time
from fastapi.testclient import TestClient

from app.core.config import settings
from app.main import app

client = TestClient(app)


def test_landing_page_served_at_root():
    res = client.get("/")
    assert res.status_code == 200
    assert "text/html" in res.headers.get("content-type", "")
    assert "FinChat" in res.text
    assert "Unduh APK" in res.text
    assert "/download/apk" in res.text
    assert "/api/app-info" in res.text
    assert 'href="/masuk"' in res.text
    assert "Portal Admin Maintenance" not in res.text
    assert "/static/assets/finchat-icon.png" in res.text
    assert "/static/assets/mockup-beranda.png" in res.text
    assert "/static/assets/mockup-chatbot.png" in res.text
    assert "#4F46E5" in res.text
    assert "#7417F6" in res.text
    assert "#1E1B4B" in res.text
    assert "Sistem Pencatatan Keuangan Personal" in res.text
    assert "Catat Keuangan Tanpa Ribet" in res.text
    assert "Mahasiswa &amp; Anak Kos" in res.text
    assert "Pekerja &amp; Freelancer" in res.text
    assert "Keuangan Pribadi &amp; Rumah Tangga" in res.text
    assert "Panduan Penggunaan" in res.text
    assert "Kopi 20k" in res.text
    assert "Makan siang 35rb pakai Gopay" in res.text
    assert "Gaji 5jt masuk BCA" in res.text
    assert "Taruh file screenshot" not in res.text
    assert "Kebijakan Privasi" in res.text
    assert "Ketentuan Layanan" in res.text
    assert "11 Desember 2026" in res.text
    assert "UU PDP" in res.text
    assert "infodompetkuu@gmail.com" in res.text
    assert "in-memory bytes" in res.text
    assert "&copy; 2026 FinChat" in res.text
    assert "Dibangun dengan Flutter" not in res.text
    import re
    assert re.search(r"\bAI\b", res.text) is None


def test_static_assets_launcher_icon_served():
    for asset_name in ("finchat-icon.png", "mockup-beranda.png", "mockup-chatbot.png"):
        res = client.get(f"/static/assets/{asset_name}")
        assert res.status_code == 200, asset_name
        assert "image/png" in res.headers.get("content-type", "")
        assert res.content.startswith(b"\x89PNG\r\n\x1a\n")

    portal_res = client.get("/masuk")
    assert portal_res.status_code == 200
    assert "/static/assets/finchat-icon.png" in portal_res.text
    assert "#4F46E5" in portal_res.text
    assert "#7417F6" in portal_res.text
    assert "Akses Web Dibatasi" in portal_res.text


def test_app_info_and_download_when_no_apk_present(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "APK_DOWNLOAD_URL", "")
    monkeypatch.setattr(
        type(settings),
        "apk_downloads_dir",
        property(lambda self: tmp_path),
    )

    info_res = client.get("/api/app-info")
    assert info_res.status_code == 200, info_res.text
    info = info_res.json()
    assert info["available"] is False
    assert info["filename"] is None
    assert info["size_mb"] is None
    assert info["version"] == settings.APP_VERSION
    assert info["min_android"] == settings.MIN_ANDROID_VERSION
    assert info["download_url"] == "/download/apk"

    dl_res = client.get("/download/apk")
    assert dl_res.status_code == 404
    assert "text/html" in dl_res.headers.get("content-type", "")
    assert "Sedang Disiapkan" in dl_res.text


def test_app_info_and_download_serves_latest_local_apk(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "APK_DOWNLOAD_URL", "")
    monkeypatch.setattr(
        type(settings),
        "apk_downloads_dir",
        property(lambda self: tmp_path),
    )

    older = tmp_path / "finchat-v0.9.apk"
    newer = tmp_path / "finchat-v1.0.0.apk"
    older.write_bytes(b"PK\x03\x04old-apk")
    time.sleep(0.02)
    payload = b"PK\x03\x04" + (b"A" * 1024 * 64)
    newer.write_bytes(payload)

    info_res = client.get("/api/app-info")
    assert info_res.status_code == 200
    info = info_res.json()
    assert info["available"] is True
    assert info["filename"] == "finchat-v1.0.0.apk"
    assert info["size_mb"] == round(len(payload) / (1024 * 1024), 2)
    assert info["download_url"] == "/download/apk"

    dl_res = client.get("/download/apk")
    assert dl_res.status_code == 200
    assert dl_res.headers.get("content-type") == "application/vnd.android.package-archive"
    assert "finchat-v1.0.0.apk" in dl_res.headers.get("content-disposition", "")
    assert dl_res.content == payload


def test_app_info_and_download_redirects_external_url(monkeypatch):
    external = "https://github.com/example/finchat/releases/download/v1.0.0/finchat-release.apk"
    monkeypatch.setattr(settings, "APK_DOWNLOAD_URL", external)

    info_res = client.get("/api/app-info")
    assert info_res.status_code == 200
    info = info_res.json()
    assert info["available"] is True
    assert info["filename"] == "finchat-release.apk"
    assert info["download_url"] == "/download/apk"

    dl_res = client.get("/download/apk", follow_redirects=False)
    assert dl_res.status_code == 302
    assert dl_res.headers.get("location") == external
