import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/app_colors.dart';

class GuidePage extends StatelessWidget {
  const GuidePage({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.bgDark : AppColors.bgLight;
    final cardColor = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final borderColor = isDark ? AppColors.borderDark : AppColors.borderLight;
    final primaryText =
        isDark ? AppColors.textDarkPrimary : AppColors.textPrimary;
    final secondaryText =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Panduan Penggunaan',
          style: TextStyle(
            color: primaryText,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        iconTheme: IconThemeData(color: primaryText),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          _buildHeroCard(),
          const SizedBox(height: 22),
          _buildSectionLabel('MULAI CEPAT (3 LANGKAH)', secondaryText),
          const SizedBox(height: 10),
          _buildQuickStartCard(
            cardColor: cardColor,
            borderColor: borderColor,
            primaryText: primaryText,
            secondaryText: secondaryText,
            isDark: isDark,
          ),
          const SizedBox(height: 24),
          _buildSectionLabel('PANDUAN FITUR FINCHAT', secondaryText),
          const SizedBox(height: 10),
          _GuideAccordionCard(
            icon: Icons.smart_toy_outlined,
            iconColor: const Color(0xFF5B4DFF),
            title: 'Chat Bot & Scan Struk',
            subtitle: 'Catat transaksi cukup dengan ketik atau foto struk',
            isDark: isDark,
            cardColor: cardColor,
            borderColor: borderColor,
            primaryText: primaryText,
            secondaryText: secondaryText,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _GuideSubHeading(
                  text: '1. Catat Cepat Lewat Chat',
                  color: primaryText,
                ),
                const SizedBox(height: 6),
                Text(
                  'Buka menu Chat Bot lalu ketik pengeluaran atau pemasukan dengan bahasa sehari-hari. Bot akan otomatis mendeteksi nominal, kategori, dan dompet.',
                  style: TextStyle(
                    color: secondaryText,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 10),
                _PromptExampleBox(
                  isDark: isDark,
                  examples: const [
                    ('Kopi 20k', 'Pengeluaran cepat'),
                    ('Makan siang 35rb pakai Gopay', 'Sebutkan dompet'),
                    ('Gaji 5jt masuk BCA', 'Catat pemasukan'),
                    ('Beli bensin 50rb', 'Kategori otomatis'),
                  ],
                ),
                const SizedBox(height: 14),
                _GuideSubHeading(
                  text: '2. Scan Struk / Screenshot M-Banking',
                  color: primaryText,
                ),
                const SizedBox(height: 6),
                _BulletList(
                  color: secondaryText,
                  items: const [
                    'Ketuk ikon scanner di sebelah kiri kotak input chat.',
                    'Pilih Ambil Foto Struk (Kamera) atau Pilih dari Galeri (termasuk screenshot bukti transfer m-banking/QRIS).',
                    'Bot akan membaca isi struk dan menampilkan draf transaksi.',
                    'Periksa nominal, kategori, serta dompet, lalu tekan Simpan.',
                  ],
                ),
                const SizedBox(height: 10),
                _InfoTipBox(
                  isDark: isDark,
                  text:
                      'Draf hasil scan tidak langsung mengubah saldo sampai kamu menekan tombol Simpan.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _GuideAccordionCard(
            icon: Icons.account_balance_wallet_outlined,
            iconColor: AppColors.primaryBrand,
            title: 'Dompet, Transfer & Mata Uang (Opsional)',
            subtitle:
                'Pisahkan sumber dana dan sesuaikan saldo riil sesuai kebutuhan Anda',
            isDark: isDark,
            cardColor: cardColor,
            borderColor: borderColor,
            primaryText: primaryText,
            secondaryText: secondaryText,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BulletList(
                  color: secondaryText,
                  items: const [
                    'Langsung Pakai atau Kustomisasi (Opsional): Akun Anda sudah dibekali dompet bawaan sehingga dapat langsung digunakan mencatat transaksi. Jika ingin pencatatan lebih terperinci, Anda dapat menambahkan sumber dana lain (Tunai, Bank, E-Wallet) maupun melakukan Penyesuaian Saldo agar selaras dengan kondisi uang riil Anda.',
                    'Kelola Dompet & Transfer: Buka Profil → Sumber Dana / Dompet (atau menu Dompet di Beranda) untuk menambah dompet baru, menyesuaikan saldo nyata, serta memindahkan dana lewat fitur Transfer Antar Dompet (termasuk pencatatan biaya admin jika ada).',
                    'Sinkronisasi Saldo Otomatis: Setiap transaksi yang dicatat akan otomatis menambah atau mengurangi saldo pada dompet yang dipilih.',
                    'Preferensi Mata Uang: Ubah tampilan mata uang di Profil → Mata Uang (Multi-Currency) jika ingin menampilkan nominal dalam format mata uang lain.',
                  ],
                ),
                const SizedBox(height: 10),
                _InfoTipBox(
                  isDark: isDark,
                  text:
                      'FinChat tidak meminta akses mutasi rekening bank secara otomatis—seluruh pencatatan dan penyesuaian saldo berada sepenuhnya di bawah kendali Anda.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _GuideAccordionCard(
            icon: Icons.receipt_long_outlined,
            iconColor: const Color(0xFF0EA5E9),
            title: 'Catat Manual & Riwayat Transaksi',
            subtitle: 'Input detail lengkap, cari, edit, atau hapus catatan',
            isDark: isDark,
            cardColor: cardColor,
            borderColor: borderColor,
            primaryText: primaryText,
            secondaryText: secondaryText,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BulletList(
                  color: secondaryText,
                  items: const [
                    'Gunakan tombol Tambah Transaksi untuk mencatat secara manual jika ingin mengisi catatan lengkap dan tanggal khusus.',
                    'Buka menu Riwayat / Transaksi untuk melihat seluruh pemasukan dan pengeluaran berdasarkan periode atau pencarian.',
                    'Ketuk salah satu transaksi untuk melihat detail, mengedit data yang keliru, atau menghapus transaksi.',
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _GuideAccordionCard(
            icon: Icons.pie_chart_outline_rounded,
            iconColor: AppColors.warning,
            title: 'Anggaran (Budget) Bulanan',
            subtitle: 'Kontrol batas pengeluaran tiap kategori',
            isDark: isDark,
            cardColor: cardColor,
            borderColor: borderColor,
            primaryText: primaryText,
            secondaryText: secondaryText,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BulletList(
                  color: secondaryText,
                  items: const [
                    'Buka Profil → Anggaran Bulanan untuk menetapkan batas pengeluaran maksimal per kategori.',
                    'Progres anggaran terupdate otomatis setiap kali kamu mencatat pengeluaran pada kategori tersebut.',
                  ],
                ),
                const SizedBox(height: 10),
                _BudgetLegendRow(isDark: isDark, textColor: secondaryText),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _GuideAccordionCard(
            icon: Icons.savings_outlined,
            iconColor: AppColors.accent,
            title: 'Target Tabungan',
            subtitle: 'Wujudkan tujuan finansial secara bertahap',
            isDark: isDark,
            cardColor: cardColor,
            borderColor: borderColor,
            primaryText: primaryText,
            secondaryText: secondaryText,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BulletList(
                  color: secondaryText,
                  items: const [
                    'Buka Profil → Target Tabungan lalu buat target baru (contoh: Dana Darurat, Laptop Baru, Liburan).',
                    'Tentukan nominal target dan tambahkan setoran secara berkala.',
                    'Pantau persentase progres hingga target tabunganmu tercapai 100%.',
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _GuideAccordionCard(
            icon: Icons.handshake_outlined,
            iconColor: const Color(0xFFEC4899),
            title: 'Utang & Piutang',
            subtitle: 'Catat pinjaman, tagihan, dan status pelunasan',
            isDark: isDark,
            cardColor: cardColor,
            borderColor: borderColor,
            primaryText: primaryText,
            secondaryText: secondaryText,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BulletList(
                  color: secondaryText,
                  items: const [
                    'Utang: pinjaman yang kamu terima dan perlu dibayar kembali.',
                    'Piutang: uang yang kamu pinjamkan ke orang lain dan menunggu dibayar.',
                    'Catat nama pihak terkait, nominal, dan tanggal jatuh tempo agar tidak terlupa.',
                    'Tandai cicilan atau lunas ketika pembayaran sudah diselesaikan.',
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _GuideAccordionCard(
            icon: Icons.bar_chart_rounded,
            iconColor: AppColors.brandPurple,
            title: 'Laporan & Analisis',
            subtitle: 'Pantau kesehatan arus kas setiap bulan',
            isDark: isDark,
            cardColor: cardColor,
            borderColor: borderColor,
            primaryText: primaryText,
            secondaryText: secondaryText,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BulletList(
                  color: secondaryText,
                  items: const [
                    'Buka menu Laporan untuk melihat perbandingan total pemasukan dan pengeluaran.',
                    'Periksa grafik rincian per kategori untuk mengetahui pos pengeluaran terbesar.',
                    'Gunakan data ini sebagai bahan evaluasi anggaran di bulan berikutnya.',
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _GuideAccordionCard(
            icon: Icons.tune_rounded,
            iconColor: const Color(0xFF6366F1),
            title: 'Kategori, Tema & Pengingat',
            subtitle: 'Sesuaikan aplikasi dengan kebiasaanmu',
            isDark: isDark,
            cardColor: cardColor,
            borderColor: borderColor,
            primaryText: primaryText,
            secondaryText: secondaryText,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BulletList(
                  color: secondaryText,
                  items: const [
                    'Kategori Transaksi: tambah, ubah, atau hapus kategori pengeluaran & pemasukan sesuai kebutuhan.',
                    'Tampilan & Tema: pilih Mode Terang atau Mode Gelap agar nyaman di mata.',
                    'Notifikasi & Pengingat: aktifkan pengingat harian agar tidak lupa mencatat pengeluaran setiap hari.',
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionLabel('PERTANYAAN UMUM (FAQ)', secondaryText),
          const SizedBox(height: 10),
          _FaqCard(
            isDark: isDark,
            cardColor: cardColor,
            borderColor: borderColor,
            primaryText: primaryText,
            secondaryText: secondaryText,
            items: const [
              (
                'Kenapa hasil scan struk belum masuk ke riwayat?',
                'Untuk menjaga akurasi data, bot menampilkan draf lebih dulu. Pastikan kamu menekan tombol Simpan pada kartu draf setelah memeriksa nominal, kategori, dan dompet.'
              ),
              (
                'Bagaimana jika salah memasukkan nominal atau kategori?',
                'Buka menu Riwayat/Transaksi, ketuk transaksi yang dimaksud, lalu pilih Edit atau Hapus. Saldo dompet akan ikut menyesuaikan secara otomatis.'
              ),
              (
                'Apakah data hilang jika saya keluar akun atau ganti perangkat?',
                'Tidak. Seluruh data transaksi, dompet, anggaran, dan tabungan tersimpan di akun FinChat kamu. Cukup masuk kembali menggunakan akun yang sama.'
              ),
              (
                'Bagaimana cara mengganti nama, foto profil, atau kata sandi?',
                'Pada halaman Profil, ketuk tombol edit di kartu profil untuk mengganti nama/kata sandi, atau ketuk foto profil untuk mengganti maupun menghapus avatar.'
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildClosingTip(
            isDark: isDark,
            primaryText: primaryText,
            secondaryText: secondaryText,
          ),
          const SizedBox(height: 14),
          _buildDeveloperContactCard(
            context: context,
            isDark: isDark,
            cardColor: cardColor,
            borderColor: borderColor,
            primaryText: primaryText,
            secondaryText: secondaryText,
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.balanceGradient,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.menu_book_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Selamat Datang di FinChat',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Panduan lengkap penggunaan aplikasi',
                      style: TextStyle(
                        color: Color(0xFFC7D2FE),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Catat keuangan harian semudah berkirim pesan. Pelajari setiap fitur di bawah ini agar pengelolaan uangmu makin cepat dan rapi.',
            style: TextStyle(
              color: Color(0xFFE0E7FF),
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String title, Color color) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
        color: color,
      ),
    );
  }

  Widget _buildQuickStartCard({
    required Color cardColor,
    required Color borderColor,
    required Color primaryText,
    required Color secondaryText,
    required bool isDark,
  }) {
    const steps = [
      (
        '1',
        'Siapkan Dompet',
        'Tambahkan rekening bank, e-wallet, atau uang tunai di menu Profil → Sumber Dana.'
      ),
      (
        '2',
        'Catat via Chat / Scan',
        'Ketik langsung seperti "Kopi 20k" atau unggah foto struk di halaman Chat Bot.'
      ),
      (
        '3',
        'Pantau Anggaran & Laporan',
        'Cek batas pengeluaran bulanan dan ringkasan arus kas secara berkala.'
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.primaryBrand.withOpacity(0.25)
                        : AppColors.brandBlueLight,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    steps[i].$1,
                    style: TextStyle(
                      color: isDark
                          ? const Color(0xFFA5B4FC)
                          : AppColors.primaryBrand,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        steps[i].$2,
                        style: TextStyle(
                          color: primaryText,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        steps[i].$3,
                        style: TextStyle(
                          color: secondaryText,
                          fontSize: 12.5,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (i != steps.length - 1) ...[
              const SizedBox(height: 12),
              Divider(height: 1, color: borderColor),
              const SizedBox(height: 12),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildClosingTip({
    required bool isDark,
    required Color primaryText,
    required Color secondaryText,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.accent.withOpacity(0.12)
            : const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.accent.withOpacity(isDark ? 0.35 : 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.lightbulb_outline_rounded,
            color: AppColors.accent,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tips Kebiasaan Baik',
                  style: TextStyle(
                    color: primaryText,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Biasakan mencatat transaksi segera setelah berbelanja lewat Chat Bot — cukup 5 detik agar tidak ada pengeluaran kecil yang terlewat.',
                  style: TextStyle(
                    color: secondaryText,
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeveloperContactCard({
    required BuildContext context,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color primaryText,
    required Color secondaryText,
  }) {
    const devEmail = 'infodompetkuu@gmail.com';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primaryBrand.withOpacity(isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.support_agent_rounded,
                  color: isDark
                      ? const Color(0xFFA5B4FC)
                      : AppColors.primaryBrand,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Butuh Bantuan?',
                      style: TextStyle(
                        color: primaryText,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Hubungi tim developer jika ada kendala atau masukan.',
                      style: TextStyle(
                        color: secondaryText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? AppColors.bgDark : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.email_outlined,
                  size: 18,
                  color: isDark
                      ? const Color(0xFFA5B4FC)
                      : AppColors.primaryBrand,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    devEmail,
                    style: TextStyle(
                      color: primaryText,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(const ClipboardData(text: devEmail));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Email developer berhasil disalin'),
                        behavior: SnackBarBehavior.floating,
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: isDark
                        ? const Color(0xFFA5B4FC)
                        : AppColors.primaryBrand,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: const Text(
                    'Salin',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GuideAccordionCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget content;
  final bool isDark;
  final Color cardColor;
  final Color borderColor;
  final Color primaryText;
  final Color secondaryText;

  const _GuideAccordionCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.content,
    required this.isDark,
    required this.cardColor,
    required this.borderColor,
    required this.primaryText,
    required this.secondaryText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          iconColor: primaryText,
          collapsedIconColor: secondaryText,
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconColor.withOpacity(isDark ? 0.2 : 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 21),
          ),
          title: Text(
            title,
            style: TextStyle(
              color: primaryText,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: TextStyle(
              color: secondaryText,
              fontSize: 12,
            ),
          ),
          children: [
            Divider(height: 1, color: borderColor),
            const SizedBox(height: 12),
            content,
          ],
        ),
      ),
    );
  }
}

class _GuideSubHeading extends StatelessWidget {
  final String text;
  final Color color;

  const _GuideSubHeading({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _BulletList extends StatelessWidget {
  final List<String> items;
  final Color color;

  const _BulletList({required this.items, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.primaryBrand,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  items[i],
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
          if (i != items.length - 1) const SizedBox(height: 6),
        ],
      ],
    );
  }
}

class _PromptExampleBox extends StatelessWidget {
  final bool isDark;
  final List<(String, String)> examples;

  const _PromptExampleBox({
    required this.isDark,
    required this.examples,
  });

  @override
  Widget build(BuildContext context) {
    final boxBg = isDark ? AppColors.bgDark : const Color(0xFFF8FAFC);
    final boxBorder = isDark ? AppColors.borderDark : AppColors.borderLight;
    final labelColor =
        isDark ? AppColors.textDarkSecondary : AppColors.textSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: boxBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: boxBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Contoh format chat:',
            style: TextStyle(
              color: labelColor,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < examples.length; i++) ...[
            Row(
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.primaryBrand.withOpacity(0.24)
                          : AppColors.brandBlueLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '"${examples[i].$1}"',
                      style: TextStyle(
                        color: isDark
                            ? const Color(0xFFC7D2FE)
                            : AppColors.primaryBrand,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  examples[i].$2,
                  style: TextStyle(
                    color: labelColor,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
            if (i != examples.length - 1) const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }
}

class _InfoTipBox extends StatelessWidget {
  final bool isDark;
  final String text;

  const _InfoTipBox({required this.isDark, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.primaryBrand.withOpacity(0.16)
            : AppColors.brandBlueLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: isDark ? const Color(0xFFA5B4FC) : AppColors.primaryBrand,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: isDark
                    ? AppColors.textDarkPrimary
                    : AppColors.primaryDark,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetLegendRow extends StatelessWidget {
  final bool isDark;
  final Color textColor;

  const _BudgetLegendRow({
    required this.isDark,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    const items = [
      (AppColors.accent, 'Aman (< 80%)'),
      (AppColors.warning, 'Waspada (80-100%)'),
      (AppColors.expense, 'Melebihi (> 100%)'),
    ];

    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final item in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: item.$1,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                item.$2,
                style: TextStyle(
                  color: textColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _FaqCard extends StatelessWidget {
  final bool isDark;
  final Color cardColor;
  final Color borderColor;
  final Color primaryText;
  final Color secondaryText;
  final List<(String, String)> items;

  const _FaqCard({
    required this.isDark,
    required this.cardColor,
    required this.borderColor,
    required this.primaryText,
    required this.secondaryText,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: Column(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 2,
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                iconColor: primaryText,
                collapsedIconColor: secondaryText,
                title: Text(
                  items[i].$1,
                  style: TextStyle(
                    color: primaryText,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      items[i].$2,
                      style: TextStyle(
                        color: secondaryText,
                        fontSize: 12.5,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
              if (i != items.length - 1)
                Divider(height: 1, indent: 16, endIndent: 16, color: borderColor),
            ],
          ],
        ),
      ),
    );
  }
}
