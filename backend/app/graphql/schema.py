from datetime import date
from decimal import Decimal
from typing import Any, Dict, List, Optional

from fastapi import Depends, HTTPException, Request
from fastapi.security import HTTPAuthorizationCredentials
from graphql import GraphQLError
from sqlalchemy import extract, func, or_
from sqlalchemy.orm import Session, joinedload
import strawberry
from strawberry.fastapi import GraphQLRouter

from app.core.database import get_db
from app.core.security import get_current_user
from app.core.validators import validate_positive_amount
from app.models.models import Category, Expense, Income, User, Wallet
from app.routers.categories import can_user_access_category, seed_categories_if_empty
from app.routers.wallets import calculate_wallet_balance


# ----------------- GRAPHQL OBJECT TYPES -----------------


@strawberry.type
class UserType:
    id: int
    name: str
    email: str
    role: str
    is_verified: bool


@strawberry.type
class WalletType:
    id: int
    name: str
    type: str
    balance: float
    icon: str
    color: str


@strawberry.type
class CategoryType:
    id: int
    name: str
    type: str
    icon: Optional[str] = None
    color: Optional[str] = None


@strawberry.type
class TransactionType:
    id: str
    amount: float
    type: str
    description: str
    transaction_date: str
    category: Optional[CategoryType] = None
    wallet: Optional[WalletType] = None


@strawberry.type
class DashboardSummaryType:
    total_balance: float
    monthly_income: float
    monthly_expense: float
    wallets: List[WalletType]
    recent_transactions: List[TransactionType]


# ----------------- CONTEXT & AUTH HELPERS -----------------


def get_graphql_context(
    request: Request,
    db: Session = Depends(get_db),
) -> Dict[str, Any]:
    """
    Resolve DB session dan current_user dari header Authorization: Bearer <token>.
    Mengembalikan current_user=None bila token tidak dikirim agar GET /graphql (GraphiQL)
    dan inspeksi skema tetap berjalan; resolver privat memvalidasi autentikasi secara ketat.
    """
    current_user: Optional[User] = None
    auth_error: Optional[str] = None

    auth_header = (request.headers.get("Authorization") or "").strip()
    if auth_header:
        parts = auth_header.split(" ", 1)
        if len(parts) == 2 and parts[0].lower() == "bearer" and parts[1].strip():
            credentials = HTTPAuthorizationCredentials(
                scheme="Bearer",
                credentials=parts[1].strip(),
            )
            try:
                current_user = get_current_user(auth=credentials, db=db)
            except HTTPException as exc:
                auth_error = str(exc.detail)
        else:
            auth_error = "Format header Authorization harus 'Bearer <token>'"

    return {
        "request": request,
        "db": db,
        "current_user": current_user,
        "auth_error": auth_error,
    }


def _require_auth(info: strawberry.Info) -> tuple[User, Session]:
    ctx = info.context
    db: Session = ctx["db"]
    user: Optional[User] = ctx.get("current_user")
    if user is None:
        message = (
            ctx.get("auth_error")
            or "Autentikasi diperlukan: sertakan header Authorization: Bearer <token>"
        )
        raise GraphQLError(message, extensions={"code": "UNAUTHENTICATED"})
    return user, db


# ----------------- SERIALIZATION HELPERS -----------------


def _to_user_type(user: User) -> UserType:
    return UserType(
        id=user.id,
        name=user.name,
        email=user.email,
        role=user.role or "personal",
        is_verified=bool(user.is_verified),
    )


def _to_wallet_type(wallet: Wallet, balance: float) -> WalletType:
    return WalletType(
        id=wallet.id,
        name=wallet.name,
        type=wallet.type or "cash",
        balance=round(float(balance), 2),
        icon=wallet.icon or "cash",
        color=wallet.color or "#10B981",
    )


def _to_category_type(category: Optional[Category]) -> Optional[CategoryType]:
    if category is None:
        return None
    return CategoryType(
        id=category.id,
        name=category.name,
        type=category.type or "expense",
        icon=category.icon,
        color=category.color,
    )


def _fetch_user_transactions(
    db: Session,
    user_id: int,
    *,
    limit: int = 20,
    tx_type: Optional[str] = None,
    wallet_balances: Optional[Dict[int, float]] = None,
) -> List[TransactionType]:
    safe_limit = max(1, min(int(limit or 20), 100))
    clean_type = tx_type.strip().lower() if tx_type else None
    if clean_type is not None and clean_type not in ("income", "expense"):
        raise GraphQLError(
            "Filter type transaksi harus 'income' atau 'expense'",
            extensions={"code": "BAD_USER_INPUT"},
        )

    balance_cache: Dict[int, float] = dict(wallet_balances or {})
    records: List[tuple[str, str, TransactionType]] = []

    def _wallet_for(wallet: Optional[Wallet]) -> Optional[WalletType]:
        if wallet is None:
            return None
        if wallet.id not in balance_cache:
            balance_cache[wallet.id] = float(calculate_wallet_balance(db, wallet))
        return _to_wallet_type(wallet, balance_cache[wallet.id])

    if clean_type != "expense":
        incomes = (
            db.query(Income)
            .options(joinedload(Income.category), joinedload(Income.wallet))
            .filter(Income.user_id == user_id)
            .order_by(Income.date.desc(), Income.created_at.desc(), Income.id.desc())
            .limit(safe_limit)
            .all()
        )
        for inc in incomes:
            date_iso = inc.date.isoformat() if inc.date else ""
            created_iso = inc.created_at.isoformat() if inc.created_at else ""
            records.append(
                (
                    date_iso,
                    created_iso,
                    TransactionType(
                        id=f"inc-{inc.id}",
                        amount=float(inc.amount),
                        type="income",
                        description=inc.description or "",
                        transaction_date=date_iso,
                        category=_to_category_type(inc.category),
                        wallet=_wallet_for(inc.wallet),
                    ),
                )
            )

    if clean_type != "income":
        expenses = (
            db.query(Expense)
            .options(joinedload(Expense.category), joinedload(Expense.wallet))
            .filter(Expense.user_id == user_id)
            .order_by(Expense.date.desc(), Expense.created_at.desc(), Expense.id.desc())
            .limit(safe_limit)
            .all()
        )
        for exp in expenses:
            date_iso = exp.date.isoformat() if exp.date else ""
            created_iso = exp.created_at.isoformat() if exp.created_at else ""
            records.append(
                (
                    date_iso,
                    created_iso,
                    TransactionType(
                        id=f"exp-{exp.id}",
                        amount=float(exp.amount),
                        type="expense",
                        description=exp.description or "",
                        transaction_date=date_iso,
                        category=_to_category_type(exp.category),
                        wallet=_wallet_for(exp.wallet),
                    ),
                )
            )

    records.sort(key=lambda item: (item[0], item[1]), reverse=True)
    return [item[2] for item in records[:safe_limit]]


# ----------------- QUERIES -----------------


@strawberry.type
class Query:
    @strawberry.field(description="Profil pengguna yang sedang login.")
    def me(self, info: strawberry.Info) -> UserType:
        user, _ = _require_auth(info)
        return _to_user_type(user)

    @strawberry.field(description="Daftar dompet aktif milik pengguna beserta saldo terkini.")
    def wallets(self, info: strawberry.Info) -> List[WalletType]:
        user, db = _require_auth(info)
        active_wallets = (
            db.query(Wallet)
            .filter(Wallet.user_id == user.id, Wallet.is_archived == False)
            .order_by(Wallet.id.asc())
            .all()
        )
        return [
            _to_wallet_type(w, float(calculate_wallet_balance(db, w)))
            for w in active_wallets
        ]

    @strawberry.field(description="Daftar kategori global dan pribadi milik pengguna.")
    def categories(
        self,
        info: strawberry.Info,
        type: Optional[str] = None,
    ) -> List[CategoryType]:
        user, db = _require_auth(info)
        seed_categories_if_empty(db)

        query = db.query(Category).filter(
            Category.is_active == True,
            or_(Category.created_by.is_(None), Category.created_by == user.id),
        )
        if type is not None and type.strip():
            clean_type = type.strip().lower()
            if clean_type not in ("income", "expense"):
                raise GraphQLError(
                    "Filter type kategori harus 'income' atau 'expense'",
                    extensions={"code": "BAD_USER_INPUT"},
                )
            query = query.filter(Category.type == clean_type)

        rows = query.order_by(Category.id.asc()).all()
        return [_to_category_type(c) for c in rows if c is not None]

    @strawberry.field(description="Daftar transaksi pengguna beserta relasi kategori dan dompet.")
    def transactions(
        self,
        info: strawberry.Info,
        limit: int = 20,
        type: Optional[str] = None,
    ) -> List[TransactionType]:
        user, db = _require_auth(info)
        return _fetch_user_transactions(db, user.id, limit=limit, tx_type=type)

    @strawberry.field(
        description="Ringkasan dashboard lengkap (saldo, arus kas bulan berjalan, dompet, dan 5 transaksi terbaru) dalam satu query."
    )
    def dashboard_summary(self, info: strawberry.Info) -> DashboardSummaryType:
        user, db = _require_auth(info)
        today = date.today()

        active_wallets = (
            db.query(Wallet)
            .filter(Wallet.user_id == user.id, Wallet.is_archived == False)
            .order_by(Wallet.id.asc())
            .all()
        )

        wallet_balances: Dict[int, float] = {}
        wallet_types: List[WalletType] = []
        total_wallet_balance = Decimal("0.0")

        for w in active_wallets:
            bal = calculate_wallet_balance(db, w)
            total_wallet_balance += bal
            bal_float = float(bal)
            wallet_balances[w.id] = bal_float
            wallet_types.append(_to_wallet_type(w, bal_float))

        # Pemasukan & pengeluaran bulan berjalan (mengecualikan kategori netral sistem)
        monthly_income = float(
            db.query(func.coalesce(func.sum(Income.amount), 0.0))
            .outerjoin(Category, Income.category_id == Category.id)
            .filter(
                Income.user_id == user.id,
                Income.status == "approved",
                (Category.is_neutral == False) | (Category.is_neutral.is_(None)),
                extract("month", Income.date) == today.month,
                extract("year", Income.date) == today.year,
            )
            .scalar()
        )

        monthly_expense = float(
            db.query(func.coalesce(func.sum(Expense.amount), 0.0))
            .outerjoin(Category, Expense.category_id == Category.id)
            .filter(
                Expense.user_id == user.id,
                Expense.status == "approved",
                (Category.is_neutral == False) | (Category.is_neutral.is_(None)),
                extract("month", Expense.date) == today.month,
                extract("year", Expense.date) == today.year,
            )
            .scalar()
        )

        if active_wallets:
            total_balance = float(total_wallet_balance)
        else:
            # Fallback bila akun belum memiliki dompet aktif: kas bersih operasional
            all_income = float(
                db.query(func.coalesce(func.sum(Income.amount), 0.0))
                .outerjoin(Category, Income.category_id == Category.id)
                .filter(
                    Income.user_id == user.id,
                    Income.status == "approved",
                    (Category.is_neutral == False) | (Category.is_neutral.is_(None)),
                )
                .scalar()
            )
            all_expense = float(
                db.query(func.coalesce(func.sum(Expense.amount), 0.0))
                .outerjoin(Category, Expense.category_id == Category.id)
                .filter(
                    Expense.user_id == user.id,
                    Expense.status == "approved",
                    (Category.is_neutral == False) | (Category.is_neutral.is_(None)),
                )
                .scalar()
            )
            total_balance = all_income - all_expense

        recent_transactions = _fetch_user_transactions(
            db,
            user.id,
            limit=5,
            wallet_balances=wallet_balances,
        )

        return DashboardSummaryType(
            total_balance=round(total_balance, 2),
            monthly_income=round(monthly_income, 2),
            monthly_expense=round(monthly_expense, 2),
            wallets=wallet_types,
            recent_transactions=recent_transactions,
        )


# ----------------- MUTATIONS -----------------


@strawberry.type
class Mutation:
    @strawberry.mutation(
        description="Catat transaksi baru (income/expense) dan perbarui saldo dompet secara atomik."
    )
    def create_transaction(
        self,
        info: strawberry.Info,
        amount: float,
        type: str,
        description: str,
        wallet_id: int,
        category_id: Optional[int] = None,
    ) -> TransactionType:
        user, db = _require_auth(info)

        try:
            validated_amount = validate_positive_amount(amount, "Jumlah transaksi")
        except HTTPException as exc:
            raise GraphQLError(str(exc.detail), extensions={"code": "BAD_USER_INPUT"})

        tx_type = (type or "").strip().lower()
        if tx_type not in ("income", "expense"):
            raise GraphQLError(
                "Tipe transaksi harus 'income' atau 'expense'",
                extensions={"code": "BAD_USER_INPUT"},
            )

        clean_description = (description or "").strip()

        # Kunci baris dompet dalam satu transaksi DB untuk menjamin konsistensi saldo atomik
        wallet = (
            db.query(Wallet)
            .filter(Wallet.id == wallet_id, Wallet.user_id == user.id)
            .with_for_update()
            .first()
        )
        if not wallet:
            raise GraphQLError(
                "Dompet tidak ditemukan atau bukan milik Anda",
                extensions={"code": "NOT_FOUND"},
            )
        if wallet.is_archived:
            raise GraphQLError(
                f"Dompet '{wallet.name}' telah diarsipkan dan tidak dapat digunakan untuk transaksi baru",
                extensions={"code": "BAD_USER_INPUT"},
            )

        category: Optional[Category] = None
        if category_id is not None:
            category = (
                db.query(Category)
                .filter(Category.id == category_id, Category.is_active == True)
                .first()
            )
            if not category or not can_user_access_category(category, user.id):
                raise GraphQLError(
                    "Kategori tidak ditemukan",
                    extensions={"code": "NOT_FOUND"},
                )
            if category.type != tx_type:
                raise GraphQLError(
                    f"Kategori '{category.name}' (tipe: {category.type}) tidak cocok dengan transaksi bertipe {tx_type}",
                    extensions={"code": "BAD_USER_INPUT"},
                )

        tx_status = "pending" if user.parent_id else "approved"
        tx_date = date.today()
        decimal_amount = Decimal(str(validated_amount))

        try:
            if tx_type == "income":
                record = Income(
                    user_id=user.id,
                    category_id=category.id if category else None,
                    wallet_id=wallet.id,
                    amount=decimal_amount,
                    source=wallet.type or "cash",
                    description=clean_description,
                    date=tx_date,
                    status=tx_status,
                )
                id_prefix = "inc"
            else:
                record = Expense(
                    user_id=user.id,
                    category_id=category.id if category else None,
                    wallet_id=wallet.id,
                    amount=decimal_amount,
                    source=wallet.type or "cash",
                    description=clean_description,
                    date=tx_date,
                    status=tx_status,
                )
                id_prefix = "exp"

            db.add(record)
            db.commit()
            db.refresh(record)
            updated_balance = float(calculate_wallet_balance(db, wallet))
        except GraphQLError:
            db.rollback()
            raise
        except Exception as exc:
            db.rollback()
            raise GraphQLError(
                f"Gagal menyimpan transaksi: {exc}",
                extensions={"code": "INTERNAL_SERVER_ERROR"},
            )

        return TransactionType(
            id=f"{id_prefix}-{record.id}",
            amount=float(record.amount),
            type=tx_type,
            description=record.description or "",
            transaction_date=record.date.isoformat() if record.date else tx_date.isoformat(),
            category=_to_category_type(category),
            wallet=_to_wallet_type(wallet, updated_balance),
        )


schema = strawberry.Schema(query=Query, mutation=Mutation)
graphql_router = GraphQLRouter(
    schema,
    context_getter=get_graphql_context,
    graphql_ide="graphiql",
)
