# Phase 4.1 — Data layer pengingat perawatan

## Audit dan keputusan migrasi

Pekerjaan dimulai dari `main` pada checkpoint `2d5693c`, sejajar dengan referensi lokal `origin/main` dan dengan working tree bersih. Audit mencakup pedoman proyek, PRD F10, design system, arsitektur, roadmap, laporan QA Phase 2F, tabel Drift beserta entitas hasil generasi, repository kendaraan dan transaksi, rekonsiliasi odometer, provider, jalur Dashboard dan Quick Add, serta tes migrasi dan lifecycle kendaraan.

Schema Drift v2 sudah menyediakan ID dan foreign key kendaraan, judul hingga 120 karakter, `triggerType` (`date`, `odometer`, `both`), kedua target, `intervalDays`, `intervalKm`, `status` (`active`, `completed`, `snoozed`), `notificationsEnabled`, `completedAt`, catatan, dan timestamp. SQLite mengaktifkan foreign key saat membuka database. Archive melalui `vehicles.isArchived` sehingga baris pengingat dan transaksi bertahan. Dengan cakupan tersebut, migrasi v3 tidak diperlukan. Riwayat per siklus dan kategori pengingat belum memiliki kolom atau tabel di v2.

`flutter_local_notifications` sudah tercantum di dependency proyek. Dashboard memiliki agregasi kartu servis terdekat dari baris reminder. Quick Add menyediakan pencatatan BBM dan servis. Adopsi keluaran domain baru pada tampilan dijadwalkan bersama integrasi UI.

## Kontrak domain dan repository

| Kebutuhan | Implementasi |
| --- | --- |
| CRUD dan isolasi | Create, update, lookup, watch detail, watch daftar, enable, disable, complete, dan delete melalui `ReminderRepository`. Query detail serta mutasi dibatasi oleh pasangan ID pengingat dan ID kendaraan. Delete hanya menghapus baris pengingat. |
| Validasi | Judul di-trim dan panjangnya 1–120 karakter. Target harus cocok dengan trigger dan tanggal lokal berada di tahun 1–9999. Odometer adalah bilangan bulat nonnegatif dalam rentang eksak lintas native/web. Interval positif dan sesuai trigger. Gabungan memakai dua target serta dua interval untuk pengulangan, atau tanpa interval untuk sekali jalan. Target yang sudah terlewati valid. |
| Status kalender dan odometer | Evaluasi memakai tanggal kalender lokal dan `vehicles.currentOdometer`. Tepat pada batas berarti `due`, lewat berarti `overdue`. `dueSoon` mencakup 1–7 hari atau 1–300 km. Gabungan memakai kondisi paling mendesak. Selisih hari dan kilometer disajikan terpisah dengan nilai bertanda. Status hasil hitung tidak disimpan. Baris lama dengan target yang kurang lengkap tetap terbaca sebagai `unscheduled`. |
| Keadaan tersimpan | `snoozed` mewakili pengingat yang sengaja dinonaktifkan sampai diaktifkan kembali. `notificationsEnabled` adalah pilihan terpisah untuk pengiriman notifikasi. Pengingat selesai bersifat terminal. |
| Lifecycle kendaraan | Pengingat aktif menjadi `suspended` saat kendaraan diarsipkan. Baca tetap tersedia, mutasi ditolak selama arsip, dan restore memicu kalkulasi dari tanggal dan odometer terkini. Status disabled dan target asli tetap tersimpan. |
| Penyelesaian | Pengingat sekali jalan berstatus `completed` dengan target asli dan waktu perawatan. Pengingat berulang memperbarui kedua target yang dipakai pada baris yang sama, dengan ID tetap. Waktu penyelesaian dan perubahan target tersimpan dalam satu transaksi Drift. |

Tanggal siklus berikutnya memakai tanggal perawatan aktual ditambah sejumlah hari kalender. Contohnya, satu hari dari 28 Februari 2028 jatuh pada 29 Februari. Schema menyimpan unit hari, sehingga 30 hari dari 1 Maret jatuh pada 31 Maret. Siklus odometer memakai odometer perawatan aktual ditambah interval kilometer. Selisih siklus sebelumnya tidak dibawa ke siklus baru.

Penyelesaian menerima snapshot pengingat dan data perawatan aktual, atau ID servis yang telah tersimpan untuk kendaraan yang sama. Repository membaca catatan servis dan menyelesaikan pengingat di dalam transaksi yang sama. Pencatatan servis tetap memakai flow yang ada. Pengingat lain dengan kategori atau judul serupa tetap independen. Snapshot yang sudah berubah dan waktu perawatan yang sama atau lebih lama dari penyelesaian terakhir ditolak. Resolusi waktu yang disimpan Drift v2 adalah detik.

## Riverpod dan rekonsiliasi

Join Drift antara pengingat dan kendaraan memberi satu snapshot yang diperbarui saat target, status arsip, atau odometer berubah. Provider auto-dispose menyediakan daftar per kendaraan, daftar kendaraan aktif, detail dengan pasangan ID, status dan selisih, daftar mendatang/dekat, dan daftar jatuh tempo/terlambat. Scope kendaraan mengikuti `activeVehicleProvider`. Setiap evaluasi membaca tanggal lokal terbaru. Saat aplikasi kembali aktif atau tanggal berganti tanpa perubahan database, pemanggil dapat menginvalidasi family `remindersByVehicleProvider` dan `reminderDetailProvider`. Refresh menghitung ulang proyeksi dari snapshot Drift yang sama. Clock dapat dioverride pada tes.

## File

- `lib/features/reminders/domain/reminder_schedule.dart`
- `lib/features/reminders/data/reminder_repository.dart`
- `lib/features/reminders/presentation/providers/reminder_providers.dart`
- `test/features/reminders/domain/reminder_schedule_test.dart`
- `test/features/reminders/data/reminder_repository_test.dart`
- `docs/PHASE_4_1_REPORT.md`
- `docs/IMPLEMENTATION_PLAN.md`
- `docs/ARCHITECTURE.md`

Skill yang diterapkan mencakup `using-agent-skills`, `spec-driven-development`, `constraint-driven-development`, `incremental-implementation`, `test-driven-development`, `code-review-and-quality`, `security-and-hardening`, dan `documentation-and-adrs`. Verifikasi kontrak mencakup batas tanggal dan kilometer, tahun kabisat, cakupan ID, input invalid, penyelesaian sekali jalan dan berulang, duplicate completion, kepemilikan servis, retensi arsip, status disabled, perubahan odometer, pergantian kendaraan aktif, dan refresh tanggal.

## Verifikasi

Toolchain aktual menggunakan Flutter 3.47.5 dan Dart 3.13.4.

| Pemeriksaan | Hasil |
| --- | --- |
| `dart format lib test` | PASS, exit 0 |
| `flutter analyze --no-pub` | PASS, 0 issues, exit 0 |
| `flutter test --no-pub --reporter expanded` | PASS, 216 lulus, 0 gagal, exit 0. Seluruh 193 tes baseline dan 23 tes baru lulus. |
| `flutter build web --no-pub` | PASS, exit 0. Wasm dry run lulus dan keluaran tersedia di `build/web`. Build JavaScript diulang setelah penyesuaian clock dengan `--no-wasm-dry-run` dan lulus, exit 0. |
| `git diff --check` | PASS, exit 0. File baru juga diperiksa tanpa menambahkannya ke index. |

## Keterbatasan dan handover

- Schema v2 menyimpan waktu penyelesaian terakhir dan target saat ini. Riwayat siklus terpisah, asosiasi permanen ke ID servis, kategori pada pengingat, dan pengulangan dalam unit bulan memerlukan kontrak tambahan. Asosiasi ke catatan servis hanya dipakai saat penyelesaian, sehingga perubahan catatan servis setelahnya tidak merekonsiliasi siklus yang sudah tersimpan.
- Target tanggal memakai penyimpanan lokal v2. Perpindahan zona waktu perangkat di antara penyimpanan dan pembacaan belum diverifikasi.
- Konsumen UI masih memerlukan integrasi refresh tanggal dan adopsi status baru, termasuk kartu pemeliharaan Dashboard. Android notification scheduling, cancellation, dan permission dijadwalkan pada Phase 4.3. APK dan smoke test runtime di luar verifikasi data layer subphase ini.

**Phase 4.1 COMPLETED. GO menuju Phase 4.2 setelah persetujuan pengguna.**
