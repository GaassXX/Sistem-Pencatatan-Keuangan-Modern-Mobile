from datetime import datetime
from pathlib import Path
from typing import Optional
from fastapi import APIRouter, Body, Depends, HTTPException, Query, status
from pydantic import BaseModel
from sqlalchemy import func, or_, text
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.database import get_db
from app.core.security import create_access_token, get_current_admin_user, get_password_hash
from app.models.models import (
    AdminAuditLog,
    Budget,
    Category,
    EmailOTP,
    Expense,
    Income,
    User,
    Wallet,
)
from app.routers.auth import (
    _OTP_COOLDOWN_SECONDS,
    _check_otp_cooldown,
    _create_email_otp,
    _get_valid_otp,
    _is_valid_email,
)
from app.routers.categories import DEFAULT_CATEGORY_NAMES, seed_categories_if_empty
from app.services.email_service import send_otp_email
from app.services.receipt_ocr_service import get_ocr_status
from app.services.system_monitor import (
    get_maintenance_state,
    get_server_error_logs,
    record_admin_log,
    set_maintenance_state,
)

router = APIRouter(
    prefix="/api/admin",
    tags=["Admin Maintenance"],
    dependencies=[Depends(get_current_admin_user)],
)

ALLOWED_USER_ROLES = {"personal", "parent", "child", "admin"}
ALLOWED_USER_STATUS_FILTERS = {"all", "active", "inactive", "unverified"}


class AdminUserStatusUpdate(BaseModel):
    is_active: Optional[bool] = None
    is_verified: Optional[bool] = None
    role: Optional[str] = None


class AdminCategoryCreate(BaseModel):
    name: str
    type: str  # income | expense
    icon: Optional[str] = None
    color: Optional[str] = None


class AdminCategoryUpdate(BaseModel):
    name: Optional[str] = None
    type: Optional[str] = None  # income | expense
    icon: Optional[str] = None
    color: Optional[str] = None


class AdminMaintenanceCleanupRequest(BaseModel):
    clean_otps: bool = True
    clean_orphan_files: bool = True


class AdminProfileUpdate(BaseModel):
    name: str


class AdminEmailChangeRequest(BaseModel):
    new_email: str


class AdminEmailChangeConfirm(BaseModel):
    new_email: str
    code: str


class AdminSettingsUpdate(BaseModel):
    maintenance_mode: Optional[bool] = None
    maintenance_message: Optional[str] = None


LEGACY_DEFAULT_ADMIN_EMAIL = "admin@finchat.local"


def seed_default_admin(db: Session) -> Optional[User]:
    """
    Buat atau perbarui akun admin default saat startup berdasarkan ADMIN_EMAIL & ADMIN_PASSWORD.
    Jika di DB lokal masih ada akun default lama 'admin@finchat.local' sementara ADMIN_EMAIL
    berubah (mis. 'infodompetkuu@gmail.com'), otomatis migrasikan agar langsung bisa login.
    """
    email = (settings.ADMIN_EMAIL or "infodompetkuu@gmail.com").strip().lower()
    password = settings.ADMIN_PASSWORD or "AdminFinChat123!"
    if not email or not password:
        return None

    existing = db.query(User).filter(func.lower(User.email) == email).first()
    if existing:
        changed = False
        if (existing.role or "").strip().lower() != "admin":
            existing.role = "admin"
            changed = True
        if existing.is_active is not True:
            existing.is_active = True
            changed = True
        if existing.is_verified is not True:
            existing.is_verified = True
            changed = True
        if changed:
            db.commit()
            db.refresh(existing)
        return existing

    # Migrasi akun default lama admin@finchat.local jika ada & ADMIN_EMAIL memakai email baru
    if email != LEGACY_DEFAULT_ADMIN_EMAIL:
        legacy_admin = (
            db.query(User)
            .filter(
                func.lower(User.email) == LEGACY_DEFAULT_ADMIN_EMAIL,
                func.lower(User.role) == "admin",
            )
            .first()
        )
        if legacy_admin:
            legacy_admin.email = email
            legacy_admin.is_active = True
            legacy_admin.is_verified = True
            db.commit()
            db.refresh(legacy_admin)
            return legacy_admin

    admin_user = User(
        name="Administrator FinChat",
        email=email,
        password=get_password_hash(password),
        role="admin",
        is_active=True,
        is_verified=True,
        is_independent=True,
    )
    db.add(admin_user)
    db.commit()
    db.refresh(admin_user)
    return admin_user


def _serialize_admin_user(user: User) -> dict:
    """Serialisasi user khusus Admin tanpa pernah menyertakan password hash."""
    return {
        "id": user.id,
        "name": user.name,
        "email": user.email,
        "role": user.role,
        "is_active": bool(user.is_active) if user.is_active is not None else True,
        "is_verified": bool(user.is_verified) if user.is_verified is not None else True,
        "has_google": bool(user.google_id),
        "created_at": user.created_at.isoformat() if user.created_at else None,
    }


def _serialize_admin_category(cat: Category, usage_count: int = 0) -> dict:
    return {
        "id": cat.id,
        "name": cat.name,
        "type": cat.type,
        "icon": cat.icon or ("payments" if cat.type == "income" else "category"),
        "color": cat.color or ("#10B981" if cat.type == "income" else "#4F46E5"),
        "is_active": bool(cat.is_active) if cat.is_active is not None else True,
        "is_neutral": bool(cat.is_neutral) if cat.is_neutral is not None else False,
        "is_default": cat.name in DEFAULT_CATEGORY_NAMES,
        "usage_count": usage_count,
    }


def _get_category_usage_count(db: Session, category_id: int) -> int:
    inc_count = db.query(func.count(Income.id)).filter(Income.category_id == category_id).scalar() or 0
    exp_count = db.query(func.count(Expense.id)).filter(Expense.category_id == category_id).scalar() or 0
    bgt_count = db.query(func.count(Budget.id)).filter(Budget.category_id == category_id).scalar() or 0
    return int(inc_count + exp_count + bgt_count)


def _get_referenced_avatar_filenames(db: Session) -> set[str]:
    rows = db.query(User.avatar_url).filter(User.avatar_url.isnot(None)).all()
    filenames: set[str] = set()
    for (avatar_url,) in rows:
        if not avatar_url:
            continue
        cleaned = str(avatar_url).strip()
        if cleaned:
            filenames.add(Path(cleaned).name)
    return filenames


def _compute_upload_dir_size_bytes() -> int:
    upload_dir = settings.resolved_upload_dir
    if not upload_dir.exists() or not upload_dir.is_dir():
        return 0
    resolved_root = upload_dir.resolve()
    total_bytes = 0
    for entry in resolved_root.rglob("*"):
        try:
            if not entry.is_file() or entry.is_symlink():
                continue
            entry.resolve().relative_to(resolved_root)
            total_bytes += entry.stat().st_size
        except (OSError, ValueError):
            continue
    return total_bytes


def _scan_avatar_storage(db: Session) -> dict:
    avatars_dir = settings.avatar_upload_dir
    total_upload_bytes = _compute_upload_dir_size_bytes()
    if not avatars_dir.exists() or not avatars_dir.is_dir():
        return {
            "total_files": 0,
            "total_size_bytes": 0,
            "orphan_files": 0,
            "orphan_size_bytes": 0,
            "upload_dir_size_bytes": total_upload_bytes,
        }

    referenced = _get_referenced_avatar_filenames(db)
    resolved_dir = avatars_dir.resolve()
    total_files = 0
    total_size_bytes = 0
    orphan_files = 0
    orphan_size_bytes = 0

    for entry in resolved_dir.iterdir():
        try:
            if not entry.is_file() or entry.is_symlink():
                continue
            if entry.resolve().parent != resolved_dir:
                continue
            size = entry.stat().st_size
            total_files += 1
            total_size_bytes += size
            if entry.name not in referenced:
                orphan_files += 1
                orphan_size_bytes += size
        except OSError:
            continue

    return {
        "total_files": total_files,
        "total_size_bytes": total_size_bytes,
        "orphan_files": orphan_files,
        "orphan_size_bytes": orphan_size_bytes,
        "upload_dir_size_bytes": total_upload_bytes,
    }


@router.get("/overview")
def get_admin_overview(
    current_admin: User = Depends(get_current_admin_user),
    db: Session = Depends(get_db),
):
    now = datetime.utcnow()

    database_status = "online"
    try:
        db.execute(text("SELECT 1"))
    except Exception:
        database_status = "offline"

    total_users = db.query(func.count(User.id)).scalar() or 0
    active_users = (
        db.query(func.count(User.id)).filter(User.is_active == True).scalar() or 0
    )
    inactive_users = (
        db.query(func.count(User.id)).filter(User.is_active == False).scalar() or 0
    )
    unverified_users = (
        db.query(func.count(User.id)).filter(User.is_verified == False).scalar() or 0
    )
    google_users = (
        db.query(func.count(User.id))
        .filter(User.google_id.isnot(None), User.google_id != "")
        .scalar()
        or 0
    )

    total_incomes = db.query(func.count(Income.id)).scalar() or 0
    total_expenses = db.query(func.count(Expense.id)).scalar() or 0
    total_transactions = total_incomes + total_expenses
    total_wallets = db.query(func.count(Wallet.id)).scalar() or 0

    expired_otps_count = (
        db.query(func.count(EmailOTP.id))
        .filter(or_(EmailOTP.expires_at < now, EmailOTP.is_used == True))
        .scalar()
        or 0
    )

    ocr_status = get_ocr_status()
    smtp_configured = bool(
        (settings.SMTP_USER or "").strip()
        and (settings.SMTP_PASSWORD or "").strip()
    )
    avatar_storage = _scan_avatar_storage(db)

    upload_dir_size_kb = round(avatar_storage["upload_dir_size_bytes"] / 1024, 2)
    orphan_avatars_size_kb = round(avatar_storage["orphan_size_bytes"] / 1024, 2)
    maintenance_state = get_maintenance_state(db)

    return {
        "success": True,
        "data": {
            "users": {
                "total": total_users,
                "active": active_users,
                "inactive": inactive_users,
                "unverified": unverified_users,
                "google_users": google_users,
            },
            "activity": {
                "total_transactions": total_transactions,
                "total_wallets": total_wallets,
            },
            "system": {
                "database_status": database_status,
                "maintenance_mode": bool(maintenance_state["maintenance_mode"]),
                "ocr_ready": bool(ocr_status["ready"]),
                "ocr_installed": bool(ocr_status["installed"]),
                "ocr_status": ocr_status["status"],
                "ocr_label": ocr_status["label"],
                "smtp_configured": smtp_configured,
                "expired_otps_count": expired_otps_count,
                "orphan_avatars_count": avatar_storage["orphan_files"],
                "orphan_avatars_size_kb": orphan_avatars_size_kb,
                "avatar_files_count": avatar_storage["total_files"],
                "upload_dir_size_kb": upload_dir_size_kb,
            },
            "admin": _serialize_admin_user(current_admin),
        },
    }


@router.get("/users")
def list_admin_users(
    search: Optional[str] = Query(None),
    status_filter: Optional[str] = Query("all", alias="status"),
    db: Session = Depends(get_db),
):
    normalized_status = (status_filter or "all").strip().lower()
    if normalized_status not in ALLOWED_USER_STATUS_FILTERS:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Filter status harus salah satu dari: all, active, inactive, unverified",
        )

    query = db.query(User)

    if normalized_status == "active":
        query = query.filter(User.is_active == True)
    elif normalized_status == "inactive":
        query = query.filter(User.is_active == False)
    elif normalized_status == "unverified":
        query = query.filter(User.is_verified == False)

    if search and search.strip():
        keyword = search.strip().lower()
        query = query.filter(
            or_(
                func.lower(User.name).contains(keyword),
                func.lower(User.email).contains(keyword),
            )
        )

    users = query.order_by(User.created_at.desc(), User.id.desc()).all()
    return {
        "success": True,
        "data": [_serialize_admin_user(u) for u in users],
    }


@router.patch("/users/{user_id}/status")
def update_user_status(
    user_id: int,
    req: AdminUserStatusUpdate,
    current_admin: User = Depends(get_current_admin_user),
    db: Session = Depends(get_db),
):
    if req.is_active is None and req.is_verified is None and req.role is None:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Minimal satu field status (is_active atau is_verified) wajib diisi",
        )

    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Pengguna tidak ditemukan",
        )

    if user.id == current_admin.id:
        if req.is_active is False:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Admin tidak dapat menonaktifkan akunnya sendiri",
            )
        if req.role is not None and req.role.strip().lower() != "admin":
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Admin tidak dapat menurunkan role akunnya sendiri",
            )

    changes = []
    if req.role is not None:
        clean_role = req.role.strip().lower()
        if clean_role not in ALLOWED_USER_ROLES:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Role pengguna tidak valid",
            )
        user.role = clean_role
        changes.append(f"role={clean_role}")

    if req.is_active is not None:
        user.is_active = req.is_active
        changes.append(f"is_active={req.is_active}")
    if req.is_verified is not None:
        user.is_verified = req.is_verified
        changes.append(f"is_verified={req.is_verified}")

    db.commit()
    db.refresh(user)

    record_admin_log(
        db,
        current_admin.email,
        "UPDATE_USER_STATUS",
        target=f"{user.email} (ID #{user.id})",
        detail=", ".join(changes) if changes else "Status diperbarui",
    )

    return {
        "success": True,
        "message": f"Status pengguna '{user.name}' berhasil diperbarui",
        "data": _serialize_admin_user(user),
    }


@router.get("/categories")
def list_admin_categories(
    type: Optional[str] = Query(None),
    include_neutral: bool = Query(False),
    db: Session = Depends(get_db),
):
    seed_categories_if_empty(db)
    query = db.query(Category).filter(
        Category.is_active == True,
        Category.created_by.is_(None),
    )
    if not include_neutral:
        query = query.filter(Category.is_neutral == False)
    if type in ("income", "expense"):
        query = query.filter(Category.type == type)

    categories = query.order_by(Category.type.asc(), Category.name.asc()).all()
    return {
        "success": True,
        "data": [
            _serialize_admin_category(c, usage_count=_get_category_usage_count(db, c.id))
            for c in categories
        ],
    }


@router.post("/categories", status_code=status.HTTP_201_CREATED)
def create_admin_category(
    req: AdminCategoryCreate,
    current_admin: User = Depends(get_current_admin_user),
    db: Session = Depends(get_db),
):
    seed_categories_if_empty(db)
    clean_name = (req.name or "").strip()
    if not clean_name:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Nama kategori wajib diisi",
        )
    if req.type not in ("income", "expense"):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Tipe kategori harus 'income' atau 'expense'",
        )

    existing = (
        db.query(Category)
        .filter(
            func.lower(Category.name) == clean_name.lower(),
            Category.is_active == True,
            Category.created_by.is_(None),
        )
        .first()
    )
    if existing:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Kategori global '{clean_name}' sudah ada",
        )

    default_color = "#10B981" if req.type == "income" else "#4F46E5"
    default_icon = "payments" if req.type == "income" else "category"
    cat = Category(
        name=clean_name,
        type=req.type,
        icon=(req.icon or "").strip() or default_icon,
        color=(req.color or "").strip() or default_color,
        is_active=True,
        is_neutral=False,
        created_by=None,
    )
    db.add(cat)
    db.commit()
    db.refresh(cat)

    record_admin_log(
        db,
        current_admin.email,
        "CREATE_CATEGORY",
        target=cat.name,
        detail=f"Tipe={cat.type}, ikon={cat.icon}, warna={cat.color}",
    )

    return {
        "success": True,
        "message": f"Kategori global '{cat.name}' berhasil ditambahkan",
        "data": _serialize_admin_category(cat, usage_count=0),
    }


@router.put("/categories/{category_id}")
def update_admin_category(
    category_id: int,
    req: AdminCategoryUpdate,
    current_admin: User = Depends(get_current_admin_user),
    db: Session = Depends(get_db),
):
    seed_categories_if_empty(db)
    cat = (
        db.query(Category)
        .filter(
            Category.id == category_id,
            Category.is_active == True,
            Category.created_by.is_(None),
        )
        .first()
    )
    if not cat:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Kategori global tidak ditemukan",
        )

    if cat.is_neutral:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Kategori sistem netral tidak dapat diubah",
        )

    if req.name is not None:
        clean_name = req.name.strip()
        if not clean_name:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Nama kategori tidak boleh kosong",
            )
        duplicate = (
            db.query(Category)
            .filter(
                Category.id != cat.id,
                func.lower(Category.name) == clean_name.lower(),
                Category.is_active == True,
                Category.created_by.is_(None),
            )
            .first()
        )
        if duplicate:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Kategori global '{clean_name}' sudah ada",
            )
        cat.name = clean_name

    if req.type is not None:
        if req.type not in ("income", "expense"):
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Tipe kategori harus 'income' atau 'expense'",
            )
        cat.type = req.type

    if req.icon is not None:
        clean_icon = req.icon.strip()
        if clean_icon:
            cat.icon = clean_icon

    if req.color is not None:
        clean_color = req.color.strip()
        if clean_color:
            cat.color = clean_color

    db.commit()
    db.refresh(cat)

    record_admin_log(
        db,
        current_admin.email,
        "UPDATE_CATEGORY",
        target=f"{cat.name} (ID #{cat.id})",
        detail=f"Tipe={cat.type}, ikon={cat.icon}, warna={cat.color}",
    )

    return {
        "success": True,
        "message": f"Kategori global '{cat.name}' berhasil diperbarui",
        "data": _serialize_admin_category(cat, usage_count=_get_category_usage_count(db, cat.id)),
    }


@router.delete("/categories/{category_id}")
def delete_admin_category(
    category_id: int,
    current_admin: User = Depends(get_current_admin_user),
    db: Session = Depends(get_db),
):
    seed_categories_if_empty(db)
    cat = (
        db.query(Category)
        .filter(
            Category.id == category_id,
            Category.is_active == True,
            Category.created_by.is_(None),
        )
        .first()
    )
    if not cat:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Kategori global tidak ditemukan",
        )

    if cat.is_neutral:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Kategori sistem netral tidak dapat dihapus",
        )

    usage_count = _get_category_usage_count(db, cat.id)
    if usage_count > 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                f"Kategori '{cat.name}' sedang digunakan oleh {usage_count} "
                "transaksi/anggaran aktif sehingga tidak dapat dihapus. "
                "Anda tetap dapat mengedit nama, ikon, atau warnanya."
            ),
        )

    cat_name = cat.name
    cat_type = cat.type
    db.delete(cat)
    db.commit()

    record_admin_log(
        db,
        current_admin.email,
        "DELETE_CATEGORY",
        target=f"{cat_name} (ID #{category_id})",
        detail=f"Kategori global tipe {cat_type} dihapus",
    )

    return {
        "success": True,
        "message": f"Kategori global '{cat_name}' berhasil dihapus",
    }


@router.post("/maintenance/cleanup")
def run_system_cleanup(
    req: Optional[AdminMaintenanceCleanupRequest] = Body(default=None),
    current_admin: User = Depends(get_current_admin_user),
    db: Session = Depends(get_db),
):
    options = req or AdminMaintenanceCleanupRequest()
    if not options.clean_otps and not options.clean_orphan_files:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Minimal satu target pembersihan (clean_otps atau clean_orphan_files) harus aktif",
        )

    now = datetime.utcnow()
    deleted_otps = 0
    deleted_orphan_files = 0
    freed_bytes = 0

    if options.clean_otps:
        deleted_otps = (
            db.query(EmailOTP)
            .filter(or_(EmailOTP.expires_at < now, EmailOTP.is_used == True))
            .delete(synchronize_session=False)
        )
        db.commit()

    if options.clean_orphan_files:
        referenced = _get_referenced_avatar_filenames(db)
        avatars_dir = settings.avatar_upload_dir
        if avatars_dir.exists() and avatars_dir.is_dir():
            resolved_dir = avatars_dir.resolve()
            for entry in resolved_dir.iterdir():
                try:
                    if not entry.is_file() or entry.is_symlink():
                        continue
                    if entry.resolve().parent != resolved_dir:
                        continue
                    if entry.name in referenced:
                        continue
                    size = entry.stat().st_size
                    entry.unlink()
                    deleted_orphan_files += 1
                    freed_bytes += size
                except OSError:
                    continue

    freed_kb = round(freed_bytes / 1024, 2)
    parts = []
    if options.clean_otps:
        parts.append(f"{deleted_otps} OTP kedaluwarsa/terpakai")
    if options.clean_orphan_files:
        parts.append(f"{deleted_orphan_files} file avatar sampah ({freed_kb} KB)")

    summary_text = " dan ".join(parts)
    record_admin_log(
        db,
        current_admin.email,
        "CLEANUP_SYSTEM",
        target="Server Maintenance",
        detail=f"Membersihkan {summary_text}",
    )

    return {
        "success": True,
        "message": f"Pembersihan selesai: {summary_text} berhasil dibersihkan",
        "data": {
            "deleted_otps": deleted_otps,
            "deleted_orphan_files": deleted_orphan_files,
            "freed_bytes": freed_bytes,
            "freed_kb": freed_kb,
            "cleaned_at": now.isoformat(),
        },
    }


@router.patch("/profile")
def update_admin_profile(
    req: AdminProfileUpdate,
    current_admin: User = Depends(get_current_admin_user),
    db: Session = Depends(get_db),
):
    clean_name = (req.name or "").strip()
    if not clean_name:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Nama lengkap admin wajib diisi.",
        )
    if len(clean_name) > 255:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Nama lengkap maksimal 255 karakter.",
        )

    current_admin.name = clean_name
    db.commit()
    db.refresh(current_admin)

    record_admin_log(
        db,
        current_admin.email,
        "UPDATE_PROFILE",
        target=current_admin.email,
        detail=f"Nama admin diperbarui menjadi '{clean_name}'",
    )

    return {
        "success": True,
        "message": "Nama profil admin berhasil diperbarui.",
        "data": _serialize_admin_user(current_admin),
    }


@router.post("/profile/request-email-change")
async def request_admin_email_change(
    req: AdminEmailChangeRequest,
    current_admin: User = Depends(get_current_admin_user),
    db: Session = Depends(get_db),
):
    new_email = (req.new_email or "").strip().lower()
    if not _is_valid_email(new_email):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Format alamat email baru tidak valid.",
        )

    if new_email == (current_admin.email or "").strip().lower():
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Email baru sama dengan email admin yang sedang aktif.",
        )

    taken = (
        db.query(User)
        .filter(func.lower(User.email) == new_email, User.id != current_admin.id)
        .first()
    )
    if taken:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Alamat email tersebut sudah digunakan oleh akun lain.",
        )

    _check_otp_cooldown(db, new_email, "change_email")
    otp = _create_email_otp(db, new_email, "change_email")
    await send_otp_email(new_email, otp.code, "change_email", user_name=current_admin.name)

    return {
        "success": True,
        "message": f"Kode OTP 6 digit telah dikirim ke {new_email}.",
        "data": {
            "new_email": new_email,
            "cooldown_seconds": _OTP_COOLDOWN_SECONDS,
            "expires_in_minutes": max(1, int(settings.OTP_EXPIRE_MINUTES or 10)),
        },
    }


@router.post("/profile/confirm-email-change")
def confirm_admin_email_change(
    req: AdminEmailChangeConfirm,
    current_admin: User = Depends(get_current_admin_user),
    db: Session = Depends(get_db),
):
    new_email = (req.new_email or "").strip().lower()
    if not _is_valid_email(new_email):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Format alamat email baru tidak valid.",
        )

    taken = (
        db.query(User)
        .filter(func.lower(User.email) == new_email, User.id != current_admin.id)
        .first()
    )
    if taken:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Alamat email tersebut sudah digunakan oleh akun lain.",
        )

    otp = _get_valid_otp(db, new_email, "change_email", req.code)
    otp.is_used = True

    old_email = current_admin.email
    current_admin.email = new_email
    current_admin.is_verified = True
    db.commit()
    db.refresh(current_admin)

    record_admin_log(
        db,
        current_admin.email,
        "CHANGE_EMAIL",
        target=current_admin.email,
        detail=f"Email admin diubah dari {old_email} ke {current_admin.email}",
    )

    refreshed_token = create_access_token(
        {
            "sub": str(current_admin.id),
            "email": current_admin.email,
            "role": current_admin.role,
        }
    )

    return {
        "success": True,
        "message": f"Alamat email admin berhasil diperbarui ke {current_admin.email}.",
        "data": {
            **_serialize_admin_user(current_admin),
            "token": refreshed_token,
        },
    }


@router.get("/logs")
def get_admin_logs(
    limit: int = Query(50, ge=1, le=100),
    db: Session = Depends(get_db),
):
    rows = (
        db.query(AdminAuditLog)
        .order_by(AdminAuditLog.created_at.desc(), AdminAuditLog.id.desc())
        .limit(limit)
        .all()
    )
    audit_logs = [
        {
            "id": row.id,
            "admin_email": row.admin_email,
            "action": row.action,
            "target": row.target or "-",
            "detail": row.detail or "-",
            "created_at": row.created_at.isoformat() if row.created_at else None,
        }
        for row in rows
    ]
    error_logs = get_server_error_logs(limit=limit)

    return {
        "success": True,
        "data": {
            "audit_logs": audit_logs,
            "error_logs": error_logs,
        },
    }


@router.get("/settings")
def get_admin_settings(db: Session = Depends(get_db)):
    state = get_maintenance_state(db)
    return {
        "success": True,
        "data": state,
    }


@router.patch("/settings")
def update_admin_settings(
    req: AdminSettingsUpdate,
    current_admin: User = Depends(get_current_admin_user),
    db: Session = Depends(get_db),
):
    if req.maintenance_mode is None and req.maintenance_message is None:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Minimal satu pengaturan (maintenance_mode atau maintenance_message) wajib diisi.",
        )

    prev = get_maintenance_state(db)
    updated = set_maintenance_state(
        db,
        maintenance_mode=req.maintenance_mode,
        maintenance_message=req.maintenance_message,
    )

    status_label = (
        "Mode Pemeliharaan DIAKTIFKAN"
        if updated["maintenance_mode"]
        else "Mode Pemeliharaan DINONAKTIFKAN (Normal Operasional)"
    )
    if req.maintenance_mode is None:
        detail_text = f"Pesan pemeliharaan diperbarui: {updated['maintenance_message']}"
    else:
        detail_text = f"{status_label}. Pesan: {updated['maintenance_message']}"

    record_admin_log(
        db,
        current_admin.email,
        "TOGGLE_MAINTENANCE",
        target="maintenance_mode",
        detail=detail_text,
    )

    return {
        "success": True,
        "message": (
            f"Pengaturan layanan diperbarui: {status_label}."
            if prev["maintenance_mode"] != updated["maintenance_mode"]
            else "Pengaturan mode pemeliharaan berhasil disimpan."
        ),
        "data": updated,
    }
