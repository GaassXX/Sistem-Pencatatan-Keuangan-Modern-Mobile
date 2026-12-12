import io
import re
import threading
import time
from datetime import date
from pathlib import Path
from typing import Any, Dict, List, Optional, Sequence, Tuple

ALLOWED_IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}
MAX_RECEIPT_SIZE_MB = 5
MAX_RECEIPT_SIZE_BYTES = MAX_RECEIPT_SIZE_MB * 1024 * 1024
MAX_OCR_IMAGE_SIDE = 960

_ocr_engine = None
_ocr_lock = threading.Lock()
_preload_started = False


class ReceiptValidationError(ValueError):
    """Kesalahan validasi berkas gambar (ekstensi, header, atau korup)."""


class ReceiptTooLargeError(ValueError):
    """Ukuran berkas gambar melebihi batas maksimum."""


class ReceiptUnreadableError(ValueError):
    """Gambar buram atau tidak ditemukan nominal yang dapat dibaca."""


class OcrEngineUnavailableError(RuntimeError):
    """Dependensi RapidOCR / ONNX Runtime belum terpasang di server."""


def is_valid_image_magic_bytes(header: bytes) -> bool:
    """Validasi magic bytes JPEG, PNG, atau WEBP dari memori."""
    if len(header) < 12:
        return False
    if header.startswith(b"\xff\xd8\xff"):
        return True
    if header.startswith(b"\x89PNG\r\n\x1a\n"):
        return True
    if header[:4] == b"RIFF" and header[8:12] == b"WEBP":
        return True
    return False


def validate_receipt_upload(filename: Optional[str], image_bytes: bytes) -> None:
    """Validasi ekstensi, ukuran maks 5 MB, dan integritas header bytes gambar."""
    ext = Path(filename or "").suffix.lower()
    if ext not in ALLOWED_IMAGE_EXTENSIONS:
        raise ReceiptValidationError(
            "Format gambar tidak didukung. Gunakan berkas JPG, JPEG, PNG, atau WEBP."
        )

    if not image_bytes:
        raise ReceiptValidationError("Berkas gambar kosong.")

    if len(image_bytes) > MAX_RECEIPT_SIZE_BYTES:
        raise ReceiptTooLargeError(
            f"Ukuran gambar maksimal {MAX_RECEIPT_SIZE_MB} MB."
        )

    if not is_valid_image_magic_bytes(image_bytes[:16]):
        raise ReceiptValidationError(
            "Berkas yang diunggah bukan gambar struk yang valid."
        )


def _get_ocr_engine():
    """Lazy & thread-safe singleton RapidOCR (ONNX Runtime CPU, use_cls=False)."""
    global _ocr_engine
    if _ocr_engine is not None:
        return _ocr_engine

    with _ocr_lock:
        if _ocr_engine is not None:
            return _ocr_engine
        try:
            from rapidocr_onnxruntime import RapidOCR
        except ImportError as exc:
            raise OcrEngineUnavailableError(
                "Engine OCR (rapidocr-onnxruntime) belum terpasang di server. "
                "Jalankan 'pip install -r requirements.txt' pada backend."
            ) from exc
        t0 = time.perf_counter()
        _ocr_engine = RapidOCR(use_cls=False)
        load_ms = (time.perf_counter() - t0) * 1000.0
        print(f"[OCR] Model RapidOCR (use_cls=False) siap di RAM dalam {load_ms:.1f} ms")
        return _ocr_engine


def preload_ocr_engine_in_background() -> None:
    """Warm-up model RapidOCR di background daemon thread saat FastAPI startup."""
    global _preload_started
    if _preload_started or _ocr_engine is not None:
        return
    _preload_started = True

    def _worker() -> None:
        try:
            engine = _get_ocr_engine()
            import numpy as np

            # Dummy warm-up ringan agar graph ONNX Runtime sudah terkompilasi sebelum scan pertama
            dummy = np.full((64, 64, 3), 255, dtype=np.uint8)
            engine(dummy, use_cls=False)
        except Exception as exc:
            print(f"[OCR Startup Warning] Preload RapidOCR dilewati: {exc}")
            try:
                from app.services.system_monitor import record_server_error
                record_server_error(
                    source="OCR",
                    endpoint="RapidOCR/preload",
                    level="WARNING",
                    message=f"Preload RapidOCR gagal: {type(exc).__name__}: {exc}",
                )
            except Exception:
                pass

    threading.Thread(
        target=_worker,
        name="rapidocr-preload",
        daemon=True,
    ).start()


def get_ocr_status() -> Dict[str, Any]:
    """Mengembalikan status kesiapan engine RapidOCR tanpa memicu pemuatan model."""
    import importlib.util

    installed = importlib.util.find_spec("rapidocr_onnxruntime") is not None
    ready = _ocr_engine is not None
    if ready:
        status_code = "ready"
        label = "Siap (Termuat di RAM)"
    elif not installed:
        status_code = "unavailable"
        label = "Tidak Terpasang"
    elif _preload_started:
        status_code = "loading"
        label = "Sedang Memuat"
    else:
        status_code = "standby"
        label = "Tersedia (Standby)"
    return {
        "ready": ready,
        "installed": installed,
        "preload_started": _preload_started,
        "status": status_code,
        "label": label,
    }


def _decode_image_to_numpy(image_bytes: bytes):
    """Decode bytes gambar sepenuhnya di memori (tanpa menyimpan ke disk)."""
    try:
        import numpy as np
        from PIL import Image, ImageOps
    except ImportError as exc:
        raise OcrEngineUnavailableError(
            "Dependensi Pillow/numpy belum terpasang di server."
        ) from exc

    try:
        with Image.open(io.BytesIO(image_bytes)) as img:
            img = ImageOps.exif_transpose(img)
            img = img.convert("RGB")
            if max(img.size) > MAX_OCR_IMAGE_SIDE:
                img.thumbnail(
                    (MAX_OCR_IMAGE_SIDE, MAX_OCR_IMAGE_SIDE),
                    Image.Resampling.LANCZOS,
                )
            return np.array(img)
    except Exception as exc:
        raise ReceiptValidationError(
            "Gambar rusak atau tidak dapat dibaca. Coba unggah ulang foto struk."
        ) from exc


def run_ocr_on_bytes(image_bytes: bytes) -> List[Tuple[Any, str, float]]:
    """Menjalankan RapidOCR langsung dari bytes gambar di memori (resize <=960px, use_cls=False)."""
    t_total = time.perf_counter()
    img_np = _decode_image_to_numpy(image_bytes)
    engine = _get_ocr_engine()
    t_infer = time.perf_counter()
    raw_output = engine(img_np, use_cls=False)
    infer_ms = (time.perf_counter() - t_infer) * 1000.0
    elapsed_ms = (time.perf_counter() - t_total) * 1000.0

    result = raw_output[0] if isinstance(raw_output, tuple) else raw_output
    if not result:
        h, w = img_np.shape[:2]
        print(
            f"[OCR] RapidOCR selesai: elapsed_ms={elapsed_ms:.1f} ms "
            f"(infer={infer_ms:.1f} ms, size={w}x{h}, boxes=0)"
        )
        return []

    items: List[Tuple[Any, str, float]] = []
    # Kompatibel dengan format list [[box, text, score], ...] dari rapidocr-onnxruntime
    if isinstance(result, list):
        for entry in result:
            if not isinstance(entry, (list, tuple)) or len(entry) < 2:
                continue
            box = entry[0]
            text = str(entry[1]).strip()
            score = float(entry[2]) if len(entry) > 2 and entry[2] is not None else 1.0
            if text:
                items.append((box, text, score))
    elif hasattr(result, "boxes") and hasattr(result, "txts"):
        boxes = getattr(result, "boxes") or []
        txts = getattr(result, "txts") or []
        scores = getattr(result, "scores") or [1.0] * len(txts)
        for box, txt, score in zip(boxes, txts, scores):
            text = str(txt).strip()
            if text:
                items.append((box, text, float(score or 1.0)))

    h, w = img_np.shape[:2]
    print(
        f"[OCR] RapidOCR selesai: elapsed_ms={elapsed_ms:.1f} ms "
        f"(infer={infer_ms:.1f} ms, size={w}x{h}, boxes={len(items)})"
    )
    return items


def group_ocr_items_to_lines(items: Sequence[Tuple[Any, str, float]]) -> List[str]:
    """
    Mengelompokkan bounding box OCR yang sejajar secara horizontal menjadi
    satu baris logis (label di kiri + nominal di kanan).
    """
    parsed_boxes: List[Dict[str, Any]] = []
    for box, text, _score in items:
        clean_text = re.sub(r"\s+", " ", str(text)).strip()
        if not clean_text:
            continue
        if isinstance(box, (list, tuple)) and len(box) >= 4:
            try:
                xs = [float(pt[0]) for pt in box]
                ys = [float(pt[1]) for pt in box]
                y_min, y_max = min(ys), max(ys)
                parsed_boxes.append(
                    {
                        "x_min": min(xs),
                        "y_center": (y_min + y_max) / 2.0,
                        "height": max(y_max - y_min, 10.0),
                        "text": clean_text,
                    }
                )
                continue
            except (TypeError, ValueError, IndexError):
                pass
        parsed_boxes.append(
            {
                "x_min": 0.0,
                "y_center": float(len(parsed_boxes) * 20),
                "height": 16.0,
                "text": clean_text,
            }
        )

    if not parsed_boxes:
        return []

    parsed_boxes.sort(key=lambda b: (b["y_center"], b["x_min"]))
    rows: List[List[Dict[str, Any]]] = []

    for item in parsed_boxes:
        if not rows:
            rows.append([item])
            continue
        last_row = rows[-1]
        avg_y = sum(b["y_center"] for b in last_row) / len(last_row)
        avg_h = sum(b["height"] for b in last_row) / len(last_row)
        threshold = max(avg_h * 0.65, 10.0)
        if abs(item["y_center"] - avg_y) <= threshold:
            last_row.append(item)
        else:
            rows.append([item])

    lines: List[str] = []
    for row in rows:
        row.sort(key=lambda b: b["x_min"])
        line = " ".join(b["text"] for b in row).strip()
        if line:
            lines.append(line)
    return lines


# ── Parser Nominal Rupiah ────────────────────────────────────────────────────

_DATE_TIME_STRIP_PATTERNS = [
    re.compile(r"\b\d{4}[-/.]\d{1,2}[-/.]\d{1,2}\b"),
    re.compile(r"\b\d{1,2}[-/.]\d{1,2}[-/.]\d{2,4}\b"),
    re.compile(r"\b\d{1,2}:\d{2}(?::\d{2})?\b"),
    re.compile(r"(?:\+?62|0)8\d{7,12}\b"),
    re.compile(r"\b0\d{2,3}[-\s]?\d{6,8}\b"),
]

_AMOUNT_TOKEN_RE = re.compile(
    r"(?:(?:rp\.?|idr)\s*)?"
    r"(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{2})?|\d+(?:[.,]\d{2})?)"
    r"(?:\s*,-)?",
    re.IGNORECASE,
)

_PRIORITY_1_TOTAL_KEYWORDS = (
    "grand total",
    "total bayar",
    "total pembayaran",
    "total transfer",
    "total transaksi",
    "total belanja",
    "total tagihan",
    "total harga",
    "jumlah transfer",
    "jumlah bayar",
    "jumlah pembayaran",
    "nominal transfer",
    "net total",
    "nett total",
)

_PRIORITY_2_TOTAL_REGEXES = (
    re.compile(r"\btotal\b", re.IGNORECASE),
    re.compile(r"\bnominal\b", re.IGNORECASE),
    re.compile(r"\bjumlah\b", re.IGNORECASE),
    re.compile(r"\btagihan\b", re.IGNORECASE),
    re.compile(r"\bamount\b", re.IGNORECASE),
)

_IGNORE_LINE_KEYWORDS = (
    "tunai",
    "cash",
    "kembali",
    "kembalian",
    "change",
    "diskon",
    "discount",
    "potongan",
    "hemat",
    "ppn",
    "pajak",
    "tax",
    "biaya admin",
    "admin fee",
    "biaya layanan",
    "biaya transaksi",
    "saldo",
    "balance",
    "poin",
    "point",
    "total item",
    "total qty",
    "total barang",
    "total produk",
    "total pcs",
    "no. ref",
    "no ref",
    "nomor referensi",
    "kode referensi",
    "no. transaksi",
    "id transaksi",
    "npwp",
    "telp",
)

_SUBTOTAL_KEYWORDS = ("subtotal", "sub total", "sub-total")


def _parse_numeric_token(raw_token: str, has_currency_prefix: bool) -> Optional[float]:
    token = raw_token.strip()
    if not token:
        return None

    # Abaikan angka panjang tanpa pemisah ribuan (rekening / VA / kode referensi)
    if re.fullmatch(r"\d+", token):
        if len(token) >= 9:
            return None
        val = float(token)
    elif re.fullmatch(r"\d{1,3}(?:\.\d{3})+(?:,\d{2})?", token):
        # Format Indonesia: 1.250.000 atau 45.000,00
        cleaned = token.split(",")[0].replace(".", "")
        val = float(cleaned)
    elif re.fullmatch(r"\d{1,3}(?:,\d{3})+(?:\.\d{2})?", token):
        # Format internasional: 1,250,000 atau 45,000.00
        cleaned = token.split(".")[0].replace(",", "")
        val = float(cleaned)
    elif re.fullmatch(r"\d+[.,]\d{2}", token):
        # Contoh: 45000,00 atau 45000.00
        int_part = re.split(r"[.,]", token)[0]
        if len(int_part) >= 9:
            return None
        val = float(int_part)
    else:
        return None

    min_val = 100.0 if has_currency_prefix else 500.0
    if val < min_val or val > 500_000_000.0:
        return None
    return val


def extract_amounts_from_line(line: str) -> List[Tuple[float, bool]]:
    """Mengembalikan daftar (nilai_rupiah, punya_prefix_rp_atau_pemisah) dari 1 baris."""
    cleaned = line
    for pat in _DATE_TIME_STRIP_PATTERNS:
        cleaned = pat.sub(" ", cleaned)

    results: List[Tuple[float, bool]] = []
    for match in _AMOUNT_TOKEN_RE.finditer(cleaned):
        full_match = match.group(0).lower()
        raw_num = match.group(1)
        has_currency = ("rp" in full_match) or ("idr" in full_match)
        has_separator = ("." in raw_num) or ("," in raw_num)

        # Cegah angka yang menempel di tengah kode alfanumerik (misal TRX123456)
        start, end = match.span()
        prev_char = cleaned[start - 1] if start > 0 else " "
        next_char = cleaned[end] if end < len(cleaned) else " "
        if prev_char.isalnum() and not has_currency:
            continue
        if next_char.isalnum():
            continue

        val = _parse_numeric_token(raw_num, has_currency_prefix=has_currency)
        if val is not None:
            results.append((val, has_currency or has_separator))
    return results


def _has_ignore_keyword(norm_line: str) -> bool:
    for kw in _IGNORE_LINE_KEYWORDS:
        if kw in norm_line:
            return True
    return False


def _is_subtotal_line(norm_line: str) -> bool:
    return any(kw in norm_line for kw in _SUBTOTAL_KEYWORDS)


def _pick_amount_on_line_or_next(
    lines: Sequence[str], idx: int
) -> Optional[float]:
    same_line = extract_amounts_from_line(lines[idx])
    if same_line:
        # Di struk, angka harga berada di kolom kanan (token terakhir)
        return same_line[-1][0]

    # Di screenshot m-banking, angka sering berada tepat di baris bawah label
    if idx + 1 < len(lines):
        next_norm = lines[idx + 1].lower()
        if not _has_ignore_keyword(next_norm) and not _is_subtotal_line(next_norm):
            next_amounts = extract_amounts_from_line(lines[idx + 1])
            if next_amounts:
                return next_amounts[-1][0]
    return None


def extract_receipt_total(lines: Sequence[str]) -> float:
    """
    Ekstraksi nominal total cerdas untuk struk kasir & screenshot m-banking.
    Prioritas:
    1. GRAND TOTAL / TOTAL BAYAR / TOTAL TRANSFER / TOTAL PEMBAYARAN / dll.
    2. TOTAL / NOMINAL / JUMLAH / TAGIHAN (mengabaikan TUNAI, KEMBALI, SUBTOTAL, DISKON, PPN, BIAYA ADMIN).
    3. SUBTOTAL (hanya jika tidak ada Total di seluruh gambar).
    4. Fallback: nominal rupiah terbesar yang masuk akal pada baris yang tidak diabaikan.
    """
    tier1_matches: List[float] = []
    tier2_matches: List[float] = []
    subtotal_matches: List[float] = []
    fallback_formatted: List[float] = []
    fallback_plain: List[float] = []

    for idx, line in enumerate(lines):
        norm = re.sub(r"\s+", " ", line).strip().lower()
        if not norm:
            continue

        if _has_ignore_keyword(norm):
            continue

        if _is_subtotal_line(norm):
            amt = _pick_amount_on_line_or_next(lines, idx)
            if amt is not None:
                subtotal_matches.append(amt)
            continue

        if any(kw in norm for kw in _PRIORITY_1_TOTAL_KEYWORDS):
            amt = _pick_amount_on_line_or_next(lines, idx)
            if amt is not None:
                tier1_matches.append(amt)
                continue

        if any(rx.search(norm) for rx in _PRIORITY_2_TOTAL_REGEXES):
            amt = _pick_amount_on_line_or_next(lines, idx)
            if amt is not None:
                tier2_matches.append(amt)
                continue

        for val, is_formatted in extract_amounts_from_line(line):
            if is_formatted:
                fallback_formatted.append(val)
            else:
                fallback_plain.append(val)

    if tier1_matches:
        return tier1_matches[-1]
    if tier2_matches:
        return tier2_matches[-1]
    if subtotal_matches:
        return subtotal_matches[-1]
    if fallback_formatted:
        return max(fallback_formatted)
    if fallback_plain:
        return max(fallback_plain)
    return 0.0


# ── Parser Merchant / Penerima ───────────────────────────────────────────────

_MBANKING_RECIPIENT_PATTERNS = [
    re.compile(
        r"^(?:nama\s+penerima|penerima|nama\s+merchant|merchant|tujuan\s+transfer|"
        r"transfer\s+ke|bayar\s+ke|pembayaran\s+ke|kepada|tujuan|ke)\b\s*[:\-]?\s*(.*)$",
        re.IGNORECASE,
    ),
]

_NOISE_HEADER_REGEXES = [
    re.compile(r"^[\W_\d\s]+$"),
    re.compile(r"^(?:jl\.?|jalan|telp|tlp|hp|wa|npwp|struk|receipt|nota|kasir|cashier|no\.?|tgl|tanggal|date|waktu|time)\b", re.IGNORECASE),
    re.compile(r"^(?:transaksi\s+berhasil|pembayaran\s+berhasil|transfer\s+berhasil|berhasil|sukses|success|m-transfer|mybca|livin|brimo)\b", re.IGNORECASE),
    re.compile(r"\b\d{1,2}[-/]\d{1,2}[-/]\d{2,4}\b"),
    re.compile(r"\b(?:rp\.?|idr)\s*\d", re.IGNORECASE),
]

_GENERIC_LABEL_WORDS = {
    "penerima",
    "nama penerima",
    "merchant",
    "nama merchant",
    "tujuan",
    "ke",
    "rekening tujuan",
    "bank tujuan",
    "sumber dana",
    "nominal",
    "total",
    "biaya admin",
    "berita",
    "catatan",
    "tanggal",
    "waktu",
    "status",
    "berhasil",
}


def _clean_merchant_candidate(text: str) -> str:
    cleaned = re.sub(r"\s+", " ", text).strip(" :-|*#=_")
    if len(cleaned) < 2:
        return ""
    if cleaned.lower() in _GENERIC_LABEL_WORDS:
        return ""
    # Abaikan jika hanya angka/masking rekening seperti ****1234 atau 0812xxxx
    if re.fullmatch(r"[\d\s\-*./]+", cleaned):
        return ""
    if any(rx.search(cleaned) for rx in _NOISE_HEADER_REGEXES):
        return ""
    return cleaned[:80]


_PLN_TOKEN_KEYWORDS = (
    "listrik prabayar",
    "pln prabayar",
    "stroom/token",
    "stroom / token",
    "token listrik",
    "token pln",
)


def is_pln_token_receipt(text: str) -> bool:
    low = text.lower()
    return any(kw in low for kw in _PLN_TOKEN_KEYWORDS)


def extract_merchant_or_recipient(lines: Sequence[str]) -> str:
    """
    Ambil nama penerima/merchant dari screenshot m-banking (setelah kata kunci
    Penerima / Ke / Merchant) atau 1-2 baris teratas untuk struk kasir.
    Khusus struk Token Listrik / PLN Prabayar dikembalikan sebagai 'Token Listrik PLN'.
    """
    if is_pln_token_receipt("\n".join(lines)):
        return "Token Listrik PLN"

    # 1. Mode M-Banking / E-Wallet: cari kata kunci Penerima / Ke / Merchant
    for idx, line in enumerate(lines):
        stripped = line.strip()
        for pat in _MBANKING_RECIPIENT_PATTERNS:
            m = pat.match(stripped)
            if not m:
                continue
            inline_val = _clean_merchant_candidate(m.group(1))
            if inline_val:
                return inline_val
            # Cek 1-2 baris tepat di bawah label
            for offset in (1, 2):
                if idx + offset < len(lines):
                    next_val = _clean_merchant_candidate(lines[idx + offset])
                    if next_val:
                        return next_val

    # 2. Mode Struk Kasir: ambil 1-2 baris teratas yang bersih
    top_candidates: List[str] = []
    for line in lines[:5]:
        cand = _clean_merchant_candidate(line)
        if cand:
            top_candidates.append(cand)
        if len(top_candidates) >= 2:
            break

    if not top_candidates:
        return "Transaksi Scan Struk"

    # Gabungkan baris 1 & 2 hanya jika baris 1 pendek (misal "PT. SUMBER ALFARIA" + "ALFAMART")
    if len(top_candidates) >= 2 and len(top_candidates[0]) <= 25 and not top_candidates[1].lower().startswith(("jl", "cab", "store")):
        combined = f"{top_candidates[0]} - {top_candidates[1]}"
        return combined[:80]
    return top_candidates[0]


# ── Deteksi Kategori Otomatis ────────────────────────────────────────────────

_CATEGORY_KEYWORDS_MAP: Dict[str, Tuple[str, ...]] = {
    "Belanja Bulanan": (
        "indomaret",
        "alfamart",
        "alfamidi",
        "superindo",
        "hypermart",
        "transmart",
        "lotte",
        "carrefour",
        "yogya",
        "tip top",
        "minimarket",
        "supermarket",
        "swalayan",
        "belanja",
        "sabun",
        "shampoo",
        "detergen",
        "minyak goreng",
        "beras",
        "tisu",
    ),
    "Makanan & Minuman": (
        "kopi",
        "coffee",
        "cafe",
        "kafe",
        "starbucks",
        "kenangan",
        "janji jiwa",
        "fore",
        "mixue",
        "chatime",
        "hokben",
        "mcdonald",
        "mcd",
        "kfc",
        "burger",
        "pizza",
        "mie",
        "ramen",
        "bakso",
        "soto",
        "nasi",
        "ayam",
        "warung",
        "resto",
        "restoran",
        "bakery",
        "roti",
        "gofood",
        "grabfood",
        "shopeefood",
        "makan",
        "minum",
        "teh",
        "es ",
        "snack",
    ),
    "Transportasi": (
        "pertamina",
        "spbu",
        "shell",
        "vivo",
        "bp ",
        "pertalite",
        "pertamax",
        "solar",
        "bensin",
        "parkir",
        "parking",
        "tol",
        "e-toll",
        "gojek",
        "goride",
        "gocar",
        "grab",
        "maxim",
        "bluebird",
        "kai",
        "kereta",
        "whoosh",
        "transjakarta",
        "mrt",
        "lrt",
        "bengkel",
        "servis",
    ),
    "Tagihan & Utilitas": (
        "pln",
        "listrik",
        "token",
        "pdam",
        "indihome",
        "biznet",
        "first media",
        "myrepublic",
        "wifi",
        "internet",
        "telkomsel",
        "indosat",
        "xl ",
        "axis",
        "tri ",
        "smartfren",
        "pulsa",
        "paket data",
        "kuota",
        "bpjs",
        "tagihan",
    ),
    "Kesehatan": (
        "apotek",
        "apotik",
        "kimia farma",
        "k24",
        "guardian",
        "watsons",
        "century",
        "klinik",
        "rumah sakit",
        "rs ",
        "rsud",
        "dokter",
        "halodoc",
        "obat",
        "vitamin",
        "lab ",
    ),
    "Pendidikan & Kuliah": (
        "gramedia",
        "toko buku",
        "buku",
        "fotocopy",
        "fotokopi",
        "print",
        "atk",
        "alat tulis",
        "spp",
        "ukt",
        "kuliah",
        "universitas",
        "kursus",
        "bootcamp",
    ),
    "Hiburan & Rekreasi": (
        "xxi",
        "cinema",
        "cgv",
        "cinepolis",
        "bioskop",
        "spotify",
        "netflix",
        "youtube",
        "disney",
        "steam",
        "playstation",
        "nintendo",
        "game",
        "tiket",
        "wisata",
        "karaoke",
    ),
}


def guess_receipt_category(
    merchant: str,
    full_text: str,
    categories: Sequence[Dict[str, Any]],
) -> Optional[Dict[str, Any]]:
    """Cocokkan kategori pengeluaran aktif paling relevan dari merchant & isi teks OCR."""
    expense_cats = [c for c in categories if c.get("type") == "expense"]
    if not expense_cats:
        return categories[0] if categories else None

    combined = f"{merchant} {full_text}".lower()

    # Prioritas khusus struk Token Listrik / PLN Prabayar (termasuk yang dibeli di Indomaret/Alfamart)
    if is_pln_token_receipt(combined):
        for cat in expense_cats:
            c_name = str(cat.get("name", "")).lower()
            if "tagihan" in c_name or "utilitas" in c_name or "listrik" in c_name:
                return cat

    matched_label: Optional[str] = None
    for cat_name, kws in _CATEGORY_KEYWORDS_MAP.items():
        if any(kw in combined for kw in kws):
            matched_label = cat_name
            break

    if matched_label:
        for cat in expense_cats:
            if matched_label.lower() in str(cat.get("name", "")).lower():
                return cat

    # Fallback aman: Lain-lain -> Makanan & Minuman -> kategori expense pertama
    for fallback_name in ("lain-lain", "lainnya", "makanan & minuman"):
        for cat in expense_cats:
            if fallback_name in str(cat.get("name", "")).lower():
                return cat
    return expense_cats[0]


# ── Deteksi Otomatis Sumber Dompet ───────────────────────────────────────────

# Urutan prioritas: aplikasi/brand spesifik terlebih dahulu agar tidak kalah oleh
# baris "KEMBALI: 0" pada struk kasir non-tunai.
_SPECIFIC_PROVIDER_RULES: List[Tuple[str, str, Tuple[str, ...], Tuple[str, ...]]] = [
    # (label_hint, wallet_type, strong_app_keywords, brand_keywords)
    ("BCA", "bank", ("mybca", "m-transfer", "m-bca", "mbca", "bca mobile", "debit bca", "flazz"), ("bca",)),
    ("Mandiri", "bank", ("livin'", "livin", "debit mandiri", "mandiri online"), ("mandiri",)),
    ("BRI", "bank", ("brimo", "bri mobile", "debit bri", "brizzi"), ("bank bri", "bri")),
    ("BNI", "bank", ("wondr", "bni mobile", "debit bni"), ("bank bni", "bni")),
    ("BSI", "bank", ("bsi mobile", "byond"), ("bank syariah indonesia", "bsi")),
    ("SeaBank", "bank", ("seabank", "sea bank"), ("seabank",)),
    ("Bank Jago", "bank", ("bank jago",), ("jago",)),
    ("CIMB Niaga", "bank", ("octo mobile", "cimb niaga"), ("cimb",)),
    ("Permata", "bank", ("permatamobile", "permata bank"), ("permata",)),
    ("GoPay", "emoney", ("gopay", "go-pay", "go pay"), ("gopay",)),
    ("OVO", "emoney", ("ovo cash", "ovo points"), ("ovo",)),
    ("DANA", "emoney", ("aplikasi dana", "saldo dana", "bayar pakai dana"), ("dana",)),
    ("ShopeePay", "emoney", ("shopeepay", "shopee pay", "spay"), ("shopeepay",)),
    ("LinkAja", "emoney", ("linkaja", "link aja"), ("linkaja",)),
]

_GENERIC_QRIS_KEYWORDS = ("qris",)
_GENERIC_CARD_KEYWORDS = ("debit", "edc", "kartu debit", "kartu kredit", "visa", "mastercard", "gpn")
_CASH_KEYWORDS = ("tunai", "cash", "uang tunai", "kembali", "kembalian", "change")

_MBANKING_SCREENSHOT_INDICATORS = (
    "m-transfer",
    "mybca",
    "m-bca",
    "mbca",
    "bca mobile",
    "livin'",
    "livin",
    "brimo",
    "bri mobile",
    "bni mobile",
    "wondr",
    "bsi mobile",
    "byond",
    "octo mobile",
    "permatamobile",
    "transfer berhasil",
    "pembayaran berhasil",
    "transaksi berhasil",
    "rekening tujuan",
    "bank tujuan",
    "sumber dana",
)

_NON_CASH_CASHWORD_EXCLUSIONS = (
    "non tunai",
    "non-tunai",
    "nontunai",
    "cashless",
    "ovo cash",
)


def _is_mbanking_screenshot(full_lower: str) -> bool:
    return any(_contains_keyword(full_lower, kw) for kw in _MBANKING_SCREENSHOT_INDICATORS)


def _has_strong_cash_evidence(lines: Sequence[str], full_lower: str) -> bool:
    """
    Deteksi bukti bayar tunai kuat pada struk fisik (bukan screenshot m-banking):
    - Baris TUNAI / UANG TUNAI / CASH (bukan non-tunai / OVO Cash), atau
    - Baris KEMBALI / KEMBALIAN / CHANGE (kecuali 'KEMBALI 0' pada struk DEBIT/EDC/QRIS).
    """
    if _is_mbanking_screenshot(full_lower):
        return False

    has_explicit_card_or_qris = any(
        _contains_keyword(full_lower, kw)
        for kw in (_GENERIC_QRIS_KEYWORDS + _GENERIC_CARD_KEYWORDS)
    )

    for line in lines:
        norm = re.sub(r"\s+", " ", line).strip().lower()
        if not norm:
            continue

        if any(excl in norm for excl in _NON_CASH_CASHWORD_EXCLUSIONS):
            continue

        if re.search(r"\b(?:uang\s+tunai|tunai|cash)\b", norm):
            return True

        if re.search(r"\b(?:kembali|kembalian|change)\b", norm):
            # Jika tertulis 'KEMBALI 0' pada struk yang jelas ada DEBIT/EDC/QRIS, anggap non-tunai
            nums = re.findall(r"\d+", norm)
            is_zero_change = bool(nums) and all(int(n) == 0 for n in nums)
            if has_explicit_card_or_qris and is_zero_change:
                continue
            return True

    return False


def _contains_keyword(text_lower: str, keyword: str) -> bool:
    if len(keyword) <= 4 and keyword.isalpha():
        return re.search(rf"\b{re.escape(keyword)}\b", text_lower) is not None
    return keyword in text_lower


def _find_wallet_by_name_tokens(
    wallets: Sequence[Dict[str, Any]],
    tokens: Sequence[str],
    preferred_type: Optional[str] = None,
) -> Optional[Dict[str, Any]]:
    matches: List[Dict[str, Any]] = []
    for w in wallets:
        w_name = str(w.get("name", "")).lower()
        if any(_contains_keyword(w_name, tok) for tok in tokens):
            matches.append(w)

    if not matches:
        return None
    if preferred_type:
        for w in matches:
            if w.get("type") == preferred_type:
                return w
    return matches[0]


def detect_suggested_wallet(
    lines: Sequence[str],
    active_wallets: Sequence[Dict[str, Any]],
) -> Tuple[Optional[int], Optional[str], Optional[str]]:
    """
    Mencocokkan teks OCR dengan daftar dompet aktif milik user.
    Mengembalikan (suggested_wallet_id, suggested_wallet_name, detected_payment_hint).
    Jika tidak ada petunjuk metode pembayaran di gambar, kembalikan (None, None, None).
    """
    if not active_wallets:
        return None, None, None

    full_lower = "\n".join(lines).lower()

    # Prioritas 1 (Bukti Tunai Kuat): TUNAI / KEMBALI / CHANGE pada struk fisik
    # selalu menang atas nama bank mitra di header (mis. struk PLN di Indomaret dengan 'BANK MANDIRI').
    if _has_strong_cash_evidence(lines, full_lower):
        cash_wallets = [w for w in active_wallets if w.get("type") == "cash"]
        if cash_wallets:
            return int(cash_wallets[0]["id"]), str(cash_wallets[0]["name"]), "Tunai"
        matched = _find_wallet_by_name_tokens(active_wallets, ("tunai", "cash", "dompet"))
        if matched:
            return int(matched["id"]), str(matched["name"]), "Tunai"
        return None, None, "Tunai"

    # Batasi deteksi brand bank pengirim dari bagian header (sebelum bagian penerima)
    # agar "Transfer BCA ke Bank Mandiri" tetap mendeteksi BCA, bukan Mandiri.
    header_lines: List[str] = []
    for line in lines:
        low = line.lower().strip()
        if re.match(r"^(?:penerima|nama penerima|rekening tujuan|bank tujuan|tujuan)\b", low):
            break
        header_lines.append(line)
    header_lower = "\n".join(header_lines).lower() if header_lines else full_lower

    # Prioritas 2a: Cocokkan strong app/payment keywords terlebih dahulu (myBCA, Livin', BRImo, GoPay, dll.)
    for label, expected_type, strong_kws, brand_kws in _SPECIFIC_PROVIDER_RULES:
        if any(_contains_keyword(full_lower, kw) for kw in strong_kws):
            name_tokens = tuple(set(brand_kws + (label.lower(),) + strong_kws))
            matched = _find_wallet_by_name_tokens(active_wallets, name_tokens, preferred_type=expected_type)
            if matched:
                return int(matched["id"]), str(matched["name"]), label
            # Jika tidak ada nama spesifik, cocokkan hanya bila user punya tepat 1 dompet bertipe sama
            same_type = [w for w in active_wallets if w.get("type") == expected_type]
            if len(same_type) == 1:
                return int(same_type[0]["id"]), str(same_type[0]["name"]), label
            return None, None, label

    # Prioritas 2b: Cocokkan brand bank/e-wallet di bagian header / keseluruhan
    for scope_text in (header_lower, full_lower):
        for label, expected_type, strong_kws, brand_kws in _SPECIFIC_PROVIDER_RULES:
            if any(_contains_keyword(scope_text, kw) for kw in brand_kws):
                name_tokens = tuple(set(brand_kws + (label.lower(),) + strong_kws))
                matched = _find_wallet_by_name_tokens(active_wallets, name_tokens, preferred_type=expected_type)
                if matched:
                    return int(matched["id"]), str(matched["name"]), label
                same_type = [w for w in active_wallets if w.get("type") == expected_type]
                if len(same_type) == 1:
                    return int(same_type[0]["id"]), str(same_type[0]["name"]), label
                return None, None, label

    # Prioritas 2c: QRIS
    if any(_contains_keyword(full_lower, kw) for kw in _GENERIC_QRIS_KEYWORDS):
        matched = _find_wallet_by_name_tokens(active_wallets, ("qris",))
        if matched:
            return int(matched["id"]), str(matched["name"]), "QRIS"
        emoney_wallets = [w for w in active_wallets if w.get("type") == "emoney"]
        if len(emoney_wallets) == 1:
            return int(emoney_wallets[0]["id"]), str(emoney_wallets[0]["name"]), "QRIS"
        bank_wallets = [w for w in active_wallets if w.get("type") == "bank"]
        if len(emoney_wallets) == 0 and len(bank_wallets) == 1:
            return int(bank_wallets[0]["id"]), str(bank_wallets[0]["name"]), "QRIS"
        return None, None, "QRIS"

    # Prioritas 2d: DEBIT / EDC
    if any(_contains_keyword(full_lower, kw) for kw in _GENERIC_CARD_KEYWORDS):
        matched = _find_wallet_by_name_tokens(active_wallets, ("debit", "bank", "atm"))
        if matched:
            return int(matched["id"]), str(matched["name"]), "Debit / EDC"
        bank_wallets = [w for w in active_wallets if w.get("type") == "bank"]
        if len(bank_wallets) == 1:
            return int(bank_wallets[0]["id"]), str(bank_wallets[0]["name"]), "Debit / EDC"
        return None, None, "Debit / EDC"

    # Prioritas 3: Tidak ada petunjuk metode pembayaran -> jangan asal tebak
    return None, None, None


# ── Orkestrasi Parsing Draft ─────────────────────────────────────────────────

def parse_ocr_lines_to_draft(
    lines: Sequence[str],
    active_wallets: Sequence[Dict[str, Any]],
    active_categories: Sequence[Dict[str, Any]],
) -> Dict[str, Any]:
    """Mengubah baris teks hasil OCR menjadi draft transaksi terstruktur (tanpa simpan ke DB)."""
    if not lines:
        raise ReceiptUnreadableError(
            "Teks pada gambar tidak terbaca. Pastikan foto struk terang dan fokus, atau ketik transaksi secara manual."
        )

    amount = extract_receipt_total(lines)
    if amount <= 0:
        raise ReceiptUnreadableError(
            "Nominal total tidak ditemukan pada gambar. Coba foto ulang bagian total struk lebih jelas, atau ketik transaksi secara manual."
        )

    merchant = extract_merchant_or_recipient(lines)
    full_text = "\n".join(lines)
    category = guess_receipt_category(merchant, full_text, active_categories)
    wallet_id, wallet_name, payment_hint = detect_suggested_wallet(lines, active_wallets)

    return {
        "is_draft": True,
        "type": "expense",
        "amount": float(amount),
        "description": merchant,
        "category_id": int(category["id"]) if category and category.get("id") is not None else None,
        "category": str(category["name"]) if category and category.get("name") else "Lain-lain",
        "date": date.today().isoformat(),
        "suggested_wallet_id": wallet_id,
        "suggested_wallet_name": wallet_name,
        "detected_payment_hint": payment_hint,
        "source_type": "receipt_ocr",
    }


def scan_receipt_bytes(
    filename: Optional[str],
    image_bytes: bytes,
    active_wallets: Sequence[Dict[str, Any]],
    active_categories: Sequence[Dict[str, Any]],
) -> Dict[str, Any]:
    """Entrypoint sinkron (dijalankan di threadpool) untuk validasi, OCR, dan parsing struk."""
    validate_receipt_upload(filename, image_bytes)
    ocr_items = run_ocr_on_bytes(image_bytes)
    lines = group_ocr_items_to_lines(ocr_items)
    return parse_ocr_lines_to_draft(lines, active_wallets, active_categories)
