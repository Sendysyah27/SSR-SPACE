# Input Melayang, Ikon SVG Premium, Pilihan Font, dan Suara Live (2026-12-15)

Status: arah disetujui owner (paket satu rilis 2.87.0, font bundel saja, fokus asisten pada Asisten Suara); builder check selesai 2026-12-15 dan kelima temuannya diputuskan sebagai calls desain di bagian 5, 6, 7, dan 8 (gerbang offline dan grace final juga di jalur mikrofon TxInputSheet, dua aset chevron terpisah, font berlaku untuk semua slot teks termasuk numerik tanpa pengecualian, label melayang hanya untuk field berlabel pendek existing, daftar site ikon Material yang bermigrasi ditutup eksplisit). Disetujui owner 2026-12-15 bersama plan pelaksananya.
Spec induk: `2026-12-15-ios-hybrid-design.md` dan `2026-12-15-glass-premium-design.md` tetap berlaku kecuali yang diubah eksplisit di sini.

## 1. Intent dan alasan

Berangkat dari screenshot terbaru owner (Beranda gelap dengan sheet Aksi Cepat terbuka, 2026-12-15 19:14) dan permintaan lanjutan owner, ada lima pekerjaan dalam satu rilis:

1. Semua design input melayang tanpa background, pada bagian input yang ditunjuk SS (sheet input).
2. Ikon diganti dengan SVG premium hasil generate, sekaligus memperbaiki ikon rusak yang terlihat di SS.
3. Fitur pilihan font di Pengaturan.
4. Perbaikan Asisten Suara yang masih gagal terus menurut owner.
5. Desain asisten suara live: teks terbaca langsung saat user masih berbicara.

Temuan akar dari recon kode dan SS, yang menjadi acceptance rilis ini:

- **Ikon rusak (penyebab langsung tampilan SS).** Tiga tile Aksi Cepat (Tambah Transaksi, Scan Struk, Asisten Suara) tampil sebagai glyph kotak-silangan. Akarnya: `_QaSheet` menggambar ikon dengan `Icon()` polos untuk `AppIcons.*` yang berjenis font Phosphor Duotone, padahal font itu sudah tidak dibundel (hanya Phosphor Fill yang terdaftar di pubspec). Ikon yang lolos adalah yang terpetakan ke SVG Coolicons lewat `DuoIcon` atau ikon Material asli. Pola cacat yang sama mengintai di semua call site `Icon(AppIcons...)` polos, termasuk ikon mikrofon besar di sheet suara (`voice_listening_sheet.dart:231`).
- **Suara tidak terbaca live.** Native recognizer sudah mengirim partial result (`onPartialResults` dengan `EXTRA_PARTIAL_RESULTS true` di injeksi CI untuk Kotlin dan Java), dan callback Dart `VoiceNative.onResult(words, final)` sudah membedakannya, tetapi sheet suara tidak pernah merender `_words` sama sekali di UI-nya. User berbicara dan hanya melihat hint statis.
- **Suara gagal karena gate offline pasif.** `_prepare` di sheet suara gagal total (`vc_offline`) sebelum izin dan start bila `netOnline.value == false`. Flag itu pasif: ia hanya berubah bila panggilan service nyata gagal/berhasil, sehingga satu kegagalan jaringan lampau dapat menguncinya false sampai panggilan lain berhasil, dan recognizer tidak pernah diberi kesempatan mencoba padahal ia memiliki jalur error jaringan sendiri yang jujur.
- **Hasil final bisa hilang saat stop.** `_onStop` memanggil `stop()` yang di native langsung `stopListening()` lalu `destroy()`, kemudian Dart langsung mem-parse `_words`. recognizer yang hanya mengirim hasil final tanpa partial akan kehilangan hasil akhirnya karena destroy mendahului callback.
- **Font terpusat sebagian.** Hanya 33 situs eksplisit `fontFamily: SsrFonts.body` di 4 file (`app_theme.dart`, `beranda_screen.dart`, `primary_button.dart`, `status_chip.dart`) plus pemakaian `DribTokens.fontFamily` di gaya angka. Sisanya mewarisi tema, sehingga pemilih font layak dibuat tanpa rombak total.

Design Read: aplikasi keuangan phone-first pemakai Indonesia, mode Operate, bahasa visual iOS hibrida plus kaca terukur dari rilis sebelumnya, kini dengan input melayang, ikon stroke premium, font yang bisa dipilih user, dan suapan suara live. Dial tetap ENERGY 1 / RHYTHM 2 / MOTION 1; animasi yang bertambah hanya umpan balik fungsional mikrofon dan thumb segmented existing.

## 2. Goals, non-goals, anti-goals

Goals:

1. Tidak ada lagi ikon tofu di seluruh app: semua call site ikon aplikasi dirender lewat satu dispatcher yang benar (SVG terpetakan, atau font bila memang jenisnya font, atau ikon Material bila memang Material), dibuktikan grep audit di akhir.
2. Ikon utama tampil sebagai set SVG premium garapan baru yang konsisten (grid 24, stroke seragam, sudut membulat), menimpa pemetaan Coolicons lama untuk ikon-ikon utama itu.
3. Field input di sheet input dan sheet Ollo melayang tanpa latar isian: label kecil di atas, teks langsung di permukaan sheet, garis bawah hairline yang hanya menebal menjadi aksen saat fokus.
4. Pengaturan memiliki kartu pilihan font dengan pratinjau langsung per opsi, pilihan bertahan antar sesi, dan seluruh teks aplikasi benar-benar berubah font (bukan hanya contohnya).
5. Asisten Suara tidak lagi gagal karena alasan kode yang teridentifikasi di bagian 1, dan kegagalan apa pun yang tersisa di device menampilkan kode diagnostik yang tepat, bukan pesan generik.
6. Saat berbicara di sheet suara, teks terdengar tampil langsung dan dapat dibaca (interim vs final dibedakan visual), plus pratinjau uraian nominal/kategori/dompet yang ikut berubah.

Non-goals:

1. Chat AI teks tidak diubah dalam rilis ini (provider, fallback, dan prompt sama persis). Fokus asisten sesuai konfirmasi owner adalah Asisten Suara.
2. Tidak menggambar ulang seluruh katalog ikon Coolicons yang panjang. Set garapan baru hanya untuk ikon utama daftar bagian 5; ekor panjang tetap Coolicons existing.
3. Font baru dari unduhan tidak ditambahkan: daftar font memakai aset yang sudah dibundel (pilihan owner).
4. Form di Pengaturan dan layar lain di luar sheet input tidak ikut dibuat melayang; cakupannya hanya input di bagian yang ditunjuk SS.
5. Tidak ada dep pub baru, migration, perubahan service/data, atau string kunci baru di luar kunci yang benar-benar diperlukan untuk label kartu font dan status suara live (kunci baru bila perlu mengikuti pola `st_font_*` dan `vc_*` existing, ID+EN).

Anti-goals (hasil gagal meski kode selesai):

1. Satu ikon garapan terlihat amatiran dan menurunkan rasa premium dibanding Coolicons yang digantikannya pada permukaan yang sama.
2. Pilihan font hanya mengubah contoh di kartu pengaturan, bukan teks aplikasi keseluruhan.
3. Teks interim suara tampil tetapi uraian akhir berubah senyap tanpa kesempatan koreksi, atau draft suara terkirim ganda.
4. Field melayang membuat batas field tak terlihat saat tidak fokus sampai pengguna tidak tahu mana yang bisa diketuk, atau kontras label melayang turun di bawah AA di atas permukaan sheet terang/gelap.
5. Perbaikan suara menutupi penyebab device-spesifik dengan pesan lebih umum, bukan lebih jujur.

## 3. Constraints

1. Antislop DURING tetap aktif sesi ini. Override dosis kaca dari rilis glass tidak berubah; pekerjaan ini tidak menambah permukaan kaca baru di luar daftar tertutup spec glass. Ikon garapan wajib lolos uji visual yang sama dengan Coolicons yang digantikan: bila sebuah ikon garapan terbukti lebih jelek dari pendahulunya pada screenshot QA, pendahulunya dikembalikan untuk ikon itu saja.
2. `flutter_svg` sudah menjadi dependensi; aset SVG baru tinggal di `assets/icons/premium/` dan didaftarkan di pubspec assets existing section. Tidak ada generator ikon runtime dan tidak ada file ikon hasil unduhan pihak ketiga di rilis ini; semua path digambar dalam kode oleh implementer sebagai aset teks.
3. Native suara hanya diubah pada blok injeksi CI existing di `.github/workflows/apk.yml` untuk channel `ssr_space/voice`, pada kedua varian Kotlin dan Java secara simetris, dengan assert keras existing yang tetap lolos. Perilaku stop final-wait adalah satu-satunya perubahan semantik native.
4. `flutter` tidak terpasang di Termux: analyze/test adalah gate CI, sedangkan bukti lokal adalah grep audit, parse-check dart format, dan aritmetika kontras. Screenshot device owner adalah gate visual terakhir untuk ikon garapan, input melayang, kartu font, dan sheet suara live.
5. Aturan proyek: satu bump versi `2.87.0+318` identik di pubspec dan `AppInfo.version`, entri changelog mengikuti pola file saat ini (ID + EN + stamp versi terpasang), catatan AGENTS/AUDIT lokal bergabung dengan commit rilis ini.
6. Kontrak perilaku yang tidak boleh berubah: parsing ketik-cepat (`parseQuickInput`, `normalizeSpoken`), pemetaan dompet default dari fix 2.86.1, locale attempts suara existing, pesan error suara existing untuk permission/offline/tidak terdengar, dan semua callback sheet input selain sumber teks interim.

## 4. Pendekatan dan keputusan owner

### 4.1 Paket (dipilih owner: semua satu rilis)

1. Semua satu rilis 2.87.0 (DIPILIH): kelima pekerjaan dalam satu spec, satu plan, satu branch, satu push. Tradeoff: review permukaan besar, tetapi permukaan-permukaan ini saling bersentuhan (sheet input memakai ikon premium dan suara live sekaligus), jadi rilis terpisah akan menyentuh file yang sama dua kali.
2. Bertahap (ditolak): rilis kecil fix ikon rusak dan suara dulu. Tradeoff: lebih cepat sampai, tetapi sheet input dibuka dua kali dan screenshot QA dua kali.

### 4.2 Ikon (rekomendasi yang disetujui lewat paket)

1. DSP-1 dispatcher + set garapan untuk ikon utama (DIPILIH sebagai rekomendasi): widget dispatcher `SsrIcon` (nama final mengikuti pola repo) yang memilih renderer berdasarkan jenis data ikonnya, set SVG garapan baru untuk daftar ikon utama bagian 5, dan pemetaan yang sudah ada (Coolicons) tetap dipakai untuk semua ikon lain. Call site lama yang memakai `DuoIcon` dan `Icon` polos dimigrasi ke dispatcher, sehingga pola cacat tidak bisa kembali.
2. Ganti total semua ikon dengan garapan (ditolak): sekitar 45 ikon termasuk yang rumit (gear, wallet, eye) digambar dari nol. Risiko kualitas tidak konsisten dan waktu review visual besar, sementara Coolicons existing untuk ekor panjang sudah merupakan set profesional yang sama bahasanya dengan garapan stroke 24px.
3. Perbaiki pemetaan saja tanpa garapan baru (ditolak oleh permintaan owner): cukup mengganti `Icon` menjadi `DuoIcon` di site yang rusak. Ini menyelesaikan tofu tetapi mengabaikan permintaan eksplisit ikon premium baru.

### 4.3 Font (dipilih owner: bundel saja)

Opsi kartu font: `system` (default platform, Roboto di Android), `pjs` (Plus Jakarta Sans, default app), `fraunces` (serif editorial), `anton` (display padat, diperlihatkan dengan peringatan keterbacaan kecil di kartu). Nilai default `pjs` persis sama dengan perilaku hari ini sebelum user memilih.

### 4.4 Suara (fokus dikonfirmasi owner: Asisten Suara)

Perbaikan akar di bagian 1 (gate offline pasif, final-result grace saat stop, diagnostik kode di layar error) plus desain live. Chat AI teks tidak disentuh.

## 5. Ikon SVG premium garapan

1. **Gaya.** Grid 24x24, stroke seragam 1.8, ujung dan sambungan membulat (`stroke-linecap/linejoin round`), tanpa isian selain titik/aksen kecil yang memang bagian dari ikonnya. Warna tidak dihardcode di aset: semua jalur memakai `currentColor` semantik SVG agar `ColorFilter.mode` existing di `DuoIcon` tetap bekerja persis seperti Coolicons hari ini. Kontras bentuk: ikon garapan harus terbaca pada ukuran 20dp di atas permukaan terang maupun gelap karena digambar stroke tebal relatif terhadap Coolicons 1.5 tipisnya.
2. **Daftar ikon utama garapan (tertutup, tidak meluas tanpa amendemen):** navigasi dan aksi: `home`, `transactions` (daftar dua arah), `budget` (pie), `reports` (batang), `add` (plus), `scan`, `voice` (mic), `chat` (robot/bubble untuk Chat AI yang hari ini Material), `settings` (gear), `eye`, `eyeOff`, `search`, `close`, `check`, `trash`, `lock`, `calendar`, `wallet`, `chevronLeft` dan `chevronRight` (dua aset terpisah mengikuti codepoint existing `monthPrev`/`monthNext`/`chevron` yang memang berbeda), `arrowDown`, `arrowUp`, `docOcr` (dokumen bergaris untuk Scan OCR), `backspace`, `camera` (tombol scan di sheet input). Ikon mikrofon memakai aset `voice` yang sama di semua permukaan. Setiap aset adalah file teks `.svg` di `assets/icons/premium/` dengan nama `<snake_name>.svg`.
3. **Pemetaan.** `CoolSvg.pathForCodePoint` (atau pemeta penggantinya di file yang sama) diperiksa lebih dulu untuk codepoint ikon utama: bila aset garapan ada, path itulah yang dikembalikan; bila tidak, pemetaan Coolicons existing berlaku persis. `DuoIcon` tidak berubah API-nya. Aset garapan yang gagal lolos QA visual device dikembalikan pemetaannya ke Coolicons lama untuk ikon itu saja, dan keputusan itu dicatat di report task ikon, bukan dibiarkan.
4. **Dispatcher.** Widget baru `SsrIcon(IconData icon, {double? size, Color? color})` di `app_icons.dart` berdampingan dengan `DuoIcon`: bila `icon.fontFamily == kPhosphorDuotoneFamily` ia mendelegasikan ke `DuoIcon` (jalur SVG terpetakan dan fallback font-nya), selain itu ia menggambar `Icon` Material polos. Semua call site `Icon(AppIcons...)`, `Icon(icon)` berparam generik yang terbukti menerima `AppIcons`, dan tile `_QaSheet` dimigrasi ke dispatcher ini. Call site yang murni memakai ikon Material hanya dimigrasi bila konsepnya adalah ikon utama garapan dalam daftar tertutup ini: tile Chat AI dan Scan OCR pada `_QaSheet`, ikon chat AppBar Beranda, tombol kamera sheet Ollo, dan ikon kamera `ocr_scan_sheet.dart`; untuk itu `AppIcons` mendapat konstanta baru `chat`, `docOcr`, dan `camera` (codepoint bebas yang belum terpakai di katalog existing, diverifikasi plan dari daftar codepoint file itu) yang masuk peta SVG garapan pada butir 3. Avatar robot dan ikon sejenis di dalam layar Chat AI serta ilustrasi feature intro TIDAK diubah (layar chat di luar scope rilis ini).

## 6. Input melayang tanpa background

Lingkup: hanya field input di `TxInputSheet` dan sheet Ollo (`ollo_entry_sheet.dart`), yaitu judul, catatan, quick input, dan baris nilai dompet/kategori yang hari ini berupa kotak isian. Field di Pengaturan, auth, dan form lain tidak berubah.

1. **Bentuk.** Tanpa isian kotak: teks field langsung di atas permukaan sheet (sheet tetap grouped/kartu existing), garis bawah hairline separator yang tidak terlihat saat diam dan menjadi aksen primer 1.5 saat fokus. Label statis kecil 11-12 secondary di atas nilai HANYA ditambahkan pada field yang sudah mempunyai string label/hint pendek existing, dan teks labelnya memakai ulang kunci string yang sama dengan hint itu (tanpa kunci baru); field yang hint-nya kalimat panjang (ketik-cepat dan catatan Ollo) dikecualikan dari label tambahan dan cukup bergaya garis bawah dengan hint di dalamnya. Ikon pendamping field tetap di kiri seperti sekarang. Tinggi sentuh field tetap minimum 44.
2. **Keadaan.** Error memakai garis bawah destruktif plus teks error existing di bawah field (helper text lama dipertahankan posisinya). Nilai terisi tidak pernah mengandalkan placeholder untuk terbaca. Kontras label 11px di atas kedua permukaan sheet memakai pasangan secondary yang sudah terverifikasi di glass ( Task 1 rilis glass), dan garis fokus memakai primer token per tema.
3. **Yang tidak berubah.** Controller, validasi per field, error anchoring existing, parser ketik-cepat, pilihan dompet/baris nilai (sudah menjadi baris label-nilai dari fix wave 2.85), numpad, dan susunan langkah wizard. Migrasi ini murni dekorasi field: `InputDecoration` yang dipakai kedua sheet diselaraskan ke satu dekorasi melayang bersama di tema atau helper lokal, bukan mengutak-atik logika field.
4. **Tile Aksi Cepat.** Pada sheet yang sama di SS, tile ikon yang hari ini berupa kotak berwarna ikut kehilangan latarnya sejalan dengan bahasa melayang: ikon premium dan label langsung di atas permukaan sheet (tile tetap dapat diketuk 48+ dengan ripple), warna aksinya dipertahankan hanya pada glyph-nya. Ini satu-satunya permukaan di luar form yang ikut dalam rilis ini, karena menempel pada temuan SS yang sama.

## 7. Pilihan font di Pengaturan

1. **Opsi dan persistensi.** Notifier baru `appFontFamily` di `lib/services/app_settings.dart` (nilai `system|pjs|fraunces|anton`, default `pjs`, validasi fail-safe ke `pjs` untuk nilai rusak) dengan kunci prefs `app_font_family`, dimuat di `loadAppSettings` existing dan ditulis setter simetris seperti setting lain. `SsrFonts.body` tetap bernilai `'PlusJakartaSans'` sebagai konstanta kompatibilitas; nilai efektif untuk tema adalah resolusi notifier: `system` berarti `null` (default platform), `pjs` berarti `PlusJakartaSans`, `fraunces` berarti `Fraunces`, `anton` berarti `Anton`.
2. **Penerapan tema.** `AppTheme.light()` dan `dark()` membaca resolusi notifier saat dipanggil untuk mengisi `fontFamily` tema dan keluarga pada `textTheme.apply(fontFamily: ...)` untuk semua slot. `main.dart` membungkus `MaterialApp` dengan pendengar notifier yang sama polanya dengan pendengar fontScale/locale existing, sehingga perubahan pilihan membangun ulang tema tanpa restart. Tidak ada pengecualian slot teks: pilihan berlaku juga untuk `displaySmall` (judul besar dan momen wordmark yang hari ini memakai PJS lewat token display) dan untuk gaya numerik/uang, karena Anton terbukti belum dipakai di mana pun dalam kode hari ini sehingga tidak ada permukaan brand yang perlu dilindungi dari pilihan user. Fitur `tabularFigures` pada gaya uang tetap dipertahankan apa pun fontnya; font tanpa fitur tnum akan menurun ke angka proporsional sebagai konsekuensi pilihan user yang terlihat di pratinjau. Font ikon yang dinyatakan eksplisit per `IconData` tidak terpengaruh oleh konstruksi tema apa pun.
3. **Pembersihan situs eksplisit.** Semua pemakaian `fontFamily: SsrFonts.body` (33 situs di 4 file dari recon, inventaris final dari grep plan) dan `fontFamily: DribTokens.fontFamily` di gaya angka dihilangkan agar mewarisi keluarga tema, termasuk situs numerik yang hari ini sengaja memakai PJS demi kesejajaran kolom (misalnya di `tx_row.dart` dan gaya `SsrType` di `app_typography.dart`): kesejajaran itu kini hanya dijamin fitur tabular pada font terpilih bila fontnya mendukungnya, sebagai konsekuensi sadar dari pilihan user. Tidak ada situs teks yang tertinggal memakai PJS keras.
4. **Kartu pengaturan.** Kartu baru di grup Tampilan Pengaturan mengikuti pola kartu pilihan existing (kartu dapat diketuk dengan keadaan terpilih): empat baris opsi, tiap baris dipratinjau dengan teks contohnya sendiri yang dirender dalam font opsi itu (nama opsi cukup menjadi contohnya), keadaan terpilih memakai check/border primer existing, dan subteks peringatan kecil hanya pada baris Anton. Jangkauan pencarian pengaturan mencatat rute kartu ini dengan kunci pencarian existing bila polanya memang mendaftar per kartu.

## 8. Asisten Suara: perbaikan akar dan desain live

Perubahan Dart (tanpa mengubah protokol channel yang sudah ada):

1. **Hapus gate offline pasif di kedua jalur suara.** `_prepare` di sheet suara tidak lagi gagal total sebelum izin hanya karena `netOnline.value == false`, dan gerbang pasif identik di jalur mikrofon `TxInputSheet` (sekitar baris 399 di HEAD recon) dihapus dengan cara yang sama, karena keduanya tahap awal dari fitur suara yang sama dan akar penyebabnya satu. Izin mikrofon tetap diminta persis seperti sekarang di kedua jalur; bila start gagal, pesan error membedakan keadaan jaringan dari flag pasif saat itu juga (bila flag false, pesan menyebut koneksi sebagai kemungkinan penyebab selain kode recognizer asli).
2. **Tangkap hasil final saat stop di kedua jalur.** Alur stop sheet suara maupun toggle mikrofon `TxInputSheet` menunggu sesaat (grace window terukur, nilai akhirnya keputusan implementer dalam rentang 800-1500ms dan dicatat di report) sesudah `stop()` agar callback hasil final dari recognizer sempat diterima sebelum parse, bila partial belum pernah datang. Teks yang sudah ada dari partial tetap dipakai bila final tidak datang dalam window itu.
3. **UI live di sheet suara.** Area keterangan interim dengan tinggi minimum cadangan (anti layout jump) tepat di bawah orb mikrofon: kata interim tampil secondary miring saat partial, kata final tampil label w600 saat `final == true`, dan satu baris pratinjau uraian (`parseQuickInput` atas teks berjalan) menampilkan nominal/kategori/dompet yang terdeteksi atau teks nada "terdengar: <teks>" bila uraian belum lengkap. Orb mikrofon memakai ikon garapan premium baru dan pulsasi existing dipertahankan. Tombol stop existing tetap satu-satunya jalur commit.
4. **Diagnostik di layar error.** Keadaan error sheet suara menambah satu baris kecil berisi kode error recognizer asli, fase saat gagal (init/izin/start/dengar/stop), dan percobaan locale yang dipakai, memakai pola detail yang sudah ada di jalur mikrofon sheet input (`formatMicDiagnostic` existing) bila bentuknya dapat dipakai ulang; bila tidak, format teks setara dicatat plan. Pesan ramah existing tetap teks utama, kode adalah baris pendukung kecil.
5. **Jalur mikrofon sheet input.** Selain gerbang offline dan grace final pada butir 1-2 yang berlaku juga di sini, kata partial masuk ke field ketik-cepat saat berbicara sama seperti perilaku hari ini (partial menimpa teks field), dan hasil final menimpa persis seperti perilaku hari ini. Pembedaan gaya interim di dalam `TextField` tidak dilakukan: satu controller teks tidak dapat membawa dua gaya, dan caption live yang bergaya penuh hanya hidup di sheet suara pada butir 3. Keterbatasan ini dicatat di sini sebagai keputusan, bukan diam-diam.

Perubahan native (injeksi CI, Kotlin dan Java simetris):

6. **Stop tanpa destroy segera.** Handler `stop` native hanya memanggil `stopListening()`; pemanggilan `destroy()` dipindah ke jalur akhir sesi (hasil final diterima, error diterima, atau `start` baru menggantikan recognizer lama yang sudah ada di kode). Listener existing yang sudah meneruskan partial dan final tidak diubah kontrak pesannya (`onResult{words, final}`, `onError{code}`, `onStatus{status}`).

Yang sengaja tidak diubah: locale attempts existing, parser, permission flow, dan seluruh jalur Chat AI teks.

## 9. File yang akan diubah

Ikon dan dispatcher:

- `lib/theme/app_icons.dart`: dispatcher `SsrIcon`, pemetaan premium mendahului Coolicons di pemeta existing.
- `lib/theme/cool_icons.dart`: baris pemetaan codepoint ikon utama diarahkan ke aset garapan.
- `assets/icons/premium/*.svg`: aset garapan baru daftar bagian 5 butir 2.
- `pubspec.yaml`: registrasi folder aset premium di daftar assets existing.
- Call site ikon polos: `lib/screens/shell/main_shell.dart` (tile _QaSheet), `lib/widgets/entry/voice_listening_sheet.dart` (ikon mikrofon), `lib/widgets/entry/ocr_scan_sheet.dart` (ikon kamera), dan site hasil inventaris plan dari grep `Icon(AppIcons` serta parameter generik terbukti menerima AppIcons.

Input melayang:

- `lib/widgets/tx_input_sheet.dart`, `lib/widgets/entry/ollo_entry_sheet.dart`: dekorasi field melayang bersama untuk field-fieldnya, tile Aksi Cepat melayang di shell bila termasuk inventaris tile.

Font:

- `lib/services/app_settings.dart`: notifier, kunci prefs, load, setter.
- `lib/theme/app_theme.dart`: resolusi font tema; `lib/main.dart`: pendengar rebuild tema.
- `lib/screens/lainnya/settings_screen.dart`: kartu pilihan font. `lib/screens/lainnya/settings_search.dart` hanya bila pola pendaftarannya memang per kartu.
- File situs eksplisit `fontFamily`: `app_theme.dart`, `beranda_screen.dart`, `primary_button.dart`, `status_chip.dart`, `lib/theme/app_typography.dart` (gaya `SsrType` numerik), `lib/widgets/tx_row.dart` (numerik nominal), dan situs `DribTokens.fontFamily` hasil inventaris plan.

Suara:

- `lib/widgets/entry/voice_listening_sheet.dart`: gate offline dihapus, live caption dan pratinjau, diagnostik error, tunggu final saat stop.
- `lib/widgets/tx_input_sheet.dart`: hanya bila inventaris membuktikan jalur mikrofonnya perlu penyesuaian interim yang bersih (butir 5 di atas).
- `lib/services/voice_native.dart`: hanya bila grace-wait final memerlukan penyesuaian kecil yang terbukti dari kode.
- `.github/workflows/apk.yml`: blok injeksi suara Kotlin dan Java untuk semantik stop/destroy butir 6.

Docs dan versi:

- `DESIGN.md`: sub-bagian ikon garapan dan dispatcher, input melayang, pilihan font, dan suara live di atas arah aktif existing.
- `assets/changelog_id.md`: entri teratas 2.87.0+318 mengikuti pola ID+EN+stamp.
- `pubspec.yaml` + `lib/utils/app_info.dart`: `2.87.0+318`.
- `AGENTS.md` + `AUDIT.md`: catatan lokal mengikuti pola entri terakhir, termasuk catatan bahwa edit docs lokal sesi sebelumnya ikut commit ini bila masih menggantung.

Test: grup baru di `test/ios_chrome_test.dart` untuk pemilih font resolusi dan dispatcher ikon, test widget segmented existing tidak diubah perilakunya, test parser suara existing tetap menjadi jangkar regresi bagian suara.

## 10. Verifikasi dan kriteria selesai

1. Ikon: grep audit akhir membuktikan nol `Icon(AppIcons` polos dan nol `Icon(icon)` berparam yang terbukti menerima AppIcons di seluruh `lib/`; screenshot device Aksi Cepat dan sheet suara menunjukkan glyph garapan terbaca, bukan tofu.
2. Font: test unit resolusi nilai rusak ke default dan persistensi setter, plus screenshot Pengaturan terang/gelap membuktikan kartu pilihan dan teks aplikasi benar-benar berubah font di dua opsi berbeda.
3. Input melayang: screenshot sheet input terang/gelap membuktikan field tanpa isian kotak, label dan nilai terbaca kontras AA, dan garis fokus terlihat saat field aktif.
4. Suara: di device, berbicara di sheet suara menampilkan kata interim yang berubah saat berbicara dan hasil final yang sama menjadi draft; menghentikan di tengah kata tetap menghasilkan uraian dari teks yang sudah terdengar. Kegagalan yang dipaksakan (misalnya izin ditolak) menampilkan kode diagnostik yang tepat di baris pendukung.
5. CI hijau penuh pada commit 2.87.0+318 (analyze + test + build + upload), APK arm64 berpola terunduh ke `/sdcard/Download/SSR-SPACE/` dan zip utuh terverifikasi. Screenshot QA device owner untuk ikon garapan, kartu font, input melayang, dan sheet suara adalah gate visual terakhir sebelum rilis dinyatakan selesai; temuan visual sesudahnya masuk fix wave dengan bump patch berikutnya.

## 11. Risiko yang diterima dan mitigasi

1. Ikon garapan tangan terlihat lebih jelek dari Coolicons pada permukaan tertentu. Mitigasi: daftar garapan tertutup pada ikon utama saja, pemetaan lama dapat dikembalikan per ikon dari satu baris pemeta, dan screenshot QA adalah gate per ikon.
2. Font Anton sebagai font badan menurunkan keterbacaan teks kecil. Mitigasi: ia hanya aktif bila user memilihnya dari kartu berpratinjau dengan peringatan kecil; default tetap Plus Jakarta Sans.
3. Partial result tidak didukung layanan pengenal di device tertentu. Mitigasi: teks final tetap menjadi jalur utama, interim kosong tidak pernah menghalangi commit, dan diagnostik butir 4 menunjukkan keadaan itu apa adanya.
4. Grace window stop menunda respons tombol stop terasa. Mitigasi: window dibatasi dan hanya menunggu callback yang sudah berjanji dari recognizer; teks partial yang sudah ada langsung dapat dipakai bila window habis.
5. Migrasi dispatcher menyentuh puluhan call site ikon. Mitigasi: dispatcher mempertahankan tanda tangan visual `Icon`-like (size/color dari argumen atau IconTheme), dan grep audit memisahkan site Material murni yang sengaja tidak diubah.
