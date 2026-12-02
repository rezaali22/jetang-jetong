-- Jetang Jetong: Kebijakan Privasi and Syarat Layanan, text and look from
-- the "Jetang Jetong – Kebijakan Privasi & Syarat Layanan" artifact
-- (2026-12-03), replacing the first drafts of 20261203020000_support_pages.sql.
--
-- New in the page format (see that file):
--   **bold**                 bold text (the artifact's list labels)
--   data.numbered = true     section headings are numbered 1, 2, 3 ...
--   data.footer              a line under the text (copyright and contact)
--
-- Run once in Supabase: Dashboard > SQL Editor > New query > paste > Run.
-- This OVERWRITES the privacy and terms rows (title, body, data). Running it
-- again after editing them in the Table Editor undoes those edits.

insert into public.app_pages (slug, locale, title, body, data) values
('privacy', 'id', 'Kebijakan Privasi',
$t$## Siapa kami
Jetang Jetong dibuat dan dikelola oleh RAH Creatives ("kami"). Kebijakan ini menjelaskan data apa yang kami kumpulkan saat kamu bermain, untuk apa, dan apa saja hakmu.

## Data yang kami kumpulkan
- **Akun:** ID akun dari Google atau Apple, nama, dan email yang kamu izinkan saat login.
- **Profil game:** username unik, nama tampilan, dan rentang umur yang kamu pilih.
- **Data permainan:** skor, progres, statistik minigame, dan riwayat room.
- **Data teknis:** model perangkat, versi sistem operasi dan game, laporan crash, serta alamat IP untuk koneksi online.
- **Donasi:** ID transaksi dan nominal dari Google Play. Kami **tidak** pernah menerima nomor kartu atau detail pembayaranmu.
- **Masukan:** isi pesan, tangkapan layar, dan info perangkat yang kamu kirim lewat menu Kirim Masukan.

## Untuk apa data dipakai
- Menjalankan akun, menyimpan dan menyinkronkan progres.
- Menjalankan mode bermain bareng dan room online.
- Memperbaiki bug dan menjaga game tetap lancar.
- Mencegah kecurangan, akun palsu, dan nama yang tidak pantas.
- Memproses donasi dan membalas masukanmu.
- Kami **tidak menjual** data pribadimu dan tidak memakainya untuk iklan bertarget.

## Berbagi dengan pihak lain
Kami hanya berbagi data dengan penyedia layanan yang membantu game berjalan: Google (login, Google Play Games, dan Google Play Billing), Apple (login di iOS), penyedia server dan penyimpanan, serta layanan laporan crash. Mereka hanya boleh memakai data sesuai instruksi kami. Kami juga dapat membuka data jika diwajibkan oleh hukum.

## Pemain anak-anak
Kami menanyakan umur saat pertama kali bermain. Untuk pemain di bawah 13 tahun, kami mengumpulkan data seminimal mungkin dan tidak menampilkan iklan yang dipersonalisasi. Orang tua atau wali dapat menghubungi kami untuk melihat atau menghapus data anak.

## Penyimpanan dan keamanan
Data dikirim lewat koneksi terenkripsi dan disimpan selama akunmu aktif. Jika kamu menghapus akun, data akan dihapus dalam 30 hari, kecuali catatan transaksi yang wajib kami simpan menurut hukum.

## Hak kamu
Sesuai UU No. 27 Tahun 2022 tentang Pelindungan Data Pribadi, kamu berhak meminta akses, memperbaiki, atau menghapus datamu, serta menarik persetujuan. Hapus akun bisa langsung lewat Pengaturan, lalu Kelola akun, lalu Hapus akun.

## Perubahan kebijakan
Jika kebijakan ini berubah, kami akan memberi tahu lewat game sebelum perubahan berlaku.

## Hubungi kami
Pertanyaan soal privasi? Kirim email ke halo@rahcreatives.id atau lewat menu Kirim Masukan.$t$,
'{"numbered": true, "footer": "© 2026 RAH Creatives · halo@rahcreatives.id"}')
on conflict (slug, locale) do update
  set title = excluded.title, body = excluded.body, data = excluded.data, published = true;

insert into public.app_pages (slug, locale, title, body, data) values
('terms', 'id', 'Syarat Layanan',
$t$## Menerima syarat ini
Dengan bermain Jetang Jetong, kamu setuju dengan Syarat Layanan ini dan Kebijakan Privasi kami. Jika tidak setuju, mohon jangan memakai game ini.

## Akun
Satu orang satu akun. Jaga akun Google atau Apple-mu tetap aman, karena semua aktivitas di akunmu menjadi tanggung jawabmu. Pemain di bawah 13 tahun harus bermain dengan izin orang tua atau wali.

## Main yang sportif
- Jangan curang, memakai aplikasi pihak ketiga, atau memanfaatkan bug dengan sengaja.
- Jangan memakai username atau nama yang kasar, SARA, atau meniru orang lain.
- Hormati pemain lain di room. Jangan mengganggu, mengancam, atau menipu.
- Pelanggaran dapat berujung peringatan, pembatasan fitur, atau penutupan akun.

## Hak cipta
Game, karakter, musik, dan logo Jetang Jetong adalah milik RAH Creatives. Kamu boleh membuat video atau streaming permainanmu, tapi tidak boleh menyalin atau menjual aset game.

## Donasi
- Donasi bersifat sukarela untuk mendukung pengembangan game.
- Donasi tidak memberi keuntungan apa pun di dalam game.
- Pembayaran diproses oleh Google Play (atau App Store di iOS) memakai saldo atau metode pembayaran di akunmu.
- Pengembalian dana mengikuti kebijakan Google Play atau App Store.

## Layanan online
Kami berusaha menjaga server tetap aktif, tetapi layanan bisa terganggu saat pemeliharaan atau gangguan teknis. Fitur dapat berubah, ditambah, atau dihentikan.

## Penghentian
Kamu bisa berhenti kapan saja dan menghapus akun lewat Pengaturan. Kami dapat menangguhkan akun yang melanggar syarat ini.

## Batasan tanggung jawab
Game disediakan "sebagaimana adanya". Sejauh diizinkan hukum, kami tidak bertanggung jawab atas kerugian tidak langsung akibat pemakaian game.

## Hukum yang berlaku
Syarat ini tunduk pada hukum Republik Indonesia.

## Perubahan dan kontak
Kami akan memberi tahu lewat game jika syarat ini berubah. Pertanyaan? Hubungi halo@rahcreatives.id.$t$,
'{"numbered": true, "footer": "© 2026 RAH Creatives · halo@rahcreatives.id"}')
on conflict (slug, locale) do update
  set title = excluded.title, body = excluded.body, data = excluded.data, published = true;

insert into public.app_pages (slug, locale, title, body, data) values
('privacy', 'en', 'Privacy Policy',
$t$## Who we are
Jetang Jetong is made and run by RAH Creatives ("we"). This policy explains what data we collect when you play, why, and what your rights are.

## Data we collect
- **Account:** your Google or Apple account ID, plus the name and email you allow at sign-in.
- **Game profile:** unique username, display name and the age range you choose.
- **Gameplay data:** scores, progress, minigame stats and room history.
- **Technical data:** device model, OS and game version, crash reports, and IP address for online play.
- **Donations:** transaction ID and amount from Google Play. We **never** receive your card number or payment details.
- **Feedback:** the message, screenshot and device info you send through Send Feedback.

## How we use data
- Run your account and save and sync your progress.
- Run play-together mode and online rooms.
- Fix bugs and keep the game running smoothly.
- Prevent cheating, fake accounts and offensive names.
- Process donations and reply to your feedback.
- We **do not sell** your personal data or use it for targeted ads.

## Sharing with others
We only share data with service providers that help run the game: Google (sign-in, Google Play Games and Google Play Billing), Apple (sign-in on iOS), our server and storage providers, and crash reporting. They may only use it as we instruct. We may also disclose data when the law requires it.

## Young players
We ask your age the first time you play. For players under 13 we collect as little as possible and show no personalised ads. Parents or guardians can contact us to see or delete a child's data.

## Storage and security
Data travels over encrypted connections and is kept while your account is active. If you delete your account, your data is deleted within 30 days, except transaction records we must keep by law.

## Your rights
Under Indonesia's Personal Data Protection Law (Law No. 27 of 2022) you can ask to access, correct or delete your data and withdraw consent. You can delete your account directly in Settings, then Manage account, then Delete account.

## Changes
If this policy changes, we will tell you in the game before the change takes effect.

## Contact us
Privacy questions? Email halo@rahcreatives.id or use Send Feedback.$t$,
'{"numbered": true, "footer": "© 2026 RAH Creatives · halo@rahcreatives.id"}')
on conflict (slug, locale) do update
  set title = excluded.title, body = excluded.body, data = excluded.data, published = true;

insert into public.app_pages (slug, locale, title, body, data) values
('terms', 'en', 'Terms of Service',
$t$## Accepting these terms
By playing Jetang Jetong you agree to these Terms of Service and our Privacy Policy. If you do not agree, please do not use the game.

## Accounts
One person, one account. Keep your Google or Apple account secure: you are responsible for activity on it. Players under 13 must play with a parent or guardian's permission.

## Play fair
- No cheating, third-party tools, or deliberately exploiting bugs.
- No offensive usernames or names, and no impersonating others.
- Respect other players in rooms. No harassment, threats or scams.
- Breaking these rules can lead to a warning, feature limits or account closure.

## Ownership
The game, characters, music and Jetang Jetong logo belong to RAH Creatives. You may make videos or streams of your play, but you may not copy or sell game assets.

## Donations
- Donations are voluntary and support the game's development.
- Donations give no advantage in the game.
- Payments are processed by Google Play (or the App Store on iOS) using the balance or payment method on your account.
- Refunds follow Google Play or App Store policy.

## Online service
We try to keep servers running, but service may be interrupted for maintenance or technical issues. Features may change, be added or be retired.

## Ending
You can stop at any time and delete your account in Settings. We may suspend accounts that break these terms.

## Limitation of liability
The game is provided "as is". To the extent the law allows, we are not liable for indirect losses from using the game.

## Governing law
These terms are governed by the laws of the Republic of Indonesia.

## Changes and contact
We will tell you in the game if these terms change. Questions? Contact halo@rahcreatives.id.$t$,
'{"numbered": true, "footer": "© 2026 RAH Creatives · halo@rahcreatives.id"}')
on conflict (slug, locale) do update
  set title = excluded.title, body = excluded.body, data = excluded.data, published = true;
