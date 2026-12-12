from contextlib import asynccontextmanager
import os
from pathlib import Path
from typing import Optional
from urllib.parse import urlparse
from fastapi import FastAPI, Request, status
from fastapi.responses import FileResponse, HTMLResponse, JSONResponse, RedirectResponse
from fastapi.exceptions import RequestValidationError
from starlette.exceptions import HTTPException as StarletteHTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from sqlalchemy import text

from app.core.config import settings
from app.core.database import Base, engine, SessionLocal, get_db
from app.routers.categories import seed_categories_if_empty
from app.routers.admin import seed_default_admin
from app.routers import (
    auth, admin, dashboard, categories, wallets, 
    transactions, debts, savings, budgets, chatbot, reports
)
from app.graphql.schema import graphql_router
from app.services.receipt_ocr_service import preload_ocr_engine_in_background
from app.services.system_monitor import get_maintenance_state, record_server_error

# Inisialisasi tabel database dengan aman (Koeksistensi dengan Laravel)
try:
    if engine.dialect.name == "sqlite":
        Base.metadata.create_all(bind=engine)
        # Auto-migration jika tabel sqlite sudah ada sebelumnya
        with engine.connect() as conn:
            for sqlite_ddl in [
                "ALTER TABLE categories ADD COLUMN is_neutral BOOLEAN DEFAULT 0",
                "ALTER TABLE categories ADD COLUMN created_by INT NULL DEFAULT 1",
                "UPDATE categories SET is_active = 1 WHERE is_active IS NULL",
                "UPDATE categories SET is_neutral = 0 WHERE is_neutral IS NULL",
                "ALTER TABLE saving_deposits ADD COLUMN wallet_id INT NULL",
                "ALTER TABLE users ADD COLUMN google_id VARCHAR(255) NULL",
                "CREATE UNIQUE INDEX IF NOT EXISTS ix_users_google_id ON users (google_id)",
                "ALTER TABLE users ADD COLUMN is_verified BOOLEAN DEFAULT 1",
                "UPDATE users SET is_verified = 1 WHERE is_verified IS NULL",
                "ALTER TABLE email_otps ADD COLUMN failed_attempts INT DEFAULT 0",
                "UPDATE email_otps SET failed_attempts = 0 WHERE failed_attempts IS NULL",
            ]:
                try:
                    conn.execute(text(sqlite_ddl))
                    conn.commit()
                except Exception:
                    pass
    else:
        # Untuk MySQL / MariaDB (Docker / Laravel):
        # Jalankan DDL migration terlebih dahulu agar kolom baru ada sebelum tabel diakses
        with engine.connect() as conn:
            ddls = [
                "ALTER TABLE categories ADD COLUMN icon VARCHAR(50) NULL",
                "ALTER TABLE categories ADD COLUMN color VARCHAR(30) NULL",
                "ALTER TABLE categories ADD COLUMN is_neutral BOOLEAN DEFAULT 0",
                "ALTER TABLE categories MODIFY COLUMN created_by INT NULL",
                "UPDATE categories SET is_active = 1 WHERE is_active IS NULL",
                "UPDATE categories SET is_neutral = 0 WHERE is_neutral IS NULL",
                "ALTER TABLE users ADD COLUMN avatar_url VARCHAR(255) NULL",
                "ALTER TABLE users ADD COLUMN is_active BOOLEAN DEFAULT 1",
                "ALTER TABLE users ADD COLUMN is_verified BOOLEAN DEFAULT 1",
                "UPDATE users SET is_verified = 1 WHERE is_verified IS NULL",
                "ALTER TABLE email_otps ADD COLUMN failed_attempts INT DEFAULT 0",
                "UPDATE email_otps SET failed_attempts = 0 WHERE failed_attempts IS NULL",
                "ALTER TABLE users ADD COLUMN is_independent BOOLEAN DEFAULT 1",
                "ALTER TABLE users ADD COLUMN google_id VARCHAR(255) NULL",
                "CREATE UNIQUE INDEX ix_users_google_id ON users (google_id)",
                "ALTER TABLE saving_deposits ADD COLUMN wallet_id INT NULL",
                """CREATE TABLE IF NOT EXISTS saving_deposits (
                    id INT AUTO_INCREMENT PRIMARY KEY,
                    saving_id INT NOT NULL,
                    user_id INT NOT NULL,
                    wallet_id INT NULL,
                    amount DECIMAL(15, 2) NOT NULL,
                    date DATE NULL,
                    note TEXT NULL,
                    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
                    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
                    INDEX idx_saving_id (saving_id),
                    INDEX idx_user_id (user_id)
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4""",
                """CREATE TABLE IF NOT EXISTS wallet_transfers (
                    id INT AUTO_INCREMENT PRIMARY KEY,
                    user_id INT NOT NULL,
                    from_wallet_id INT NOT NULL,
                    to_wallet_id INT NOT NULL,
                    amount DECIMAL(15, 2) NOT NULL,
                    notes TEXT NULL,
                    date DATE NULL,
                    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
                    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
                    INDEX idx_wt_user (user_id),
                    INDEX idx_wt_from (from_wallet_id),
                    INDEX idx_wt_to (to_wallet_id)
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4"""
            ]
            for ddl in ddls:
                try:
                    conn.execute(text(ddl))
                    conn.commit()
                except Exception:
                    pass

        # Buat tabel yang belum ada secara aman (tidak akan menimpa tabel lama)
        Base.metadata.create_all(bind=engine)

    db = SessionLocal()
    seed_categories_if_empty(db)
    seed_default_admin(db)
    db.close()
except Exception as e:
    print(f"[Startup Warning] Error creating tables / seeding: {e}")

@asynccontextmanager
async def lifespan(_app: FastAPI):
    # Preload model RapidOCR di background thread agar bebas delay cold start
    preload_ocr_engine_in_background()
    yield


app = FastAPI(
    title=settings.APP_NAME,
    version=settings.APP_VERSION,
    description="Backend REST API untuk Aplikasi Mobile FinChat (Sistem Pencatatan Keuangan Modern)",
    lifespan=lifespan,
    docs_url=None if settings.is_production else "/docs",
    redoc_url=None if settings.is_production else "/redoc",
    openapi_url=None if settings.is_production else "/openapi.json",
)

# ----------------- GLOBAL EXCEPTION HANDLERS (Untuk Flutter) -----------------
@app.exception_handler(StarletteHTTPException)
async def http_exception_handler(request: Request, exc: StarletteHTTPException):
    if exc.status_code == 422:
        print(f"[422 HTTPException] {request.method} {request.url.path} -> {exc.detail}")
    return JSONResponse(
        status_code=exc.status_code,
        headers=exc.headers,
        content={
            "success": False,
            "message": str(exc.detail),
            "data": None
        }
    )

@app.exception_handler(RequestValidationError)
async def validation_exception_handler(request: Request, exc: RequestValidationError):
    raw_errors = exc.errors()
    # Bersihkan field 'input' agar password/token/OTP tidak bocor ke log atau respons 422
    sanitized_errors = [
        {
            "loc": e.get("loc", []),
            "msg": e.get("msg", ""),
            "type": e.get("type", ""),
        }
        for e in raw_errors
    ]
    first_msg = "Validasi data gagal"
    if sanitized_errors:
        loc_parts = [str(l) for l in sanitized_errors[0].get("loc", []) if l != "body"]
        loc = " -> ".join(loc_parts)
        msg = sanitized_errors[0].get("msg", "")
        first_msg = f"{loc}: {msg}" if loc else msg
    print(f"[422 ValidationError] {request.method} {request.url.path} -> {first_msg}")
    return JSONResponse(
        status_code=422,
        content={
            "success": False,
            "message": first_msg,
            "errors": sanitized_errors,
            "data": None
        }
    )

@app.exception_handler(Exception)
async def generic_exception_handler(request: Request, exc: Exception):
    import traceback
    traceback.print_exc()
    record_server_error(
        source="API",
        endpoint=f"{request.method} {request.url.path}",
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        message=f"{type(exc).__name__}: {exc}",
    )
    return JSONResponse(
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        content={
            "success": False,
            "message": "Terjadi kesalahan internal pada server",
            "data": None
        }
    )


_MAINTENANCE_BLOCKED_PREFIXES = (
    "/api/transactions",
    "/api/wallets",
    "/api/budgets",
    "/api/savings",
    "/api/debts",
    "/api/reports",
    "/api/chat-bot",
    "/api/chatbot",
    "/api/dashboard",
    "/api/categories",
    "/api/auth/register",
    "/api/auth/google",
)


def _is_maintenance_blocked_path(path: str) -> bool:
    for prefix in _MAINTENANCE_BLOCKED_PREFIXES:
        if path == prefix or path.startswith(prefix + "/"):
            return True
    return False


def _is_maintenance_blocked_request(method: str, path: str) -> bool:
    if method == "OPTIONS":
        return False
    if method == "POST" and (path == "/graphql" or path.startswith("/graphql/")):
        return True
    return _is_maintenance_blocked_path(path)


@app.middleware("http")
async def maintenance_mode_middleware(request: Request, call_next):
    if _is_maintenance_blocked_request(request.method, request.url.path):
        db_provider = app.dependency_overrides.get(get_db, get_db)
        db_gen = db_provider()
        try:
            db = next(db_gen)
            state = get_maintenance_state(db)
        except Exception:
            state = {"maintenance_mode": False}
        finally:
            try:
                next(db_gen)
            except StopIteration:
                pass
            except Exception:
                pass

        if state.get("maintenance_mode"):
            msg = state.get(
                "maintenance_message",
                "Sistem FinChat sedang dalam pemeliharaan berkala. Silakan coba beberapa saat lagi.",
            )
            return JSONResponse(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                content={
                    "success": False,
                    "detail": msg,
                    "message": msg,
                    "data": {"maintenance_mode": True},
                },
            )

    return await call_next(request)

# Setup CORS aman untuk mobile & web (ketat di production, fleksibel di development)
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.allowed_cors_origins,
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Folder upload avatar (dapat dikonfigurasi via UPLOAD_DIR di .env)
upload_dir = str(settings.resolved_upload_dir)
os.makedirs(upload_dir, exist_ok=True)
app.mount("/uploads", StaticFiles(directory=upload_dir), name="uploads")

# Folder aset statis publik untuk Landing Page & Web Admin (logo, screenshot mockup APK)
STATIC_DIR = Path(__file__).resolve().parent / "static"
STATIC_ASSETS_DIR = STATIC_DIR / "assets"
os.makedirs(STATIC_ASSETS_DIR, exist_ok=True)
app.mount("/static/assets", StaticFiles(directory=str(STATIC_ASSETS_DIR)), name="static_assets")

# Include semua router modul
app.include_router(auth.router)
app.include_router(admin.router)
app.include_router(dashboard.router)
app.include_router(categories.router)
app.include_router(wallets.router)
app.include_router(transactions.router)
app.include_router(debts.router)
app.include_router(savings.router)
app.include_router(budgets.router)
app.include_router(chatbot.router)
app.include_router(chatbot.alias_router)
app.include_router(reports.router)
app.include_router(graphql_router, prefix="/graphql")

LANDING_HTML_PATH = STATIC_DIR / "index.html"
ADMIN_HTML_PATH = STATIC_DIR / "admin.html"


def _get_external_apk_url() -> str:
    raw = (settings.APK_DOWNLOAD_URL or "").strip()
    if not raw:
        return ""
    parsed = urlparse(raw)
    if parsed.scheme in ("http", "https") and parsed.netloc:
        return raw
    return ""


def _find_latest_apk() -> Optional[tuple[Path, int]]:
    downloads_dir = settings.apk_downloads_dir
    if not downloads_dir.exists() or not downloads_dir.is_dir():
        return None
    resolved_dir = downloads_dir.resolve()
    candidates: list[tuple[float, str, Path, int]] = []
    for entry in resolved_dir.iterdir():
        try:
            if not entry.is_file() or entry.is_symlink():
                continue
            if entry.suffix.lower() != ".apk":
                continue
            if entry.resolve().parent != resolved_dir:
                continue
            stat = entry.stat()
            candidates.append((stat.st_mtime, entry.name, entry, stat.st_size))
        except OSError:
            continue
    if not candidates:
        return None
    candidates.sort(key=lambda item: (item[0], item[1]), reverse=True)
    _, _, apk_path, apk_size = candidates[0]
    return apk_path, apk_size


@app.get("/", include_in_schema=False)
def serve_landing_page():
    return FileResponse(
        path=LANDING_HTML_PATH,
        media_type="text/html; charset=utf-8",
        headers={"Cache-Control": "no-cache"},
    )


@app.get("/masuk", include_in_schema=False)
def serve_login_portal():
    return FileResponse(
        path=ADMIN_HTML_PATH,
        media_type="text/html; charset=utf-8",
        headers={"Cache-Control": "no-cache"},
    )


@app.get("/admin", include_in_schema=False)
def redirect_admin_to_login():
    return RedirectResponse(url="/masuk", status_code=status.HTTP_302_FOUND)


@app.get("/api/app-info", tags=["Public"])
def get_app_info():
    external_url = _get_external_apk_url()
    if external_url:
        parsed_name = Path(urlparse(external_url).path).name
        filename = parsed_name if parsed_name.lower().endswith(".apk") else f"finchat-v{settings.APP_VERSION}.apk"
        return {
            "available": True,
            "filename": filename,
            "size_mb": None,
            "version": settings.APP_VERSION,
            "min_android": settings.MIN_ANDROID_VERSION,
            "download_url": "/download/apk",
        }

    latest_apk = _find_latest_apk()
    if latest_apk is not None:
        apk_path, size_bytes = latest_apk
        return {
            "available": True,
            "filename": apk_path.name,
            "size_mb": round(size_bytes / (1024 * 1024), 2),
            "version": settings.APP_VERSION,
            "min_android": settings.MIN_ANDROID_VERSION,
            "download_url": "/download/apk",
        }

    return {
        "available": False,
        "filename": None,
        "size_mb": None,
        "version": settings.APP_VERSION,
        "min_android": settings.MIN_ANDROID_VERSION,
        "download_url": "/download/apk",
    }


@app.get("/download/apk", include_in_schema=False)
def download_apk():
    external_url = _get_external_apk_url()
    if external_url:
        return RedirectResponse(url=external_url, status_code=status.HTTP_302_FOUND)

    latest_apk = _find_latest_apk()
    if latest_apk is not None:
        apk_path, _ = latest_apk
        return FileResponse(
            path=apk_path,
            media_type="application/vnd.android.package-archive",
            filename=apk_path.name,
        )

    friendly_html = f"""<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>APK FinChat Sedang Disiapkan</title>
  <style>
    body {{
      margin: 0; font-family: system-ui, -apple-system, sans-serif;
      min-height: 100vh; display: flex; align-items: center; justify-content: center;
      background: #F8FAFC; color: #0F172A; padding: 24px;
    }}
    .card {{
      max-width: 460px; width: 100%; background: #FFFFFF; border: 1px solid #E2E8F0;
      border-radius: 20px; padding: 32px; text-align: center;
      box-shadow: 0 20px 40px -20px rgba(15, 23, 42, 0.12);
    }}
    .badge {{
      display: inline-block; padding: 6px 12px; border-radius: 999px;
      background: #F2F0FF; color: #5B46F6; font-size: 12px; font-weight: 700;
      margin-bottom: 16px;
    }}
    h1 {{ font-size: 22px; margin: 0 0 10px; }}
    p {{ font-size: 14px; line-height: 1.6; color: #475569; margin: 0 0 24px; }}
    a {{
      display: inline-block; padding: 12px 22px; border-radius: 12px;
      background: #5B46F6; color: #FFFFFF; text-decoration: none;
      font-weight: 600; font-size: 14px;
    }}
    a:hover {{ background: #4C38E0; }}
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">FinChat Android v{settings.APP_VERSION}</div>
    <h1>File APK Sedang Disiapkan</h1>
    <p>
      Paket instalasi FinChat Android belum tersedia di server saat ini.
      Silakan coba kembali beberapa saat lagi atau hubungi administrator.
    </p>
    <a href="/">Kembali ke Beranda FinChat</a>
  </div>
</body>
</html>"""
    return HTMLResponse(content=friendly_html, status_code=status.HTTP_404_NOT_FOUND)


@app.get("/api/health")
def health_check():
    return {"status": "ok", "app": settings.APP_NAME}
