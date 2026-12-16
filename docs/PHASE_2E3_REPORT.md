# Phase 2E.3 — Performa Kendaraan

## Implementasi

Bagian Performa Kendaraan mengikuti statistik transaksi di Analitik. Empat MetricTile menampilkan efisiensi, biaya per kilometer, jarak tercatat dan harga rata-rata. Di bawahnya terdapat grafik garis efisiensi, garis harga, batang jarak, dan garis biaya per kilometer.

InsightsScreen meneruskan AnalyticsReport untuk kendaraan aktif dan periode terpilih. PerformanceSummary menggunakan summary.metrics dan PerformanceTrend menggunakan months[].metrics. Perubahan relatif berasal dari PeriodComparison.compare dengan jendela pembanding domain. Persentase hanya tampil bila kedua nilai tersedia dan nilai sebelumnya bukan nol.

| Metrik | Sumber dan arti |
| --- | --- |
| km/L | Total jarak interval penuh-ke-penuh valid dibagi volume konsumsi interval. Pengisian parsial ikut dihitung. Bulan penutup menerima interval termasuk yang dimulai sebelum periode. |
| Rp/L | Total biaya transaksi BBM aktual dibagi volume yang dibeli, meliputi seluruh jenis BBM. |
| km | recordedDistanceKm dari riwayat kronologis BBM dan servis. Satu observasi tanpa pendahulu belum cukup untuk menghitung jarak. Dua observasi dengan odometer sama dapat menghasilkan nol. |
| Rp/km | Biaya BBM dalam interval valid dibagi jarak dari interval yang sama. |

Skala vertikal menggunakan maksimum seluruh bulan pada metrik yang sama. Lebar dan skala teks menentukan kapasitas halaman, maksimal delapan bulan. Tooltip dan daftar nilai menyertakan bulan dan tahun. Grafik tanpa animasi memakai titik untuk observasi tunggal, FlSpot.nullSpot untuk putusnya garis, dan grup tanpa batang untuk jarak yang belum tersedia. Perubahan kendaraan atau periode mengatur ulang halaman grafik.

## Dataset dan regresi

Dataset referensi memiliki odometer awal 52.000 km dan akhir 52.300 km. Pengeluaran Rp137.500 untuk 11 L dan servis Rp150.000 menghasilkan total Rp287.500. Jarak tercatat 300 km. Interval 250 km dan 6 L menghasilkan 41,6667 km/L (41,7 km/L pada kartu), Rp300/km dan harga pembelian rata-rata Rp12.500/L.

Tes widget membaca nilai kartu dan data plot, membedakan bulan kosong di antara dua pengisian, serta memeriksa kendaraan dengan servis saja. Matriks widget 320, 360, 390, 430 dan 1200 dp menggunakan skala teks 1,25 serta tema terang/gelap. Tes domain dan integrasi sebelumnya tetap mencakup periode khusus, pembanding nol, pergantian kendaraan, koreksi transaksi, Dashboard dan Aktivitas.

## Berkas dan cara kerja

- Baru: lib/features/insights/presentation/widgets/performance_trends.dart dan docs/PHASE_2E3_REPORT.md.
- Diubah untuk fase ini: lib/features/insights/presentation/insights_screen.dart, test/features/insights/insights_screen_test.dart dan docs/IMPLEMENTATION_PLAN.md.
- Skill yang digunakan: using-agent-skills, spec-driven-development, frontend-ui-engineering, incremental-implementation, test-driven-development, code-review-and-quality, performance-optimization, antislop-ui, antislop-layoutmobile, antislop-human dan documentation-and-adrs.
- APK release dan UAT perangkat fisik terakhir berasal dari Phase 2E.2. Pengguna melaporkan pemeriksaan manual aman sejauh ini. Hasil tersebut berlaku untuk build sebelumnya.

## Hasil verifikasi

| Pemeriksaan | Hasil |
| --- | --- |
| dart format lib test | 105 file, 0 perubahan pada pemeriksaan akhir |
| flutter analyze --no-pub | 0 issue |
| flutter test --no-pub | 116/116 lulus, termasuk 113 tes baseline |
| flutter build web --no-pub | Berhasil |
| git diff --check | Lulus |
| Smoke test browser | Profil privat, database web aktif. Membuka Analitik tanpa kendaraan, menambah kendaraan uji, menyimpan pengisian penuh pertama Rp50.000 untuk 4 L dan mengamati kartu Rp12.500/L serta status efisiensi belum tersedia. |
| Android | Build dan UAT fisik khusus 2E.3 belum dilakukan. |

Saat suite berjalan, tes Aktivitas yang memakai jeda tetap 80 ms sempat membaca hasil sebelum stream siap. test/features/activity/data/activity_repository_test.dart kini menunggu future provider kendaraan dan aktivitas. Nilai ekspektasi dan fixture tetap sama. Tes widget grafik juga menunggu tombol paginasi terlihat setelah tinggi konten berubah.

Cakupan browser langsung terbatas pada alur pengisian pertama. Pengujian grafik dengan histori panjang, lintas bulan, tema dan ukuran layar menggunakan Flutter widget tests. GO untuk Phase 2E.4 setelah persetujuan pengguna.
