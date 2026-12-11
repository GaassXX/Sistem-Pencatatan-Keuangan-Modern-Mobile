import bcrypt
import threading
import time
from datetime import datetime, timedelta, timezone
from typing import Dict, Optional
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from jose import JWTError, jwt
from sqlalchemy.orm import Session
from app.core.config import settings
from app.core.database import get_db

security_bearer = HTTPBearer(auto_error=False)

# Blacklist token in-memory untuk mencabut JWT yang sudah logout (otomatis dibersihkan saat kadaluwarsa)
_revoked_tokens_lock = threading.Lock()
_revoked_tokens: Dict[str, float] = {}


def _prune_revoked_tokens(now: float) -> None:
    expired = [tok for tok, exp in _revoked_tokens.items() if exp <= now]
    for tok in expired:
        _revoked_tokens.pop(tok, None)


def revoke_token(token: str) -> None:
    """Catat token ke daftar blacklist hingga waktu kedaluwarsanya."""
    now = time.time()
    exp_ts = now + (settings.ACCESS_TOKEN_EXPIRE_MINUTES * 60)
    try:
        payload = jwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
        if payload.get("exp"):
            exp_ts = float(payload["exp"])
    except JWTError:
        pass
    with _revoked_tokens_lock:
        _prune_revoked_tokens(now)
        _revoked_tokens[token] = exp_ts


def is_token_revoked(token: str) -> bool:
    """Cek apakah token sudah dicabut melalui logout."""
    now = time.time()
    with _revoked_tokens_lock:
        _prune_revoked_tokens(now)
        exp_ts = _revoked_tokens.get(token)
        return exp_ts is not None and exp_ts > now

def verify_password(plain_password: str, hashed_password: str) -> bool:
    # Laravel password hash format $2y$ can be verified as $2b$
    if hashed_password.startswith("$2y$"):
        hashed_password = "$2b$" + hashed_password[4:]
    try:
        return bcrypt.checkpw(
            plain_password.encode('utf-8')[:72],
            hashed_password.encode('utf-8')
        )
    except Exception:
        return False

def get_password_hash(password: str) -> str:
    pwd_bytes = password.encode('utf-8')[:72]
    salt = bcrypt.gensalt()
    return bcrypt.hashpw(pwd_bytes, salt).decode('utf-8')

def create_access_token(data: dict, expires_delta: Optional[timedelta] = None) -> str:
    to_encode = data.copy()
    if expires_delta:
        expire = datetime.now(timezone.utc) + expires_delta
    else:
        expire = datetime.now(timezone.utc) + timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)
    to_encode.update({"exp": expire})
    encoded_jwt = jwt.encode(to_encode, settings.SECRET_KEY, algorithm=settings.ALGORITHM)
    return encoded_jwt

def get_current_user(
    auth: Optional[HTTPAuthorizationCredentials] = Depends(security_bearer),
    db: Session = Depends(get_db)
):
    from app.models.models import User

    if not auth:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token otentikasi tidak ditemukan",
            headers={"WWW-Authenticate": "Bearer"},
        )
    
    token = auth.credentials
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Sesi login kedaluwarsa atau token tidak valid",
        headers={"WWW-Authenticate": "Bearer"},
    )

    if is_token_revoked(token):
        raise credentials_exception
    
    try:
        payload = jwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
        user_id_str: str = payload.get("sub")
        if user_id_str is None:
            raise credentials_exception
        user_id = int(user_id_str)
    except JWTError:
        raise credentials_exception

    user = db.query(User).filter(User.id == user_id).first()
    if user is None:
        raise credentials_exception
    if user.is_active is False:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Akun Anda sedang nonaktif. Silakan hubungi administrator.",
        )
    return user


def get_current_admin_user(
    current_user=Depends(get_current_user),
):
    if (current_user.role or "").strip().lower() != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Akses ditolak: akun ini bukan Admin",
        )
    return current_user
