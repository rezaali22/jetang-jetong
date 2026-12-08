# Kolaborasi Jetang Jetong

Dokumen ini untuk siapa pun yang ikut mengerjakan repo ini, manusia maupun
Claude Code di akun lain. Isinya hal-hal yang tidak terlihat dari kode: status,
keputusan yang sudah dikunci, pekerjaan tertunda, dan jebakan teknis.

Memory Claude dan `production/session-state/` tersimpan lokal di mesin
masing-masing dan tidak ikut git. Semua konteks yang perlu dibagi harus ditulis
di sini.

> **Untuk Claude:** baca dokumen ini di awal sesi. Kalau kamu memutuskan atau
> menemukan sesuatu yang perlu diketahui kolaborator lain, tambahkan ke bagian
> yang sesuai dan cantumkan tanggalnya.

Terakhir diperbarui: 2026-12-08

---

## 1. Mulai kerja

1. Install Godot **4.7.2** (versi harus persis sama, lihat
   [engine-reference/godot/VERSION.md](engine-reference/godot/VERSION.md)).
2. Baca [README.md](../README.md), [design/game-brief.md](../design/game-brief.md),
   lalu dokumen ini.
3. `./dev.sh run` untuk menjalankan game, `./dev.sh test` sebelum menyerahkan
   pekerjaan.
4. Build Android butuh `export_presets.cfg` yang dibuat sendiri (tidak
   di-commit) dan SHA-1 keystore debug kamu didaftarkan di Android OAuth client
   Google Cloud. Tanpa itu login Google gagal dengan `[16] Account reauth failed`.
5. Blender (opsional) hanya untuk mengubah model di `assets/source/`.

## 2. Aturan kerja bersama

- **Commit dan push hanya dilakukan manusia.** Claude tidak boleh menjalankan
  `git commit` atau `git push`. Claude meninggalkan perubahan di working tree,
  melaporkan file yang berubah, dan boleh mengusulkan pesan commit.
- Pesan commit memakai Conventional Commits (`feat:`, `fix:`, `docs:`, ...).
- Jangan commit file sampah: APK/AAB, `*.keystore`/`*.jks`, `*:Zone.Identifier`,
  `*.blend1`, path absolut milik mesin pribadi. Nilai per mesin masuk ke file
  yang di-gitignore (`project.local.yaml`, `export_presets.cfg`) atau dicari
  otomatis oleh `dev.sh`.
- Root repo khusus untuk game. File bawaan template Claude Code Game Studios
  (README, LICENSE, CHANGELOG, dan lain-lain) tinggal di `.claude/`. Saat upgrade
  template, jangan sampai file itu kembali ke root.
- Sebelum mengerjakan area yang sama, kabari dulu supaya tidak bentrok
  (terutama `project.godot`, file `.tres` di `assets/data/`, dan migrasi Supabase).
- Migrasi Supabase baru selalu dibuat sebagai file baru dengan timestamp. Jangan
  mengubah migrasi yang sudah dijalankan.

## 3. Keputusan yang sudah dikunci

Ubah bagian ini hanya atas keputusan pemilik proyek.

### Akun dan login
- Login Google **wajib** untuk semua umur. Tidak ada mode tamu dan tidak ada
  tombol putuskan Google. Tombol **Hapus akun** tetap ada karena diwajibkan
  Google Play.
- Semua login lewat Google asli. Mock hanya aktif kalau `use_mock=true`. Di
  desktop login lewat browser (Supabase OAuth PKCE, callback
  `http://localhost:47615/auth/callback`).
- Nama tampilan diambil dari DB, kalau kosong dari nama Google lalu langsung
  disimpan ke DB. Nama tidak pernah diambil dari HP. Tidak ada nama acak.
- `@username` wajib, unik, dibuat oleh Supabase (trigger), minimal 2 angka, dan
  bisa diubah di Kelola Akun.
- Satu akun satu perangkat: sesi terakhir yang menang (`SessionGuard`,
  `src/auth/device_guard.gd`). Jalankan screenshot dengan `--no-session-guard`
  supaya sesi desktop tidak menendang HP.
- Detail lengkap: [design/ux/auth-flow.md](../design/ux/auth-flow.md).

### Tampilan dan karakter
- **Karakter di dalam game tidak memakai model 3D.** Pakai sprite/potret 2D atau
  2.5D yang dirender dari sumber 3D. GLB karakter tidak boleh ditaruh di folder
  yang di-import Godot (`assets/source/` punya `.gdignore`).
- Layar depan memakai kit PlayUi (`src/core/play_*.gd`), bukan JJUi.
- Loading screen 2.5D: layer terpisah, tanpa goyang atau zoom kamera, cuma
  lampu berkedip. Khusus taman bermain: ayunan berayun dan kawanan burung lewat.
- Rambut karakter: halus, bentuk hanya dari gradasi warna, tanpa garis tinta di
  dalam rambut, tidak ada rambut yang menembus topi.
- Referensi seperti Bishi Bashi atau karakter game lain hanya untuk energi dan
  suasana, tidak boleh ditiru.

### Konten
- Halaman Dukungan (masukan, privasi, syarat, donasi) diambil dari tabel
  Supabase `app_pages`. Ubah teks dengan mengedit baris DB, bukan kode.
- Donasi lewat Google Play Billing (produk `donasi_10000` sampai `donasi_100000`).

## 4. Pekerjaan tertunda

Status terakhir yang tercatat. Coret atau perbarui saat selesai.

| Item | Status | Catatan |
|---|---|---|
| Migrasi `20261203030000`, `040000`, `050000`, `060000` di Supabase live | Per 2026-12-03 belum dijalankan, cek ulang | Jalankan lewat SQL Editor; kunci publishable tidak cukup |
| Migrasi `20261208000000_cekih_minigame` | Belum diketahui | |
| Redeploy Edge Function `delete-account` | Belum | Langkah di [supabase/README.md](../supabase/README.md) |
| Produk donasi di Play Console | Belum dibuat | |
| Tes room Main Bareng di HP dengan dua akun asli | Belum | |
| Hasil minigame dikirim ke `ScoreService` (`submit_solo/bot/group`) | Belum dipanggil | |
| Kerangka ronde (timer, skor, pindah ronde) | Belum | Build order no. 2 di game brief |
| Teks privasi/syarat | Draf, perlu review hukum | |
| Aturan umur (UU PDP: di bawah 18 = anak) | Perlu review hukum | |
| Karakter: rig dan konversi material | Belum | `jj_duo.blend` belum di-rig |
| Karakter "cewek futuris" (prefix `F_`) | Belum masuk repo, desain belum disetujui | Masih di mesin pemilik |

## 5. Arsitektur singkat

- `src/` dibagi per fitur: `boot`, `auth`, `onboarding`, `menu`, `lobby`,
  `minigames`, `score`, `settings`, `support`, `loading`, `core`.
- Nilai gameplay dan konfigurasi ada di `assets/data/*.tres`, tidak di-hardcode.
- Room Main Bareng: Godot tidak punya client Supabase Realtime, jadi room
  disinkronkan dengan polling `room_poll` (sekaligus heartbeat) di
  `SupabaseRoomService`. Semua penulisan lewat RPC security-definer.
  `room_max_players` dan `room_code_length` di tabel `game_rules` harus sama
  dengan `lobby_config.tres`.
- Poin peringkat diatur di tabel `game_rules`.

## 6. Pipeline aset

- **Karakter lineup:** `tools/asset-pipeline/build_characters.py` dari
  `assets/source/characters/lineup.{png,fbx}` menghasilkan sticker 2D di
  `assets/images/characters/`.
- **Potret koboi:** dirender dari `assets/source/characters/koboi_rigged.glb`
  (skeleton 22 tulang gaya Mixamo) dengan Blender mode background
  (`blender -b --factory-startup -P script.py`).
- **Loading screen:** `tools/asset-pipeline/extract_loading_scenes.py
  <index.html>` memecah scene dari artifact prototipe menjadi layer dan `.tres`.
- **Video Get Ready:** layar CSS dari artifact prototipe direkam per frame
  (`tools/asset-pipeline/capture_get_ready.mjs`), lalu di-encode ke
  `assets/video/get_ready_N.ogv` dengan Movie Maker (`frames_to_ogv.gd`). Kalau
  desain berubah, rekam ulang; jangan dibuat ulang dengan node native.

Artifact claude.ai (prototipe, desain logo dan halaman dukungan) ada di akun
pemilik proyek. Minta pemilik membagikannya kalau kamu perlu sumber desainnya.

## 7. Jebakan teknis

**Godot 4.7.2**
- `@export var x: PackedStringArray = []` kehilangan nilainya di APK hasil
  export (desktop normal, HP kosong). Selalu pakai `PackedStringArray()` /
  `PackedColorArray()`. Setelah membetulkan script, hapus baris resource itu di
  `.godot/exported/<id>/file_cache` dan file `export-*-<nama>.res`-nya, kalau
  tidak versi kosong lama ikut terkirim lagi.
- Resource yang punya array bertipe kelasnya sendiri (`Array[LoadingLayer]` di
  dalam `LoadingLayer`) membuat leak saat keluar dan `./dev.sh test` gagal.
  Pakai `Array[Resource]` lalu cast saat dibaca.
- Importer glTF hanya memakai vertex color sebagai albedo kalau material tidak
  punya tekstur. Pakai swatch di tekstur.
- Loader JPEG Godot menolak tekstur JPEG dari exporter glTF Blender 5.3
  (err 43). Encode ulang tekstur dengan `save_jpg_to_buffer` Godot.
- `DisplayServer.accessibility_should_reduce_animation()` mengembalikan int
  (1/0/-1), bukan bool.
- Kualitas video Movie Maker hanya dibaca dari `project.godot`, dan autoload
  game merusak run `--script`. Encode dari proyek sementara.

**Blender dan alat lain**
- Font Baloo 2 variable menggambar garis putih di dalam huruf ber-stroke di
  Chromium. Pakai instance statis wght=800 (`fonttools varLib.instancer
  --remove-overlaps`).
- Outline inverted-hull (modifier solidify `Outline`) ikut kena `ray_cast` dan
  tidak terekspor ke glTF apa adanya.

**WSL2 dan Android**
- adb Linux di WSL2 tidak melihat perangkat USB. Pakai `adb.exe` Windows; kalau
  port 5037 tidak bisa di-bind, pakai `-P` dengan port lain. Salin APK ke path
  Windows dulu sebelum `install`.
- Package Android: `com.rahcreatives.jetangjetong`.

## 8. Log keputusan dan temuan

Tambahkan baris baru di paling atas.

| Tanggal | Siapa | Catatan |
|---|---|---|
| 2026-12-08 | Pemilik + Claude | Dokumen kolaborasi dibuat dari memory lokal Claude pemilik |
