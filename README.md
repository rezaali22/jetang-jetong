# Jetang Jetong

Party game komedi berisi kumpulan minigame kilat bertema Indonesia, untuk HP.
Dibuat dengan Godot dan Blender oleh RAH Creatives.

> **Status:** tahap awal pengembangan. Alur menu, akun dan room Main Bareng
> sudah jalan; isi minigame belum. Target Android dan iOS, saat ini dibangun
> dan dites di Android.

## Yang sudah ada

- Layar pembuka: logo studio, lalu layar judul dengan siluet candi, musik dan
  efek suara orisinal
- Onboarding: tahun lahir dan nama tampilan
- Login Google lewat Supabase, satu akun satu perangkat
- Main Sendiri dan Lawan Bot (Santai / Sedang / Jago) dengan halaman pilih minigame
- Main Bareng: room dengan kode, undang teman lewat @username, host dan tamu, tombol Siap
- Poin peringkat per mode, total dan mingguan
- Bahasa Indonesia dan Inggris
- Pengaturan: musik, efek suara, getaran, bahasa, kualitas grafis, akun, dukungan

Belum ada: kerangka ronde (timer, skor, pindah ronde) dan isi minigame.

## Teknologi

- Godot 4.7.2, GDScript, renderer Mobile
- Blender untuk model 3D (`.blend` → `.glb`)
- Supabase untuk akun, room dan skor
- Plugin Android buatan sendiri untuk Google Sign-In dan halaman dukungan

## Menjalankan

Butuh Godot 4.7.2. `dev.sh` mencari Godot dari `$GODOT`, lalu `godot` di PATH,
lalu `~/.local/bin/godot`.

```bash
./dev.sh run        # jalankan game
./dev.sh editor     # buka editor Godot
./dev.sh test       # parse check + smoke test
./dev.sh apk        # build APK debug Android
./dev.sh phone      # build, pasang ke HP lewat adb, lalu jalankan
```

Build Android memakai `export_presets.cfg` milik masing-masing mesin (tidak
di-commit). Setup Supabase ada di [supabase/README.md](supabase/README.md).

## Struktur folder

| Folder | Isi |
|---|---|
| `src/` | Kode game per fitur: boot, menu, auth, lobby, minigames, dan lain-lain |
| `assets/` | Gambar, audio, model dan data (`.tres`) |
| `design/` | Game brief dan spesifikasi UX |
| `supabase/` | Migrasi database dan edge function |
| `addons/`, `tools/android-plugins/` | Plugin Android |
| `tools/` | Pipeline aset dan smoke test |
| `production/` | Catatan QA dan screenshot bukti |
| `.claude/`, `CLAUDE.md`, `project.yaml` | Workflow Claude Code dari template [Claude Code Game Studios](https://github.com/Donchitos/Claude-Code-Game-Studios). Dokumentasinya di [.claude/README.md](.claude/README.md) |

## Lisensi

Kode dan aset game: hak cipta dilindungi, semua hak dilindungi.
Isi folder `.claude/` berasal dari Claude Code Game Studios dengan lisensi MIT
([.claude/LICENSE](.claude/LICENSE)).
