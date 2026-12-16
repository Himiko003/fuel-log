# Phase 2F.1 - Vehicle Data Layer and Lifecycle Management

## Audit awal

Baseline main berada pada commit 5ab55ba, sejajar dengan origin/main, dengan working tree bersih. Schema Drift v2 sudah mempunyai vehicles.isArchived dengan default false. ID adalah primary key dan fuel logs, service logs, serta reminders terikat ke vehicleId. Pemilihan kendaraan semula memakai satu ID dari SharedPreferences, dengan fallback tampilan ke kendaraan pertama. Repository kendaraan semula mendukung create dan daftar nonarsip. Switcher, onboarding, dan form transaksi sudah terhubung ke provider kendaraan, dengan form mengunci vehicleId.

## Kontrak lifecycle

- VehicleRepository menyediakan lookup dan stream detail per ID, daftar dan stream nonarsip/arsip, create, penggantian metadata, archive, dan restore. Lookup ID yang tidak ada menghasilkan null. Mutasi ID yang tidak ada ditolak.
- Archive dan restore hanya menulis status dan updatedAt pada baris kendaraan. Identitas, odometer, histori dan reminders tetap merujuk pada baris yang sama.
- Update metadata menormalisasi teks seperti onboarding, memvalidasi nama dan kapasitas, dan tidak membuka field odometer. Odometer tetap dihitung dengan aturan kronologis dari repository transaksi. Koreksi odometer manual merupakan kebutuhan terpisah. Perubahan jenis BBM atau kapasitas kendaraan tidak menulis ulang snapshot transaksi.
- Create BBM dan servis memeriksa status kendaraan di transaksi Drift sebelum menyimpan. Form lama dengan ID yang sudah diarsipkan tidak dapat membuat transaksi baru. Restore mengaktifkan pencatatan lagi. Akses baca dan edit/hapus histori di repository tetap menggunakan pemeriksaan ownership existing. Rute normal dan switcher tetap memakai daftar nonarsip. Akses histori arsip melalui UI Garasi belum tersedia.
- Provider daftar dan detail membawa AsyncValue untuk loading dan error. Dashboard, Activity dan Analytics tetap mengikuti activeVehicleProvider. Quick Add memakai identitas kendaraan yang dikunci form. Onboarding tetap membuka Beranda setelah insert berhasil apabila penyimpanan pilihan gagal. Pesan status membedakan hasil insert dari hasil penyimpanan pilihan.

## Pilihan aktif dan pemulihan

Urutan fallback adalah createdAt menaik, kemudian ID menaik. Pilihan valid dipertahankan. Saat pilihan hilang, arsip, atau stale setelah restart, provider menampilkan fallback dari daftar tersedia, atau null jika daftar kosong. Rekonsiliasi menyimpan ID fallback atau menghapus key pilihan aktif. Restore mempertahankan pilihan aktif yang masih tersedia.

Aksi pemilihan dan rekonsiliasi diserialisasikan dalam notifier. Pemilihan eksplisit memeriksa row terkini dan baru memperbarui state setelah penyimpanan berhasil. Ketika penyimpanan gagal, notifier meminta reload cache SharedPreferences. Fallback akibat perubahan lifecycle tetap berlaku dalam memori. Rekonsiliasi dapat dicoba pada perubahan daftar berikutnya, panggilan eksplisit, atau restart. Operasi SQLite dan SharedPreferences tidak berbagi transaksi. Jika proses berhenti saat penyimpanan preferensi gagal, startup merekonsiliasi ulang isi storage terhadap daftar kendaraan.

## Keputusan schema

Tetap di Drift v2. Kolom isArchived existing mencukupi. Model, lokasi database, foreign key, dan migrasi existing dipertahankan pada native dan web.

## Berkas

- Baru: lib/features/garage/data/vehicle_data_providers.dart, test/features/garage/data/vehicle_lifecycle_test.dart, dan docs/PHASE_2F1_REPORT.md.
- Diubah: repository dan provider kendaraan, preferences_provider.dart, odometer_consistency_service.dart, repository BBM/servis, switcher kendaraan, vehicle_setup_screen.dart, onboarding_flow_test.dart, IMPLEMENTATION_PLAN.md, dan ARCHITECTURE.md.
- Skill: using-agent-skills, spec-driven-development, constraint-driven-development, incremental-implementation, test-driven-development, code-review-and-quality, security-and-hardening, documentation-and-adrs. Skill migrasi tidak diperlukan karena schema existing sudah mendukung arsip.

## Pengujian

Enam tes in-memory baru memeriksa metadata dan validasi, arsip dan restore dengan histori, pemilihan dan restart, fallback, kegagalan SharedPreferences, serta perubahan scope Dashboard, Activity dan Analytics. Satu widget test onboarding memeriksa bahwa kendaraan yang sudah dibuat tetap muncul di Beranda saat penyimpanan pilihan gagal. Pada pengujian awal widget ini, timer cleanup Drift masih pending. Teardown kini memajukan clock widget setelah unmount, sejalan dengan tes onboarding existing.

- dart format lib test memformat dan memeriksa 107 file.
- flutter analyze --no-pub melaporkan 0 issue.
- flutter test --no-pub melaporkan 134/134 lulus, 127 baseline dan 7 tes baru.
- flutter build web --no-pub lulus. Artefak tersedia di build/web.
- git diff --check lulus. Git melaporkan peringatan konversi LF/CRLF.

Pengujian lifecycle memakai Drift in-memory dan SharedPreferences mock. Build Android dan pengujian browser interaktif di luar verifikasi Phase 2F.1.

**GO menuju Phase 2F.2 setelah persetujuan pengguna.**
