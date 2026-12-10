import secrets
import uuid
from pathlib import Path
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Request, UploadFile, File, status
from sqlalchemy import func
from sqlalchemy.orm import Session
from starlette.concurrency import run_in_threadpool
from app.core.config import settings
from app.core.database import get_db
from app.core.rate_limit import (
    get_client_ip,
    login_rate_limiter,
    register_rate_limiter,
)
from fastapi.security import HTTPAuthorizationCredentials
from app.core.security import (
    verify_password, get_password_hash, create_access_token, get_current_user,
    revoke_token, security_bearer
)
from app.models.models import User, Wallet
from app.routers.categories import seed_categories_if_empty
from app.schemas.schemas import (
    LoginRequest, GoogleAuthRequest, RegisterRequest, ProfileUpdateRequest, ApiResponse, UserOut
)

try:
    from google.oauth2 import id_token as google_id_token
    from google.auth.transport import requests as google_requests
except ImportError:
    google_id_token = None
    google_requests = None

router = APIRouter(prefix="/api/auth", tags=["Auth"])


def _initialize_new_user_data(db: Session, user: User) -> None:
    """Inisialisasi data awal user baru (dompet default & pastikan kategori default tersedia)."""
    default_wallet = Wallet(
        user_id=user.id,
        name="Uang Tunai (Cash)",
        type="cash",
        initial_balance=0.0,
        color="#10B981",
        icon="payments",
        is_archived=False
    )
    db.add(default_wallet)
    db.commit()
    seed_categories_if_empty(db)


def _verify_google_id_token(token: str, audience: str) -> dict:
    if google_id_token is None or google_requests is None:
        raise RuntimeError(
            "Dependensi google-auth/requests belum terpasang di server. "
            "Jalankan: pip install -r requirements.txt"
        )
    return google_id_token.verify_oauth2_token(
        token,
        google_requests.Request(),
        audience,
    )

def serialize_user(user: User) -> dict:
    return {
        "id": user.id,
        "name": user.name,
        "email": user.email,
        "role": user.role,
        "is_active": user.is_active,
        "is_independent": user.is_independent,
        "parent_id": user.parent_id,
        "avatar_url": user.avatar_url,
        "telegram_chat_id": user.telegram_chat_id,
        "telegram_pair_code": user.telegram_pair_code,
        "created_at": user.created_at.isoformat() if user.created_at else None
    }

@router.post("/register", status_code=status.HTTP_201_CREATED)
def register(req: RegisterRequest, request: Request, db: Session = Depends(get_db)):
    client_ip = get_client_ip(request)
    reg_key = f"register:ip:{client_ip}"
    register_rate_limiter.check(reg_key, action_label="percobaan registrasi")
    register_rate_limiter.record(reg_key)

    if len(req.password) < 8:
        raise HTTPException(status_code=422, detail="Password minimal 8 karakter")

    if req.password_confirmation and req.password != req.password_confirmation:
        raise HTTPException(status_code=422, detail="Konfirmasi password tidak cocok")
    
    existing_user = db.query(User).filter(User.email == req.email).first()
    if existing_user:
        raise HTTPException(status_code=422, detail="Email sudah terdaftar")
    
    role = "personal"
    if req.account_type == "parent":
        role = "parent"
    elif req.account_type == "child":
        role = "child"
    
    is_independent = req.account_type == "independent"

    user = User(
        name=req.name,
        email=req.email,
        password=get_password_hash(req.password),
        role=role,
        is_independent=is_independent,
        is_active=True
    )
    db.add(user)
    db.commit()
    db.refresh(user)

    # Inisialisasi dompet default & kategori default
    _initialize_new_user_data(db, user)

    token = create_access_token({"sub": str(user.id), "email": user.email, "role": user.role})

    return {
        "success": True,
        "message": "Registrasi berhasil",
        "data": {
            "token": token,
            "user": serialize_user(user)
        }
    }

@router.post("/login")
def login(req: LoginRequest, request: Request, db: Session = Depends(get_db)):
    client_ip = get_client_ip(request)
    email_norm = req.email.lower().strip()
    ip_key = f"login:ip:{client_ip}"
    acct_key = f"login:acct:{client_ip}:{email_norm}"

    login_rate_limiter.check(acct_key, action_label="percobaan login gagal")
    login_rate_limiter.check(ip_key, action_label="percobaan login gagal")

    user = db.query(User).filter(User.email == req.email).first()
    if not user or not verify_password(req.password, user.password):
        rem_acct = login_rate_limiter.record(acct_key)
        rem_ip = login_rate_limiter.record(ip_key)
        remaining = min(rem_acct, rem_ip)
        if remaining == 0:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Terlalu banyak percobaan login gagal. Silakan coba lagi dalam 15 menit.",
                headers={"Retry-After": str(15 * 60)},
            )
        raise HTTPException(
            status_code=401,
            detail=f"Email atau password salah. Sisa percobaan: {remaining} kali.",
        )

    login_rate_limiter.reset(acct_key)
    login_rate_limiter.reset(ip_key)

    token = create_access_token({"sub": str(user.id), "email": user.email, "role": user.role})

    return {
        "success": True,
        "message": "Login berhasil",
        "data": {
            "token": token,
            "user": serialize_user(user)
        }
    }


@router.post("/google")
async def google_auth(
    req: GoogleAuthRequest,
    db: Session = Depends(get_db),
):
    client_id = (settings.GOOGLE_CLIENT_ID or "").strip()
    if not client_id:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Google Sign-In belum dikonfigurasi di server (GOOGLE_CLIENT_ID kosong).",
        )

    raw_token = (req.id_token or "").strip()
    if not raw_token:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="ID token Google tidak boleh kosong.",
        )

    try:
        id_info = await run_in_threadpool(_verify_google_id_token, raw_token, client_id)
    except RuntimeError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        ) from exc
    except ValueError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token Google tidak valid atau sudah kedaluwarsa.",
        )
    except Exception:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Gagal memverifikasi token Google. Silakan coba lagi.",
        )

    google_id = str(id_info.get("sub") or "").strip()
    email = str(id_info.get("email") or "").strip().lower()
    email_verified = id_info.get("email_verified") is True
    name = str(id_info.get("name") or "").strip()
    picture = str(id_info.get("picture") or "").strip() or None
    if picture and len(picture) > 255:
        picture = None

    if not google_id or not email:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Data akun Google tidak lengkap.",
        )

    if not email_verified:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Email akun Google belum terverifikasi.",
        )

    user = db.query(User).filter(User.google_id == google_id).first()
    if not user:
        user = db.query(User).filter(func.lower(User.email) == email).first()

    if user:
        if not user.is_active:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Akun Anda sedang nonaktif. Silakan hubungi administrator.",
            )
        if user.google_id and user.google_id != google_id:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Email ini sudah tertaut dengan akun Google lain.",
            )

        updated = False
        if not user.google_id:
            user.google_id = google_id
            updated = True
        if not user.avatar_url and picture:
            user.avatar_url = picture
            updated = True
        if updated:
            db.commit()
            db.refresh(user)
    else:
        display_name = (name or email.split("@")[0] or "Pengguna FinChat")[:255]
        random_password = secrets.token_urlsafe(32)
        user = User(
            name=display_name,
            email=email,
            password=get_password_hash(random_password),
            google_id=google_id,
            role="personal",
            is_independent=True,
            is_active=True,
            avatar_url=picture,
        )
        db.add(user)
        db.commit()
        db.refresh(user)
        _initialize_new_user_data(db, user)

    token = create_access_token({"sub": str(user.id), "email": user.email, "role": user.role})

    return {
        "success": True,
        "message": "Login berhasil",
        "data": {
            "token": token,
            "user": serialize_user(user)
        }
    }

@router.get("/me")
def get_profile(current_user: User = Depends(get_current_user)):
    return {
        "success": True,
        "data": serialize_user(current_user)
    }

@router.put("/me")
def update_profile(
    req: ProfileUpdateRequest, 
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    if req.name:
        current_user.name = req.name
    if req.email and req.email != current_user.email:
        existing = db.query(User).filter(User.email == req.email).first()
        if existing:
            raise HTTPException(status_code=422, detail="Email sudah digunakan user lain")
        current_user.email = req.email
    
    if req.new_password:
        if not req.current_password or not verify_password(req.current_password, current_user.password):
            raise HTTPException(status_code=422, detail="Password lama salah")
        if req.new_password_confirmation and req.new_password != req.new_password_confirmation:
            raise HTTPException(status_code=422, detail="Konfirmasi password baru tidak cocok")
        current_user.password = get_password_hash(req.new_password)
    
    db.commit()
    db.refresh(current_user)

    return {
        "success": True,
        "message": "Profil berhasil diperbarui",
        "data": serialize_user(current_user)
    }

_ALLOWED_AVATAR_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}
_UPLOAD_CHUNK_SIZE = 64 * 1024  # 64 KB


def _is_valid_image_bytes(header: bytes) -> bool:
    if header.startswith(b"\xff\xd8\xff"):
        return True  # JPEG
    if header.startswith(b"\x89PNG\r\n\x1a\n"):
        return True  # PNG
    if len(header) >= 12 and header[:4] == b"RIFF" and header[8:12] == b"WEBP":
        return True  # WEBP
    return False


def _remove_avatar_file(avatar_url: Optional[str]) -> None:
    """Hapus file avatar lama dari disk secara aman (tanpa risiko path traversal)."""
    if not avatar_url or not avatar_url.startswith("/uploads/avatars/"):
        return
    try:
        filename = Path(avatar_url).name
        avatars_dir = settings.avatar_upload_dir.resolve()
        target_path = (avatars_dir / filename).resolve()
        if target_path.parent == avatars_dir and target_path.is_file():
            target_path.unlink()
    except OSError:
        pass


@router.post("/me/avatar")
async def upload_avatar(
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    try:
        ext = Path(file.filename or "").suffix.lower()
        if ext not in _ALLOWED_AVATAR_EXTENSIONS:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Format foto harus JPG, JPEG, PNG, atau WEBP",
            )

        max_bytes = settings.max_avatar_size_bytes
        buffer = bytearray()
        while True:
            chunk = await file.read(_UPLOAD_CHUNK_SIZE)
            if not chunk:
                break
            buffer.extend(chunk)
            if len(buffer) > max_bytes:
                raise HTTPException(
                    status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
                    detail=f"Ukuran foto profil maksimal {settings.MAX_AVATAR_SIZE_MB} MB",
                )

        if not buffer:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Berkas foto kosong",
            )

        if not _is_valid_image_bytes(bytes(buffer[:16])):
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Berkas yang diunggah bukan gambar yang valid",
            )

        avatars_dir = settings.avatar_upload_dir
        avatars_dir.mkdir(parents=True, exist_ok=True)

        filename = f"user_{current_user.id}_{uuid.uuid4().hex[:12]}{ext}"
        file_path = avatars_dir / filename
        file_path.write_bytes(buffer)

        old_avatar_url = current_user.avatar_url
        new_avatar_url = f"/uploads/avatars/{filename}"
        current_user.avatar_url = new_avatar_url
        db.commit()

        if old_avatar_url and old_avatar_url != new_avatar_url:
            _remove_avatar_file(old_avatar_url)

        return {
            "success": True,
            "message": "Avatar berhasil diperbarui",
            "data": {"avatar_url": current_user.avatar_url},
        }
    finally:
        await file.close()


@router.delete("/me/avatar")
def delete_avatar(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    old_avatar_url = current_user.avatar_url
    current_user.avatar_url = None
    db.commit()

    _remove_avatar_file(old_avatar_url)

    return {
        "success": True,
        "message": "Avatar berhasil dihapus",
    }

@router.post("/logout")
def logout(
    current_user: User = Depends(get_current_user),
    auth: Optional[HTTPAuthorizationCredentials] = Depends(security_bearer),
):
    if auth and auth.credentials:
        revoke_token(auth.credentials)
    return {
        "success": True,
        "message": "Logout berhasil"
    }
