/// Centralized Indonesian UI copy structured for future localization (l10n).
abstract final class AppStrings {
  static const String appName = 'FuelLog';
  static const String appTagline =
      'Catatan BBM dan perawatan kendaraan pribadi';

  // Splash
  static const String splashLoading = 'Menyiapkan data kendaraan...';
  static const String splashErrorTitle = 'Gagal memuat data lokal';
  static const String splashRetry = 'Coba Lagi';

  // Onboarding
  static const String onboardingSkip = 'Lewati';
  static const String onboardingNext = 'Lanjut';
  static const String onboardingStart = 'Tambah Kendaraan Pertama';
  static const String onboardingTitle1 =
      'Catat pengisian BBM dalam hitungan detik';
  static const String onboardingDesc1 =
      'Simpan total biaya, harga per liter, dan odometer setiap kali mengisi bahan bakar.';
  static const String onboardingTitle2 = 'Hitung konsumsi BBM yang nyata';
  static const String onboardingDesc2 =
      'Nilai km/L hanya dihitung dari pengisian penuh ke pengisian penuh berikutnya agar tetap akurat.';
  static const String onboardingTitle3 = 'Jadwal servis lebih teratur';
  static const String onboardingDesc3 =
      'Catat riwayat bengkel dan atur pengingat perawatan berdasarkan tanggal atau jarak tempuh.';

  // Vehicle Setup
  static const String vehicleSetupTitle = 'Tambah Kendaraan';
  static const String vehicleSetupSubtitle =
      'Lengkapi data kendaraan pertama Anda untuk mulai mencatat BBM dan servis.';
  static const String vehicleTypeLabel = 'Jenis Kendaraan';
  static const String vehicleTypeCar = 'Mobil';
  static const String vehicleTypeMotorcycle = 'Motor';
  static const String vehicleTypeOther = 'Lainnya';
  static const String vehicleNameLabel = 'Nama Kendaraan';
  static const String vehicleNameHint = 'Contoh: Honda HR-V atau Vario 160';
  static const String vehicleBrandLabel = 'Merek (opsional)';
  static const String vehicleBrandHint = 'Contoh: Honda';
  static const String vehicleModelLabel = 'Model (opsional)';
  static const String vehicleModelHint = 'Contoh: HR-V SE';
  static const String vehiclePlateLabel = 'Nomor Polisi (opsional)';
  static const String vehiclePlateHint = 'Contoh: B 1234 ABC';
  static const String vehicleFuelTypeLabel = 'Jenis BBM Utama';
  static const String vehicleOdometerLabel = 'Odometer Awal (km)';
  static const String vehicleOdometerHint = 'Contoh: 12.500';
  static const String vehicleTankLabel =
      'Kapasitas Tangki dalam Liter (opsional)';
  static const String vehicleTankHint = 'Contoh: 40';
  static const String vehicleSaveButton = 'Simpan Kendaraan';
  static const String vehicleSavingButton = 'Menyimpan...';
  static const String vehicleSavedMessage = 'Kendaraan berhasil ditambahkan.';
  static const String vehicleSaveError =
      'Gagal menyimpan kendaraan. Periksa kembali data Anda.';

  // Bottom Navigation
  static const String navHome = 'Beranda';
  static const String navActivity = 'Aktivitas';
  static const String navInsights = 'Analitik';
  static const String navGarage = 'Garasi';

  // Quick Add
  static const String quickAddTitle = 'Tambah Catatan';
  static const String quickAddFuelTitle = 'Catat Pengisian BBM';
  static const String quickAddFuelSubtitle =
      'Simpan pengeluaran bahan bakar dan odometer';
  static const String quickAddServiceTitle = 'Catat Servis & Perawatan';
  static const String quickAddServiceSubtitle =
      'Catat ganti oli, ban, perbaikan, atau pajak';

  // Placeholder / Phase 1 Screen Copy
  static const String homePlaceholderTitle = 'Ringkasan Kendaraan';
  static const String homePlaceholderDesc =
      'Pengeluaran bulan ini, efisiensi BBM, dan pengingat servis akan tampil di sini.';
  static const String activityPlaceholderTitle = 'Riwayat Transaksi';
  static const String activityPlaceholderDesc =
      'Semua catatan pengisian BBM dan servis akan tersusun rapi di sini.';
  static const String insightsPlaceholderTitle = 'Analitik & Grafik';
  static const String insightsPlaceholderDesc =
      'Tren konsumsi BBM (km/L) dan rincian biaya bulanan akan tampil di sini.';
  static const String garagePlaceholderTitle = 'Garasi & Pengaturan';
  static const String garagePlaceholderDesc =
      'Kelola daftar kendaraan, pengingat perawatan, dan tema aplikasi.';

  // Domain Messages
  static const String insufficientEfficiencyData =
      'Butuh minimal 2 pengisian penuh untuk menghitung konsumsi BBM';
  static const String phase1Badge = 'Fondasi Fase 1';
}
