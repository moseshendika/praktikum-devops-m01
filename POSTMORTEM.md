# Blameless Postmortem - Insiden Kegagalan Deployment Manual

## Ringkasan Insiden
Pada simulasi JOB 2, proses serah-terima aplikasi dari Developer ke Operations mengalami kegagalan saat dijalankan di lingkungan yang bersih (virtual environment baru). Aplikasi gagal berjalan dengan pesan error ModuleNotFoundError: No module named 'flask'.

## Kronologi (Timeline)
- Developer menyelesaikan aplikasi dan menguji coba di mesin lokal, aplikasi berjalan normal.
- Developer membuat dokumen HANDOVER.md yang berisi instruksi umum tanpa detail teknis spesifik.
- Developer menyerahkan artefak (folder src/ dan HANDOVER.md) kepada Operations melalui repository GitHub, TANPA menyertakan requirements.txt.
- Operations menerima artefak dan mencoba menjalankan aplikasi secara langsung (tanpa virtual environment) — aplikasi kebetulan berhasil berjalan karena dependency Flask sudah terpasang secara global di sistem Operations sebelumnya.
- Operations kemudian menguji ulang di virtual environment yang benar-benar bersih — pada percobaan ini aplikasi gagal dengan pesan ModuleNotFoundError.

## Dampak
- Waktu terbuang untuk debugging dan investigasi penyebab kegagalan.
- Jumlah kegagalan: 1 kali percobaan gagal pada lingkungan bersih.
- Risiko tersembunyi: keberhasilan awal di lingkungan Operations bersifat semu, bukan hasil dari proses serah-terima yang benar, sehingga berpotensi menimbulkan masalah serupa di lingkungan produksi yang sesungguhnya.

## Akar Masalah pada SISTEM (bukan pada orang)
1. Tidak ada standar baku untuk dokumen serah-terima (HANDOVER.md) yang mewajibkan pencantuman seluruh dependency aplikasi.
2. Tidak ada proses verifikasi otomatis (automated testing/CI) yang memastikan aplikasi dapat dijalankan di lingkungan yang benar-benar terisolasi sebelum diserahkan ke tahap berikutnya.
3. Proses serah-terima masih bergantung pada komunikasi manual dan dokumen bebas format, sehingga rentan terhadap informasi yang terlewat.

## Tindakan Perbaikan (Action Items)
1. Membuat skrip otomasi (setup.sh) yang menangani instalasi dependency secara otomatis melalui requirements.txt dengan versi yang dikunci — Penanggung jawab peran: Developer.
2. Menetapkan standar wajib bahwa setiap serah-terima aplikasi harus menyertakan requirements.txt dan diverifikasi dengan git status sebelum commit — Penanggung jawab peran: Developer & Operations.
3. Melakukan pengujian aplikasi pada lingkungan virtual environment yang bersih sebagai bagian dari checklist sebelum serah-terima dinyatakan selesai — Penanggung jawab peran: Operations.

## Pelajaran yang Diambil
Keberhasilan yang terjadi secara kebetulan (karena kondisi lingkungan yang sudah sesuai sebelumnya) dapat menyembunyikan cacat proses yang sesungguhnya. Otomasi melalui skrip seperti setup.sh terbukti efektif menghilangkan ketergantungan pada asumsi manual dan memastikan hasil yang konsisten (idempotent) di lingkungan mana pun, sejalan dengan prinsip The First Way (Flow) dalam DevOps.
