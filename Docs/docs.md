# 📘 Dokumen Master Konsolidasi Revisi BRD & PRD — FinChat v3.0

**Dokumen Acuan:** Konsolidasi menyeluruh seluruh revisi dokumen spesifikasi kebutuhan bisnis (*Business Requirement Document / BRD*) dan spesifikasi produk (*Product Requirement Document / PRD*) aplikasi **FinChat — Sistem Pencatatan Keuangan Personal Modern**, menggabungkan:
1. **Revisi 1 (`Revisi_BRD%PRD.md` — v2.2, 17 November 2026):** Evolusi multi-dompet, pelunasan utang berdompet, tampilan 30+ mata uang global, redesign target tabungan, pengurutan transaksi presisi, dan perizinan Android.
2. **Revisi 2 (`Revisi_Kedua_BRD_PRD.md` — v2.3, 21 November 2026):** Migrasi backend ke FastAPI (Python 3.12), standarisasi kontrak HTTP `201 Created`, akuntansi setoran tabungan murni, kategori netral sistem (`is_neutral`), concurrency locking (`with_for_update`), kebijakan saldo minus & biaya admin transfer, arsip dompet dengan evakuasi saldo, proteksi IDOR, presisi `Decimal`, dan parser teks berbasis aturan (*Rule-Based Text Parser*).
3. **Revisi 3 / Final (v3.0 — 11 Desember 2026):** Verifikasi Email OTP 6 digit & Lupa/Reset Password (Gmail SMTP), Google Sign-In (OAuth 2.0), Ubah Email via OTP & Ubah Kata Sandi, Fitur **Hapus Akun Permanen & Cabut Email** di Android, Scan Struk Belanja & Screenshot M-Banking lokal gratis berbasis **RapidOCR (ONNX Runtime CPU, in-memory)**, hardening keamanan menyeluruh, pembersihan 100% repo Flutter ke Android Mobile, **Landing Page Resmi & Distribusi APK** (`/` & `/download/apk`), **Kebijakan Privasi (UU PDP No. 27/2022) & Ketentuan Layanan**, **Web Admin Maintenance (`/masuk`)** lengkap (Overview & Pembersihan Sampah Server, Manajemen Pengguna, Sinkronisasi 100% Master Kategori Global + Visual Material Icon Picker, Profil & Keamanan Admin via OTP, Audit Log Admin, Log Error Server, Kontrol Mode Pemeliharaan HTTP 503), serta **Isolasi Database Pengujian Otomatis (`conftest.py` + Skill `clean-test-db`)**.

**Tanggal Konsolidasi:** 11 Desember 2026  
**Status Sistem:** Production Ready / Hardened & Verified (**37/37 Pytest Passed**, Isolated Test DB)  
**Kontak Resmi Layanan:** `infodompetkuu@gmail.com`  
**Arsitektur Repositori:**
- **Aplikasi Mobile Android (100% Flutter Mobile):** `lib/` (`minSdk 23 / Android 6.0+`, `compileSdk 35`, `targetSdk 35`, ukuran APK rilis ~21,7 MB)
- **Backend REST API, Landing Page, & Web Admin:** `backend/` (Python 3.12 / FastAPI / SQLAlchemy 2.0 / RapidOCR ONNX / SQLite & MySQL)

---

## 📌 Daftar Isi

1. [Ringkasan Eksekutif & Matriks Evolusi Lengkap (v2.0 → v3.0)](#1-ringkasan-eksekutif--matriks-evolusi-lengkap)
2. [Bagian A — Konsolidasi BRD (Business Requirement Document)](#2-bagian-a--konsolidasi-brd-business-requirement-document)
   - [2.1 Ruang Lingkup Ekosistem & Arsitektur Solusi](#21-ruang-lingkup-ekosistem--arsitektur-solusi)
   - [2.2 Prinsip Privasi Data & Kepatuhan UU PDP](#22-prinsip-privasi-data--kepatuhan-uu-pdp)
   - [2.3 Matriks Persyaratan Fungsional Lengkap (FR-38 s/d FR-75)](#23-matriks-persyaratan-fungsional-lengkap-fr-38-sd-fr-75)
   - [2.4 Kebutuhan Non-Fungsional (NFR: Keamanan, Konkurensi, Performa, Privasi, Pengujian)](#24-kebutuhan-non-fungsional-nfr)
   - [2.5 Standarisasi Kontrak HTTP & Format Error](#25-standarisasi-kontrak-http--format-error)
3. [Bagian B — Konsolidasi PRD (Product Requirement Document)](#3-bagian-b--konsolidasi-prd-product-requirement-document)
   - [3.1 Visi, Identitas Produk, & Segmentasi Pengguna](#31-visi-identitas-produk--segmentasi-pengguna)
   - [3.2 Arsitektur Sistem Terpadu](#32-arsitektur-sistem-terpadu)
   - [3.3 Spesifikasi Fitur Detail & User Flow](#33-spesifikasi-fitur-detail--user-flow)
   - [3.4 Skema Basis Data Lengkap (13 Tabel)](#34-skema-basis-data-lengkap-13-tabel)
   - [3.5 Perizinan Sistem & Kompatibilitas Android](#35-perizinan-sistem--kompatibilitas-android)
   - [3.6 Desain Sistem & Style Guide UI/UX Terpadu](#36-desain-sistem--style-guide-uiux-terpadu)
4. [Bagian C — Katalog Lengkap Endpoint API & Route Web Terverifikasi](#4-bagian-c--katalog-lengkap-endpoint-api--route-web-terverifikasi)
5. [Bagian D — Bukti Pengujian Otomatis (`Pytest`) & Tata Kelola Database Uji](#5-bagian-d--bukti-pengujian-otomatis-pytest--tata-kelola-database-uji)

---

## 1. Ringkasan Eksekutif & Matriks Evolusi Lengkap

Selama tiga fase revisi pengembangan, proyek telah bertransformasi dari rancangan awal aplikasi web keluarga (*DompetKuu v2.0/v2.1*) menjadi ekosistem finansial personal modern terpadu **FinChat v3.0** yang mencakup aplikasi Android ramping, backend REST API FastAPI berkeamanan tinggi, situs distribusi APK resmi, dan panel pemeliharaan administrator berbasis web.

| Komponen / Fitur | Draft Awal (v2.0/v2.1) | Revisi 1 (v2.2) | Revisi 2 (v2.3) | Revisi 3 / Aktual (v3.0 — 11 Des 2026) |
|---|---|---|---|---|
| **Identitas & Platform** | DompetKuu Web Keluarga tunggal (Parent-Child). | Ekosistem Mobile Flutter + Web Laravel. | **FinChat** Mobile Flutter + Backend FastAPI. | **FinChat v3.0**: Repo Flutter 100% fokus Android Mobile + FastAPI melayani REST API, Landing Page (`/`), & Web Admin Maintenance (`/masuk`). |
| **Engine Backend** | Laravel 12 Sanctum. | Laravel 12 Sanctum + MariaDB. | FastAPI (Python 3.12), SQLAlchemy 2.0, SQLite fallback & MySQL. | FastAPI + Middleware **Mode Pemeliharaan (`503`)**, `RapidOCR` warm-up di `lifespan`, SMTP OTP async, Audit Log DB, & Ring Buffer Error Server. |
| **Autentikasi & Akun** | Email & Password standar. | Email, Password, Upload Avatar. | JWT Bearer + Standarisasi `201 Created`. | **Email OTP 6 Digit** (Verifikasi Registrasi, Reset Sandi, Ganti Email), **Google Sign-In (OAuth 2.0)**, Rate Limiting, Brute-Force Lockout 5x, Secure Storage, & **Hapus Akun Permanen (cabut email)** di Android. |
| **Sumber Dana (Dompet)** | Teks `source` sederhana (`cash/bank/emoney`). | Modul `Wallet` multi-rekening + arsip. | Transfer atomik `with_for_update`, biaya admin, saldo minus terkonfirmasi, arsip + evakuasi saldo, `adjust` netral. | Konsisten dengan perbaikan kontrak `POST /api/wallets/{id}/adjust` (`new_balance`) & panduan eksplisit bahwa kustomisasi multi-dompet bersifat **opsional** (tanpa akses mutasi bank otomatis). |
| **Pencatatan Transaksi & Asisten** | Form manual & bot chat dasar. | Sorting kronologis (`date DESC`, `created_at DESC`). | Rule-Based Text Parser (Regex + Keyword Map), kategori netral `is_neutral`, validasi kecocokan tipe. | **FinChat Assistant** (tanpa overclaim AI generatif): Chat Rule-Based Parser + **Scan Struk Belanja & Screenshot M-Banking (`RapidOCR` ONNX lokal, in-memory)** dengan alur 2-Step Draft-Confirm & deteksi otomatis sumber dompet. |
| **Master Kategori** | Daftar kategori statis / duplikat per user. | Kategori kustom dasar. | Kategori netral sistem (`is_neutral`) + proteksi IDOR & self-heal. | **Single Source of Truth**: Kategori global (`created_by IS NULL`) dikelola bebas oleh Admin via **Visual Material Icon Picker** & warna kustom, otomatis sinkron ke semua HP user lama/baru + tampil ikon & warna asli di Flutter. |
| **Utang-Piutang & Tabungan** | Pencatatan & pelunasan dasar. | Pelunasan terhubung dompet + Savings Goals v2 (emoji, quick chips, riwayat deposit). | Row-level locking, proteksi overpayment & limit target, setoran tabungan sebagai alokasi aset murni (bukan Expense). | Stabil, teruji penuh di `test_finchat.py`, terintegrasi dengan penghapusan kaskade saat user menghapus akun permanen. |
| **Mata Uang & Ekspor** | Hanya IDR. | 30+ Mata Uang Global (layer presentasi) + ekspor PDF/Excel. | Presisi backend `Decimal` / `Numeric(15, 2)`. | 30+ Mata Uang + Laporan visual interaktif + Ekspor PDF & Excel (`.xlsx`) langsung di perangkat Android. |
| **Web Distribusi & Privasi** | Tidak ada. | Tidak ada. | Tidak ada. | **Landing Page Resmi (`/`)** dengan tombol **Unduh APK** (`/download/apk`, `/api/app-info`), mockup screenshot asli HP, Panduan Penggunaan sinkron 100% dengan Flutter, serta modal **Kebijakan Privasi (UU PDP No. 27/2022)** & **Ketentuan Layanan**. |
| **Web Admin Maintenance** | Panel admin campuran dengan akses data user. | Web Admin Laravel. | Belum dipisahkan. | **Portal `/masuk`** (redirect `/admin → /masuk`, pop-up blokir non-admin): Overview & Kesehatan Sistem (DB, RapidOCR, SMTP, Storage), Pembersihan OTP/Avatar Yatim, Manajemen Status User (Prinsip Privasi Ketat), Master Kategori Global, **Log & Kontrol Layanan** (Audit Log, Error Log, Mode Maintenance `503`), dan **Profil & Keamanan Admin via OTP**. |
| **Pengujian & Kualitas** | Uji manual. | Uji manual. | 8 tes `pytest`. | **37 tes otomatis `pytest` (100% Passed)** terisolasi penuh di `test_suite.db` via `conftest.py` (auto-hapus) + aturan permanen `clean-test-db` agar database utama tidak pernah tercemar akun dummy. |

---

## 2. Bagian A — Konsolidasi BRD (Business Requirement Document)

### 2.1 Ruang Lingkup Ekosistem & Arsitektur Solusi

#### Ruang Lingkup Masuk (*In-Scope*):
1. **Aplikasi Mobile Android Personal Edition (Flutter — `lib/`):**
   - Manajemen akun personal lengkap (Registrasi OTP, Google Sign-In, Lupa Sandi OTP, Edit Profil & Ganti Email OTP, Ubah Sandi, Foto Profil terkompresi, Hapus Akun Permanen).
   - Pencatatan transaksi pemasukan/pengeluaran (manual, cepat via pesan teks FinChat Assistant, serta Scan Struk Belanja & Screenshot M-Banking via RapidOCR).
   - Manajemen Multi-Dompet opsional (Tunai, Rekening Bank, E-Wallet, Lainnya), transfer antar dompet berbiaya admin & proteksi overdraft, penyesuaian saldo riil, riwayat mutasi lengkap, dan arsip dompet dengan evakuasi saldo otomatis.
   - Manajemen Anggaran Bulanan/Mingguan, Target Tabungan Impian v2 dengan riwayat setoran, serta Pencatatan Utang-Piutang & cicilan bertahap.
   - Laporan visual interaktif, ekspor dokumen PDF & Excel (`.xlsx`), tampilan 30+ mata uang global (layer presentasi tanpa mengubah basis IDR), pengingat lokal harian, Mode Gelap/Terang, dan Panduan Penggunaan terintegrasi.
2. **Backend REST API & Layanan Web Terpadu (FastAPI — `backend/`):**
   - Engine REST API asinkron (Python 3.12 + FastAPI + SQLAlchemy 2.0) dengan strategi *Dual-Database* (MySQL/MariaDB untuk produksi, SQLite lokal sebagai fallback mandiri).
   - Layanan **Landing Page Produk (`GET /`)** dan **Distribusi APK (`GET /api/app-info`, `GET /download/apk`)** langsung dari server backend.
   - Layanan **Web Admin Maintenance (`GET /masuk`, `GET /admin → 302 /masuk`, `/api/admin/*`)** khusus operasional sistem, kesehatan infrastruktur, manajemen status akun, master kategori global, pembersihan sampah server, audit log, log galat server, kontrol mode pemeliharaan, dan profil keamanan admin.

#### Ruang Lingkup Keluar (*Out-of-Scope*):
- FinChat **bukan** layanan pinjaman online (pinjol), kredit, pembayaran, ataupun agregator mutasi rekening bank otomatis.
- FinChat **tidak** menggunakan layanan AI/LLM generatif pihak ketiga (seperti OpenAI/Gemini) untuk memproses teks maupun gambar struk pengguna; seluruh parsing teks menggunakan *Rule-Based Text Parser* lokal dan pembacaan gambar menggunakan `RapidOCR` lokal di server.
- Administrator **tidak** memiliki akses apa pun untuk membaca, mengedit, atau mengekspor data keuangan pribadi pengguna.

---

### 2.2 Prinsip Privasi Data & Kepatuhan UU PDP

Sistem FinChat dirancang dengan mengacu pada **Undang-Undang Nomor 27 Tahun 2022 tentang Pelindungan Data Pribadi (UU PDP)** serta **Google API Services User Data Policy (Limited Use)**:

1. **Pemisahan Akses Admin yang Ketat (*Zero Financial Snooping*):**
   - Admin hanya melihat angka agregat global (`total_users`, `total_transactions`, `total_wallets`) serta metadata operasional akun (`id`, `name`, `email`, `role`, `is_active`, `is_verified`, `has_google`, `created_at`).
   - Admin dilarang keras memiliki endpoint atau antarmuka untuk melihat/mengubah detail transaksi, nominal saldo dompet, anggaran, tabungan, maupun utang-piutang pribadi user. Kolom `password` (*hash*) tidak pernah dikirim pada respons API mana pun.
2. **Pemrosesan Gambar Struk Sementara di Memori (*Zero Disk Storage*):**
   - Foto struk belanja dan screenshot m-banking diproses langsung di memori server (*in-memory bytes*) menggunakan `RapidOCR`, lalu segera dibuang setelah menghasilkan draft JSON pratinjau. Server tidak menyimpan foto struk pengguna secara permanen.
3. **Pengelolaan Foto Profil & Sampah Server:**
   - Mengganti atau menghapus foto profil otomatis menghapus file lama dari disk server. File yatim (*orphan files*) dan token OTP kedaluwarsa/terpakai dibersihkan berkala melalui alat pemeliharaan admin.
4. **Hak Penghapusan Data Permanen (*Right to Erasure*):**
   - Pengguna dapat menghapus akun secara mandiri langsung dari aplikasi Android (**Profil → Hapus Akun Permanen**), yang menghapus seluruh data relasional keuangan, avatar, jejak OTP, serta mencabut alamat email & `google_id` dari daftar pengguna, atau mengajukan permintaan melalui email resmi `infodompetkuu@gmail.com` (respons maks. 3 × 24 jam).

---

### 2.3 Matriks Persyaratan Fungsional Lengkap (`FR-38` s/d `FR-75`)

#### A. Kebutuhan Fungsional Revisi 1 (v2.2 — Multi-Dompet, Multi-Currency, Tabungan, & Perizinan)

| ID | Nama Kebutuhan | Deskripsi & Aturan Bisnis |
|---|---|---|
| **FR-38** | Pelunasan Utang/Piutang Terintegrasi Dompet | Pelunasan utang (`debt`) wajib memilih `wallet_id`, memvalidasi kecukupan saldo dompet, dan memotong saldo secara otomatis dengan kategori netral. Penerimaan piutang (`receivable`) otomatis menambah saldo dompet terpilih. |
| **FR-40** | Manajemen Multi-Dompet (Opsional) | Pengguna dibekali dompet bawaan (`Uang Tunai`) agar langsung bisa mencatat, dan secara opsional dapat menambah dompet baru (`cash`, `bank`, `emoney`, `other`) lengkap dengan saldo awal, warna, dan ikon. |
| **FR-41** | Pelacakan Saldo Riil per Dompet | Saldo berjalan tiap dompet dihitung real-time dengan presisi `Decimal`: $\text{Saldo Awal} + \sum\text{Income} + \sum\text{Transfer Masuk} - \sum\text{Expense} - \sum\text{Transfer Keluar}$. |
| **FR-42** | Arsip Dompet Non-Aktif | Dompet yang tidak lagi dipakai dapat diarsipkan agar tidak muncul pada pilihan transaksi baru tanpa menghapus riwayat pembukuan historisnya. |
| **FR-43** | Konversi Tampilan Mata Uang Global | Pengguna dapat memilih preferensi tampilan dari 30+ mata uang global di Profil (disimpan lokal perangkat). Data database tetap berbasis IDR utuh; konversi hanya di layer presentasi. |
| **FR-44** | Format Angka Internasional Dinamis | Format IDR memakai pemisah ribuan titik dan singkatan `rb`/`jt`/`M`; mata uang asing memakai format desimal internasional, pemisah koma, dan singkatan `K`/`M`/`B`. |
| **FR-45** | Target Tabungan Impian v2 & Riwayat Setoran | Pengelompokan kategori impian (Gadget, Liburan, Kendaraan, Properti, Pendidikan, Menikah, Dana Darurat, Umum), tombol quick deposit (`+50rb`, `+100rb`, `+250rb`, `+500rb`, `Penuhi Target`), filter status, dan riwayat kronologis setoran. |
| **FR-46** | Foto Profil & Manajemen Izin Perangkat | Upload/hapus foto profil (kompresi otomatis + hapus foto lama di server) serta penanganan izin kamera, galeri, dan notifikasi secara aman tanpa crash. |

#### B. Kebutuhan Fungsional Revisi 2 (v2.3 — Standarisasi REST, Akuntansi, & Integritas Data)

| ID | Nama Kebutuhan | Deskripsi & Aturan Bisnis |
|---|---|---|
| **FR-47** | Standarisasi Status HTTP `201 Created` | Setiap endpoint pembuatan entitas (`POST` Register, Dompet, Transfer, Transaksi, Kategori, Utang, Pembayaran Utang, Tabungan, Setoran, Anggaran) wajib mengembalikan `HTTP 201 Created` dan payload standar `{ success, message, data }`. |
| **FR-48** | Logika Akuntansi Setoran Tabungan | Setoran tabungan impian merupakan **alokasi aset murni**, bukan pengeluaran (`Expense`), sehingga tidak mendistorsi laporan laba/rugi bulanan namun mengurangi *Saldo Tersedia*. |
| **FR-49** | Kategori Finansial Netral (`is_neutral`) | Kategori sistem *Penyesuaian Saldo*, *Pembayaran Hutang*, dan *Penerimaan Piutang* diberi flag `is_neutral = True` dan otomatis dikecualikan dari statistik arus kas bulanan, grafik tren, serta batas anggaran. |
| **FR-50** | Transfer Dompet Atomik & Biaya Admin | Transfer antar dompet mendukung biaya admin opsional (`admin_fee`, dicatat sebagai `Expense` kategori *Biaya Admin*) dengan penguncian baris database (`with_for_update()`). |
| **FR-51** | Kebijakan Saldo Minus Terkonfirmasi | Transfer melebihi saldo ditolak default (`HTTP 422`), namun dapat dieksekusi jika pengguna menyetujui dialog konfirmasi eksplisit (`allow_negative: true`) disertai pesan peringatan. |
| **FR-52** | Riwayat Mutasi Dompet Gabungan | Endpoint `/api/wallets/{id}/transactions` menggabungkan seluruh mutasi: `income`, `expense`, `transfer_in`, dan `transfer_out` terurut kronologis (`date DESC`, `created_at DESC`). |
| **FR-53** | Evakuasi Saldo Saat Arsip Dompet | Jika dompet yang akan diarsipkan masih bersaldo $> 0$, sistem mewajibkan pemilihan dompet penampung (`transfer_to_wallet_id`) dan memindahkan sisa saldo secara atomik sebelum mengarsipkan dompet. |
| **FR-54** | Proteksi Overpayment Utang & Limit Tabungan | Sistem menolak pembayaran utang melebihi sisa kewajiban serta menolak setoran tabungan melebihi sisa target; status otomatis berubah menjadi `paid` / `completed` tepat saat lunas. |
| **FR-55** | Validasi Kesesuaian Tipe Kategori & Penyesuaian Saldo | Menolak kategori `income` untuk transaksi `expense` (dan sebaliknya). Penyesuaian saldo riil (`POST /api/wallets/{id}/adjust`) menggunakan payload `new_balance` dan mencatat selisih dengan kategori netral *Penyesuaian Saldo*. |

#### C. Kebutuhan Fungsional Revisi 3 / Final (v3.0 — OTP, Google Sign-In, RapidOCR, Delete Account, Landing Page, & Web Admin)

| ID | Nama Kebutuhan | Deskripsi & Aturan Bisnis |
|---|---|---|
| **FR-56** | Registrasi & Verifikasi Email OTP 6 Digit | Pendaftaran akun manual membuat akun dengan `is_verified = False` dan mengirim OTP 6 digit (berlaku 10 menit, cooldown kirim ulang 60 detik, lockout setelah 5 percobaan salah) via Gmail SMTP (`VerifyEmailPage`). |
| **FR-57** | Lupa & Reset Kata Sandi 2 Langkah (OTP) | Pengguna meminta kode OTP reset ke email terdaftar (`/api/auth/forgot-password`), lalu menetapkan sandi baru (`/api/auth/reset-password`) setelah OTP tervalidasi. |
| **FR-58** | Login & Daftar dengan Google (OAuth 2.0) | Aplikasi Android mengirim Google ID Token ke `POST /api/auth/google`; backend memverifikasi token resmi ke Google, menautkan atau membuat akun terverifikasi otomatis (`has_google = True`), dan menerbitkan JWT. |
| **FR-59** | Ganti Email via OTP & Ubah Kata Sandi di Profil | Perubahan alamat email profil wajib melewati verifikasi OTP 6 digit yang dikirim ke email baru (`/api/auth/me/request-email-change` → `PUT /api/auth/me`). Ubah kata sandi mendukung validasi sandi lama maupun reset via OTP email. |
| **FR-60** | Hapus Akun Permanen & Cabut Email (Android) | Melalui **Profil → Keamanan & Bantuan → Hapus Akun Permanen** (`DELETE /api/auth/me`), pengguna dapat menghapus akun permanen dengan konfirmasi ketik `HAPUS` (+ verifikasi kata sandi bagi non-Google). Seluruh data keuangan, avatar fisik, OTP, dan baris `users` (email & `google_id`) dihapus permanen sehingga email bebas dipakai mendaftar ulang. Akun `admin` dilindungi (`403`). |
| **FR-61** | Scan Struk & Screenshot M-Banking (`RapidOCR`) | Endpoint `POST /api/chat-bot/scan-receipt` memproses gambar JPG/PNG/WEBP (maks. 5 MB, in-memory) menggunakan `RapidOCR(use_cls=False)` menjadi draft transaksi (nominal total, merchant/penerima, rekomendasi kategori, rekomendasi dompet) tanpa menyimpan ke DB sebelum dikonfirmasi pengguna di `ChatReceiptDraftCard`. |
| **FR-62** | Landing Page Resmi & Distribusi APK | Backend melayani halaman produk resmi di `GET /` (tanpa klaim AI generatif, menampilkan screenshot asli aplikasi, spesifikasi APK, segmentasi pengguna, dan Panduan Penggunaan sinkron 100% dengan `GuidePage` Flutter), metadata APK (`GET /api/app-info`), serta unduh langsung (`GET /download/apk` dari `backend/app/static/downloads/` atau redirect `APK_DOWNLOAD_URL`). |
| **FR-63** | Modal Kebijakan Privasi (UU PDP) & Ketentuan Layanan | Footer Landing Page menyediakan modal interaktif berisi teks lengkap Kebijakan Privasi FinChat (Versi 1 · 11 Desember 2026, mengacu UU No. 27/2022) dan Ketentuan Layanan resmi dengan kontak `infodompetkuu@gmail.com`. |
| **FR-64** | Gerbang Portal Web `/masuk` & Blokir Non-Admin | Tautan `Masuk` mengarah ke `GET /masuk` (`GET /admin` redirect `302` ke `/masuk`). Jika akun non-admin login di web, token langsung dicabut/dihapus dan muncul pop-up **"Akses Web Dibatasi"** dengan tombol **Unduh APK Android**. |
| **FR-65** | Seeder Akun Admin Otomatis saat Startup | Saat FastAPI menyala, `seed_default_admin()` otomatis memastikan akun `ADMIN_EMAIL` (default `infodompetkuu@gmail.com`) aktif, terverifikasi, dan ber-role `admin` tanpa menimpa sandi admin yang sudah diubah, serta mendukung migrasi dari akun legacy `admin@finchat.local`. |
| **FR-66** | Dashboard Overview & Kesehatan Infrastruktur Admin | `GET /api/admin/overview` menampilkan statistik agregat pengguna & aktivitas (tanpa data pribadi user), status Database, kesiapan `RapidOCR`, status konfigurasi SMTP, jumlah OTP kedaluwarsa/terpakai, serta jumlah & ukuran file avatar yatim. |
| **FR-67** | Alat Pembersihan Sampah Server | `POST /api/admin/maintenance/cleanup` memungkinkan admin membersihkan OTP kedaluwarsa/`is_used` dan/atau file avatar yatim di disk dengan modal konfirmasi & laporan jumlah record serta KB ruang disk yang dibebaskan. |
| **FR-68** | Manajemen Status Akun Pengguna (Privasi Terjaga) | `GET /api/admin/users` (pencarian nama/email & filter `all/active/inactive/unverified`) dan `PATCH /api/admin/users/{id}/status` untuk verifikasi manual atau blokir/aktifkan akun (mencegah admin menonaktifkan/menurunkan role dirinya sendiri). |
| **FR-69** | Sinkronisasi 100% Master Kategori Global & Visual Icon Picker | Admin bebas menambah, mengedit (nama, tipe, ikon Material via **Visual Icon Picker**, warna), dan menghapus kategori global (`created_by IS NULL`, ditolak ramah jika sedang dipakai transaksi aktif). Seluruh perubahan langsung tampil seragam dengan ikon & warna asli di semua akun mobile (`GET /api/categories` menggabungkan kategori global + kategori pribadi user tanpa duplikasi). |
| **FR-70** | Profil & Keamanan Admin (Nama, Email OTP, Sandi OTP) | Menu **Profil & Keamanan Admin** di `/masuk` mendukung edit nama (`PATCH /api/admin/profile`), ganti email terverifikasi OTP 6 digit dengan cooldown 60 detik & refresh JWT (`POST /api/admin/profile/request-email-change` & `confirm-email-change`), serta ganti kata sandi berbasis OTP email (`/api/auth/forgot-password` & `/api/auth/reset-password`). |
| **FR-71** | Audit Log Aktivitas Admin (`admin_audit_logs`) | Setiap aksi penting admin (`LOGIN_ADMIN`, `UPDATE_USER_STATUS`, `CREATE_CATEGORY`, `UPDATE_CATEGORY`, `DELETE_CATEGORY`, `CLEANUP_SYSTEM`, `TOGGLE_MAINTENANCE`, `UPDATE_PROFILE`, `CHANGE_EMAIL`) dicatat otomatis ke tabel `admin_audit_logs` dan ditampilkan di `GET /api/admin/logs` (50 terbaru). |
| **FR-72** | Log Error Server In-Memory (`error_logs`) | Ring buffer memori (`deque(maxlen=100)`) menangkap galat HTTP `500`, kegagalan `SMTP`, dan kegagalan `RapidOCR` beserta timestamp dan endpoint dengan sanitasi otomatis (`[REDACTED]`) agar password/token/OTP tidak pernah tercatat. |
| **FR-73** | Kontrol Mode Pemeliharaan (`Maintenance Mode`) | Pengaturan `maintenance_mode` & pesan kustom disimpan di tabel `app_settings` (`GET/PATCH /api/admin/settings`). Saat aktif, middleware mengembalikan `HTTP 503 Service Unavailable` pada endpoint API mobile sementara `/`, `/masuk`, `/admin`, `/download/apk`, `/api/app-info`, `/api/auth/login`, `/api/auth/me`, dan `/api/admin/*` tetap terbuka bagi admin. |

---

### 2.4 Kebutuhan Non-Fungsional (NFR)

- **NFR-SEC-01 (Proteksi IDOR Menyeluruh):** Seluruh operasi CRUD transaksi, dompet, kategori pribadi, utang, tabungan, dan anggaran wajib memeriksa kepemilikan `user_id == current_user.id`.
- **NFR-SEC-02 (Proteksi Brute-Force & Rate Limiting):** Pembatasan percobaan login (lockout 15 menit setelah 5 gagal), pembatasan registrasi per IP, cooldown kirim ulang OTP 60 detik, dan pembatalan OTP otomatis setelah 5 percobaan salah.
- **NFR-SEC-03 (Enkripsi Sesi & Kredensial):** Kata sandi di-hash satu arah dengan `bcrypt`; token JWT disimpan di `flutter_secure_storage` (Android Keystore) pada mobile dan `sessionStorage` pada Web Admin; pencabutan token aktif (`revoke_token`) saat logout atau hapus akun; penolakan startup produksi jika `SECRET_KEY` kosong/default.
- **NFR-SEC-04 (Otorisasi Ketat Admin & Sanitasi Log):** Seluruh `/api/admin/*` dilindungi dependency `get_current_admin_user` (`HTTP 403` untuk non-admin). Error validasi `422` dan ring buffer error server menyensor input sensitif (password, token, OTP).
- **NFR-CONC-01 (Atomisitas Transaksi):** Transfer dompet, pelunasan utang, arsip dompet, dan setoran tabungan menggunakan `SELECT ... FOR UPDATE` dalam satu transaksi DB.
- **NFR-DATA-01 (Presisi Finansial):** Kalkulasi saldo menggunakan `Decimal` dan kolom database `Numeric(15, 2)` tanpa galat floating-point.
- **NFR-PERF-01 (Ringan untuk Android 6.0+ / API 23):** Ukuran APK rilis ramping (~21,7 MB dengan ProGuard/R8 & pembersihan kode web dari repo Flutter), seluruh inferensi OCR berjalan di server (~0,5–1 detik dengan preload warm-up), kompresi gambar upload (`960×1280`, kualitas 75%), dan modularisasi widget (`ValueNotifier` + `RepaintBoundary`).
- **NFR-TEST-01 (Isolasi Pengujian Otomatis):** Seluruh `pytest` wajib berjalan pada SQLite sementara (`backend/test_suite.db`) melalui `backend/tests/conftest.py` dan terhapus otomatis saat selesai agar database utama tidak pernah tercemar akun dummy.

---

### 2.5 Standarisasi Kontrak HTTP & Format Error

- **Sukses Pembuatan Data (`HTTP 201 Created`):**
  ```json
  { "success": true, "message": "Transaksi berhasil disimpan", "data": { "...": "..." } }
  ```
- **Sukses Operasi / Query (`HTTP 200 OK`):**
  ```json
  { "success": true, "message": "...", "data": { "...": "..." } }
  ```
- **Error Validasi / Aturan Bisnis (`HTTP 422 Unprocessable Entity`):**
  ```json
  { "success": false, "message": "Saldo tidak cukup untuk transfer...", "data": null }
  ```
- **Mode Pemeliharaan Aktif (`HTTP 503 Service Unavailable` pada API mobile):**
  ```json
  {
    "success": false,
    "detail": "Sistem FinChat sedang dalam pemeliharaan berkala. Silakan coba beberapa saat lagi.",
    "message": "Sistem FinChat sedang dalam pemeliharaan berkala. Silakan coba beberapa saat lagi.",
    "data": { "maintenance_mode": true }
  }
  ```

---

## 3. Bagian B — Konsolidasi PRD (Product Requirement Document)

### 3.1 Visi, Identitas Produk, & Segmentasi Pengguna

- **Slogan Resmi:** *"Catat Keuangan Tanpa Ribet, Pantau Arus Kas Setiap Hari."*
- **Definisi Produk:** FinChat adalah aplikasi pencatatan keuangan personal untuk Android yang membantu pengguna mengelola pemasukan, pengeluaran, multi-dompet (Tunai, Bank, E-Wallet), anggaran bulanan, target tabungan, dan cicilan utang-piutang — cukup ketik pesan singkat pada **FinChat Assistant** atau pindai foto struk belanja/m-banking secara otomatis (*RapidOCR lokal*, tanpa klaim AI generatif pihak ketiga).
- **Segmentasi Pengguna Utama:**
  1. **Mahasiswa & Anak Kos:** Mengatur uang saku bulanan, batas anggaran makan/transport, dan mencatat patungan/utang-piutang teman.
  2. **Pekerja & Freelancer:** Memisahkan sumber dana gaji, rekening bank, e-wallet, memantau target dana darurat, dan mengekspor laporan PDF/Excel.
  3. **Keuangan Pribadi & Rumah Tangga:** Mengawasi pengeluaran rutin bulanan, tagihan utilitas (PLN/WiFi/PDAM), serta target tabungan jangka panjang.

---

### 3.2 Arsitektur Sistem Terpadu

```mermaid
flowchart LR
    subgraph Client["Klien Pengguna & Administrator"]
        Mobile["Aplikasi Android (Flutter)\nAndroid 6.0+ (API 23)\nSecureStorage • PDF/Excel • Google Sign-In"]
        WebUser["Pengunjung Web\nLanding Page (/) & Unduh APK"]
        WebAdmin["Administrator Web\nPortal /masuk (Tailwind + Alpine.js)"]
    end

    subgraph Backend["FastAPI Backend Engine (Python 3.12)"]
        MW["Maintenance Mode Middleware\n(HTTP 503 untuk API Mobile saat aktif)"]
        Routers["REST Routers (/api/*)\nJWT • Rate Limiter • Role Guard 403"]
        Assist["FinChat Assistant\nRule-Based Parser + RapidOCR (RAM)"]
        Notify["Email Service (Gmail SMTP OTP)\n& System Monitor (Audit + Error Buffer)"]
        Static["Static Web & Downloads\nindex.html • admin.html • *.apk"]
        MW --> Routers
        Routers --> Assist
        Routers --> Notify
    end

    DB[("SQLAlchemy 2.0 ORM\nSQLite Lokal / MySQL / MariaDB\n13 Tabel Terstruktur")]

    Mobile -- "HTTPS/HTTP JSON & Multipart" --> MW
    WebUser -- "GET /, /api/app-info, /download/apk" --> Static
    WebAdmin -- "GET /masuk, /api/admin/*" --> Routers
    Routers --> DB
```

---

### 3.3 Spesifikasi Fitur Detail & User Flow

#### A. Alur Autentikasi & Keamanan Akun Mobile
1. **Registrasi & Verifikasi OTP:** Input nama, email, sandi → `POST /api/auth/register` (`201`) → kirim OTP 6 digit ke email → `VerifyEmailPage` → `POST /api/auth/verify-email` (`200`, terbit JWT & auto-buat dompet bawaan *Uang Tunai*).
2. **Google Sign-In:** 1-tap pilih akun Google → `POST /api/auth/google` → verifikasi ID Token Google → akun terverifikasi otomatis & langsung masuk Beranda.
3. **Lupa Kata Sandi:** `POST /api/auth/forgot-password` (kirim OTP 6 digit) → `POST /api/auth/reset-password` (verifikasi OTP + sandi baru).
4. **Hapus Akun Permanen:** **Profil → Hapus Akun Permanen** → `DeleteAccountSheet` menampilkan ringkasan data yang akan dihapus → input kata sandi (untuk akun non-Google; disembunyikan otomatis bagi akun Google) + ketik `HAPUS` → `DELETE /api/auth/me` → hapus seluruh data relasional, file avatar, OTP, dan baris `users` → putus sesi Google & hapus token lokal → kembali ke `LoginPage`.

#### B. Alur Scan Struk & Screenshot M-Banking (`RapidOCR` — 2-Step Draft-Confirm)
```mermaid
sequenceDiagram
    autonumber
    actor User as Pengguna
    participant App as FinChat Assistant (Flutter)
    participant API as FastAPI /api/chat-bot/scan-receipt
    participant OCR as RapidOCR (In-Memory RAM)
    participant TX as FastAPI /api/transactions

    User->>App: Pilih ikon Scan (Kamera / Galeri)
    App->>App: Kompresi gambar (960x1280, q=75)
    App->>API: Multipart POST gambar (Bearer JWT)
    API->>OCR: Validasi <=5MB & magic bytes -> EXIF transpose -> RapidOCR(use_cls=False)
    OCR-->>API: Draft JSON (nominal, merchant, kategori, suggested_wallet_id)
    API-->>App: 200 OK (Gambar dibuang dari RAM, belum disimpan ke DB)
    App-->>User: Tampilkan ChatReceiptDraftCard (koreksi & pilih dompet 1-tap)
    User->>App: Konfirmasi "Simpan"
    App->>TX: POST /api/transactions
    TX-->>App: 201 Created (Saldo dompet terbarui)
```

#### C. Alur Multi-Dompet, Transfer Atomik, Saldo Minus, & Arsip
- **Opsional & Fleksibel:** Akun baru otomatis memiliki dompet bawaan agar langsung bisa dipakai; pengguna bebas menambah dompet lain, menyesuaikan saldo nyata (`POST /api/wallets/{id}/adjust` dengan payload `new_balance`), dan mentransfer dana antar dompet.
- **Transfer & Saldo Minus:** `POST /api/wallets/transfer` mengunci dompet (`with_for_update`), mencatat biaya admin terpisah jika ada, dan jika saldo tidak mencukupi mengembalikan `422` sehingga Flutter memunculkan `AlertDialog` konfirmasi *"Ya, Izinkan Minus"* (`allow_negative: true`).
- **Arsip Dompet:** Jika dompet masih memiliki saldo $> 0$, sistem mewajibkan `transfer_to_wallet_id` untuk memindahkan sisa saldo secara atomik sebelum menandai `is_archived = True`.

#### D. Aturan Akuntansi Saldo & Kategori Netral
- **Saldo Bersih Kas:** $\text{Saldo Kas} = \sum \text{Income (Non-Netral)} - \sum \text{Expense (Non-Netral)}$
- **Saldo Tersedia (*Available Balance*):** $\max(0,\; \text{Saldo Kas} - \sum \text{Utang Belum Lunas} - \sum \text{Alokasi Tabungan Aktif})$
- **Filter Netral:** Seluruh analitik arus kas bulanan, grafik tren, dan realisasi anggaran menyaring `categories.is_neutral = FALSE OR categories.is_neutral IS NULL`.

#### E. Web Admin Maintenance (`/masuk` — 5 Menu Operasional)
1. **Overview & System Maintenance:** 4 kartu metrik agregat, kartu status kesehatan (Database, RapidOCR ONNX, SMTP Email, Storage Upload), serta alat pembersihan OTP kedaluwarsa & file avatar yatim dengan modal konfirmasi & toast real-time.
2. **Manajemen Pengguna:** Pencarian nama/email, tab filter (`Semua`, `Aktif`, `Nonaktif`, `Belum Verifikasi`), badge metode login (`Google`/`Email`), tombol cepat **Verifikasi Manual** & **Blokir/Aktifkan** (tanpa akses data keuangan pribadi).
3. **Master Kategori Global:** Layout 2 kolom dengan **Visual Material Icon Picker** (grid ikon bergambar asli + pratinjau langsung), pemilih warna, dan daftar kategori Pemasukan/Pengeluaran yang menjadi *single source of truth* untuk seluruh aplikasi Android.
4. **Log & Kontrol Layanan:** Saklar **Mode Pemeliharaan** (toggle + modal konfirmasi + pesan kustom HTTP `503`), tab **Riwayat Aktivitas Admin (Audit Log)** dengan badge warna per aksi, dan tab **Log Error Server (API/SMTP/OCR)** dengan tombol **Refresh Log**.
5. **Profil & Keamanan Admin:** 3 kartu terpisah untuk ubah nama tampilan, ganti alamat email aktif melalui OTP 6 digit (countdown 60 detik), dan ubah kata sandi melalui OTP email admin.

---

### 3.4 Skema Basis Data Lengkap (13 Tabel)

| No | Nama Tabel | Model SQLAlchemy | Fungsi Utama |
|---:|---|---|---|
| 1 | `users` | `User` | Identitas akun, `email` (unik), `password` (bcrypt), `google_id`, `role`, `is_active`, `is_verified`, `avatar_url`. |
| 2 | `wallets` | `Wallet` | Multi-dompet user (`cash`, `bank`, `emoney`, `other`), `initial_balance`, `icon`, `color`, `is_archived`. |
| 3 | `wallet_transfers` | `WalletTransfer` | Riwayat transfer antar dompet (`from_wallet_id`, `to_wallet_id`, `amount`, `notes`, `date`). |
| 4 | `categories` | `Category` | Master kategori global (`created_by IS NULL`) & pribadi (`created_by = user_id`), `type`, `icon`, `color`, `is_neutral`, `is_active`. |
| 5 | `incomes` | `Income` | Catatan pemasukan terhubung ke `user_id`, `category_id`, `wallet_id`, dan opsional `debt_id`. |
| 6 | `expenses` | `Expense` | Catatan pengeluaran terhubung ke `user_id`, `category_id`, `wallet_id`, dan opsional `debt_id`. |
| 7 | `debts` | `Debt` | Catatan utang (`debt`) & piutang (`receivable`), jatuh tempo, dan status (`unpaid`/`paid`). |
| 8 | `savings` | `Saving` | Target tabungan impian (`name`, `category`, `target_amount`, `current_amount`, `target_date`, `status`). |
| 9 | `saving_deposits` | `SavingDeposit` | Riwayat setoran bertahap per target tabungan terhubung ke `wallet_id`. |
| 10 | `budgets` | `Budget` | Batas anggaran pengeluaran bulanan/mingguan per kategori non-netral. |
| 11 | `email_otps` | `EmailOTP` | Kode OTP 6 digit sementara (`register_verify`, `reset_password`, `change_email`), masa berlaku, `is_used`, `failed_attempts`. |
| 12 | `admin_audit_logs` | `AdminAuditLog` | Jejak audit aktivitas administrator (`admin_email`, `action`, `target`, `detail`, `created_at`). |
| 13 | `app_settings` | `AppSetting` | Pengaturan global key-value (`maintenance_mode`, `maintenance_message`, `updated_at`). |

---

### 3.5 Perizinan Sistem & Kompatibilitas Android

- **Konfigurasi SDK Android:**
  - `minSdk`: **23** (**Android 6.0 Marshmallow+**)
  - `compileSdk`: **35** (Android 15 Compatibility)
  - `targetSdk`: **35**
  - Ukuran rilis APK: **~21,7 MB** (ProGuard/R8 minify aktif, repo Flutter 100% fokus Android Mobile tanpa kode Flutter Web Admin).
- **Izin Runtime (`AndroidManifest.xml` & `PermissionService`):**
  1. `CAMERA`: Mengambil foto struk belanja & foto profil.
  2. `READ_MEDIA_IMAGES` (Android 13+) & `READ_EXTERNAL_STORAGE` (`maxSdkVersion="32"`): Memilih screenshot m-banking & foto profil dari galeri.
  3. `POST_NOTIFICATIONS` (Android 13+): Pengingat pencatatan harian & peringatan anggaran/utang.
  - Penanganan *permanently denied* secara elegan menuju *App Settings* tanpa crash.

---

### 3.6 Desain Sistem & Style Guide UI/UX Terpadu

Identitas visual disamakan 100% antara aplikasi Android (`lib/constants/app_colors.dart`), Landing Page (`/`), dan Web Admin (`/masuk`):

| Token Desain | Kode Hex | Penggunaan Antarmuka |
|---|---|---|
| **Primary Brand Indigo** | `#4F46E5` | Tombol aksi utama, tab aktif, progress bar, aksen brand. |
| **FinChat Official Purple** | `#7417F6` | Gradien ikon & tombol utama CTA FinChat (`#4F46E5 → #7417F6`). |
| **Balance Hero Gradient** | `#1E1B4B → #312E81` | Kartu saldo Beranda, summary Tabungan, dan aksen hero. |
| **Success / Income** | `#10B981` | Pemasukan, status Aktif/Lunas/Terverifikasi, layanan Normal Operasional. |
| **Danger / Expense** | `#EF4444` | Pengeluaran, status Nonaktif/Bahaya, tombol Hapus Akun / Blokir, error log. |
| **Warning / Alert** | `#F59E0B` | Peringatan anggaran > 80%, saldo minus, Mode Pemeliharaan Aktif. |
| **Light Surface / Bg** | `#FFFFFF` / `#F8FAFC` | Kartu & latar belakang Mode Terang (`Slate-50`, border `#E2E8F0`). |
| **Dark Surface / Bg** | `#1E293B` / `#0F172A` | Kartu & latar belakang Mode Gelap (`Slate-800`/`900`, border `#334155`). |
| **Tipografi & Ikon** | `Plus Jakarta Sans` / `Inter` & `Material Icons` | Konsisten pada aplikasi mobile, Landing Page, dan Web Admin. |

---

## 4. Bagian C — Katalog Lengkap Endpoint API & Route Web Terverifikasi

### 4.1 Route Web Publik & Distribusi APK
| Method | Route | Keterangan |
|:---:|---|---|
| `GET` | `/` | Landing Page resmi FinChat (`backend/app/static/index.html`) |
| `GET` | `/masuk` | Portal Login & Dashboard Web Admin Maintenance (`backend/app/static/admin.html`) |
| `GET` | `/admin` | Redirect `302` ke `/masuk` |
| `GET` | `/api/app-info` | Metadata APK (`available`, `filename`, `size_mb`, `version`, `min_android`, `download_url`) |
| `GET` | `/download/apk` | Unduh langsung file `.apk` terbaru di `static/downloads/` atau redirect `APK_DOWNLOAD_URL` |

### 4.2 Autentikasi & Profil Pengguna (`/api/auth/*`)
| Method | Endpoint | Status | Keterangan |
|:---:|---|:---:|---|
| `POST` | `/api/auth/register` | `201` | Daftar akun baru + kirim OTP verifikasi 6 digit via SMTP |
| `POST` | `/api/auth/verify-email` | `200` | Verifikasi OTP pendaftaran & terbitkan JWT |
| `POST` | `/api/auth/resend-otp` | `200` | Kirim ulang OTP (cooldown 60 detik) |
| `POST` | `/api/auth/login` | `200` | Login email/password (JWT + rate limiter + audit log jika admin) |
| `POST` | `/api/auth/google` | `200` | Login/Daftar via Google OAuth 2.0 ID Token |
| `POST` | `/api/auth/forgot-password` | `200` | Kirim OTP 6 digit reset kata sandi ke email terdaftar |
| `POST` | `/api/auth/reset-password` | `200` | Verifikasi OTP & simpan kata sandi baru |
| `GET` | `/api/auth/me` | `200` | Ambil profil pengguna aktif (termasuk `is_verified` & `has_google`) |
| `POST` | `/api/auth/me/request-email-change` | `200` | Kirim OTP 6 digit konfirmasi ganti email ke alamat baru |
| `PUT` | `/api/auth/me` | `200` | Perbarui nama, email (wajib OTP), atau sandi |
| `POST` | `/api/auth/change-password` | `200` | Ubah kata sandi dengan validasi kata sandi lama |
| `POST` | `/api/auth/me/avatar` | `200` | Upload foto profil (validasi ekstensi/magic bytes/ukuran + hapus foto lama) |
| `DELETE` | `/api/auth/me/avatar` | `200` | Hapus foto profil & file fisik di disk |
| `DELETE` | `/api/auth/me` | `200` | **Hapus akun permanen**, seluruh data relasional, avatar, OTP, & cabut email |
| `POST` | `/api/auth/logout` | `200` | Logout & cabut token JWT aktif (`revoke_token`) |

### 4.3 Modul Keuangan Mobile (`/api/*`)
| Modul | Method | Endpoint | Status | Keterangan |
|---|:---:|---|:---:|---|
| **Dashboard** | `GET` | `/api/dashboard/stats` | `200` | Ringkasan saldo, arus kas non-netral, & Saldo Tersedia |
| | `GET` | `/api/dashboard/chart` | `200` | Grafik arus kas 6 bulan terakhir (terfilter non-netral) |
| **Dompet** | `GET` / `POST` | `/api/wallets` | `200`/`201` | Daftar dompet & saldo real-time / buat dompet baru |
| | `GET` / `PUT` / `DELETE` | `/api/wallets/{id}` | `200` | Detail, ubah, & hapus dompet |
| | `POST` | `/api/wallets/transfer` | `201` | Transfer atomik (`with_for_update`), biaya admin, & `allow_negative` |
| | `POST` | `/api/wallets/{id}/adjust` | `200` | Penyesuaian saldo riil (`new_balance`) berkategori netral |
| | `POST` | `/api/wallets/{id}/archive` | `200` | Arsip dompet + transfer otomatis sisa saldo |
| | `GET` | `/api/wallets/{id}/transactions` | `200` | Mutasi lengkap (`income`, `expense`, `transfer_in`, `transfer_out`) |
| **Transaksi** | `GET` / `POST` | `/api/transactions` | `200`/`201` | Daftar kronologis berfilter / catat transaksi (validasi tipe kategori) |
| | `GET` / `PUT` / `DELETE` | `/api/transactions/{id}` | `200` | Detail, edit (cek IDOR & arsip), & hapus transaksi |
| **Kategori** | `GET` / `POST` | `/api/categories` | `200`/`201` | Gabungan kategori global Admin + pribadi user / tambah kategori pribadi |
| | `PUT` / `DELETE` | `/api/categories/{id}` | `200` | Ubah / hapus kategori pribadi user (IDOR protected) |
| **Utang** | `GET` / `POST` | `/api/debts` | `200`/`201` | Daftar & tambah catatan utang/piutang |
| | `POST` | `/api/debts/{id}/pay` | `201` | Bayar cicilan atomik berdompet, anti-overpayment, kategori netral |
| | `DELETE` | `/api/debts/{id}` | `200` | Hapus catatan utang/piutang |
| **Tabungan** | `GET` / `POST` | `/api/savings` | `200`/`201` | Daftar & buat target tabungan impian |
| | `GET` / `POST` | `/api/savings/{id}/deposits` | `200`/`201` | Riwayat & setor tabungan (alokasi aset murni, proteksi limit target) |
| | `DELETE` | `/api/savings/{id}` | `200` | Hapus target tabungan |
| **Anggaran** | `GET` / `POST` | `/api/budgets` | `200`/`201` | Daftar realisasi & tetapkan batas anggaran (tolak kategori netral) |
| | `PUT` / `DELETE` | `/api/budgets/{id}` | `200` | Ubah / hapus anggaran |
| **Asisten & OCR** | `POST` | `/api/chat-bot/parse-and-save` | `200` | Rule-Based Text Parser (Regex nominal & kamus kata kunci) |
| | `POST` | `/api/chat-bot/scan-receipt` | `200` | Scan struk & screenshot m-banking (`RapidOCR` in-memory → draft JSON) |
| **Laporan** | `GET` | `/api/reports/summary` | `200` | Ringkasan arus kas, rasio kesehatan finansial, & komposisi kategori |

### 4.4 Web Admin Maintenance (`/api/admin/*` — Wajib `role == "admin"`, `403` Non-Admin)
| Method | Endpoint | Status | Keterangan |
|:---:|---|:---:|---|
| `GET` | `/api/admin/overview` | `200` | Statistik agregat & kesehatan infrastruktur (DB, RapidOCR, SMTP, Storage, Maintenance) |
| `GET` | `/api/admin/users` | `200` | Daftar akun (`search`, filter `status`), tanpa `password` & tanpa data finansial |
| `PATCH` | `/api/admin/users/{id}/status` | `200` | Ubah `is_active` / `is_verified` (cegah blokir diri sendiri + catat audit log) |
| `GET` / `POST` | `/api/admin/categories` | `200`/`201` | Kelola master kategori global (`created_by IS NULL`) + audit log |
| `PUT` / `DELETE` | `/api/admin/categories/{id}` | `200` | Edit / hapus kategori global (lindungi yang dipakai transaksi + audit log) |
| `POST` | `/api/admin/maintenance/cleanup` | `200` | Bersihkan OTP kedaluwarsa/terpakai & file avatar yatim + audit log |
| `GET` | `/api/admin/logs` | `200` | 50 riwayat aktivitas admin (`audit_logs`) & 50 log error server (`error_logs`) |
| `GET` / `PATCH` | `/api/admin/settings` | `200` | Baca & ubah `maintenance_mode` serta pesan pemeliharaan + audit log |
| `PATCH` | `/api/admin/profile` | `200` | Edit nama tampilan admin aktif + audit log |
| `POST` | `/api/admin/profile/request-email-change` | `200` | Kirim OTP 6 digit ganti email admin (cooldown 60 detik) |
| `POST` | `/api/admin/profile/confirm-email-change` | `200` | Verifikasi OTP ganti email admin, terbitkan JWT baru, + audit log |

---

## 5. Bagian D — Bukti Pengujian Otomatis (`Pytest`) & Tata Kelola Database Uji

Seluruh modul backend telah terverifikasi secara otomatis melalui 4 berkas pengujian di `backend/tests/` dengan **isolasi penuh database sementara (`backend/test_suite.db`)** melalui `backend/tests/conftest.py` dan kebijakan permanen `.agent/skills/clean-test-db/SKILL.md`:

- **Hasil Eksekusi Terakhir (`cd backend && ./venv/bin/pytest -v`):** **`37 passed, 0 failed`**
  1. `tests/test_admin.py` (**9 passed**): Redirect `/admin → /masuk`, proteksi `401`/`403` seluruh endpoint admin, overview & manajemen status user, CRUD master kategori global & sinkronisasi, pembersihan OTP/avatar yatim, profil admin (nama, email OTP, sandi OTP), seeder admin default, audit log + sanitasi error log, serta mode pemeliharaan (`503` pada 11 endpoint mobile sementara admin & landing page tetap aktif).
  2. `tests/test_finchat.py` (**13 passed**): Registrasi `201` + verifikasi OTP, login & JWT, multi-dompet `201`, transaksi `201` & validasi tipe kategori, transfer atomik + saldo minus, pelunasan utang + anti-overpayment, tabungan + proteksi limit, arsip dompet + evakuasi saldo, lockout brute-force OTP 5x, proteksi IDOR & validasi nominal, self-heal kategori default, ganti email OTP & ganti sandi (2 mode), serta **hapus akun permanen (`DELETE /api/auth/me`) + pencabutan email & pendaftaran ulang**.
  3. `tests/test_receipt_ocr.py` (**10 passed**): Pengelompokan bounding box, parsing struk kertas (abaikan tunai/kembali/diskon/PPN), parsing screenshot m-banking BCA & deteksi dompet, struk debit `kembali 0`, struk token PLN Indomaret tunai, fallback nominal, validasi file/error, serta pengujian endpoint `/api/chat-bot/scan-receipt` & aliasnya (tanpa menulis ke DB).
  4. `tests/test_web_and_apk.py` (**5 passed**): Penyajian Landing Page `/`, aset ikon launcher resmi, `/api/app-info` & `/download/apk` saat APK belum tersedia, penyajian APK lokal terbaru, dan redirect URL APK eksternal.
- **Jaminan Kebersihan Database Utama:** Setelah `pytest` selesai, `backend/test_suite.db` otomatis terhapus dan jumlah akun pada database utama (`backend/dompetkuu.db`) tidak bertambah satu pun.

---
*Dokumen master ini menyatukan seluruh riwayat revisi BRD & PRD (`Revisi_BRD%PRD.md` v2.2, `Revisi_Kedua_BRD_PRD.md` v2.3, serta seluruh pengembangan v3.0 hingga 11 Desember 2026) sebagai acuan tunggal resmi dokumentasi FinChat.*
