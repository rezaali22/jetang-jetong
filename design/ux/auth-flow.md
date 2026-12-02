# UX Spec: Akun (cek umur, masuk dan daftar, profil)

> **Status**: UI jalan dengan layanan auth tiruan (mock). Google, Apple, dan server asli belum tersambung.
> **Dibuat**: 2026-12-01
> **Keputusan pemilik (2026-12-01)**: ada mode tamu; cek umur sebelum login; daftar email pakai email + kata sandi.
> **Kode**: `src/auth/`, gaya bersama di `src/core/jj_ui.gd` dan `src/core/jj_icon.gd`
> **Bukti**: `production/qa/evidence/auth-flow/`

> **Berubah 2026-12-02**: pemilik memilih onboarding versi prototipe. Pertama kali buka, pemain sekarang melihat **Umur → Nama** di `src/onboarding/` (gaya ungu-oranye, tanpa pilih jagoan dan tanpa login), lalu Menu. **Pengaturan → Kelola akun** sekarang membuka layar baru bergaya prototipe (`src/settings/account_screen.gd`): nama tampilan, @username unik (cek "Tersedia"), Google tersambung + "Putuskan", "Keluar dari akun", dan "Hapus akun" dengan ketik HAPUS. Tamu melihat "Hubungkan" ke Google dan "Hapus data di HP ini". Layar di dokumen ini hanya dibuka lewat "Hubungkan" (mulai di Gerbang); langkah **Akunmu** di dokumen ini tidak lagi dipakai dari menu. Back dari layar pertamanya kembali ke Menu, bukan keluar dari app. Setelah masuk, `auth_config.tres` → `next_scene_path` membawa ke Menu. Bukti layar baru: `production/qa/evidence/front-screens/`.

## 1. Ringkasan

Layar akun muncul setelah loading pertama kali (`boot_config.tres` → `next_scene_path`). Pemain baru menjawab tahun lahir, memilih cara masuk, lalu memilih jagoan dan nama panggilan. Pemain yang kembali tidak melihat form sama sekali: hanya "Halo lagi, {nama}!" sebentar, lalu masuk.

**"Daftar via Google" dan "Login via Google" adalah satu tombol**: "Lanjutkan dengan Google". Server yang tahu akun itu baru atau lama. Akun baru lanjut ke langkah profil; akun lama langsung masuk.

## 2. Alur

```
Buka pertama kali:  Umur ─► Gerbang ─┬─ Google / Apple ──► (baru) Profil ─► Perayaan ─► game
                                      │                     (lama) Halo lagi ─► game
                                      ├─ Email (Daftar | Masuk) ─► sama seperti di atas
                                      └─ Tamu ─────────────► Profil ─► Perayaan ─► game
Buka lagi:          Halo lagi ─► game
Profil belum disimpan (app ditutup di tengah): langsung ke Profil
```

Selama `next_scene_path` di `auth_config.tres` masih kosong, "game" adalah layar **Akunmu** (keluar, hapus akun, hubungkan tamu ke Google). Layar ini juga mengatakan bahwa minigame belum ada.

Tombol Back Android: Email → Gerbang; Profil → Gerbang (keluar dari akun yang belum selesai); konfirmasi hapus → batal; Umur, Gerbang, dan Akunmu → keluar dari app. `quit_on_go_back` dimatikan supaya Back tidak menutup game di tengah form.

## 3. Layar

| Langkah | Isi kartu | Reaksi jagoan (kiri) |
|---|---|---|
| Umur | "Kamu lahir tahun berapa?" Pilih dekade (1930-an s.d. 2020-an), lalu tahun. Dua ketukan, tanpa keyboard, tanpa nilai bawaan | "Kenalan dulu, yuk!" |
| Gerbang (dewasa) | Lanjutkan dengan Google · Lanjutkan dengan Apple (iOS saja) · Daftar pakai email · atau · Main dulu sebagai tamu · Syarat Layanan, Kebijakan Privasi | "Ayo main bareng!" |
| Gerbang (13 s.d. 17) | Sama, ditambah centang "Orang tua atau wali sudah mengizinkan aku bikin akun." Tombol akun pudar sampai dicentang; diketuk saat belum dicentang, kotak centangnya bergoyang | sama |
| Gerbang (di bawah 13) | Penjelasan bahwa akun butuh bantuan orang tua, satu tombol kuning "Main sebagai tamu" | "Main bareng, yuk!" |
| Email | Tab Daftar dan Masuk dalam satu kartu (pindah tab tanpa mengetik ulang). Email, kata sandi dengan tombol lihat, meteran kekuatan (Daftar), "Lupa kata sandi?" (Masuk) | Saat kata sandi diketik, yang lain merunduk: "Tenang, kami merem kok." |
| Profil | 8 jagoan (ubin kepala), nama panggilan terisi dari nama Google atau dadu, "Siap main!" | Jagoan terpilih tampil besar dengan papan nama; dadu: "Halo, aku Bang Ojol!" |
| Perayaan | Ledakan dari logo, jagoan, "Siap main, {nama}!", konfeti 2,6 detik. Ketuk untuk lewati | |
| Akunmu | Avatar, nama, cara masuk, email; Hubungkan ke Google (tamu) atau Keluar; Hapus akun dengan konfirmasi | "Minigame-nya lagi dimasak!" |

## 4. Field dan aturan

| Field | Google | Apple | Email | Tamu | Aturan |
|---|---|---|---|---|---|
| Tahun lahir | ya | ya | ya | ya | Sekali per HP, sebelum login. Tidak bisa diubah dari game |
| Email | dari Google | dari Apple (bisa alamat relay) | diketik | - | Dirapikan dan dikecilkan; format dicek; salah ketik domain umum ditawarkan perbaikannya |
| Kata sandi | - | - | diketik | - | Minimal 8 karakter, tanpa aturan simbol. Login salah selalu "Email atau kata sandi salah" (tidak membocorkan mana yang salah) |
| Nama panggilan | dari nama depan Google | dari nama Apple bila ada | dadu | dadu | 3 s.d. 16 karakter; huruf, angka, spasi, titik, garis bawah; daftar kata terlarang |
| Jagoan | pilih | pilih | pilih | pilih | Default acak dari 8 |

Yang tidak diminta: nama lengkap, nomor HP, jenis kelamin, alamat, foto.

Kapan dicek: saat field ditinggalkan dan saat submit, tidak setiap ketukan. Error hilang begitu field diedit. Nama panggilan dicek langsung karena tidak ada field lain yang menunggu.

## 5. Status loading dan error

| Kejadian | Yang tampil | Aksi yang ditawarkan |
|---|---|---|
| Menunggu server | Tombol yang diketuk: spinner + "Sebentar..."; tombol lain menunggu; balon "Bentar, lagi otw..." | - |
| Pemain menutup pemilih akun Google | Catatan kuning "Batal masuk. Coba lagi atau pilih cara lain." (bukan error) | - |
| Offline (Gerbang) | Banner merah, jagoan kaget "Waduh!" | Main sebagai tamu |
| Email sudah punya akun | Banner | Pindah ke tab Masuk (email tetap terisi) |
| Email terdaftar lewat Google | Banner | Pakai Google |
| Lupa kata sandi | "Kalau email itu terdaftar, link reset sudah kami kirim." (tidak membocorkan siapa yang terdaftar) | - |
| Akun Google sudah punya profil lain (saat tamu menghubungkan) | Banner | - |
| Link S&K atau privasi belum punya URL | Toast "Halaman ini belum tersedia." | - |

## 6. Aturan umur

- Umur dihitung dari tahun saja, dengan **umur termuda yang mungkin** (lahir 2013, dicek 2026, dihitung 12).
- **Sejak 2026-12-03 semua umur boleh main**, termasuk di bawah 13, lewat login Google yang wajib. `child_age` = 0, jadi tidak ada lagi jalur "hanya tamu". Akun Google anak di bawah 13 adalah akun Family Link yang diawasi orang tua.
- `child_age` sampai di bawah `adult_age` (18): centang izin orang tua hanya muncul di layar lama "Hubungkan" (tamu lama).
- Kedua angka ada di `auth_config.tres`. **Wajib dikonfirmasi ke ahli hukum sebelum rilis** (UU PDP 27/2022 memperlakukan di bawah 18 sebagai anak dan meminta persetujuan orang tua; ada juga PP 17/2025 dan kebijakan Families Google Play). Centang izin adalah pengaman ringan, bukan verifikasi orang tua.

## 7. Keputusan desain (alasan satu baris)

| Keputusan | Alasan |
|---|---|
| Kartu putih ber-outline tinta tebal + bayangan keras | Motif huruf di logo; tombol yang bisa ditekan "menonjol", field datar karena tempat mengetik |
| Kuning hanya untuk aksi utama dan pilihan aktif | Satu aksen; merah dan teal logo tidak lolos kontras sebagai teks, jadi teks error dan sukses memakai versi gelapnya |
| Tombol Google mengikuti tema terang Google (putih, garis #747775, logo G resmi) | Pedoman merek Google; satu-satunya tombol yang tidak memakai outline tinta |
| Jagoan bereaksi pada kejadian, bukan bergerak terus | Gerak punya arti (merunduk saat sandi, kaget saat error, sorak saat selesai); tidak ada gerak dekoratif di atas 5 detik |
| Satu kartu yang isinya berganti | Pemain melihat satu tempat yang berubah, bukan layar baru tiap langkah |
| Kartu lebar tetap 600 di kanan, jagoan mengisi sisa | HP panjang mendapat panggung lebih luas tanpa kartu melebar |
| Kartu naik mengikuti keyboard HP | Dalam landscape keyboard menutup sekitar separuh layar; jalur Google tidak butuh ketikan sama sekali |
| Tag "Mode uji: login tiruan" | Jujur: build ini tidak menyentuh akun Google asli |
| Tidak ada font baru | Memakai font yang sama dengan layar judul dan loading; font display menunggu art bible |

Aksesibilitas: target sentuh 72 px (sekitar 7,5 mm di HP 6,5"), cincin fokus keyboard terpisah dari outline tombol, Tab mengikuti urutan visual, Esc kembali, nama aksesibilitas pada tombol ikon, centang pada jagoan terpilih (bukan warna saja), animasi dimatikan bila HP meminta "kurangi animasi".

## 8. Yang jalan sekarang dan yang masih tiruan

| Bagian | Status |
|---|---|
| Kartu login di Title (`LoginDialog`), Kelola Akun, onboarding, ID/EN | Jalan |
| Login Google asli di Android (plugin `JJGoogleSignIn`, Credential Manager) + Supabase (`SupabaseAuthService`) | Terpasang 2026-12-03, **belum diuji di HP** |
| Nama tampilan dari nama Google (utuh bila muat 16 huruf, kalau tidak nama depan) dan @username wajib dan unik yang dibuat database Supabase saat akun pertama masuk (trigger `on_auth_user_created`: selalu minimal 2 angka, mis. `reza_ali_27`; bisa diganti di Kelola Akun dengan cek unik dan aturan yang sama, dijaga juga oleh constraint tabel); onboarding hanya menanyakan nama bila Google tidak memberi nama. Nama yang diganti pemain di Kelola Akun tidak ditimpa | Jalan (`AuthService.complete_profile`, saat login dan tiap game dibuka) |
| Sebelum login: Pengaturan > Akun dan Kelola Akun kosong, hanya tombol Google | Jalan |
| Profil di server (nama, @username, jagoan), cek username, keluar, hapus akun (Edge Function) | Terpasang; butuh SQL + Edge Function dijalankan di Supabase (`supabase/README.md`) |
| Desktop / editor | Login Google asli lewat browser (OAuth PKCE ke `localhost:47615`); `MockAuthService` hanya bila `use_mock = true` |
| Email, Apple, tamu | Tidak dipakai (login wajib, Google saja) |

## 9. Untuk login Google asli

Setup server dan Google Cloud: `supabase/README.md`.

- [x] Web client ID + Android client ID (SHA-1 debug) dan provider Google di Supabase.
- [x] Plugin Android v2 sendiri (`tools/android-plugins/jj-google-sign-in`, build: `tools/android-plugins/build_google_sign_in.sh`), Gradle build menyala.
- [x] Supabase memverifikasi ID token Google + nonce; klien tidak dipercaya.
- [ ] Jalankan SQL dan deploy Edge Function `delete-account`.
- [ ] Redirect URL `http://localhost:47615/auth/callback` di Supabase dan redirect URI `https://<project>.supabase.co/auth/v1/callback` di Web client Google (login desktop).
- [ ] Uji di HP dengan akun test user.
- [ ] SHA-1 upload key dan Play App Signing sebelum rilis.
- [ ] Consent screen: logo, URL privasi dan S&K, lalu publish (keluar dari mode Testing).
- [ ] **iOS** (nanti): plugin GoogleSignIn SDK + Sign in with Apple (Guideline 4.8).
- [ ] **Token**: refresh token di `user://` (privat per app di Android, tapi tidak terenkripsi). Pertimbangkan Keystore lewat plugin.
- [ ] Moderasi nama dan username terlarang di server (sekarang hanya di klien).

## 10. Kewajiban toko dan hukum (cek ke ahli hukum)

- [ ] Hapus akun: di dalam app (sudah ada di layar Akunmu) **dan** link web (Google Play). Isi juga Data safety form.
- [ ] Kebijakan Privasi dan Syarat Layanan (UU PDP), lalu isi `terms_url` dan `privacy_url`.
- [ ] App Privacy di App Store Connect.
- [ ] Data anak: batas umur di bagian 6.
- [ ] Pendaftaran PSE Lingkup Privat di Komdigi bila game punya akun dan server untuk pengguna Indonesia.

## 11. Tuning knobs (`assets/data/auth_config.tres`)

`child_age`, `adult_age`, `oldest_age`, `nickname_min`, `nickname_max`, `password_min`, `blocked_words`, `email_domain_fixes`, `nickname_firsts`, `nickname_seconds`, roster dan `spotlight_crop`, `terms_url`, `privacy_url`, `next_scene_path`, durasi (`swap_seconds`, `year_confirm_seconds`, `celebrate_seconds`, `welcome_back_seconds`), mock (`use_mock`, `mock_delay_seconds`, akun Google tiruan). Teks ada di `assets/data/auth_strings.csv` (en, id).

## 12. Acceptance criteria

- [x] Buka pertama kali: Umur → Gerbang; buka lagi setelah profil tersimpan: "Halo lagi" → masuk tanpa form.
- [x] Satu tombol Google untuk daftar dan masuk; akun baru ke Profil, akun lama tidak.
- [x] Di bawah 13 hanya tamu; 13 s.d. 17 wajib centang izin; tahun lahir tidak menghasilkan nilai bawaan.
- [x] Error email, sandi, nama tampil di bawah field yang salah; error server tampil sebagai banner dengan satu aksi.
- [x] Setiap tombol berbuat sesuatu; link yang belum punya halaman mengatakannya.
- [x] Teks lolos WCAG AA; target sentuh minimal 72 px; Tab, Enter, Esc bekerja.
- [x] Tata letak utuh di 16:9, 19,5:9, dan 4:3.
- [ ] Login Google asli di HP Android dan iOS (menunggu bagian 9).

## 13. Shortcut dev

Argumen setelah `--`: `--auth-reset`, `--auth-step=age|welcome|email|signin|profile|account|celebrate`, `--auth-age=child|teen|adult`, `--auth-guest`, `--auth-mock=offline|cancel`, `--auth-apple`, `--auth-seed=N`, `--auth-demo=decade|google|email-errors|password|dice|delete`.

Contoh: `godot --path . res://src/auth/auth_screen.tscn -- --auth-reset --auth-step=welcome --auth-age=teen --auth-apple`

## 14. Batasan yang diketahui

- Sticker jagoan beresolusi kecil (114 s.d. 226 px lebar). Pembesaran dibatasi 2,4×, jadi jagoan anak tampil lebih kecil; versi besar tetap agak lembut. Perlu sticker resolusi lebih tinggi.
- Tombol Google memakai font bawaan game, bukan Roboto seperti pedoman Google. Cek pedoman merek sebelum rilis.
- Belum ada gdUnit4 (`/test-setup`), jadi pemeriksaan logika baru dijalankan sebagai skrip sekali pakai.
