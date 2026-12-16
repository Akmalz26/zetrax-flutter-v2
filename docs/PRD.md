# PRD Zetrax – Aplikasi Manajemen Keuangan

Versi 1.1 · Status: Draft · Platform: iOS & Android (Flutter)

Dokumen pendamping: `design.md` (panduan visual lengkap: token, gradien, animasi, responsif).

**Perubahan v1.1**

- Semua chrome UI wajib memakai komponen native `adaptive_platform_ui`: app bar, toolbar/tab bar, button, dan lainnya.
- Tombol (+) menjadi FAB bulat melayang di kanan bawah, di atas tab bar, dengan native button agar ada efek liquid glass iOS 26+.
- App bar punya aksi notifikasi dan more di kanan atas; tab bar menjadi 4 item tanpa tombol tengah.
- Background gradien hijau beranimasi dan layout responsif ditambahkan (bagian 5.2 dan 6.16).

## 1. Ringkasan Produk

**Zetrax** adalah aplikasi manajemen keuangan pribadi untuk mencatat pemasukan dan pengeluaran dengan cara yang cepat, cantik, dan cerdas. Zetrax menggabungkan pencatatan manual, input suara, pemindai struk, asisten AI, serta chat antar pengguna dalam satu aplikasi dengan tampilan modern bergaya **liquid glass** (iOS 26) dan aksen **hijau**.

**Visi:** Membuat mengatur uang terasa semudah dan semenyenangkan membuka aplikasi favorit.

**Tujuan produk**

- Pencatatan transaksi selesai dalam kurang dari 10 detik (manual) atau 5 detik (suara).
- Memberi gambaran keuangan jelas lewat dashboard dan laporan.
- Membantu pengguna disiplin: target tabungan, cicilan, pengingat.
- Memberi pengalaman UI native-feel: liquid glass di iOS 26, Material yang rapi di Android.

**Metrik keberhasilan (target 3 bulan pasca rilis)**

| Metrik | Target |
| --- | --- |
| Aktivasi (daftar lalu catat transaksi pertama < 24 jam) | ≥ 60% |
| Retensi D7 | ≥ 35% |
| Rata-rata transaksi tercatat per pengguna aktif/minggu | ≥ 8 |
| Crash-free sessions | ≥ 99,5% |
| Cold start | < 2 detik di perangkat menengah |
| Rating toko aplikasi | ≥ 4,5 |

## 2. Target Pengguna

- **Mahasiswa & fresh graduate:** uang saku/gaji pertama, butuh kontrol pengeluaran harian.
- **Pekerja muda:** banyak dompet (bank, e-wallet, tunai), punya cicilan dan target tabungan.
- **Pasangan/teman:** ingin berdiskusi soal keuangan lewat chat di dalam aplikasi.

**Persona utama – "Raka, 22":** mahasiswa semester akhir dengan uang saku, kerja sampingan, dan cicilan HP. Sering lupa mencatat, ingin cara tercepat, suka tampilan estetik.

## 3. Ruang Lingkup

**Dalam lingkup (v1.0):** semua fitur di bagian 6.

**Di luar lingkup (v1.0):** koneksi langsung ke rekening bank/e-wallet, pembayaran/transfer uang sungguhan, investasi, platform web/desktop, multi-user wallet bersama (ditaruh di roadmap).

## 4. Platform & Arsitektur Teknis (Rekomendasi)

| Area | Rekomendasi |
| --- | --- |
| Framework | Flutter (stable terbaru), Dart 3 |
| UI adaptif | `adaptive_platform_ui` – wajib untuk semua chrome UI (app bar, toolbar/tab bar, button, FAB, switch, segmented control, dialog, menu); liquid glass native di iOS 26+, fallback Material/Cupertino di iOS lama & Android |
| State management | Riverpod |
| Navigasi | go\_router |
| Backend | Supabase (Auth, Postgres + Row Level Security, Realtime, Storage, Edge Functions) |
| Database lokal / offline | Drift (SQLite) dengan sinkronisasi ke server |
| Push notification | Firebase Cloud Messaging (FCM) + APNs |
| Notifikasi lokal | flutter\_local\_notifications (pengingat cicilan & target) |
| Suara ke teks | speech\_to\_text (on-device) + parsing oleh AI |
| Receipt scanner | kamera + OCR (Google ML Kit Text Recognition) lalu ekstraksi terstruktur oleh Gemini Vision |
| AI | Gemini API atau 9router, dipanggil **lewat Edge Function** (API key tidak boleh di aplikasi) |
| Grafik | fl\_chart |
| Export | paket `pdf`, `csv`, `excel` + share sheet |
| Lokalisasi | `intl` / ARB (Indonesia & Inggris) |
| Penyimpanan aman | flutter\_secure\_storage, biometrik (local\_auth) |

**Catatan penting:** versi paket `adaptive_platform_ui` dan cakupan komponen liquid glass-nya perlu diverifikasi di awal sprint (spike teknis), karena paket ini berkembang cepat. Komponen yang belum didukung ditangani dengan widget kustom bergaya glass (`BackdropFilter`) agar tampilan konsisten.

## 5. Desain & Pengalaman Pengguna

### 5.1 Prinsip Desain

1. **Clean & fokus:** satu aksi utama per layar, banyak ruang kosong.
2. **Glass dengan makna:** efek liquid glass dipakai pada lapisan yang melayang (tab bar, tombol aksi, sheet, kartu sorotan), bukan di seluruh layar, agar tetap terbaca.
3. **Cepat:** aksi paling sering (tambah transaksi) maksimal 2 ketukan dari mana pun.
4. **Bergerak halus:** animasi menjelaskan perubahan, bukan hiasan.
5. **Aksesibel:** kontras memadai, ukuran sentuh ≥ 44pt, dukung Dynamic Type dan Reduce Motion/Reduce Transparency.

### 5.2 Design System

**Warna**

| Token | Light | Dark | Kegunaan |
| --- | --- | --- | --- |
| `primary` | #16A34A | #22C55E | Aksen utama, tombol utama |
| `primary-soft` | #DCFCE7 | #14532D | Latar chip, highlight |
| `income` | #16A34A | #4ADE80 | Pemasukan |
| `expense` | #EF4444 | #F87171 | Pengeluaran |
| `warning` | #F59E0B | #FBBF24 | Mendekati batas, jatuh tempo |
| `bg` | #F7FAF8 | #0B0F0D | Latar layar |
| `surface` | #FFFFFF | #141A17 | Kartu |
| `text` | #0F172A | #F1F5F9 | Teks utama |
| `text-muted` | #64748B | #94A3B8 | Teks sekunder |

**Tipografi:** SF Pro di iOS dan Inter/Roboto di Android (atau satu keluarga seperti *Plus Jakarta Sans* untuk konsistensi). Skala: Display 32, Title 24, Headline 18, Body 16, Caption 13. Angka uang memakai *tabular figures* agar rapi.

**Bentuk & jarak:** grid 8pt, radius kartu 20, tombol 16 (atau kapsul), sheet 28.

**Efek liquid glass (iOS 26)**

- Tab bar melayang bergaya glass dengan indikator tab yang "cair" saat berpindah.
- Tombol utama dan FAB `+` memakai native button adaptive\_platform\_ui agar efek liquid glass asli muncul di iOS 26+.
- Bottom sheet, dialog, segmented control, toggle, dan search bar memakai komponen adaptif native.
- Kartu saldo di dashboard memakai gradien hijau dengan lapisan glass.
- Android: tampilan Material 3 dengan lapisan semi-transparan blur ringan sebagai padanan, tanpa mengorbankan performa.
- Mode Reduce Transparency: efek diganti permukaan solid.

**Animasi**

| Momen | Animasi |
| --- | --- |
| Splash | Logo muncul dengan scale + fade, glow hijau lembut, transisi 1,2 dtk ke layar berikutnya |
| Pindah tab | Indikator glass bergeser, konten cross-fade |
| Tambah transaksi | FAB berubah menjadi sheet (shared-element), angka "menghitung naik" |
| Saldo & grafik | Count-up dan grafik tumbuh 600 ms |
| Hapus/geser item | Swipe action dengan haptic ringan |
| Target tabungan tercapai | Konfeti hijau + haptic sukses |
| Pesan terkirim | Tick berganti status dengan transisi mikro |

Durasi standar 200–350 ms, kurva *easeOutCubic*; target 60 fps (120 fps di perangkat ProMotion).

**Background gradien hijau**

- Latar aplikasi memakai gradien diagonal hijau (terang: #E8FBF0 → #CFF5DD → #F4FCF7; gelap: #04140C → #0A2A1A → #071A10) dengan tiga blob radial hijau yang bergerak pelan (siklus 18–26 detik) sebagai efek mesh gradient.
- Kartu glass dan tab bar melayang di atas gradien; kontras teks wajib lulus WCAG AA.
- Animasi latar berhenti saat Reduce Motion atau mode hemat daya aktif.

**Responsif**

- Compact (< 600): satu kolom, tab bar bawah, FAB kanan-bawah. Medium (600–839): konten maksimal 640 terpusat. Expanded (≥ 840): navigation rail dan dua panel untuk Transaksi dan Chat.
- Hormati safe area dan keyboard; daftar diberi padding bawah agar tidak tertutup FAB; teks mengikuti Dynamic Type sampai skala 1,4.

### 5.3 Struktur Navigasi

Chrome navigasi memakai komponen native `adaptive_platform_ui`. App bar native (judul besar yang mengecil saat scroll) punya dua aksi di kanan atas: ikon **notifikasi** (badge jumlah belum dibaca) dan ikon **more** (menu: Profil, Pengaturan, Export Laporan, Tema, Bantuan, Keluar). Tab bar bawah native melayang (liquid glass) dengan 4 tab, tanpa tombol tengah:

1. **Beranda** (Dashboard)
2. **Transaksi**
3. **Dompet & Target** (wallet, saving goals, cicilan)
4. **Lainnya** (Asisten AI, Chat, Laporan, Profil, Pengaturan)

**FAB (+) melayang:** tombol bulat 60 pt berupa native button, di kanan bawah tepat di atas tab bar (jarak kanan 20, bawah = tinggi tab bar + safe area + 16). Tap membuka menu aksi native: Manual, Suara, Scan Struk. FAB tampil di Beranda, Transaksi, dan Dompet & Target; tersembunyi di Chat, Profil, Pengaturan, layar auth, dan saat keyboard terbuka; sembunyi halus saat scroll ke bawah.

Alternatif yang dipertimbangkan: Asisten AI dan Chat sebagai tab sendiri bila usage tinggi (diputuskan lewat data analitik).

### 5.4 Daftar Layar

1. Splash
2. Onboarding (3 slide) + izin (notifikasi, mikrofon, kamera)
3. Login · Register · Lupa Password · Verifikasi Email/OTP · Login Biometrik
4. Setup awal: pilih mata uang, buat dompet pertama
5. Dashboard
6. Daftar Transaksi · Detail Transaksi · Tambah/Edit Transaksi
7. Voice Transaction (overlay)
8. Receipt Scanner (kamera → hasil → konfirmasi)
9. Daftar Dompet · Detail Dompet · Tambah/Edit Dompet · Transfer antar dompet
10. Saving Goals (daftar, detail, buat/edit, setor)
11. Cicilan (daftar, detail, tambah/edit, riwayat bayar)
12. Laporan & Export
13. Asisten AI (chat)
14. Chat: daftar percakapan · ruang chat · cari pengguna · info kontak
15. Notifikasi (pusat notifikasi)
16. Profil (lihat & edit)
17. Pengaturan (umum, tampilan, notifikasi, keamanan, data, tentang)

## 6. Spesifikasi Fitur

Prioritas: **P0** wajib rilis, **P1** penting, **P2** bila waktu ada.

### 6.1 Splash Screen (P0)

- Logo Zetrax animasi, latar hijau/netral mengikuti tema.
- Selama splash: cek sesi login, muat konfigurasi, sinkronisasi ringan.
- Rute: belum onboarding → Onboarding; belum login → Login; sudah login → Dashboard (atau kunci biometrik bila aktif).
- **Kriteria penerimaan:** tidak lebih dari 2 detik bila sesi valid; tidak berkedip putih saat mode gelap.

### 6.2 Autentikasi (P0)

- Register: nama, email, kata sandi (min. 8 karakter, indikator kekuatan), setuju syarat & privasi.
- Login: email + sandi; opsi *Sign in with Apple* (wajib di iOS bila ada login sosial) dan Google (P1).
- Verifikasi email, lupa/reset sandi, logout, hapus akun (wajib untuk kebijakan App Store).
- Biometrik (Face ID/sidik jari) dan PIN aplikasi sebagai kunci (P1).
- Sesi aman dengan refresh token; validasi inline dan pesan error ramah.
- **Kriteria penerimaan:** error jelas untuk email terdaftar/sandi salah; tidak ada data sensitif di log.

### 6.3 Dashboard (P0)

- Sapaan + avatar, tombol notifikasi (dengan badge).
- Kartu **Total Saldo** (semua dompet, bisa disembunyikan dengan ikon mata) dengan gradien hijau & glass.
- Ringkasan periode (minggu/bulan, dapat dipilih): pemasukan, pengeluaran, selisih.
- Grafik tren (garis/batang) dan donat kategori pengeluaran teratas.
- Progres anggaran/target aktif, cicilan jatuh tempo terdekat.
- 5 transaksi terbaru, aksi cepat (Tambah, Suara, Scan, Transfer).
- Insight singkat dari AI (mis. "Pengeluaran makan naik 18% minggu ini") (P1).
- Pull-to-refresh, skeleton loading, empty state yang ramah.

### 6.4 Manajemen Transaksi (P0)

- Jenis: pemasukan, pengeluaran, transfer antar dompet.
- Field: nominal, kategori, dompet, tanggal & waktu, catatan, lampiran foto, tag, lokasi (P2).
- Kategori bawaan (Makan, Transportasi, Belanja, Tagihan, Hiburan, Kesehatan, Pendidikan, Gaji, Bonus, dll.) + kategori kustom (ikon & warna).
- Transaksi berulang (harian/mingguan/bulanan) (P1).
- Daftar dikelompokkan per hari, pencarian, filter (tanggal, kategori, dompet, jenis, rentang nominal), urutkan.
- Swipe kiri untuk hapus, kanan untuk edit/duplikat; undo setelah hapus.
- Anggaran per kategori dengan peringatan 80% dan 100% (P1).
- Keypad angka kustom dengan format ribuan otomatis.
- **Kriteria penerimaan:** saldo dompet otomatis konsisten setelah tambah/edit/hapus; berfungsi offline dan tersinkron saat online.

### 6.5 Multi Wallet (P0)

- Jenis: tunai, rekening bank, e-wallet, kartu kredit, lainnya; masing-masing dengan nama, ikon, warna, saldo awal.
- Transfer antar dompet (dengan biaya admin opsional).
- Dompet utama default, arsipkan dompet (tidak dihapus agar riwayat aman).
- Dukungan multi mata uang (P2): kurs manual atau otomatis.
- Kartu dompet dengan carousel dan efek glass.

### 6.6 Voice Transaction (P1)

- Tekan dan tahan ikon mikrofon (atau ketuk untuk mulai), visualisasi gelombang suara animasi.
- Contoh ucapan: "Tadi beli kopi dua puluh lima ribu pakai GoPay".
- Alur: speech-to-text → AI mengekstrak (nominal, kategori, dompet, tanggal, catatan) → layar konfirmasi yang bisa diedit → simpan.
- Mendukung bahasa Indonesia dan Inggris, bisa memuat beberapa transaksi dalam satu ucapan (P2).
- Penanganan izin ditolak, kebisingan, dan hasil ambigu (meminta konfirmasi, tidak menyimpan otomatis).
- **Kriteria penerimaan:** akurasi ekstraksi nominal ≥ 95% pada set uji internal; pengguna selalu melihat konfirmasi sebelum tersimpan.

### 6.7 Receipt Scanner (P1)

- Kamera dengan deteksi tepi dokumen, auto-crop, opsi galeri.
- OCR lalu ekstraksi: nama toko, tanggal, total, pajak, daftar item (P2), saran kategori.
- Layar hasil dapat diedit, foto struk tersimpan sebagai lampiran transaksi.
- Penanganan gagal baca (coba ulang, input manual).
- Foto struk disimpan privat per pengguna di storage terenkripsi.

### 6.8 Saving Goals (P0)

- Buat target: nama, nominal, tenggat (opsional), ikon/gambar, dompet sumber (opsional).
- Setor dan tarik dana, progres berbentuk cincin/bar animasi, estimasi tanggal tercapai dan saran setoran per bulan.
- Pengingat menabung (harian/mingguan/bulanan) dan notifikasi milestone 25/50/75/100%.
- Animasi perayaan saat tercapai; riwayat setoran.

### 6.9 Cicilan & Pengingat (P0)

- Tambah cicilan: nama, total pinjaman, jumlah tenor, nominal per bulan, tanggal jatuh tempo, bunga (opsional), dompet pembayaran.
- Tandai bayar → otomatis membuat transaksi pengeluaran dan memajukan tenor.
- Status: aktif, jatuh tempo, terlambat, lunas; sisa tenor dan total sisa tagihan.
- **Notifikasi pengingat:** default H-3, H-1, dan hari-H pukul 09.00 (dapat diubah per cicilan); pengingat berulang bila belum dibayar.
- Notifikasi lokal sehingga tetap bekerja tanpa internet; dijadwalkan ulang setelah perangkat restart.
- Kalender cicilan bulanan (P1).

### 6.10 Export Report (P1)

- Laporan berdasarkan periode, dompet, kategori, jenis transaksi.
- Isi laporan: ringkasan, grafik, rincian transaksi.
- Format: **PDF** (visual rapi), **CSV** dan **Excel** (data mentah).
- Dibagikan lewat share sheet (simpan ke File, kirim ke WhatsApp/email).
- Laporan bulanan otomatis (P2).

### 6.11 AI Financial Assistant (P1)

**Kemampuan**

- Tanya jawab tentang data pengguna: "Berapa pengeluaran makan bulan ini?".
- Saran penghematan, analisis tren, simulasi target tabungan, ringkasan mingguan.
- Membuat transaksi dari chat setelah konfirmasi pengguna (P2).
- Respons streaming, riwayat percakapan, saran pertanyaan cepat (chips).

**Penyedia model:** Gemini atau 9router, dipilih lewat konfigurasi server (bukan di aplikasi). Seluruh panggilan melewati Edge Function sehingga API key aman, ada rate limit, dan penyedia dapat diganti tanpa rilis aplikasi baru.

**Guardrail (wajib)**

1. **Cakupan topik:** hanya keuangan pribadi dan penggunaan Zetrax; topik lain ditolak dengan sopan dan diarahkan kembali.
2. **Bukan penasihat berlisensi:** tidak memberi rekomendasi investasi spesifik (saham/kripto tertentu), nasihat hukum, atau pajak yang mengikat; selalu disertai disclaimer singkat.
3. **Akurasi data:** angka berasal dari data pengguna lewat *tool calling* (query terstruktur), bukan tebakan model; bila data tidak ada, AI menyatakan tidak tahu.
4. **Privasi:** hanya mengirim data minimum yang relevan; tidak mengirim email, nomor telepon, atau isi chat antar pengguna; data tidak dipakai melatih model.
5. **Keamanan prompt:** perlindungan prompt injection (terutama dari teks hasil OCR/catatan transaksi), system prompt tidak dapat diungkap.
6. **Aksi bersifat menulis** (membuat/mengubah data) selalu butuh konfirmasi eksplisit.
7. **Moderasi & keselamatan:** menolak konten berbahaya; bila pengguna menunjukkan tekanan finansial berat, merespons empatik dan menyarankan bantuan profesional.
8. **Batas penggunaan:** kuota harian per pengguna dan batas panjang pesan.
9. **Observabilitas:** log anonim untuk evaluasi kualitas; tombol "respons kurang tepat".

### 6.12 Profil Full Customize (P0 dasar, P1 lanjutan)

- Foto profil (kamera/galeri, crop) dan banner/sampul, nama tampilan, *username* unik, bio, status.
- Pilihan avatar bawaan dan inisial berwarna.
- Personalisasi tampilan: warna aksen (hijau default + pilihan lain), gaya kartu saldo (gradien/solid/glass), ikon aplikasi alternatif (P2).
- Privasi profil: siapa yang boleh mencari/mengirim pesan (semua / hanya kontak / tidak ada), tampilkan/sembunyikan status online dan *read receipt*.
- Pratinjau profil seperti yang dilihat pengguna lain.

### 6.13 Pengaturan Aplikasi (P0)

| Kelompok | Opsi |
| --- | --- |
| Umum | Bahasa (Indonesia/Inggris), mata uang utama, format tanggal & angka, hari pertama minggu, tanggal mulai bulan keuangan |
| Tampilan | Tema Terang / Gelap / Ikuti sistem, warna aksen, kurangi animasi, ukuran teks |
| Notifikasi | Master toggle, cicilan, target tabungan, anggaran, chat, ringkasan mingguan, jam tenang (Do Not Disturb), suara & getar |
| Keamanan | Kunci aplikasi (PIN/biometrik), sembunyikan saldo, sembunyikan konten di app switcher, ganti sandi |
| Data | Backup & sinkronisasi, export data, impor CSV (P2), hapus semua data, hapus akun |
| Tentang | Versi, syarat & privasi, bantuan/FAQ, kirim masukan, lisensi |

### 6.14 Chat Realtime Antar Pengguna (P1)

- Cari pengguna lewat *username*/email, kirim permintaan pertemanan atau mulai chat langsung (sesuai pengaturan privasi), blokir & laporkan.
- Chat 1:1 (grup di roadmap).
- Jenis pesan: teks, gambar, emoji; berbagi ringkasan transaksi atau target sebagai kartu (P2, atas persetujuan pengirim).
- **Status pesan:** terkirim (1 centang), diterima (2 centang), **dibaca** (2 centang hijau) dengan waktu baca.
- **Indikator mengetik** realtime ("Raka sedang mengetik…") dengan animasi tiga titik.
- Status online/terakhir dilihat (menghormati privasi).
- Pesan tertunda saat offline, dikirim otomatis saat online (status jam), dengan *retry*.
- **Notifikasi push** pesan baru (nama pengirim + cuplikan, dapat disembunyikan), notifikasi dibisukan per percakapan, badge jumlah belum dibaca, ketuk membuka ruang chat yang tepat.
- Hapus pesan untuk saya / untuk semua (batas waktu), balas pesan (reply), reaksi emoji (P2).
- Realtime memakai Supabase Realtime (Broadcast/Presence untuk mengetik & online, Postgres changes untuk pesan); keamanan dengan Row Level Security sehingga hanya peserta percakapan yang dapat membaca.
- Moderasi dasar: blokir, laporan, dan batas pengiriman untuk mencegah spam.
- Chat tidak otomatis memuat data keuangan; berbagi data bersifat opt-in per item.

### 6.15 Pusat Notifikasi (P1)

Riwayat semua notifikasi (cicilan, target, anggaran, chat, sistem), dikelompokkan per hari, dapat ditandai dibaca dan diatur dari Pengaturan.

### 6.16 App Shell & Pengalaman Visual (P0)

- App bar native: judul besar collapsing; aksi kanan atas berupa ikon notifikasi (badge, lonceng bergoyang saat ada notifikasi baru) dan ikon more (menu native).
- Tab bar native melayang dengan 4 item dan indikator "cair" yang bergeser saat pindah tab; haptic ringan.
- FAB (+) native, bulat, melayang di kanan bawah di atas tab bar; menu aksi Manual / Suara / Scan Struk; sembunyi saat scroll ke bawah dan saat keyboard terbuka.
- Background gradien hijau beranimasi, tema terang dan gelap, transisi layar halus, count-up saldo, grafik tumbuh, skeleton loading.
- Responsif untuk ponsel, tablet, dan landscape; mendukung Dynamic Type, Reduce Motion, dan Reduce Transparency.
- **Kriteria penerimaan:** 60 fps stabil; komponen chrome tampil sebagai Liquid Glass native di iOS 26+ dan fallback rapi di versi lain; FAB tidak pernah menutupi konten atau tab bar.

## 7. Alur Pengguna Utama

**Onboarding pertama:** Splash → Onboarding → Register → verifikasi email → pilih mata uang → buat dompet pertama → izin notifikasi → Dashboard (dengan checklist "Catat transaksi pertama").

**Catat dengan suara:** Dashboard → ketuk FAB (+) → Suara → bicara → hasil ekstraksi → edit bila perlu → Simpan → animasi saldo diperbarui.

**Scan struk:** FAB (+) → Scan → foto → OCR → konfirmasi data → Simpan dengan lampiran.

**Bayar cicilan:** Notifikasi H-1 → ketuk → Detail cicilan → Tandai Bayar → pilih dompet → transaksi otomatis + sisa tenor berkurang.

**Tanya asisten AI:** Lainnya → Asisten → ketik/pilih chip → jawaban streaming dengan angka dan grafik mini.

## 8. Model Data (Garis Besar)

| Entitas | Atribut utama |
| --- | --- |
| `profiles` | id, username, display\_name, avatar\_url, banner\_url, bio, preferensi privasi, locale, theme |
| `wallets` | id, user\_id, nama, tipe, ikon, warna, saldo\_awal, mata\_uang, diarsipkan |
| `categories` | id, user\_id (null = bawaan), nama, ikon, warna, tipe |
| `transactions` | id, user\_id, wallet\_id, kategori\_id, tipe, nominal, tanggal, catatan, lampiran\_url, sumber (manual/suara/scan), recurring\_id |
| `budgets` | id, user\_id, kategori\_id, batas, periode |
| `saving_goals` | id, user\_id, nama, target, terkumpul, tenggat, ikon |
| `goal_deposits` | id, goal\_id, nominal, tanggal, wallet\_id |
| `installments` | id, user\_id, nama, total, tenor, tenor\_terbayar, nominal\_bulanan, tanggal\_jatuh\_tempo, bunga, status |
| `installment_payments` | id, installment\_id, tanggal, transaction\_id |
| `conversations` | id, tipe, dibuat\_pada |
| `conversation_members` | conversation\_id, user\_id, dibisukan, terakhir\_dibaca |
| `messages` | id, conversation\_id, sender\_id, isi, tipe, status, dikirim/diterima/dibaca\_pada |
| `blocks` / `reports` | pemblokiran dan laporan pengguna |
| `notifications` | id, user\_id, tipe, payload, dibaca |
| `device_tokens` | user\_id, token, platform |
| `ai_conversations` / `ai_messages` | riwayat asisten AI per pengguna |

Semua tabel memakai Row Level Security berbasis `user_id`; nominal disimpan sebagai bilangan bulat satuan terkecil untuk menghindari galat desimal.

## 9. Persyaratan Non-Fungsional

- **Performa:** 60 fps, cold start < 2 dtk, daftar 10.000 transaksi tetap mulus (lazy loading/pagination).
- **Offline-first:** pencatatan, dashboard, dan pengingat cicilan berfungsi tanpa internet; sinkronisasi dengan penyelesaian konflik *last-write-wins* per field.
- **Keamanan:** TLS, enkripsi data at-rest, token di secure storage, RLS, validasi di server, rate limiting, tanpa API key di klien.
- **Privasi & kepatuhan:** UU Pelindungan Data Pribadi (UU PDP), kebijakan privasi, persetujuan eksplisit, hapus akun dan data, ekspor data pengguna.
- **Aksesibilitas:** VoiceOver/TalkBack, Dynamic Type, kontras WCAG AA, dukungan Reduce Motion/Transparency.
- **Kompatibilitas:** iOS 15+ (liquid glass native pada iOS 26, fallback pada versi lain), Android 8.0+ (API 26).
- **Keandalan:** crash reporting (Sentry/Crashlytics), monitoring Edge Function, backup database harian.
- **Lokalisasi:** Indonesia (default) dan Inggris; format rupiah (Rp 1.250.000).

## 10. Analitik & Instrumentasi

Event: `signup_completed`, `first_transaction_added`, `transaction_added` (sumber), `voice_used`, `scan_used`, `goal_created`, `installment_paid`, `report_exported`, `ai_message_sent`, `chat_message_sent`, `notification_opened`. Tanpa menyimpan nominal atau isi pesan pada analitik. Ada opsi menonaktifkan analitik di Pengaturan.

## 11. Roadmap & Milestone

| Fase | Cakupan | Estimasi |
| --- | --- | --- |
| **0 – Fondasi** | Spike `adaptive_platform_ui`, design system, setup Flutter + Supabase, CI/CD | 1–2 minggu |
| **1 – MVP inti** | Splash, onboarding, auth, dashboard, transaksi, multi wallet, pengaturan dasar | 4–5 minggu |
| **2 – Disiplin keuangan** | Saving goals, cicilan + notifikasi, anggaran, export report, profil | 3–4 minggu |
| **3 – Cerdas** | Voice transaction, receipt scanner, asisten AI + guardrail | 4 minggu |
| **4 – Sosial** | Chat realtime, status ketik/terbaca, push notification, blokir/laporan | 3–4 minggu |
| **5 – Polish & rilis** | Uji performa, aksesibilitas, beta (TestFlight/Play Internal), submit ke store | 2–3 minggu |

**Pasca v1:** wallet bersama, chat grup, impor mutasi (CSV/PDF), widget layar utama, Apple Watch/Wear OS, investasi dasar, gamifikasi (streak), Live Activities.

## 12. Risiko & Mitigasi

| Risiko | Dampak | Mitigasi |
| --- | --- | --- |
| Dukungan komponen liquid glass di `adaptive_platform_ui` belum lengkap | UI tidak konsisten | Spike di fase 0, widget kustom sebagai cadangan, abstraksi komponen sendiri |
| Biaya/latensi AI | Pengalaman lambat, biaya naik | Streaming, kuota, cache, model ringan untuk ekstraksi, penyedia dapat diganti (Gemini/9router) |
| Akurasi OCR/suara rendah | Pengguna kesal | Selalu ada layar konfirmasi dan edit |
| Notifikasi push tidak andal (khususnya Android hemat baterai) | Pengingat terlewat | Notifikasi lokal untuk cicilan, panduan pengecualian baterai |
| Privasi data keuangan dan chat | Kepercayaan hilang | RLS, minimisasi data, enkripsi, audit sebelum rilis |
| Kebijakan App Store (hapus akun, Sign in with Apple, UGC chat) | Ditolak review | Fitur hapus akun, blokir & laporan, syarat layanan sejak awal |
| Skala fitur terlalu besar | Jadwal molor | Prioritas P0/P1/P2, rilis bertahap per fase |

## 13. Pertanyaan Terbuka

1. Apakah chat hanya untuk pengguna yang berteman, atau terbuka lewat pencarian username?
2. Apakah AI boleh menjalankan aksi (membuat transaksi) di v1, atau hanya menjawab?
3. Apakah model bisnis gratis penuh, freemium, atau langganan (mis. batas AI & export)?
4. Apakah backend memakai Supabase seperti rekomendasi, atau layanan lain?
5. Gemini atau 9router sebagai penyedia utama AI? Perlu keputusan sebelum fase 3.
6. Nama paket/Bundle ID dan branding akhir (logo, ikon aplikasi).

## 14. Definisi Selesai (Release Criteria v1.0)

- Semua fitur P0 dan P1 lulus kriteria penerimaan.
- Tidak ada bug kritis/mayor terbuka; crash-free ≥ 99,5% pada beta.
- Uji pada minimal: iPhone dengan iOS 26, iPhone iOS 17/18, dan 3 perangkat Android (rendah, menengah, atas).
- Lulus checklist aksesibilitas, keamanan, dan privasi.
- Aset store (ikon, screenshot, deskripsi, kebijakan privasi) siap.

* App bar, tab bar, button, dan FAB (+) memakai komponen native `adaptive_platform_ui` dan sesuai `design.md`.
