import math
import threading
import time
from collections import deque
from typing import Deque, Dict

from fastapi import HTTPException, Request, status


def get_client_ip(request: Request) -> str:
    """Ambil alamat IP client dengan aman (mendukung X-Forwarded-For di belakang proxy)."""
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        first_ip = forwarded.split(",")[0].strip()
        if first_ip:
            return first_ip
    if request.client and request.client.host:
        return request.client.host
    return "unknown"


def format_wait_time(seconds: int) -> str:
    """Format sisa waktu tunggu ke bahasa Indonesia yang mudah dibaca."""
    secs = max(1, int(math.ceil(seconds)))
    minutes, rem_secs = divmod(secs, 60)
    if minutes > 0 and rem_secs > 0:
        return f"{minutes} menit {rem_secs} detik"
    if minutes > 0:
        return f"{minutes} menit"
    return f"{rem_secs} detik"


class InMemoryRateLimiter:
    """
    Thread-safe sliding-window rate limiter tanpa dependensi eksternal.
    Default: maksimal 5 percobaan dengan jeda 15 menit (900 detik).
    """

    def __init__(self, max_attempts: int = 5, window_seconds: int = 900) -> None:
        self.max_attempts = max_attempts
        self.window_seconds = window_seconds
        self._lock = threading.Lock()
        self._attempts: Dict[str, Deque[float]] = {}

    def _prune(self, key: str, now: float) -> Deque[float]:
        q = self._attempts.get(key)
        if q is None:
            q = deque()
            self._attempts[key] = q
            return q

        cutoff = now - self.window_seconds
        while q and q[0] <= cutoff:
            q.popleft()
        if not q:
            self._attempts.pop(key, None)
            q = deque()
        return q

    def check(self, key: str, action_label: str = "percobaan") -> None:
        """Tolak request dengan HTTP 429 jika batas percobaan sudah tercapai."""
        now = time.monotonic()
        with self._lock:
            q = self._prune(key, now)
            if len(q) >= self.max_attempts:
                retry_after = max(1, int(math.ceil(self.window_seconds - (now - q[0]))))
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail=f"Terlalu banyak {action_label}. Silakan coba lagi dalam {format_wait_time(retry_after)}.",
                    headers={"Retry-After": str(retry_after)},
                )

    def record(self, key: str) -> int:
        """Catat 1 percobaan dan kembalikan sisa percobaan yang masih tersedia."""
        now = time.monotonic()
        with self._lock:
            q = self._prune(key, now)
            q.append(now)
            self._attempts[key] = q
            return max(0, self.max_attempts - len(q))

    def reset(self, key: str) -> None:
        """Reset riwayat percobaan (dipanggil saat login berhasil)."""
        with self._lock:
            self._attempts.pop(key, None)


# Maksimal 5 percobaan, jeda 15 menit (900 detik)
login_rate_limiter = InMemoryRateLimiter(max_attempts=5, window_seconds=15 * 60)
register_rate_limiter = InMemoryRateLimiter(max_attempts=5, window_seconds=15 * 60)
otp_verify_rate_limiter = InMemoryRateLimiter(max_attempts=10, window_seconds=15 * 60)
