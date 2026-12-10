from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from sqlalchemy import or_
from sqlalchemy.orm import Session
from app.core.database import get_db
from app.core.security import get_current_user
from app.models.models import Category, User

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


def is_system_default_category(cat: Category) -> bool:
    return (
        bool(cat.is_neutral)
        or (cat.name in DEFAULT_CATEGORY_NAMES)
        or (cat.created_by is None)
    )


def can_user_access_category(cat: Category, user_id: int) -> bool:
    return is_system_default_category(cat) or cat.created_by == user_id


def seed_categories_if_empty(db: Session):
    changed = False
    for c in DEFAULT_CATEGORIES:
        existing = db.query(Category).filter(Category.name == c["name"]).first()
        if not existing:
            db.add(Category(**c, is_active=True, created_by=None))
            changed = True
        else:
            if existing.is_active is not True:
                existing.is_active = True
                changed = True
            if existing.name != c["name"]:
                existing.name = c["name"]
                changed = True
            if existing.type != c["type"]:
                existing.type = c["type"]
                changed = True
            target_neutral = c.get("is_neutral", False)
            if existing.is_neutral is None or bool(existing.is_neutral) != target_neutral:
                existing.is_neutral = target_neutral
                changed = True
            if not existing.icon and c.get("icon"):
                existing.icon = c["icon"]
                changed = True
            if not existing.color and c.get("color"):
                existing.color = c["color"]
                changed = True
    if changed:
        db.commit()

@router.get("/categories")
def get_categories(
    type: Optional[str] = Query(None),
    include_neutral: bool = Query(False),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    seed_categories_if_empty(db)
    query = db.query(Category).filter(
        Category.is_active == True,
        or_(
            Category.name.in_(DEFAULT_CATEGORY_NAMES),
            Category.created_by.is_(None),
            Category.created_by == current_user.id,
        ),
    )
    if not include_neutral:
        query = query.filter(Category.is_neutral == False)
    if type:
        query = query.filter(Category.type == type)
    
    categories = query.all()
    data = [
        {
            "id": c.id,
            "name": c.name,
            "type": c.type,
            "icon": c.icon,
            "color": c.color,
            "is_active": c.is_active
        }
        for c in categories
    ]
    return {
        "success": True,
        "data": data
    }

@router.get("/payment-methods")
def get_payment_methods():
    return {
        "success": True,
        "data": [
            {"value": "cash", "label": "Tunai"},
            {"value": "bank", "label": "Bank / M-Banking"},
            {"value": "emoney", "label": "E-Wallet"},
            {"value": "other", "label": "Lainnya"}
        ]
    }

# ── CRUD Kategori (Tambah, Edit, Hapus) ──────────────────────────────────────

@router.post("/categories", status_code=201)
def create_category(
    req: CategoryCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    clean_name = req.name.strip()
    if not clean_name:
        raise HTTPException(status_code=422, detail="Nama kategori wajib diisi")
    if req.type not in ("income", "expense"):
        raise HTTPException(status_code=422, detail="Tipe kategori harus 'income' atau 'expense'")

    existing = db.query(Category).filter(
        Category.name == clean_name,
        Category.is_active == True,
        or_(
            Category.name.in_(DEFAULT_CATEGORY_NAMES),
            Category.created_by.is_(None),
            Category.created_by == current_user.id,
        ),
    ).first()
    if existing:
        raise HTTPException(status_code=422, detail=f"Kategori '{clean_name}' sudah ada")

    cat = Category(
        name=clean_name,
        type=req.type,
        icon=req.icon,
        color=req.color or "#6B7280",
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
        "data": {
            "id": cat.id,
            "name": cat.name,
            "type": cat.type,
            "icon": cat.icon,
            "color": cat.color,
            "is_active": cat.is_active,
        }
    }

@router.put("/categories/{id}")
def update_category(
    id: int,
    req: CategoryUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    cat = db.query(Category).filter(Category.id == id, Category.is_active == True).first()
    if not cat:
        raise HTTPException(status_code=404, detail="Kategori tidak ditemukan")
    if is_system_default_category(cat):
        raise HTTPException(status_code=403, detail="Kategori bawaan sistem tidak dapat diubah")
    if cat.created_by != current_user.id:
        raise HTTPException(status_code=404, detail="Kategori tidak ditemukan")

    if req.name is not None:
        clean_name = req.name.strip()
        if not clean_name:
            raise HTTPException(status_code=422, detail="Nama kategori wajib diisi")
        dup = db.query(Category).filter(
            Category.name == clean_name,
            Category.id != id,
            Category.is_active == True,
            or_(
                Category.name.in_(DEFAULT_CATEGORY_NAMES),
                Category.created_by.is_(None),
                Category.created_by == current_user.id,
            ),
        ).first()
        if dup:
            raise HTTPException(status_code=422, detail=f"Nama kategori '{clean_name}' sudah digunakan")
        cat.name = clean_name
    if req.type is not None:
        if req.type not in ("income", "expense"):
            raise HTTPException(status_code=422, detail="Tipe kategori harus 'income' atau 'expense'")
        cat.type = req.type
    if req.icon is not None:
        cat.icon = req.icon
    if req.color is not None:
        cat.color = req.color

    db.commit()
    db.refresh(cat)
    return {
        "success": True,
        "message": "Kategori berhasil diperbarui",
        "data": {
            "id": cat.id,
            "name": cat.name,
            "type": cat.type,
            "icon": cat.icon,
            "color": cat.color,
            "is_active": cat.is_active,
        }
    }

@router.delete("/categories/{id}")
def delete_category(
    id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    cat = db.query(Category).filter(Category.id == id, Category.is_active == True).first()
    if not cat:
        raise HTTPException(status_code=404, detail="Kategori tidak ditemukan")
    if is_system_default_category(cat):
        raise HTTPException(status_code=403, detail="Kategori bawaan sistem tidak dapat dihapus")
    if cat.created_by != current_user.id:
        raise HTTPException(status_code=404, detail="Kategori tidak ditemukan")

    # Soft delete: nonaktifkan agar data transaksi lama tidak rusak
    cat.is_active = False
    db.commit()
    return {
        "success": True,
        "message": f"Kategori '{cat.name}' berhasil dihapus"
    }
