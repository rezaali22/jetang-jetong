# Game Brief: Jetang Jetong

## In your words
- Judul: "Jetang Jetong"
- Referensi: "bishi bashi"
- Genre: "party game komedi"
- "Jetang Jetong, party game komedi kumpulan minigame seperti Bishi Bashi, untuk Android dan iOS. amati tiru dan modifikasi Bishi Bashi dengan tema indonesia. Logo sudah ada di folder JETANG JETONG ASSET"
- "gamenya nanti kita buat fundamentalnya dulu, menggunakan blender dan godot"
- "2D dan 3D deh"
- "disclaimer seperti pada gambar 1 di awal buka game dan kemudian buka logo studio (to be confirm nama studio nya apa) lalu muncul seperti pada gambar 2 tapi pake logo jetang jetong dan bata bata nya diganti dengan sileut candi candi yg khas indonesia banget. dan ada tulisan klik untuk memulai"
- Disclaimer: "Indonesia + Inggris"; studio: "sementara buat jadi RAH Creatives"; isi minigame: "isi minigame nanti"
- "sementara hide dulu disclaimer jadi langsung ke nama studios, dan berikan jeda 3 detikperpindahan screen yg lebih smooth, dan buatkan juga 6 background now loading asset dipake nya nanti dengan backgroud yg indonesia banget dan lucu" (referensi: layar "Now Loading" bergaya Bishi Bashi)
- "setelah klik untuk memulai pas di klik muncul randow now loading tadi karena ada 6 jadi muncul random selama 5 detik"
- "tulisannya loading... aja deh jangan now loading"
- "lebih kecil tulisan loadingnya atau kalimatnya ubah jadi 1. tunggu bentar ya... 2. lagi otw... 3. sabar ya... 4. masih loading... 5. sebentar... 6. lagi siap siap? kalo bahasa inggrisnya tetep cuma loading aja mengikuti settingan bahasa di hp"
- "kasih backsound pas di RAH creatives, pas di logo jetang jetong coba tiru bishi bashi backsound funky music nuansa komedi pas di logo jetang jetong, pas di logo RAH creatives backsound kayak loading PS yg elegan"
- "pas klik memulai bisa gak pake sound efek ini [Jokowi kaget, myinstants]" → diganti efek "kaget" sintetis orisinal (klip asli: risiko hak cipta & suara tokoh nyata)
- Background dan kalimatnya: orang lagi mandi "Lagi otw..." · angkot ngetem "Masih loading..." · cewek lagi make up "Sabar ya..." · orang jongkok nunggu "Tunggu bentar ya..." · orang lagi usir kucing yg lagi buang air besar "Sebentar..." · cowok buka pintu seperti suami lagi nanya istrinya udah siap atau belum "udah siap?"

**Pitch:** Kumpulan minigame kilat yang kacau dan lucu, bertema Indonesia, untuk dimainkan di HP.

**Genre:** Party game komedi, koleksi minigame

**Controls:** Ketuk / geser / tahan di layar sentuh *(guessed)*

**Question:** Apakah kerangka ronde singkat (timer, skor, ronde berikutnya) terasa seru walau dengan minigame sementara?

**Hooks:** Tema Indonesia (siluet candi, kekacauan sehari-hari); komedi lewat ronde 5–10 detik *(guessed)*

## Look and references
- Look: Palet dari logo: navy, merah, kuning, teal; outline tebal navy; bentuk ledakan bintang. Siluet candi Indonesia di layar judul. Semua gambar digambar, bukan emoji.
- References: Bishi Bashi (rumus genre: ronde singkat, kacau). Minigame, karakter, dan tampilan dibuat orisinal.
- View: 2D dan 3D campuran, per minigame · Camera: ditentukan per minigame

## First minute
1. Disclaimer dwibahasa di layar hitam, lanjut otomatis *(guessed: ±4 detik)*.
2. Logo "RAH Creatives" muncul lalu hilang.
3. Layar judul: logo Jetang Jetong di depan siluet candi, "Klik untuk memulai" berkedip. Ketuk untuk masuk.
4. Ronde pertama dengan minigame sementara *(guessed)*.

## Challenge
Kerangka saja belum punya tantangan. Tantangan datang dengan minigame, sesudah fondasi jadi.

## Core loop
- Ronde singkat dimulai → player beraksi sebelum timer habis → skor dihitung → ronde berikutnya.

## Goal & fail state
- Kumpulkan skor tertinggi sepanjang sesi *(guessed)*.
- Sesi berakhir saat ronde habis / nyawa habis *(guessed)*.

## Features
- [x] Layar disclaimer dwibahasa (Indonesia + Inggris)
- [x] Layar logo studio (sementara "RAH Creatives")
- [x] Layar judul: logo, siluet candi, "Klik untuk memulai"
- [x] Layar judul versi prototipe: tombol "Klik untuk bermain", bahasa ID/EN, suara, pengaturan, versi dan studio (2026-12-02)
- [x] Onboarding: tahun lahir (dekade lalu tahun) lalu nama tampilan dengan dadu (2026-12-02)
- [x] Menu "pilih main": Main Sendiri dan Main Bareng (2026-12-02)
- [x] Pengaturan: musik, efek suara, getaran, bahasa, kualitas grafis, akun, dukungan (2026-12-02)
- [x] Lobi buat room dengan room tiruan dan bot; belum ada server (2026-12-02)
- [x] Musik judul final: "Jetang Jetong! (Tema Judul)" city pop brass, loop 43,6 dtk (96 ketukan, 132 BPM) (2026-12-02)
- [x] Loading versi prototipe: 4 adegan (kamar mandi "Udah otw...", ruang make up "Bentar lagi siap-siap...", kamar tidur "Bentar lagi otw...", depan rumah "Bentar lagi nyampe..."), teks ID/EN, progress bar; menggantikan 6 latar lama (2026-12-02)
- [x] Musik loading "Jeda Sebentar" (23, lofi, loop 43,6 dtk) dan musik menu utama "Menu Utama" (02, loop 30,5 dtk) (2026-12-02)
- [x] Suara tombol: pilihan besar "wuuung-weng" (27), tombol lain "pik!/pok!" (01/02) acak nada sedikit; "Klik untuk bermain" tetap efek "kaget" (2026-12-02)
- [x] Main Sendiri langsung ke halaman pilih minigame (15 minigame, 3 kolom, tile "Baru!") (2026-12-03)
- [x] Lawan Bot: satu lawan bot; pilih tingkat Santai/Sedang/Jago dulu, lalu "Pilih minigame" (2026-12-03)
- [x] Main Bareng sungguhan di Supabase: kode room unik, gabung pakai kode, undang akun lain lewat @username, host/tamu dengan tombol Siap, host pindah kalau host keluar (2026-12-03)
- [x] Tabel poin peringkat: poin per mode (sendiri, bot per tingkat, bareng per juara), total dan mingguan, papan per minigame; nilainya di tabel `game_rules` (2026-12-03)
- [x] Satu akun satu perangkat: login di perangkat lain mengeluarkan perangkat lama dengan alert "Akunmu dipakai di perangkat lain" (2026-12-03)
- [x] Form tidak tertutup keyboard HP: layar naik halus sampai field (dan tombolnya) ada di atas keyboard, di semua form (2026-12-03)
- [ ] Kerangka ronde: timer, skor, pindah ronde (minigame sementara)
- [ ] Input sentuh dan layout mobile Android/iOS
- [ ] Jalur aset Blender (.glb) ke Godot, dibuktikan dengan satu aset uji

## Keep
-

## Avoid
- Menyalin logo, karakter, minigame, atau gambar Bishi Bashi.
- Teks disclaimer yang disalin dari gambar referensi.
- Suara atau citra orang nyata (mis. klip tokoh publik) tanpa izin; klip dari situs soundboard tanpa lisensi.

## Out of scope
- Isi minigame (ditunda: "isi minigame nanti")
- Iklan dan IAP. Room Main Bareng sudah sungguhan (2026-12-03) tapi pakai polling, belum Realtime; room publik belum ada.

## Build order
1. Alur pembuka: disclaimer → logo studio → layar judul (membuktikan proyek Godot jalan, aset logo masuk, input sentuh)
2. Kerangka ronde dengan satu minigame sementara
3. Jalur aset Blender → Godot

---
**Kill condition:** Kalau ekspor ke Android belum jalan setelah dua kali percobaan. *(guessed)*

**Who it's for / what they feel:** Pemain kasual Indonesia yang mau tertawa bareng dalam sesi singkat. *(guessed)*

**Games you love / don't:** Love Bishi Bashi (rumus ronde singkat dan kacau).
