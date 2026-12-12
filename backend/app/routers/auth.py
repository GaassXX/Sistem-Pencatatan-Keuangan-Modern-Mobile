import secrets
import uuid
from datetime import datetime, timedelta
from pathlib import Path
from typing import Optional
from fastapi import APIRouter, Body, Depends, HTTPException, Request, UploadFile, File, status
from fastapi.responses import JSONResponse
from sqlalchemy import func, or_
from sqlalchemy.orm import Session
from starlette.concurrency import run_in_threadpool
from app.core.config import settings
from app.core.database import get_db
from app.core.rate_limit import (
    get_client_ip,
    login_rate_limiter,
    otp_verify_rate_limiter,
    register_rate_limiter,
)
from fastapi.security import HTTPAuthorizationCredentials
from app.core.security import (
    verify_password, get_password_hash, create_access_token, get_current_user,
    revoke_token, security_bearer
)
from app.models.models import (
    Budget,
    Category,
    Debt,
    EmailOTP,
    Expense,
    Income,
    Saving,
    SavingDeposit,
    User,
    Wallet,
    WalletTransfer,
)
from app.routers.categories import seed_categories_if_empty
from app.schemas.schemas import (
    LoginRequest,
    GoogleAuthRequest,
    RegisterRequest,
    VerifyEmailRequest,
    ResendOtpRequest,
    ForgotPasswordRequest,
    ResetPasswordRequest,
    ProfileUpdateRequest,
    RequestEmailChangeRequest,
    ChangePasswordRequest,
    DeleteAccountRequest,
    ApiResponse,
    UserOut,
)
from app.services.email_service import send_otp_email
from app.services.system_monitor import record_admin_log

try:
    from google.oauth2 import id_token as google_id_token
    from google.auth.transport import requests as google_requests
except ImportError:
    google_id_token = None
    google_requests = None

router = APIRouter(prefix="/api/auth", tags=["Auth"])

_OTP_COOLDOWN_SECONDS = 60
_OTP_MAX_FAILED_ATTEMPTS = 5


def _generate_otp_code() -> str:
    return f"{secrets.randbelow(1_000_000):06d}"


def _is_valid_email(email: str) -> bool:
    if not email or len(email) > 255 or " " in email:
        return False
    parts = email.split("@")
    if len(parts) != 2:
        return False
    local, domain = parts
    return bool(local) and "." in domain and not domain.startswith(".") and not domain.endswith(".")


def _check_otp_cooldown(db: Session, email: str, purpose: str) -> None:
    latest = (
        db.query(EmailOTP)
        .filter(
            func.lower(EmailOTP.email) == email,
            EmailOTP.purpose == purpose,
        )
        .order_by(EmailOTP.created_at.desc(), EmailOTP.id.desc())
        .first()
    )
    if not latest or not latest.created_at:
        return
    elapsed = (datetime.utcnow() - latest.created_at).total_seconds()
    if elapsed < _OTP_COOLDOWN_SECONDS:
        remaining = max(1, int(_OTP_COOLDOWN_SECONDS - elapsed))
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=f"Tunggu {remaining} detik sebelum meminta kode OTP baru.",
            headers={"Retry-After": str(remaining)},
        )


def _create_email_otp(db: Session, email: str, purpose: str) -> EmailOTP:
    # Nonaktifkan OTP lama yang belum dipakai untuk email & purpose yang sama
    (
        db.query(EmailOTP)
        .filter(
            func.lower(EmailOTP.email) == email,
            EmailOTP.purpose == purpose,
            EmailOTP.is_used == False,
        )
        .update({"is_used": True}, synchronize_session=False)
    )

    now = datetime.utcnow()
    expire_minutes = max(1, int(settings.OTP_EXPIRE_MINUTES or 10))
    otp = EmailOTP(
        email=email,
        code=_generate_otp_code(),
        purpose=purpose,
        expires_at=now + timedelta(minutes=expire_minutes),
        is_used=False,
        failed_attempts=0,
        created_at=now,
    )
    db.add(otp)
    db.commit()
    db.refresh(otp)
    return otp


def _get_valid_otp(db: Session, email: str, purpose: str, raw_code: str) -> EmailOTP:
    code = (raw_code or "").strip()
    if len(code) != 6 or not code.isdigit():
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Kode OTP harus terdiri dari 6 digit angka.",
        )

    otp = (
        db.query(EmailOTP)
        .filter(
            func.lower(EmailOTP.email) == email,
            EmailOTP.purpose == purpose,
            EmailOTP.is_used == False,
        )
        .order_by(EmailOTP.created_at.desc(), EmailOTP.id.desc())
        .first()
    )
    if not otp:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Kode OTP tidak ditemukan atau sudah digunakan. Silakan minta kode baru.",
        )

    if otp.expires_at < datetime.utcnow():
        otp.is_used = True
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Kode OTP sudah kedaluwarsa. Silakan kirim ulang kode OTP baru.",
        )

    if (otp.failed_attempts or 0) >= _OTP_MAX_FAILED_ATTEMPTS:
        otp.is_used = True
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=(
                f"Terlalu banyak percobaan kode OTP salah (maksimal {_OTP_MAX_FAILED_ATTEMPTS} kali). "
                "Kode OTP telah hangus, silakan minta kode OTP baru."
            ),
        )

    if not secrets.compare_digest(otp.code, code):
        otp.failed_attempts = (otp.failed_attempts or 0) + 1
        if otp.failed_attempts >= _OTP_MAX_FAILED_ATTEMPTS:
            otp.is_used = True
            db.commit()
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail=(
                    f"Terlalu banyak percobaan kode OTP salah (maksimal {_OTP_MAX_FAILED_ATTEMPTS} kali). "
                    "Kode OTP telah hangus, silakan minta kode OTP baru."
                ),
            )
        remaining = _OTP_MAX_FAILED_ATTEMPTS - otp.failed_attempts
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Kode OTP tidak valid. Sisa percobaan: {remaining} kali.",
        )

    return otp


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
        "is_verified": bool(user.is_verified) if user.is_verified is not None else True,
        "is_independent": user.is_independent,
        "has_google": bool(user.google_id),
        "parent_id": user.parent_id,
        "avatar_url": user.avatar_url,
        "telegram_chat_id": user.telegram_chat_id,
        "telegram_pair_code": user.telegram_pair_code,
        "created_at": user.created_at.isoformat() if user.created_at else None
    }

@router.post("/register", status_code=status.HTTP_201_CREATED)
async def register(req: RegisterRequest, request: Request, db: Session = Depends(get_db)):
    client_ip = get_client_ip(request)
    reg_key = f"register:ip:{client_ip}"
    register_rate_limiter.check(reg_key, action_label="percobaan registrasi")
    register_rate_limiter.record(reg_key)

    email_norm = req.email.strip().lower()
    name_clean = req.name.strip()

    if not name_clean:
        raise HTTPException(status_code=422, detail="Nama lengkap wajib diisi")

    if len(req.password) < 8:
        raise HTTPException(status_code=422, detail="Password minimal 8 karakter")

    if req.password_confirmation and req.password != req.password_confirmation:
        raise HTTPException(status_code=422, detail="Konfirmasi password tidak cocok")

    role = "personal"
    if req.account_type == "parent":
        role = "parent"
    elif req.account_type == "child":
        role = "child"

    is_independent = req.account_type == "independent"

    existing_user = db.query(User).filter(func.lower(User.email) == email_norm).first()
    if existing_user:
        if existing_user.is_verified is not False:
            raise HTTPException(status_code=422, detail="Email sudah terdaftar")

        # Akun belum diverifikasi: perbarui data & kirim ulang OTP baru agar tidak terkunci
        existing_user.name = name_clean
        existing_user.password = get_password_hash(req.password)
        existing_user.role = role
        existing_user.is_independent = is_independent
        existing_user.is_active = True
        db.commit()
        db.refresh(existing_user)
        user = existing_user

        has_wallet = db.query(Wallet).filter(Wallet.user_id == user.id).first()
        if not has_wallet:
            _initialize_new_user_data(db, user)
    else:
        user = User(
            name=name_clean,
            email=email_norm,
            password=get_password_hash(req.password),
            role=role,
            is_independent=is_independent,
            is_active=True,
            is_verified=False,
        )
        db.add(user)
        db.commit()
        db.refresh(user)

        # Inisialisasi dompet default & kategori default
        _initialize_new_user_data(db, user)

    otp = _create_email_otp(db, email_norm, "register_verify")
    await send_otp_email(email_norm, otp.code, "register_verify", user_name=user.name)

    return {
        "success": True,
        "message": "Pendaftaran berhasil! Silakan cek email Anda untuk memasukkan kode OTP 6 digit.",
        "data": {
            "requires_verification": True,
            "email": user.email,
            "expires_in_minutes": max(1, int(settings.OTP_EXPIRE_MINUTES or 10)),
            "user": serialize_user(user),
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

    user = db.query(User).filter(func.lower(User.email) == email_norm).first()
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

    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Akun Anda sedang nonaktif. Silakan hubungi administrator.",
        )

    if user.is_verified is False:
        return JSONResponse(
            status_code=status.HTTP_403_FORBIDDEN,
            content={
                "success": False,
                "error_code": "EMAIL_NOT_VERIFIED",
                "requires_verification": True,
                "message": "Email belum diverifikasi. Silakan masukkan kode OTP yang dikirim ke email Anda.",
                "data": {
                    "requires_verification": True,
                    "email": user.email,
                },
            },
        )

    token = create_access_token({"sub": str(user.id), "email": user.email, "role": user.role})

    if (user.role or "").strip().lower() == "admin":
        record_admin_log(
            db,
            user.email,
            "LOGIN_ADMIN",
            target=user.email,
            detail=f"Login administrator berhasil (IP: {client_ip})",
        )

    return {
        "success": True,
        "message": "Login berhasil",
        "data": {
            "token": token,
            "user": serialize_user(user)
        }
    }


@router.post("/verify-email")
def verify_email(req: VerifyEmailRequest, request: Request, db: Session = Depends(get_db)):
    email_norm = req.email.strip().lower()
    client_ip = get_client_ip(request)
    otp_key = f"otp:verify:{client_ip}:{email_norm}"
    otp_verify_rate_limiter.check(otp_key, action_label="percobaan verifikasi OTP")

    user = db.query(User).filter(func.lower(User.email) == email_norm).first()
    if not user:
        otp_verify_rate_limiter.record(otp_key)
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Akun dengan email tersebut tidak ditemukan.",
        )

    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Akun Anda sedang nonaktif. Silakan hubungi administrator.",
        )

    try:
        otp = _get_valid_otp(db, email_norm, "register_verify", req.code)
    except HTTPException:
        otp_verify_rate_limiter.record(otp_key)
        raise

    otp_verify_rate_limiter.reset(otp_key)
    otp.is_used = True
    user.is_verified = True
    db.commit()
    db.refresh(user)

    token = create_access_token({"sub": str(user.id), "email": user.email, "role": user.role})

    return {
        "success": True,
        "message": "Email berhasil diverifikasi",
        "data": {
            "token": token,
            "user": serialize_user(user),
        }
    }


@router.post("/resend-otp")
async def resend_otp(req: ResendOtpRequest, db: Session = Depends(get_db)):
    email_norm = req.email.strip().lower()
    user = db.query(User).filter(func.lower(User.email) == email_norm).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Akun dengan email tersebut tidak ditemukan.",
        )

    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Akun Anda sedang nonaktif. Silakan hubungi administrator.",
        )

    if req.purpose == "register_verify" and user.is_verified is not False:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Email ini sudah terverifikasi. Silakan langsung masuk.",
        )

    _check_otp_cooldown(db, email_norm, req.purpose)
    otp = _create_email_otp(db, email_norm, req.purpose)
    await send_otp_email(email_norm, otp.code, req.purpose, user_name=user.name)

    return {
        "success": True,
        "message": "Kode OTP baru telah dikirim ke email Anda.",
        "data": {
            "email": user.email,
            "purpose": req.purpose,
            "cooldown_seconds": _OTP_COOLDOWN_SECONDS,
            "expires_in_minutes": max(1, int(settings.OTP_EXPIRE_MINUTES or 10)),
        }
    }


@router.post("/forgot-password")
async def forgot_password(req: ForgotPasswordRequest, db: Session = Depends(get_db)):
    email_norm = req.email.strip().lower()
    user = db.query(User).filter(func.lower(User.email) == email_norm).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Email tidak terdaftar pada sistem FinChat.",
        )

    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Akun Anda sedang nonaktif. Silakan hubungi administrator.",
        )

    _check_otp_cooldown(db, email_norm, "reset_password")
    otp = _create_email_otp(db, email_norm, "reset_password")
    await send_otp_email(email_norm, otp.code, "reset_password", user_name=user.name)

    return {
        "success": True,
        "message": "Kode OTP reset password telah dikirim ke email Anda.",
        "data": {
            "email": user.email,
            "cooldown_seconds": _OTP_COOLDOWN_SECONDS,
            "expires_in_minutes": max(1, int(settings.OTP_EXPIRE_MINUTES or 10)),
        }
    }


@router.post("/reset-password")
def reset_password(req: ResetPasswordRequest, request: Request, db: Session = Depends(get_db)):
    email_norm = req.email.strip().lower()
    client_ip = get_client_ip(request)
    otp_key = f"otp:reset:{client_ip}:{email_norm}"
    otp_verify_rate_limiter.check(otp_key, action_label="percobaan reset password OTP")

    if len(req.new_password or "") < 6:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Password baru minimal 6 karakter.",
        )

    user = db.query(User).filter(func.lower(User.email) == email_norm).first()
    if not user:
        otp_verify_rate_limiter.record(otp_key)
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Akun dengan email tersebut tidak ditemukan.",
        )

    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Akun Anda sedang nonaktif. Silakan hubungi administrator.",
        )

    try:
        otp = _get_valid_otp(db, email_norm, "reset_password", req.code)
    except HTTPException:
        otp_verify_rate_limiter.record(otp_key)
        raise

    otp_verify_rate_limiter.reset(otp_key)
    otp.is_used = True
    user.password = get_password_hash(req.new_password)
    user.is_verified = True
    db.commit()

    return {
        "success": True,
        "message": "Password berhasil diperbarui. Silakan masuk dengan password baru Anda.",
        "data": None,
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
        if user.is_verified is False:
            user.is_verified = True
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
            is_verified=True,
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

@router.post("/me/request-email-change")
async def request_email_change(
    req: RequestEmailChangeRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    new_email = (req.new_email or "").strip().lower()
    current_email = (current_user.email or "").strip().lower()

    if not _is_valid_email(new_email):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Format alamat email baru tidak valid.",
        )

    if new_email == current_email:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Email baru sama dengan alamat email Anda saat ini.",
        )

    existing = (
        db.query(User)
        .filter(func.lower(User.email) == new_email, User.id != current_user.id)
        .first()
    )
    if existing:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Alamat email sudah digunakan oleh akun lain.",
        )

    _check_otp_cooldown(db, new_email, "change_email")
    otp = _create_email_otp(db, new_email, "change_email")
    await send_otp_email(new_email, otp.code, "change_email", user_name=current_user.name)

    return {
        "success": True,
        "message": "Kode OTP 6 digit telah dikirim ke email baru Anda.",
        "data": {
            "email": new_email,
            "cooldown_seconds": _OTP_COOLDOWN_SECONDS,
            "expires_in_minutes": max(1, int(settings.OTP_EXPIRE_MINUTES or 10)),
        },
    }


@router.post("/change-password")
def change_password(
    req: ChangePasswordRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if not (req.current_password or "") or not verify_password(req.current_password, current_user.password):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Kata sandi lama tidak sesuai.",
        )

    if len(req.new_password or "") < 6:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Kata sandi baru minimal 6 karakter.",
        )

    if req.new_password_confirmation is not None and req.new_password != req.new_password_confirmation:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Konfirmasi kata sandi baru tidak cocok.",
        )

    current_user.password = get_password_hash(req.new_password)
    db.commit()

    return {
        "success": True,
        "message": "Kata sandi berhasil diperbarui.",
        "data": None,
    }


@router.put("/me")
def update_profile(
    req: ProfileUpdateRequest,
    request: Request,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    if req.name is not None:
        name_clean = req.name.strip()
        if not name_clean:
            raise HTTPException(status_code=422, detail="Nama lengkap wajib diisi.")
        current_user.name = name_clean

    if req.email is not None:
        email_norm = req.email.strip().lower()
        current_email_norm = (current_user.email or "").strip().lower()
        if not email_norm:
            raise HTTPException(status_code=422, detail="Alamat email wajib diisi.")
        if email_norm != current_email_norm:
            if not _is_valid_email(email_norm):
                raise HTTPException(status_code=422, detail="Format alamat email tidak valid.")
            existing = (
                db.query(User)
                .filter(func.lower(User.email) == email_norm, User.id != current_user.id)
                .first()
            )
            if existing:
                raise HTTPException(status_code=422, detail="Email sudah digunakan user lain.")

            if not (req.email_otp or "").strip():
                raise HTTPException(
                    status_code=422,
                    detail="Masukkan kode OTP 6 digit yang dikirim ke email baru untuk mengganti email.",
                )

            client_ip = get_client_ip(request)
            otp_key = f"otp:change_email:{client_ip}:{current_user.id}:{email_norm}"
            otp_verify_rate_limiter.check(otp_key, action_label="percobaan verifikasi OTP ganti email")

            try:
                otp = _get_valid_otp(db, email_norm, "change_email", req.email_otp or "")
            except HTTPException:
                otp_verify_rate_limiter.record(otp_key)
                raise

            otp_verify_rate_limiter.reset(otp_key)
            otp.is_used = True
            current_user.email = email_norm
            current_user.is_verified = True

    if req.new_password:
        if not req.current_password or not verify_password(req.current_password, current_user.password):
            raise HTTPException(status_code=422, detail="Kata sandi lama tidak sesuai.")
        if len(req.new_password) < 6:
            raise HTTPException(status_code=422, detail="Kata sandi baru minimal 6 karakter.")
        if req.new_password_confirmation is not None and req.new_password != req.new_password_confirmation:
            raise HTTPException(status_code=422, detail="Konfirmasi kata sandi baru tidak cocok.")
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

@router.delete("/me")
def delete_account(
    req: Optional[DeleteAccountRequest] = Body(default=None),
    current_user: User = Depends(get_current_user),
    auth: Optional[HTTPAuthorizationCredentials] = Depends(security_bearer),
    db: Session = Depends(get_db),
):
    """
    Hapus akun pengguna secara permanen beserta seluruh data keuangan pribadi,
    file avatar, token OTP, serta mencabut alamat email dari daftar pengguna
    sehingga email tersebut tidak lagi terdaftar di sistem FinChat.
    """
    if (current_user.role or "").strip().lower() == "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Akun Administrator tidak dapat dihapus melalui aplikasi mobile.",
        )

    payload = req or DeleteAccountRequest(confirm_text="")
    confirm_norm = (payload.confirm_text or "").strip().upper()
    if confirm_norm != "HAPUS":
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Ketik HAPUS untuk mengonfirmasi penghapusan akun secara permanen.",
        )

    # Pengguna non-Google wajib memverifikasi kata sandi akun untuk mencegah penghapusan tidak sah
    if not current_user.google_id:
        raw_password = payload.password or ""
        if not raw_password or not verify_password(raw_password, current_user.password):
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Kata sandi tidak sesuai. Masukkan kata sandi akun Anda untuk menghapus akun.",
            )

    user_id = current_user.id
    user_email = (current_user.email or "").strip().lower()
    old_avatar_url = current_user.avatar_url

    wallet_ids = [
        wid for (wid,) in db.query(Wallet.id).filter(Wallet.user_id == user_id).all()
    ]
    saving_ids = [
        sid for (sid,) in db.query(Saving.id).filter(Saving.user_id == user_id).all()
    ]

    # Hapus data relasional secara berurutan agar bebas konflik foreign key (SQLite & MySQL)
    if saving_ids:
        db.query(SavingDeposit).filter(
            or_(
                SavingDeposit.user_id == user_id,
                SavingDeposit.saving_id.in_(saving_ids),
            )
        ).delete(synchronize_session=False)
    else:
        db.query(SavingDeposit).filter(SavingDeposit.user_id == user_id).delete(
            synchronize_session=False
        )

    db.query(Saving).filter(Saving.user_id == user_id).delete(synchronize_session=False)

    # Lepaskan referensi approved_by jika ada transaksi akun lain yang pernah disetujui user ini
    db.query(Income).filter(Income.approved_by == user_id).update(
        {"approved_by": None}, synchronize_session=False
    )
    db.query(Expense).filter(Expense.approved_by == user_id).update(
        {"approved_by": None}, synchronize_session=False
    )

    db.query(Income).filter(Income.user_id == user_id).delete(synchronize_session=False)
    db.query(Expense).filter(Expense.user_id == user_id).delete(synchronize_session=False)
    db.query(Budget).filter(Budget.user_id == user_id).delete(synchronize_session=False)
    db.query(Debt).filter(Debt.user_id == user_id).delete(synchronize_session=False)

    if wallet_ids:
        db.query(WalletTransfer).filter(
            or_(
                WalletTransfer.user_id == user_id,
                WalletTransfer.from_wallet_id.in_(wallet_ids),
                WalletTransfer.to_wallet_id.in_(wallet_ids),
            )
        ).delete(synchronize_session=False)
    else:
        db.query(WalletTransfer).filter(WalletTransfer.user_id == user_id).delete(
            synchronize_session=False
        )

    db.query(Wallet).filter(Wallet.user_id == user_id).delete(synchronize_session=False)

    # Hapus kategori pribadi buatan user saja; kategori global (created_by IS NULL) tetap utuh
    db.query(Category).filter(Category.created_by == user_id).delete(
        synchronize_session=False
    )

    # Lepaskan relasi parent_id jika ada
    db.query(User).filter(User.parent_id == user_id).update(
        {"parent_id": None}, synchronize_session=False
    )

    # Hapus seluruh jejak OTP untuk email tersebut
    if user_email:
        db.query(EmailOTP).filter(func.lower(EmailOTP.email) == user_email).delete(
            synchronize_session=False
        )

    # Hapus baris akun user secara permanen (mencabut email & google_id dari daftar)
    db.query(User).filter(User.id == user_id).delete(synchronize_session=False)
    db.commit()

    # Hapus file avatar fisik di disk & cabut JWT aktif
    _remove_avatar_file(old_avatar_url)
    if auth and auth.credentials:
        revoke_token(auth.credentials)

    return {
        "success": True,
        "message": "Akun beserta seluruh data dan alamat email Anda telah dihapus permanen dari FinChat.",
        "data": None,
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
