"""
Isolasi database otomatis untuk seluruh test suite FinChat.

Pytest memuat conftest.py SEBELUM mengimpor modul test_*.py. Dengan mengatur
DATABASE_URL ke SQLite sementara (backend/test_suite.db) di awal dan memasang
app.dependency_overrides[get_db], seluruh pengujian (test_finchat.py,
test_receipt_ocr.py, test_admin.py, test_web_and_apk.py) dijamin 100% terisolasi
dan tidak pernah menyentuh database utama (dompetkuu.db / MySQL).

File test_suite.db otomatis dihapus setelah sesi pytest selesai.
"""

import os
from pathlib import Path
import pytest

BACKEND_DIR = Path(__file__).resolve().parent.parent
TEST_DB_PATH = BACKEND_DIR / "test_suite.db"


def _cleanup_test_db_files() -> None:
    for suffix in ("", "-journal", "-wal", "-shm"):
        candidate = Path(f"{TEST_DB_PATH}{suffix}")
        try:
            if candidate.exists():
                candidate.unlink()
        except OSError:
            pass


# Bersihkan sisa file test_suite.db lama (jika run sebelumnya terputus mendadak)
_cleanup_test_db_files()

# Arahkan seluruh modul app.* ke SQLite sementara SEBELUM app.core.database diimpor
os.environ["DATABASE_URL"] = f"sqlite:///{TEST_DB_PATH}"
os.environ["USE_SQLITE_FALLBACK"] = "true"

from sqlalchemy.orm import sessionmaker  # noqa: E402

from app.core.database import Base, engine, get_db  # noqa: E402
from app.main import app  # noqa: E402

assert "test_suite.db" in str(engine.url), (
    f"Refusing to run pytest against non-test database: {engine.url}"
)

TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


def override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()


app.dependency_overrides[get_db] = override_get_db


@pytest.fixture(scope="session", autouse=True)
def isolated_test_database():
    """Pastikan skema test_suite.db siap dan hapus file DB begitu sesi selesai."""
    Base.metadata.create_all(bind=engine)
    yield
    app.dependency_overrides.pop(get_db, None)
    engine.dispose()
    _cleanup_test_db_files()


def pytest_sessionfinish(session, exitstatus):
    """Cadangan teardown jika terjadi error saat koleksi atau eksekusi test."""
    try:
        app.dependency_overrides.pop(get_db, None)
    except Exception:
        pass
    try:
        engine.dispose()
    except Exception:
        pass
    _cleanup_test_db_files()
