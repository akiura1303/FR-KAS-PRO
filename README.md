# FR KAS PRO

Aplikasi pencatatan keuangan pribadi Android yang mengutamakan penggunaan offline.

## Fitur awal
- Dashboard saldo, pemasukan, dan pengeluaran.
- Catat, edit, dan hapus transaksi.
- Tanggal transaksi, kategori, dompet, nominal, dan catatan.
- Database SQLite lokal.
- Ekspor laporan Excel (.xlsx), CSV, dan PDF melalui menu berbagi Android.
- Build APK otomatis dengan GitHub Actions.

## Build APK
Workflow berjalan otomatis saat ada push ke branch `main`, atau dapat dijalankan manual dari tab **Actions**.

Hasil build tersedia sebagai artifact bernama **FR-KAS-PRO-APK**.

## Teknologi
- Flutter / Dart
- SQLite melalui sqflite
- Ekspor Excel, CSV, dan PDF
- Android offline-first

## Catatan
Database tersimpan di perangkat. Uninstall aplikasi dapat menghapus data lokal; ekspor laporan secara berkala untuk menyimpan salinan data.
