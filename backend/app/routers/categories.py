from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from sqlalchemy import func, or_
from sqlalchemy.orm import Session
from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import Budget, Category, Expense, Income, User

router = APIRouter(prefix="/api", tags=["Categories & Payment Methods"])


class CategoryCreate(BaseModel):
    name: str
    type: str  # income / expense
    icon: Optional[str] = None
    color: Optional[str] = None


class CategoryUpdate(BaseModel):
    name: Optional[str] = None
    type: Optional[str] = None
    icon: Optional[str] = None
    color: Optional[str] = None


DEFAULT_CATEGORIES = [
    {"name": "Gaji & Pendapatan", "type": "income", "icon": "payments", "color": "#10B981", "is_neutral": False},
    {"name": "Investasi & Bunga", "type": "income", "icon": "trending_up", "color": "#3B82F6", "is_neutral": False},
    {"name": "Bonus & Hadiah", "type": "income", "icon": "card_giftcard", "color": "#F59E0B", "is_neutral": False},
    {"name": "Makanan & Minuman", "type": "expense", "icon": "restaurant", "color": "#EF4444", "is_neutral": False},
    {"name": "Transportasi", "type": "expense", "icon": "directions_car", "color": "#F97316", "is_neutral": False},
    {"name": "Belanja Bulanan", "type": "expense", "icon": "shopping_cart", "color": "#8B5CF6", "is_neutral": False},
    {"name": "Tagihan & Utilitas", "type": "expense", "icon": "receipt", "color": "#EC4899", "is_neutral": False},
    {"name": "Pendidikan & Kuliah", "type": "expense", "icon": "school", "color": "#6366F1", "is_neutral": False},
    {"name": "Hiburan & Rekreasi", "type": "expense", "icon": "movie", "color": "#14B8A6", "is_neutral": False},
    {"name": "Kesehatan", "type": "expense", "icon": "medical_services", "color": "#06B6D4", "is_neutral": False},
    {"name": "Lain-lain", "type": "expense", "icon": "more_horiz", "color": "#6B7280", "is_neutral": False},
    # Kategori Sistem Netral (Tidak masuk ke perhitungan laba/rugi operasional & budget)
    {"name": "Penyesuaian Saldo", "type": "expense", "icon": "tune", "color": "#64748B", "is_neutral": True},
    {"name": "Pembayaran Hutang", "type": "expense", "icon": "assignment_turned_in", "color": "#6366F1", "is_neutral": True},
    {"name": "Penerimaan Piutang", "type": "income", "icon": "call_received", "color": "#10B981", "is_neutral": True},
    {"name": "Biaya Admin", "type": "expense", "icon": "receipt_long", "color": "#EF4444", "is_neutral": False},
]

DEFAULT_CATEGORY_NAMES = {c["name"] for c in DEFAULT_CATEGORIES}

# Mapping nama kategori bawaan lama -> nama kanonis baru untuk migrasi bersih
LEGACY_DEFAULT_NAME_MAP = {
    "gaji / pendapatan": "Gaji & Pendapatan",
    "bonus / hadiah": "Bonus & Hadiah",
}


def is_system_default_category(cat: Category) -> bool:
    """Kategori global milik sistem/Admin memiliki created_by == None (atau is_neutral)."""
    return bool(cat.is_neutral) or (cat.created_by is None)


def can_user_access_category(cat: Category, user_id: int) -> bool:
    return is_system_default_category(cat) or cat.created_by == user_id


def _merge_duplicate_category(db: Session, duplicate: Category, target: Category) -> None:
    """Alihkan seluruh referensi transaksi & budget dari kategori duplikat ke target lalu hapus duplikat."""
    if duplicate.id == target.id:
        return
    db.query(Income).filter(Income.category_id == duplicate.id).update(
        {Income.category_id: target.id}, synchronize_session=False
    )
    db.query(Expense).filter(Expense.category_id == duplicate.id).update(
        {Expense.category_id: target.id}, synchronize_session=False
    )
    db.query(Budget).filter(Budget.category_id == duplicate.id).update(
        {Budget.category_id: target.id}, synchronize_session=False
    )
    db.delete(duplicate)


def normalize_global_categories(db: Session) -> None:
    """
    Pastikan kategori bawaan lama (yang sempat memiliki created_by=1 akibat DDL DEFAULT 1)
    dipromosikan ke created_by=None dan dedup baris global yang bernama sama agar
    Web Admin dan seluruh HP mobile memakai satu sumber kebenaran yang identik.
    """
    changed = False
    default_lower_map = {c["name"].lower(): c for c in DEFAULT_CATEGORIES}

    all_cats = db.query(Category).order_by(Category.id.asc()).all()

    # 1. Normalisasi nama legacy ("Gaji / Pendapatan" -> "Gaji & Pendapatan") & promosi created_by=None
    for cat in list(all_cats):
        low = (cat.name or "").strip().lower()
        if low in LEGACY_DEFAULT_NAME_MAP:
            cat.name = LEGACY_DEFAULT_NAME_MAP[low]
            low = cat.name.lower()
            changed = True
        if low in default_lower_map or cat.is_neutral:
            if cat.created_by is not None:
                cat.created_by = None
                changed = True
            meta = default_lower_map.get(low)
            if meta:
                if not cat.icon and meta.get("icon"):
                    cat.icon = meta["icon"]
                    changed = True
                if not cat.color and meta.get("color"):
                    cat.color = meta["color"]
                    changed = True

    if changed:
        db.flush()

    # 2. Dedup baris global (created_by IS NULL) dengan nama yang sama (case-insensitive)
    global_cats = (
        db.query(Category)
        .filter(Category.created_by.is_(None))
        .order_by(Category.is_active.desc(), Category.id.asc())
        .all()
    )
    seen_global: dict[str, Category] = {}
    for cat in global_cats:
        key = (cat.name or "").strip().lower()
        if not key:
            continue
        if key in seen_global:
            _merge_duplicate_category(db, cat, seen_global[key])
            changed = True
        else:
            seen_global[key] = cat

    if changed:
        db.commit()


def seed_categories_if_empty(db: Session):
    """
    - Pastikan kategori netral sistem selalu tersedia.
    - Seed kategori operasional default hanya saat database belum memiliki kategori global operasional.
    - Self-heal baris kategori bawaan yang ada di DB namun sempat berstatus is_active=False
      (sementara kategori yang sengaja dihapus oleh Admin telah di-hard-delete sehingga tidak muncul kembali).
    """
    normalize_global_categories(db)
    changed = False

    # 1. Pastikan kategori sistem netral selalu ada & aktif
    for c in DEFAULT_CATEGORIES:
        if not c.get("is_neutral"):
            continue
        existing = (
            db.query(Category)
            .filter(func.lower(Category.name) == c["name"].lower())
            .first()
        )
        if not existing:
            db.add(Category(**c, is_active=True, created_by=None))
            changed = True
        else:
            if existing.is_active is not True:
                existing.is_active = True
                changed = True
            if existing.is_neutral is not True:
                existing.is_neutral = True
                changed = True
            if existing.created_by is not None:
                existing.created_by = None
                changed = True

    # 2. Self-heal baris default lama yang ada di DB dengan is_active=False
    inactive_defaults = (
        db.query(Category)
        .filter(
            Category.name.in_(DEFAULT_CATEGORY_NAMES),
            Category.is_active == False,
        )
        .all()
    )
    for row in inactive_defaults:
        row.is_active = True
        row.created_by = None
        changed = True

    # 3. Seed kategori operasional default hanya jika belum ada satu pun kategori global operasional
    active_global_count = (
        db.query(func.count(Category.id))
        .filter(
            Category.created_by.is_(None),
            Category.is_active == True,
            Category.is_neutral == False,
        )
        .scalar()
        or 0
    )
    if active_global_count == 0:
        for c in DEFAULT_CATEGORIES:
            if c.get("is_neutral"):
                continue
            existing = (
                db.query(Category)
                .filter(func.lower(Category.name) == c["name"].lower())
                .first()
            )
            if not existing:
                db.add(Category(**c, is_active=True, created_by=None))
                changed = True
            else:
                existing.is_active = True
                existing.created_by = None
                changed = True

    if changed:
        db.commit()


def _serialize_mobile_category(cat: Category) -> dict:
    return {
        "id": cat.id,
        "name": cat.name,
        "type": cat.type,
        "icon": cat.icon or ("payments" if cat.type == "income" else "category"),
        "color": cat.color or ("#10B981" if cat.type == "income" else "#4F46E5"),
        "is_active": bool(cat.is_active) if cat.is_active is not None else True,
        "is_global": cat.created_by is None,
    }


@router.get("/categories")
def get_categories(
    type: Optional[str] = Query(None),
    include_neutral: bool = Query(False),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    seed_categories_if_empty(db)

    global_query = db.query(Category).filter(
        Category.is_active == True,
        Category.created_by.is_(None),
    )
    user_query = db.query(Category).filter(
        Category.is_active == True,
        Category.created_by == current_user.id,
    )

    if not include_neutral:
        global_query = global_query.filter(Category.is_neutral == False)
        user_query = user_query.filter(Category.is_neutral == False)
    if type in ("income", "expense"):
        global_query = global_query.filter(Category.type == type)
        user_query = user_query.filter(Category.type == type)

    global_cats = global_query.order_by(Category.type.asc(), Category.name.asc()).all()
    user_cats = user_query.order_by(Category.type.asc(), Category.name.asc()).all()

    # Abaikan salinan kategori user yang namanya sama dengan kategori global aktif agar tidak ganda
    global_names_lower = {(c.name or "").strip().lower() for c in global_cats}
    merged: list[Category] = list(global_cats)
    seen_user_names: set[str] = set()
    for uc in user_cats:
        key = (uc.name or "").strip().lower()
        if not key or key in global_names_lower or key in seen_user_names:
            continue
        seen_user_names.add(key)
        merged.append(uc)

    return {
        "success": True,
        "data": [_serialize_mobile_category(c) for c in merged],
    }


@router.get("/payment-methods")
def get_payment_methods():
    return {
        "success": True,
        "data": [
            {"value": "cash", "label": "Tunai"},
            {"value": "bank", "label": "Bank / M-Banking"},
            {"value": "emoney", "label": "E-Wallet"},
            {"value": "other", "label": "Lainnya"},
        ],
    }


# ── CRUD Kategori Pribadi User (Tambah, Edit, Hapus) ─────────────────────────


@router.post("/categories", status_code=201)
def create_category(
    req: CategoryCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    clean_name = req.name.strip()
    if not clean_name:
        raise HTTPException(status_code=422, detail="Nama kategori wajib diisi")
    if req.type not in ("income", "expense"):
        raise HTTPException(status_code=422, detail="Tipe kategori harus 'income' atau 'expense'")

    existing = (
        db.query(Category)
        .filter(
            func.lower(Category.name) == clean_name.lower(),
            Category.is_active == True,
            or_(
                Category.created_by.is_(None),
                Category.created_by == current_user.id,
            ),
        )
        .first()
    )
    if existing:
        raise HTTPException(status_code=422, detail=f"Kategori '{clean_name}' sudah ada")

    default_color = "#10B981" if req.type == "income" else "#4F46E5"
    default_icon = "payments" if req.type == "income" else "category"
    cat = Category(
        name=clean_name,
        type=req.type,
        icon=(req.icon or "").strip() or default_icon,
        color=(req.color or "").strip() or default_color,
        is_active=True,
        is_neutral=False,
        created_by=current_user.id,
    )
    db.add(cat)
    db.commit()
    db.refresh(cat)
    return {
        "success": True,
        "message": "Kategori berhasil ditambahkan",
        "data": _serialize_mobile_category(cat),
    }


@router.put("/categories/{id}")
def update_category(
    id: int,
    req: CategoryUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    cat = db.query(Category).filter(Category.id == id, Category.is_active == True).first()
    if not cat:
        raise HTTPException(status_code=404, detail="Kategori tidak ditemukan")
    if is_system_default_category(cat):
        raise HTTPException(status_code=403, detail="Kategori global bawaan sistem tidak dapat diubah oleh pengguna")
    if cat.created_by != current_user.id:
        raise HTTPException(status_code=404, detail="Kategori tidak ditemukan")

    if req.name is not None:
        clean_name = req.name.strip()
        if not clean_name:
            raise HTTPException(status_code=422, detail="Nama kategori wajib diisi")
        dup = (
            db.query(Category)
            .filter(
                func.lower(Category.name) == clean_name.lower(),
                Category.id != id,
                Category.is_active == True,
                or_(
                    Category.created_by.is_(None),
                    Category.created_by == current_user.id,
                ),
            )
            .first()
        )
        if dup:
            raise HTTPException(status_code=422, detail=f"Nama kategori '{clean_name}' sudah digunakan")
        cat.name = clean_name
    if req.type is not None:
        if req.type not in ("income", "expense"):
            raise HTTPException(status_code=422, detail="Tipe kategori harus 'income' atau 'expense'")
        cat.type = req.type
    if req.icon is not None and req.icon.strip():
        cat.icon = req.icon.strip()
    if req.color is not None and req.color.strip():
        cat.color = req.color.strip()

    db.commit()
    db.refresh(cat)
    return {
        "success": True,
        "message": "Kategori berhasil diperbarui",
        "data": _serialize_mobile_category(cat),
    }


@router.delete("/categories/{id}")
def delete_category(
    id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    cat = db.query(Category).filter(Category.id == id, Category.is_active == True).first()
    if not cat:
        raise HTTPException(status_code=404, detail="Kategori tidak ditemukan")
    if is_system_default_category(cat):
        raise HTTPException(status_code=403, detail="Kategori global bawaan sistem tidak dapat dihapus oleh pengguna")
    if cat.created_by != current_user.id:
        raise HTTPException(status_code=404, detail="Kategori tidak ditemukan")

    # Soft delete: nonaktifkan agar data transaksi lama tidak rusak
    cat.is_active = False
    db.commit()
    return {
        "success": True,
        "message": f"Kategori '{cat.name}' berhasil dihapus",
    }
