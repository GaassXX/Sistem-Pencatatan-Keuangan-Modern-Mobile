import os
from pathlib import Path
from pydantic_settings import BaseSettings

# Selalu cari .env relatif terhadap folder backend/ (bukan cwd)
_BACKEND_DIR = Path(__file__).resolve().parent.parent.parent
_ENV_FILE = _BACKEND_DIR / ".env"

class Settings(BaseSettings):
    APP_NAME: str = "FinChat API - Laporan Keuangan"
    APP_VERSION: str = "1.0.0"
    MIN_ANDROID_VERSION: str = "Android 6.0+ (API 23)"
    APK_DOWNLOAD_URL: str = ""

    # DATABASE — wajib diisi via .env; default SQLite aman untuk development lokal
    DATABASE_URL: str = "sqlite:///./dompetkuu.db"

    ENVIRONMENT: str = "development"
    DEBUG: bool = False
    # Daftar origin CORS dipisah koma untuk production (mis. "https://app.finchat.id")
    CORS_ORIGINS: str = ""

    # SECRET_KEY — TIDAK ada default. Aplikasi akan gagal start jika tidak diset.
    # Generate: python -c "import secrets; print(secrets.token_urlsafe(64))"
    SECRET_KEY: str = ""

    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 43200
    USE_SQLITE_FALLBACK: bool = True

    # Folder penyimpanan upload (bisa diarahkan keluar folder proyek via .env, misal /tmp/finchat_uploads)
    UPLOAD_DIR: str = ""
    MAX_AVATAR_SIZE_MB: int = 2

    # Google Sign-In OAuth 2.0 Web Client ID (format: xxx.apps.googleusercontent.com)
    GOOGLE_CLIENT_ID: str = ""

    # Konfigurasi SMTP Email (Gmail SMTP / App Password) & OTP
    SMTP_HOST: str = "smtp.gmail.com"
    SMTP_PORT: int = 587
    SMTP_USER: str = ""
    SMTP_PASSWORD: str = ""
    SMTP_FROM_NAME: str = "FinChat"
    OTP_EXPIRE_MINUTES: int = 10

    # Akun Admin Default untuk Web Admin Maintenance (dibuat saat startup jika belum ada)
    ADMIN_EMAIL: str = "infodompetkuu@gmail.com"
    ADMIN_PASSWORD: str = "AdminFinChat123!"

    @property
    def is_production(self) -> bool:
        return (self.ENVIRONMENT or "").strip().lower() == "production"

    @property
    def allowed_cors_origins(self) -> list[str]:
        raw = (self.CORS_ORIGINS or "").strip()
        if raw:
            return [o.strip() for o in raw.split(",") if o.strip()]
        return [] if self.is_production else ["*"]

    @property
    def resolved_upload_dir(self) -> Path:
        raw = (self.UPLOAD_DIR or "").strip()
        if raw:
            path = Path(raw).expanduser()
            if not path.is_absolute():
                path = _BACKEND_DIR / path
            return path.resolve()
        return (_BACKEND_DIR / "uploads").resolve()

    @property
    def avatar_upload_dir(self) -> Path:
        return self.resolved_upload_dir / "avatars"

    @property
    def apk_downloads_dir(self) -> Path:
        return (_BACKEND_DIR / "app" / "static" / "downloads").resolve()

    @property
    def max_avatar_size_bytes(self) -> int:
        return max(1, self.MAX_AVATAR_SIZE_MB) * 1024 * 1024

    def validate_security(self):
        # Key dianggap aman jika panjangnya >= 32 karakter dan bukan placeholder
        placeholder_keywords = [
            "finchat-secret-key",
            "change-me",
            "GANTI_DENGAN",
            "ganti-dengan",
            "dev-local-only",
        ]
        is_placeholder = not self.SECRET_KEY or any(
            kw in self.SECRET_KEY for kw in placeholder_keywords
        )
        is_too_short = len(self.SECRET_KEY) < 32

        if is_placeholder or is_too_short:
            if self.ENVIRONMENT == "production":
                raise RuntimeError(
                    "KRITIS: SECRET_KEY wajib diisi dengan kunci acak di file .env "
                    "(production mode). Jalankan: python -c \"import secrets; print(secrets.token_urlsafe(64))\""
                )
            else:
                print(
                    "[Security Warning] SECRET_KEY belum diset atau masih memakai nilai placeholder. "
                    "Buat kunci acak di file backend/.env sebelum deploy!\n"
                    "  → python -c \"import secrets; print(secrets.token_urlsafe(64))\""
                )

    class Config:
        env_file = str(_ENV_FILE)
        extra = "allow"

settings = Settings()
settings.validate_security()
