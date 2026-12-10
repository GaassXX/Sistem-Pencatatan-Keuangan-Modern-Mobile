# 📱 FinChat — Aplikasi Pencatatan & Pengelolaan Keuangan Cerdas

**FinChat** adalah aplikasi pencatatan dan pengelolaan keuangan pribadi berbasis **Flutter** (Mobile) dan **FastAPI** (Backend REST API). Aplikasi ini menggabungkan pencatatan keuangan menyeluruh (multi-dompet, anggaran, tabungan, utang-piutang, laporan PDF/Excel) dengan **FinChat Assistant** yang mendukung pencatatan via **pesan teks natural (NLP)** maupun **Scan Struk Belanja & Screenshot M-Banking berbasis OCR lokal gratis (`RapidOCR / ONNX Runtime`)**.

---

## ✨ Fitur Utama Aplikasi

1. **Autentikasi, Profil & Keamanan Sesi**
   - Registrasi manual dengan **Verifikasi Email OTP 6 Digit** (`VerifyEmailPage`) via Gmail SMTP, **Login & Register dengan Google (Google Sign-In)**, serta **Lupa Password / Reset Password 2 Langkah** berbasis OTP (`ForgotPasswordPage`).
   - Login, logout (dengan pencabutan JWT + `GoogleSignIn().signOut()`), edit profil, unggah/hapus foto profil (avatar), serta penyimpanan token terenkripsi (`flutter_secure_storage`).
2. **Dasbor Finansial Interaktif**
   - Ringkasan total saldo seluruh dompet aktif, arus kas bulanan (pemasukan vs pengeluaran), rincian kategori belanja, dan grafik statistik.
3. **Multi-Dompet (`Wallets`)**
   - Dukungan berbagai jenis dompet (**Tunai / Cash**, **Bank / M-Banking**, **E-Wallet**, **Lainnya**).
   - Transfer antar dompet (termasuk biaya admin opsional & peringatan saldo negatif), penyesuaian saldo real (*balance adjustment*), riwayat mutasi per dompet, dan pengarsipan dompet disertai pemindahan sisa saldo otomatis.
4. **Pencatatan Transaksi & Manajemen Kategori**
   - Filter transaksi berdasarkan tipe, sumber dana, dan rentang tanggal.
   - Manajemen kategori kustom (tambah, ubah, soft-delete) serta **kategori sistem netral (`is_neutral`)** seperti *Penyesuaian Saldo*, *Pembayaran Hutang*, dan *Penerimaan Piutang* agar tidak mengotori analitik laba/rugi operasional & anggaran.
5. **Hutang & Piutang (`Debts & Receivables`)**
   - Pemantauan utang dan piutang beserta tanggal jatuh tempo, pembayaran cicilan bertahap terhubung langsung ke saldo dompet, dan pencegahan kelebihan bayar (*overpayment*).
6. **Target Tabungan (`Savings`)**
   - Pembuatan target dana impian, progres pencapaian, dan riwayat setoran deposit terhubung ke sumber dompet.
7. **Batas Anggaran (`Budgets`)**
   - Penetapan batas pengeluaran bulanan/mingguan per kategori dengan indikator realisasi belanja dan tips anggaran.
8. **ChatBot FinChat (Teks NLP)**
   - Pencatatan transaksi cepat lewat bahasa santai (contoh: *"Makan siang 15rb"*, *"Gaji bulanan 5jt"*), template kilat sekali tap, serta kartu disambiguasi multi-nominal.
9. **Scan Struk Belanja & Screenshot M-Banking (OCR Gratis)**
   - Memindai foto struk kasir kertas (Kamera) maupun screenshot bukti transfer bank / QRIS / e-wallet (Galeri) menjadi **draft pratinjau** siap koreksi sebelum disimpan.
10. **Laporan & Ekspor Dokumen (`PDF` & `Excel`)**
    - Analisis arus kas, rasio kesehatan finansial, grafik donat kategori, serta ekspor laporan keuangan ke format **PDF** dan **Excel (`.xlsx`)** yang langsung dapat dibuka di perangkat.
11. **Pengingat Harian, Multi-Mata Uang & Tema**
    - Notifikasi pengingat lokal harian (*Local Notifications*), pemilih mata uang (`CurrencyService`), **Light Mode & Dark Mode** (Material 3), serta halaman panduan penggunaan dalam aplikasi (`GuidePage`).

---

## 🔍 Detail Teknis: Fitur Scan Struk & Screenshot M-Banking (OCR)

Fitur scan pada FinChat dirancang agar **100% gratis** (tanpa API berbayar), **cepat (~0,5–1 detik)**, **hemat storage server**, serta **ramping & ringan di Android < 10** karena seluruh inferensi AI/OCR dijalankan di server backend, bukan di perangkat HP.

### Teknologi yang Digunakan
- **OCR Engine (Backend):** `rapidocr-onnxruntime` (berbasis **ONNX Runtime CPU-only**, ringan, tanpa PyTorch / CUDA).
- **Pra-pemrosesan Gambar (Backend):** `Pillow` (`ImageOps.exif_transpose` untuk memperbaiki orientasi foto kamera HP, konversi `RGB`, resize otomatis sisi terpanjang ≤ `960 px`) & `numpy`.
- **Kompresi & Pengambilan Gambar (Frontend):** `image_picker` (`maxWidth: 960`, `maxHeight: 1280`, `imageQuality: 75` sehingga ukuran file upload umumnya < 150 KB) + `permission_handler`.
- **Zero Disk Storage (Privasi & Hemat Penyimpanan):** Gambar struk/screenshot diproses **100% di memori (`bytes` / `io.BytesIO`)**, divalidasi ekstensi (`.jpg`, `.jpeg`, `.png`, `.webp`), magic bytes, serta batas ukuran maks **5 MB**, dan **tidak pernah disimpan permanen ke disk server**.
- **Optimasi Kecepatan Server:**
  - Model `RapidOCR(use_cls=False)` dimuat secara **singleton** dan dilakukan **preload + dummy warm-up** di background daemon thread melalui FastAPI `lifespan` saat server menyala (menghilangkan delay *cold start*).
  - *Angle classifier* dimatikan (`use_cls=False`) karena struk/screenshot umumnya tegak, disertai log kecepatan `elapsed_ms` pada console backend.

### Alur 2-Step Draft-Confirm (Wajib Konfirmasi User)
Hasil OCR **tidak pernah langsung ditulis ke database**. Pengguna selalu melihat pratinjau pada `ChatReceiptDraftCard` untuk mengoreksi tipe transaksi, nominal, deskripsi, kategori, dan **sumber dompet** sebelum menyimpan:

```mermaid
sequenceDiagram
    participant U as Pengguna (Flutter)
    participant B as ChatBotPage
    participant API as FastAPI /api/chat-bot/scan-receipt
    participant OCR as ReceiptOcrService (RAM)
    participant TX as FastAPI /api/transactions

    U->>B: Tap ikon Scan -> Pilih Kamera / Galeri
    B->>B: Kompresi ImagePicker (960x1280, q=75)
    B->>B: Tampilkan bubble gambar (cacheWidth: 350) + loading ValueNotifier
    B->>API: Multipart POST gambar (Bearer Token)
    API->>OCR: run_in_threadpool(scan_receipt_bytes, wallets, categories)
    Note over OCR: Validasi <=5MB & magic bytes -> EXIF transpose & resize <=960px -> RapidOCR(use_cls=False)
    OCR-->>API: Draft JSON (nominal, merchant, kategori, suggested_wallet_id)
    API-->>B: 200 OK (BELUM disimpan ke DB)
    B->>U: Tampilkan ChatReceiptDraftCard (koreksi & pilih dompet 1-tap)
    U->>B: Tap tombol "Simpan"
    B->>TX: POST /api/transactions (dengan wallet_id & category_id terpilih)
    TX-->>B: 201 Created (saldo dompet otomatis terbarui)
```

### Kecerdasan Parser Struk & M-Banking (`receipt_ocr_service.py`)
- **Pengelompokan Baris Bounding Box:** Menggabungkan teks label di sisi kiri (`TOTAL BAYAR`) dengan angka di sisi kanan (`Rp 102.500`) berdasarkan koordinat vertikal sejajar.
- **Prioritas Nominal Total:** Memprioritaskan `GRAND TOTAL`, `TOTAL BAYAR`, `TOTAL TRANSFER`, `TOTAL`, `NOMINAL`, `JUMLAH`, `TAGIHAN`, sambil mengabaikan baris `TUNAI`, `CASH`, `KEMBALI`, `CHANGE`, `SUBTOTAL` (jika ada Total), `DISKON`, `PPN`, dan `BIAYA ADMIN` (jika ada Total Bayar).
- **Deteksi Otomatis Sumber Dompet (`suggested_wallet_id`):**
  1. **Prioritas 1 — Bukti Bayar Tunai Kuat:** Jika struk fisik (bukan screenshot m-banking) memuat `TUNAI` / `CASH` atau `KEMBALI` / `CHANGE` (kecuali `KEMBALI 0` pada struk `DEBIT`/`EDC`/`QRIS`), otomatis memilih dompet **Cash / Tunai** meskipun terdapat nama bank mitra di header (contoh: struk PPOB Indomaret bertuliskan `BANK MANDIRI`).
  2. **Prioritas 2 — Non-Tunai (Bank / E-Wallet / QRIS / Debit):** Mencocokkan `BCA`, `myBCA`, `m-Transfer`, `Mandiri`, `Livin'`, `BRI`, `BRImo`, `BNI`, `wondr`, `BSI`, `SeaBank`, `Bank Jago`, `QRIS`, `GoPay`, `OVO`, `DANA`, `ShopeePay`, `DEBIT`, `EDC` dengan dompet aktif milik user.
  3. **Tanpa Petunjuk:** Mengembalikan `suggested_wallet_id: null` (tidak asal tebak; user cukup memilih dengan 1 tap di kartu pratinjau).
- **Deteksi Khusus Struk Token Listrik / PPOB:** Teks mengandung `LISTRIK PRABAYAR`, `PLN PRABAYAR`, atau `STROOM/TOKEN` otomatis diberi deskripsi `"Token Listrik PLN"` dan diarahkan ke kategori **Tagihan & Utilitas**.

---

## 🏗️ Arsitektur Sistem & Tech Stack

```mermaid
flowchart LR
    subgraph Mobile["Frontend Mobile (Flutter)"]
        UI["Pages & Modular Widgets\n(ValueNotifier + RepaintBoundary)"]
        Facade["ApiService Facade\n-> lib/services/api/* (10 Domain)"]
        Local["Secure Storage, PDF/Excel,\nLocal Notifications, ImagePicker"]
        UI --> Facade
        UI --> Local
    end

    subgraph Backend["Backend REST API (FastAPI)"]
        Routers["FastAPI Routers\n(/api/* + JWT + Rate Limit)"]
        OCR["ReceiptOcrService\n(RapidOCR ONNX CPU in RAM)"]
        ORM["SQLAlchemy 2.0 ORM\n(Row Locking with_for_update)"]
        Routers --> OCR
        Routers --> ORM
    end

    DB[("SQLite Lokal /\nMySQL / MariaDB")]

    Facade -- "HTTPS / HTTP JSON & Multipart" --> Routers
    ORM --> DB
```

### Frontend (Flutter — Dart SDK `^3.5.3`)

| Kategori | Paket / Teknologi | Kegunaan |
| :--- | :--- | :--- |
| **HTTP & API** | `http`, `ApiService` Facade -> `lib/services/api/` | Komunikasi REST API JSON & Multipart upload |
| **Autentikasi Sosial** | `google_sign_in` | Login & Register 1-tap dengan akun Google (OAuth 2.0 ID Token) |
| **Kamera & Galeri** | `image_picker`, `permission_handler` | Pengambilan foto struk, screenshot m-banking, & foto profil |
| **Keamanan Lokal** | `flutter_secure_storage`, `shared_preferences` | Penyimpanan token JWT terenkripsi (Keystore/Keychain) & preferensi |
| **Ekspor Laporan** | `pdf`, `syncfusion_flutter_xlsio`, `path_provider`, `open_filex` | Pembuatan & pembukaan laporan keuangan format PDF dan Excel `.xlsx` |
| **Notifikasi** | `flutter_local_notifications`, `timezone` | Penjadwalan pengingat catat transaksi harian |
| **UI & Branding** | Material 3 (`Light`/`Dark`), `flutter_native_splash`, `flutter_launcher_icons` | Antarmuka adaptif, splash screen native, & adaptive icon |

### Backend (FastAPI — Python `3.12+`)

| Kategori | Paket / Teknologi | Kegunaan |
| :--- | :--- | :--- |
| **Web Framework** | `fastapi`, `uvicorn[standard]`, `pydantic`, `pydantic-settings` | REST API async, validasi request/response, & Swagger UI (`/docs`) |
| **Database & ORM** | `sqlalchemy`, `pymysql` | Pemetaan tabel SQLite (default lokal) maupun MySQL/MariaDB |
| **Keamanan & Auth** | `python-jose[cryptography]`, `passlib[bcrypt]`, `bcrypt`, `cryptography`, `google-auth`, `requests` | Hashing password bcrypt, JWT HS256, verifikasi Google ID Token, & validasi sesi |
| **Email OTP** | `smtplib` + `email.mime` (Python stdlib) | Pengiriman email HTML OTP 6 digit (verifikasi akun & reset password) via SMTP TLS |
| **OCR & Gambar** | `rapidocr-onnxruntime`, `Pillow`, `numpy`, `python-multipart` | Scan struk & screenshot m-banking lokal berbasis ONNX CPU di memori |
| **Pengujian** | `pytest`, `httpx` | Automated unit & integration testing seluruh modul backend |

---

## 🔒 Keamanan & Optimasi Performa (Android < 10)

### Keamanan
- **JWT + Token Revocation & Status Akun:** Token JWT diverifikasi pada setiap endpoint privat, menolak akun nonaktif (`is_active == False`), dan dicabut ke blacklist in-memory saat user logout (disertai `GoogleSignIn().signOut()` di Flutter).
- **Verifikasi Email OTP & Anti Brute-Force:** Pendaftaran email manual memerlukan verifikasi OTP 6 digit (masa berlaku 10 menit, cooldown kirim ulang 60 detik / HTTP `429`), dengan batas **maksimal 5x percobaan salah per kode OTP** sebelum OTP otomatis hangus, serta verifikasi `email_verified == True` untuk Google Sign-In.
- **Rate Limiting:** `InMemoryRateLimiter` pada endpoint login, registrasi, dan verifikasi OTP untuk mencegah brute-force.
- **Anti-IDOR & Concurrency Locking:** Seluruh akses transaksi, dompet, kategori kustom, utang, tabungan, dan anggaran divalidasi kepemilikan `user_id` (kategori bawaan sistem dilindungi dari ubah/hapus & otomatis *self-healing*), serta menggunakan `with_for_update()` untuk menjaga konsistensi saldo saat transfer/arsip/penyesuaian saldo.
- **Validasi Input Finansial & Upload Ketat:** Nominal transaksi, transfer, biaya admin, cicilan, tabungan, dan anggaran divalidasi anti nilai negatif/nol/`NaN`/overflow (`Numeric(15, 2)`), ekspor CSV dilindungi dari *CSV Formula Injection*, serta upload avatar (maks 2 MB) dan struk OCR (maks 5 MB) memeriksa ekstensi, *magic bytes*, dan anti *path traversal*.
- **Build Release Aman (R8/ProGuard):** Aturan `-keep` / `-dontwarn` untuk `google_sign_in`, Google Play Services Auth, dan seluruh plugin Flutter sudah dikonfigurasi di [android/app/proguard-rules.pro](android/app/proguard-rules.pro).

### Optimasi Performa & Kompatibilitas Android < 10
- **Ukuran APK Ramping:** Zero paket ML/OCR on-device di Flutter; seluruh beban OCR berada di backend.
- **Hemat RAM & 60 FPS:** Penggunaan `ValueNotifier` + `ValueListenableBuilder` terisolasi (menghindari `setState()` global pada riwayat chat), `RepaintBoundary` pada kartu transaksi/draft/gambar, `cacheWidth` pada thumbnail gambar, dan `dispose()` penuh pada seluruh controller.
- **Kompatibilitas Storage Lintas Android:** Ekspor laporan menggunakan app-specific external storage (`/Android/data/<pkg>/files`) yang kompatibel mulai Android < 10 hingga Android 14+ tanpa konflik izin storage.

---

## 📁 Struktur Direktori Repositori

```text
test_app_rizqi/
├── lib/
│   ├── constants/                # Palet warna Light & Dark Mode (app_colors.dart)
│   ├── models/                   # Model data (User, Wallet, DebtItem, ChatMessage)
│   ├── pages/                    # 17 halaman utama (Login, Register, VerifyEmail, ForgotPassword, Home,
│   │                             #   Transactions, Wallets, ChatBot, Reports, Savings, Debts, Budgets, dll.)
│   ├── services/
│   │   ├── api/                  # 10 layanan domain API modular + api_client.dart (pusat baseUrl & token)
│   │   ├── api_service.dart      # Backward-compatible Facade untuk seluruh layanan API
│   │   ├── currency_service.dart # Konversi & pemformatan multi-mata uang
│   │   ├── notification_service.dart # Penjadwalan pengingat lokal harian
│   │   ├── permission_service.dart   # Manajemen izin kamera, galeri, & notifikasi
│   │   └── report_export_service.dart # Generator dokumen laporan PDF & Excel (.xlsx)
│   ├── utils/                    # Helper kategori, nominal chat, tanggal, format, kalkulator laporan
│   ├── widgets/                  # Widget modular per fitur (auth, budget, chat_bot, common, home,
│   │                             #   profile, reports, savings, transactions, utang_piutang, wallets)
│   └── main.dart                 # Entrypoint Flutter, tema Light/Dark, & inisialisasi service
├── assets/                       # Ikon & aset visual aplikasi
├── android/                      # Konfigurasi native Android (AndroidManifest, network security)
├── backend/
│   ├── app/
│   │   ├── core/                 # config.py (.env), database.py, security.py (JWT/bcrypt),
│   │   │                         #   rate_limit.py, validators.py (validasi nominal finansial)
│   │   ├── models/               # SQLAlchemy ORM models (models.py — User, EmailOTP, Wallet, dll.)
│   │   ├── schemas/              # Skema validasi Pydantic (schemas.py)
│   │   ├── routers/              # Endpoint API (auth, dashboard, wallets, transactions, categories,
│   │   │                         #   budgets, savings, debts, reports, chatbot)
│   │   ├── services/             # email_service.py (SMTP OTP HTML) & receipt_ocr_service.py (RapidOCR RAM)
│   │   └── main.py               # Entrypoint FastAPI, lifespan preload OCR, & global error handlers
│   ├── tests/                    # Automated tests (test_finchat.py, test_receipt_ocr.py)
│   ├── requirements.txt          # Daftar dependensi Python (termasuk rapidocr-onnxruntime)
│   ├── run.py                    # Script runner Uvicorn
│   └── .env.example              # Template konfigurasi environment
├── PANDUAN_MENJALANKAN.md        # Panduan detail eksekusi
└── README.md                     # Dokumentasi utama proyek
```

---

## 🌐 Ringkasan Endpoint REST API

Seluruh endpoint selain autentikasi publik (`/api/auth/register`, `/api/auth/login`, `/api/auth/google`, `/api/auth/verify-email`, `/api/auth/resend-otp`, `/api/auth/forgot-password`, `/api/auth/reset-password`), `/`, dan `/api/health` memerlukan header `Authorization: Bearer <token>`. Dokumentasi lengkap interaktif tersedia di **`http://localhost:8000/docs`**.

| Modul | Endpoint Utama | Deskripsi |
| :--- | :--- | :--- |
| **Sistem** | `GET /`, `GET /api/health` | Status server & health check |
| **Auth & Profil** | `POST /api/auth/register`, `POST /api/auth/login`, `POST /api/auth/google`, `POST /api/auth/verify-email`, `POST /api/auth/resend-otp`, `POST /api/auth/forgot-password`, `POST /api/auth/reset-password`, `POST /api/auth/logout`, `GET / PUT /api/auth/me`, `POST / DELETE /api/auth/me/avatar` | Autentikasi email+OTP, Google Sign-In, reset password OTP, JWT, profil, & foto avatar |
| **Dasbor** | `GET /api/dashboard/stats`, `GET /api/dashboard/chart` | Ringkasan saldo, arus kas, & data grafik |
| **Dompet** | `GET / POST /api/wallets`, `GET / PUT /api/wallets/{id}`, `POST /api/wallets/transfer`, `POST /api/wallets/{id}/adjust`, `POST /api/wallets/{id}/archive`, `GET /api/wallets/{id}/transactions` | CRUD dompet, transfer, koreksi saldo, arsip, & mutasi |
| **Transaksi** | `GET / POST /api/transactions`, `GET / PUT / DELETE /api/transactions/{id}` | CRUD pemasukan & pengeluaran dengan filter |
| **Kategori** | `GET / POST /api/categories`, `PUT / DELETE /api/categories/{id}`, `GET /api/payment-methods` | Manajemen kategori & daftar metode pembayaran |
| **Anggaran** | `GET / POST /api/budgets`, `DELETE /api/budgets/{id}` | Pengelolaan batas pengeluaran per kategori |
| **Tabungan** | `GET / POST /api/savings`, `GET / PUT / DELETE /api/savings/{id}`, `GET / POST /api/savings/{id}/deposits` | Manajemen target tabungan & setoran deposit |
| **Utang/Piutang** | `GET / POST /api/debts`, `GET / PUT / DELETE /api/debts/{id}`, `POST /api/debts/{id}/pay` | Pencatatan & pelunasan cicilan utang/piutang |
| **Laporan** | `GET /api/reports/export` | Ekspor data laporan berkala |
| **ChatBot & OCR** | `POST /api/chat-bot/parse-and-save`, `POST /api/chat-bot/scan-receipt` | Parser teks transaksi & scan struk/m-banking OCR (draft 2-step) |

---

## 🚀 Panduan Instalasi & Menjalankan Sistem

Jalankan sistem menggunakan **2 Tab Terminal**:

### 🔹 Tab 1: Konfigurasi & Menjalankan Backend FastAPI

```bash
# 1. Masuk ke direktori backend
cd backend

# 2. Salin template konfigurasi .env dan isi SECRET_KEY acak
cp .env.example .env
# Generate SECRET_KEY aman (salin hasilnya ke variabel SECRET_KEY di backend/.env):
python3 -c "import secrets; print(secrets.token_urlsafe(64))"

# 3. Buat & aktifkan virtual environment
python3 -m venv venv
source venv/bin/activate

# 4. Install seluruh dependensi (termasuk RapidOCR / ONNX Runtime)
pip install -r requirements.txt

# 5. Jalankan backend server
python run.py
```

> Server aktif di `http://0.0.0.0:8000` (Swagger UI: **`http://localhost:8000/docs`**).
> Saat boot selesai, console akan menampilkan log `[OCR] Model RapidOCR (use_cls=False) siap di RAM dalam ... ms` yang menandakan engine scan struk sudah siap tanpa cold start.

#### Konfigurasi Opsional di `backend/.env` (Google Sign-In & Email OTP)
- **Google Sign-In:** Isi `GOOGLE_CLIENT_ID` dengan **Web Client ID** dari Google Cloud Console (format `*.apps.googleusercontent.com`, **bukan** Client Secret `GOCSPX-...`).
- **Email OTP via Gmail SMTP:** Isi `SMTP_HOST=smtp.gmail.com`, `SMTP_PORT=587`, `SMTP_USER=<email-gmail>`, dan `SMTP_PASSWORD=<gmail-app-password-16-karakter>`. Jika `SMTP_USER`/`SMTP_PASSWORD` dikosongkan (atau `DEBUG=true`), kode OTP akan dicetak aman ke console backend agar pengujian lokal tetap berjalan lancar.
- **Jangan pernah commit `backend/.env` ke Git** — berkas ini sudah otomatis diblokir oleh `.gitignore`. Gunakan [backend/.env.example](backend/.env.example) sebagai template.

---

### 🔹 Tab 2: Menjalankan Aplikasi Flutter (Mobile)

#### **Pilihan A: HP Fisik Android via Wireless Debugging (Rekomendasi)**
1. Aktifkan **Opsi Pengembang (Developer Options)** dan **Debugging Nirkabel (Wireless Debugging)** di HP Android pada jaringan Wi-Fi yang sama dengan laptop.
2. Jalankan perintah berikut:
   ```bash
   # Sambungkan ADB ke HP (ganti <IP_HP> dan <PORT_HP>)
   adb connect <IP_HP>:<PORT_HP>

   # Forward port backend laptop ke HP (Wajib untuk baseUrl 127.0.0.1)
   adb reverse tcp:8000 tcp:8000

   # Jalankan aplikasi ke HP
   flutter run -d <IP_HP>:<PORT_HP>
   ```

#### **Pilihan B: HP Fisik Android via Kabel USB**
```bash
adb reverse tcp:8000 tcp:8000
flutter run
```

#### **Pilihan C: Android Emulator**
1. Ubah `baseUrl` di `lib/services/api/api_client.dart` menjadi `http://10.0.2.2:8000/api`.
2. Jalankan `flutter run`.

#### **Pilihan D: Google Chrome / Web**
1. Ubah `baseUrl` di `lib/services/api/api_client.dart` menjadi `http://localhost:8000/api`.
2. Jalankan `flutter run -d chrome`.

---

## ⚙️ Konfigurasi Alamat API (`api_client.dart`)

Alamat backend dikonfigurasi terpusat di [lib/services/api/api_client.dart](lib/services/api/api_client.dart) (dan diekspos kembali oleh Facade `ApiService.baseUrl`):

```dart
class ApiClient {
  // Gunakan 127.0.0.1 jika menggunakan 'adb reverse tcp:8000 tcp:8000'
  static const String baseUrl = 'http://127.0.0.1:8000/api';

  // Gunakan IP LAN laptop jika menghubungkan langsung tanpa adb reverse:
  // static const String baseUrl = 'http://192.168.x.x:8000/api';

  // Gunakan 10.0.2.2 untuk Android Emulator bawaan Android Studio:
  // static const String baseUrl = 'http://10.0.2.2:8000/api';
}
```

---

## 🧪 Pengujian & Build Aplikasi

### Pengujian Otomatis Backend (`pytest`)
```bash
cd backend
./venv/bin/pytest tests/ -v
```
Mencakup **21 automated tests**: registrasi & verifikasi OTP, autentikasi JWT, proteksi brute-force OTP (maks 5x salah), proteksi IDOR & validasi nominal finansial, *self-healing* kategori default, transaksi, transfer & arsip dompet, utang-piutang, tabungan (`test_finchat.py`), serta unit & integration test OCR struk kasir, screenshot M-Banking, struk Token Listrik PLN, dan validasi upload (`test_receipt_ocr.py`).

### Analisis Statis & Build APK Flutter
```bash
# Pastikan 0 issues pada kode Dart/Flutter
flutter analyze

# Build APK rilis ramping per arsitektur (R8/ProGuard aktif)
flutter build apk --release --split-per-abi \
  --dart-define=GOOGLE_WEB_CLIENT_ID=<WEB_CLIENT_ID_ANDA>.apps.googleusercontent.com
```

---

## 👨‍💻 Lisensi & Pembuat

Dibuat untuk keperluan akademik mata kuliah **Pemrograman Mobile**.
