import time
from unittest.mock import AsyncMock, patch

from fastapi.testclient import TestClient

from app.core.database import SessionLocal
from app.main import app
from app.models.models import EmailOTP
from app.services.system_monitor import set_maintenance_state

client = TestClient(app)


def _register_verified_user(prefix: str = "graphql_user") -> tuple[dict, str]:
    """Daftarkan user uji baru, verifikasi OTP di test_suite.db, dan kembalikan header Bearer."""
    email = f"pytest_{prefix}_{time.time_ns()}@example.com"
    password = "Password123!"

    with patch("app.routers.auth.send_otp_email", new_callable=AsyncMock, return_value=True):
        reg_res = client.post(
            "/api/auth/register",
            json={
                "name": "Pengguna GraphQL",
                "email": email,
                "password": password,
                "password_confirmation": password,
                "account_type": "independent",
            },
        )
    assert reg_res.status_code == 201, reg_res.text

    db = SessionLocal()
    try:
        otp = (
            db.query(EmailOTP)
            .filter(
                EmailOTP.email == email.lower(),
                EmailOTP.purpose == "register_verify",
                EmailOTP.is_used == False,
            )
            .order_by(EmailOTP.id.desc())
            .first()
        )
        assert otp is not None
        otp_code = otp.code
    finally:
        db.close()

    ver_res = client.post(
        "/api/auth/verify-email",
        json={"email": email, "code": otp_code},
    )
    assert ver_res.status_code == 200, ver_res.text
    token = ver_res.json()["data"]["token"]
    return {"Authorization": f"Bearer {token}"}, email


def test_graphql_rejects_unauthenticated_requests():
    query = """
    query {
      dashboardSummary {
        totalBalance
        wallets {
          name
          balance
        }
      }
    }
    """
    res = client.post("/graphql", json={"query": query})
    assert res.status_code == 200, res.text
    body = res.json()
    assert body.get("data") is None
    assert body.get("errors"), "Request tanpa token harus mengembalikan GraphQL errors"
    assert body["errors"][0].get("extensions", {}).get("code") == "UNAUTHENTICATED"

    # Token tidak valid juga harus ditolak
    bad_res = client.post(
        "/graphql",
        headers={"Authorization": "Bearer token-palsu-tidak-valid"},
        json={"query": "query { me { id email } }"},
    )
    assert bad_res.status_code == 200
    bad_body = bad_res.json()
    assert bad_body.get("data") is None
    assert bad_body.get("errors")
    assert bad_body["errors"][0].get("extensions", {}).get("code") == "UNAUTHENTICATED"


def test_graphql_graphiql_ide_is_accessible():
    res = client.get("/graphql", headers={"Accept": "text/html"})
    assert res.status_code == 200
    assert "graphiql" in res.text.lower()


def test_graphql_dashboard_summary_and_queries():
    headers, email = _register_verified_user("summary")

    # Buat dompet awal via REST API agar membuktikan interoperabilitas REST + GraphQL
    wallet_res = client.post(
        "/api/wallets",
        headers=headers,
        json={
            "name": "Dompet Utama GQL",
            "type": "bank",
            "initial_balance": 500000.0,
            "color": "#4F46E5",
            "icon": "bank",
        },
    )
    assert wallet_res.status_code == 201, wallet_res.text

    query = """
    query {
      me {
        id
        name
        email
        role
        isVerified
      }
      categories(type: "expense") {
        id
        name
        type
      }
      dashboardSummary {
        totalBalance
        monthlyIncome
        monthlyExpense
        wallets {
          id
          name
          type
          balance
          icon
          color
        }
        recentTransactions {
          id
          amount
          type
        }
      }
    }
    """
    res = client.post("/graphql", headers=headers, json={"query": query})
    assert res.status_code == 200, res.text
    body = res.json()
    assert "errors" not in body or not body["errors"], body

    data = body["data"]
    assert data["me"]["email"] == email
    assert data["me"]["isVerified"] is True
    assert len(data["categories"]) > 0
    assert all(c["type"] == "expense" for c in data["categories"])

    summary = data["dashboardSummary"]
    assert summary["totalBalance"] == 500000.0
    assert summary["monthlyIncome"] == 0.0
    assert summary["monthlyExpense"] == 0.0
    assert any(
        w["name"] == "Dompet Utama GQL" and w["balance"] == 500000.0
        for w in summary["wallets"]
    )


def test_graphql_create_transaction_mutation_updates_wallet_balance_atomically():
    headers, _ = _register_verified_user("mutation")

    wallet_res = client.post(
        "/api/wallets",
        headers=headers,
        json={
            "name": "Kas Harian GQL",
            "type": "cash",
            "initial_balance": 500000.0,
        },
    )
    assert wallet_res.status_code == 201, wallet_res.text
    wallet_id = wallet_res.json()["data"]["id"]

    # Ambil kategori expense & income dari GraphQL
    cats_res = client.post(
        "/graphql",
        headers=headers,
        json={"query": "query { categories { id name type } }"},
    )
    assert cats_res.status_code == 200
    all_cats = cats_res.json()["data"]["categories"]
    expense_cat = next(c for c in all_cats if c["type"] == "expense" and c["name"] == "Makanan & Minuman")
    income_cat = next(c for c in all_cats if c["type"] == "income" and c["name"] == "Gaji & Pendapatan")

    mutation = """
    mutation CreateTx($amount: Float!, $type: String!, $description: String!, $walletId: Int!, $categoryId: Int) {
      createTransaction(
        amount: $amount
        type: $type
        description: $description
        walletId: $walletId
        categoryId: $categoryId
      ) {
        id
        amount
        type
        description
        transactionDate
        category {
          id
          name
          type
        }
        wallet {
          id
          name
          balance
        }
      }
    }
    """

    # 1. Mutation Expense 75.000 -> saldo harus turun jadi 425.000
    exp_res = client.post(
        "/graphql",
        headers=headers,
        json={
            "query": mutation,
            "variables": {
                "amount": 75000.0,
                "type": "expense",
                "description": "Makan siang GraphQL",
                "walletId": wallet_id,
                "categoryId": expense_cat["id"],
            },
        },
    )
    assert exp_res.status_code == 200, exp_res.text
    exp_body = exp_res.json()
    assert not exp_body.get("errors"), exp_body
    created_exp = exp_body["data"]["createTransaction"]
    assert created_exp["id"].startswith("exp-")
    assert created_exp["amount"] == 75000.0
    assert created_exp["type"] == "expense"
    assert created_exp["category"]["name"] == "Makanan & Minuman"
    assert created_exp["wallet"]["id"] == wallet_id
    assert created_exp["wallet"]["balance"] == 425000.0

    # 2. Mutation Income 125.000 -> saldo harus naik jadi 550.000
    inc_res = client.post(
        "/graphql",
        headers=headers,
        json={
            "query": mutation,
            "variables": {
                "amount": 125000.0,
                "type": "income",
                "description": "Bonus proyek GraphQL",
                "walletId": wallet_id,
                "categoryId": income_cat["id"],
            },
        },
    )
    assert inc_res.status_code == 200, inc_res.text
    inc_body = inc_res.json()
    assert not inc_body.get("errors"), inc_body
    created_inc = inc_body["data"]["createTransaction"]
    assert created_inc["id"].startswith("inc-")
    assert created_inc["wallet"]["balance"] == 550000.0

    # 3. Nominal negatif harus ditolak dan saldo tidak berubah
    bad_res = client.post(
        "/graphql",
        headers=headers,
        json={
            "query": mutation,
            "variables": {
                "amount": -5000.0,
                "type": "expense",
                "description": "Nominal negatif",
                "walletId": wallet_id,
                "categoryId": expense_cat["id"],
            },
        },
    )
    assert bad_res.status_code == 200
    assert bad_res.json().get("errors")

    # 4. Cek dashboardSummary & transactions query mencerminkan saldo & riwayat terbaru
    verify_query = """
    query {
      dashboardSummary {
        totalBalance
        monthlyIncome
        monthlyExpense
        wallets {
          name
          balance
        }
        recentTransactions {
          id
          description
          amount
          type
          category { name }
          wallet { name balance }
        }
      }
      transactions(limit: 5, type: "expense") {
        id
        type
        description
      }
    }
    """
    summary_res = client.post("/graphql", headers=headers, json={"query": verify_query})
    assert summary_res.status_code == 200, summary_res.text
    summary_data = summary_res.json()["data"]
    summary = summary_data["dashboardSummary"]
    assert summary["totalBalance"] == 550000.0
    assert summary["monthlyIncome"] == 125000.0
    assert summary["monthlyExpense"] == 75000.0
    assert len(summary["recentTransactions"]) == 2
    assert len(summary_data["transactions"]) == 1
    assert summary_data["transactions"][0]["description"] == "Makan siang GraphQL"

    # 5. Pastikan REST /api/wallets melihat saldo yang 100% identik (tidak double-count)
    rest_wallet_res = client.get(f"/api/wallets/{wallet_id}", headers=headers)
    assert rest_wallet_res.status_code == 200
    assert rest_wallet_res.json()["data"]["current_balance"] == 550000.0


def test_graphql_maintenance_mode_blocks_post_and_allows_get():
    headers, _ = _register_verified_user("maint")
    db = SessionLocal()
    try:
        set_maintenance_state(db, maintenance_mode=True)
        post_res = client.post(
            "/graphql",
            headers=headers,
            json={"query": "query { me { id } }"},
        )
        assert post_res.status_code == 503, post_res.text
        assert post_res.json()["data"]["maintenance_mode"] is True

        # GET /graphql harus tetap bisa dibuka untuk inspeksi skema / GraphiQL
        get_res = client.get("/graphql", headers={"Accept": "text/html"})
        assert get_res.status_code == 200
    finally:
        set_maintenance_state(db, maintenance_mode=False)
        db.close()
