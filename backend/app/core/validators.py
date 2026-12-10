import math
from fastapi import HTTPException, status

# Batas aman sesuai skema database Numeric(15, 2) (maks ~999 triliun)
MAX_FINANCIAL_AMOUNT = 999_999_999_999.99


def validate_positive_amount(value: float, label: str = "Nominal") -> float:
    """Pastikan nominal berupa angka valid (> 0) dan tidak melebihi batas overflow."""
    if value is None or not math.isfinite(value):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"{label} harus berupa angka yang valid",
        )
    if value <= 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"{label} harus lebih dari 0",
        )
    if value > MAX_FINANCIAL_AMOUNT:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"{label} melebihi batas maksimum yang diizinkan",
        )
    return float(value)


def validate_non_negative_amount(value: float, label: str = "Nominal") -> float:
    """Pastikan nominal berupa angka valid (>= 0) dan tidak melebihi batas overflow."""
    if value is None or not math.isfinite(value):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"{label} harus berupa angka yang valid",
        )
    if value < 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"{label} tidak boleh bernilai negatif",
        )
    if value > MAX_FINANCIAL_AMOUNT:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"{label} melebihi batas maksimum yang diizinkan",
        )
    return float(value)


def validate_finite_balance(value: float, label: str = "Saldo") -> float:
    """Pastikan nilai saldo (boleh negatif untuk overdraft) tetap finite dan dalam batas Numeric(15, 2)."""
    if value is None or not math.isfinite(value):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"{label} harus berupa angka yang valid",
        )
    if abs(value) > MAX_FINANCIAL_AMOUNT:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"{label} melebihi batas maksimum yang diizinkan",
        )
    return float(value)
