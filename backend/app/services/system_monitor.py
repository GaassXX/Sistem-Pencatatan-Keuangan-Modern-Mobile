from collections import deque
from datetime import datetime
import re
import threading
from typing import Any, Dict, List, Optional

from sqlalchemy.orm import Session

from app.models.models import AdminAuditLog, AppSetting

MAINTENANCE_MODE_KEY = "maintenance_mode"
MAINTENANCE_MESSAGE_KEY = "maintenance_message"
DEFAULT_MAINTENANCE_MESSAGE = (
    "Sistem FinChat sedang dalam pemeliharaan berkala. Silakan coba beberapa saat lagi."
)

_ERROR_LOG_LOCK = threading.Lock()
_ERROR_LOG_BUFFER: deque[Dict[str, Any]] = deque(maxlen=100)
_ERROR_LOG_SEQ = 0

# Pola sanitasi agar password, token JWT, OTP, atau secret tidak pernah masuk log error
_SENSITIVE_PATTERN = re.compile(
    r"(?i)(password|passwd|pwd|secret|token|authorization|bearer|otp|code)\s*[:=]\s*([^\s,;\"']+)"
)


def _sanitize_error_message(raw_message: str) -> str:
    text = str(raw_message or "").strip()
    if not text:
        return "Terjadi kesalahan internal pada server."
    text = _SENSITIVE_PATTERN.sub(r"\1=[REDACTED]", text)
    if len(text) > 500:
        text = text[:497] + "..."
    return text


def record_server_error(
    source: str,
    endpoint: str,
    message: str,
    *,
    status_code: Optional[int] = None,
    level: str = "ERROR",
) -> Dict[str, Any]:
    """Catat galat server (API 500 / SMTP / RapidOCR) ke ring buffer memori tanpa data sensitif."""
    global _ERROR_LOG_SEQ
    entry = {
        "source": (source or "API").strip().upper()[:20],
        "level": (level or "ERROR").strip().upper()[:16],
        "endpoint": (endpoint or "-")[:200],
        "status_code": status_code,
        "message": _sanitize_error_message(message),
        "timestamp": datetime.utcnow().isoformat(),
    }
    with _ERROR_LOG_LOCK:
        _ERROR_LOG_SEQ += 1
        entry["id"] = _ERROR_LOG_SEQ
        _ERROR_LOG_BUFFER.appendleft(entry)
    return entry


def get_server_error_logs(limit: int = 50) -> List[Dict[str, Any]]:
    """Ambil N catatan galat server terbaru dari memori."""
    safe_limit = max(1, min(int(limit or 50), 100))
    with _ERROR_LOG_LOCK:
        return list(_ERROR_LOG_BUFFER)[:safe_limit]


def clear_server_error_logs() -> None:
    """Utilitas bantu untuk pengujian agar buffer error dapat di-reset."""
    with _ERROR_LOG_LOCK:
        _ERROR_LOG_BUFFER.clear()


def record_admin_log(
    db: Session,
    admin_email: str,
    action: str,
    target: Optional[str] = None,
    detail: Optional[str] = None,
) -> Optional[AdminAuditLog]:
    """Catat aktivitas penting administrator ke tabel admin_audit_logs."""
    try:
        log = AdminAuditLog(
            admin_email=(admin_email or "admin").strip().lower()[:255],
            action=(action or "ADMIN_ACTION").strip().upper()[:80],
            target=(target or "").strip()[:255] or None,
            detail=(detail or "").strip()[:2000] or None,
            created_at=datetime.utcnow(),
        )
        db.add(log)
        db.commit()
        db.refresh(log)
        return log
    except Exception:
        try:
            db.rollback()
        except Exception:
            pass
        return None


def get_maintenance_state(db: Session) -> Dict[str, Any]:
    """Baca status mode pemeliharaan dan pesan opsional dari tabel app_settings."""
    rows = (
        db.query(AppSetting)
        .filter(AppSetting.key.in_([MAINTENANCE_MODE_KEY, MAINTENANCE_MESSAGE_KEY]))
        .all()
    )
    row_map = {r.key: r for r in rows}

    mode_row = row_map.get(MAINTENANCE_MODE_KEY)
    msg_row = row_map.get(MAINTENANCE_MESSAGE_KEY)

    enabled = bool(mode_row and (mode_row.value or "").strip().lower() == "true")
    message = (
        (msg_row.value or "").strip()
        if msg_row and (msg_row.value or "").strip()
        else DEFAULT_MAINTENANCE_MESSAGE
    )

    updated_candidates = [
        r.updated_at for r in (mode_row, msg_row) if r is not None and r.updated_at is not None
    ]
    updated_at = max(updated_candidates).isoformat() if updated_candidates else None

    return {
        "maintenance_mode": enabled,
        "maintenance_message": message,
        "updated_at": updated_at,
    }


def set_maintenance_state(
    db: Session,
    *,
    maintenance_mode: Optional[bool] = None,
    maintenance_message: Optional[str] = None,
) -> Dict[str, Any]:
    """Simpan status mode pemeliharaan dan/atau pesan ke tabel app_settings."""
    now = datetime.utcnow()

    if maintenance_mode is not None:
        val = "true" if maintenance_mode else "false"
        row = db.query(AppSetting).filter(AppSetting.key == MAINTENANCE_MODE_KEY).first()
        if row:
            row.value = val
            row.updated_at = now
        else:
            db.add(AppSetting(key=MAINTENANCE_MODE_KEY, value=val, updated_at=now))

    if maintenance_message is not None:
        clean_msg = maintenance_message.strip()[:500] or DEFAULT_MAINTENANCE_MESSAGE
        row = db.query(AppSetting).filter(AppSetting.key == MAINTENANCE_MESSAGE_KEY).first()
        if row:
            row.value = clean_msg
            row.updated_at = now
        else:
            db.add(AppSetting(key=MAINTENANCE_MESSAGE_KEY, value=clean_msg, updated_at=now))

    db.commit()
    return get_maintenance_state(db)
