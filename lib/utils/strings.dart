import 'package:ssr_space/services/app_settings.dart';

/// Tabel string ID/EN. Copy Indonesia = teks yang sudah tayang
/// (byte-identik); ganti teks UI hanya lewat sini.
const _t = <String, Map<String, String>>{
  // Umum
  'retry': {'id': 'Coba lagi', 'en': 'Retry'},
  'reload': {'id': 'Muat ulang', 'en': 'Reload'},
  'cancel': {'id': 'Batal', 'en': 'Cancel'},
  'save': {'id': 'Simpan', 'en': 'Save'},
  'back': {'id': 'Kembali', 'en': 'Back'},
  'clear': {'id': 'Bersihkan', 'en': 'Clear'},
  'conn_error': {'id': 'Periksa koneksi.', 'en': 'Check your connection.'},
  'catat_need_login': {
    'id': 'Masuk dulu di SSR SPACE untuk mencatat dari widget.',
    'en': 'Sign in to SSR SPACE first to record from the widget.',
  },
  // Jenis transaksi
  'tx_in': {'id': 'Masuk', 'en': 'Income'},
  'tx_out': {'id': 'Keluar', 'en': 'Expense'},
  'tx_transfer': {'id': 'Transfer', 'en': 'Transfer'},
  // Navigasi
  'nav_beranda': {'id': 'Beranda', 'en': 'Home'},
  'nav_transaksi': {'id': 'Transaksi', 'en': 'Transactions'},
  'nav_budget': {'id': 'Budget', 'en': 'Budget'},
  'nav_laporan': {'id': 'Laporan', 'en': 'Reports'},
  'nav_profil': {'id': 'Profil', 'en': 'Profile'},
  'nav_dompet': {'id': 'Dompet', 'en': 'Wallets'},
  'act_catat': {'id': 'Catat', 'en': 'Record'},
  'qa_title': {'id': 'Aksi Cepat', 'en': 'Quick Actions'},
  // Seksi Pengingat Beranda (TASK D, batch 2.78.0+263)
  'reminder_title': {'id': 'Pengingat', 'en': 'Reminders'},
  'reminder_empty': {
    'id': 'Tidak ada tagihan mendekat',
    'en': 'No upcoming bills',
  },
  // Beranda
  'beranda_recent': {'id': 'Transaksi terbaru', 'en': 'Recent transactions'},
  'beranda_chart_out': {'id': 'Pengeluaran', 'en': 'Spending'},
  'beranda_chart_hint': {
    'id': 'Ketuk batang untuk lihat nominal',
    'en': 'Tap a bar to see the amount',
  },
  'beranda_empty_t': {
    'id': 'Belum ada transaksi bulan ini',
    'en': 'No transactions this month yet',
  },
  'beranda_empty_s': {
    'id': 'Catat pemasukan atau pengeluaran untuk mengisi buku kas.',
    'en': 'Record income or expenses to fill your ledger.',
  },
  'beranda_empty_a': {'id': 'Catat transaksi', 'en': 'Record transaction'},
  'beranda_surplus': {'id': 'SURPLUS', 'en': 'SURPLUS'},
  'beranda_defisit': {'id': 'DEFISIT', 'en': 'DEFICIT'},
  'beranda_loading': {'id': 'Memuat ringkasan...', 'en': 'Loading summary...'},
  'beranda_err': {
    'id': 'Gagal memuat beranda. Periksa koneksi.',
    'en': 'Failed to load home. Check your connection.',
  },
  'beranda_tx_line': {
    'id': '{n} transaksi {m}',
    'en': '{n} transactions · {m}',
  },
  'beranda_diff': {'id': 'Selisih {m}', 'en': 'Net {m}'},
  'beranda_vs_out': {'id': '{p}% dari pengeluaran', 'en': '{p}% of expenses'},
  // Beranda: tab periode ala SSR
  'hm_period_day': {'id': 'Hari', 'en': 'Day'},
  'hm_period_week': {'id': 'Minggu', 'en': 'Week'},
  'hm_period_month': {'id': 'Bulan', 'en': 'Month'},
  'hm_period_year': {'id': 'Tahun', 'en': 'Year'},
  'hm_period_calendar': {'id': 'Kalender', 'en': 'Calendar'},
  // Beranda: label periode aktif + pembanding (batch pill 2.83.1+303)
  'per_this_week': {'id': 'Minggu ini', 'en': 'This week'},
  'per_this_month': {'id': 'Bulan ini', 'en': 'This month'},
  'per_this_year': {'id': 'Tahun ini', 'en': 'This year'},
  'per_prev_day': {'id': 'kemarin', 'en': 'yesterday'},
  'per_prev_week': {'id': 'minggu lalu', 'en': 'last week'},
  'per_prev_month': {'id': 'bulan lalu', 'en': 'last month'},
  'per_prev_year': {'id': 'tahun lalu', 'en': 'last year'},
  'per_prev_custom': {'id': 'periode lalu', 'en': 'previous period'},
  'per_no_data': {
    'id': 'Belum ada pengeluaran pada periode ini.',
    'en': 'No spending in this period yet.',
  },
  'beranda_period_in': {'id': 'Pemasukan {p}', 'en': 'Income · {p}'},
  'beranda_period_out': {'id': 'Pengeluaran {p}', 'en': 'Expenses · {p}'},
  'hm_menu_budget': {'id': 'Anggaran', 'en': 'Budget'},
  'hm_menu_recurring': {'id': 'Berulang', 'en': 'Recurring'},
  'hm_menu_goals': {'id': 'Target', 'en': 'Goals'},
  'hm_menu_bills': {'id': 'Tagihan', 'en': 'Bills'},
  'hm_bar_ai': {'id': 'Asisten AI', 'en': 'AI Assistant'},
  'hm_bar_scan': {'id': 'Scan Struk', 'en': 'Scan Receipt'},
  'hm_bar_chat': {'id': 'Chat AI', 'en': 'AI Chat'},
  'hm_bar_add': {'id': 'Tambah', 'en': 'Add'},
  // Sheet Aksi Cepat (FAB '+')
  'qa_sheet_title': {'id': 'Aksi Cepat', 'en': 'Quick Actions'},
  'qa_add_tx': {'id': 'Tambah Transaksi', 'en': 'Add Transaction'},
  'qa_scan': {'id': 'Scan Struk', 'en': 'Scan Receipt'},
  'qa_voice': {'id': 'Asisten Suara', 'en': 'Voice Assistant'},
  'qa_chat': {'id': 'Chat AI', 'en': 'AI Chat'},
  'qa_ocr': {'id': 'Scan OCR', 'en': 'Scan OCR'},
  'ocr_src_title': {'id': 'Pilih Sumber Gambar', 'en': 'Choose Image Source'},
  'ocr_src_camera': {'id': 'Kamera', 'en': 'Camera'},
  'ocr_src_gallery': {'id': 'Galeri', 'en': 'Gallery'},
  'ocr_settings_title': {'id': 'Pengaturan OCR', 'en': 'OCR Settings'},
  'ocr_enhance': {'id': 'Tingkatkan kontras', 'en': 'Enhance contrast'},
  'ocr_enhance_sub': {'id': 'Grayscale + kontras untuk struk pudar', 'en': 'Grayscale + contrast for faded receipts'},
  'ocr_process': {'id': 'Proses', 'en': 'Process'},
  'ocr_processing': {'id': 'Membaca struk…', 'en': 'Reading receipt…'},
  'ocr_err_empty': {'id': 'Teks tidak terbaca. Coba foto yang lebih jelas.', 'en': 'No text detected. Try a clearer photo.'},
  'ocr_retry': {'id': 'Coba Lagi', 'en': 'Try Again'},
  'ocr_merchant_default': {'id': 'Toko', 'en': 'Store'},
  'ocr_settings_desc': {'id': 'Sesuaikan agar teks struk terbaca dengan benar.', 'en': 'Adjust so receipt text reads correctly.'},
  'ocr_cam_title': {'id': 'Ambil Foto Struk', 'en': 'Capture Receipt'},
  'ocr_cam_none': {'id': 'Kamera tidak tersedia.', 'en': 'Camera not available.'},
  'ocr_flash': {'id': 'Flash', 'en': 'Flash'},
  // Transaksi
  'tx_err_load': {
    'id': 'Gagal memuat transaksi. Periksa koneksi.',
    'en': 'Failed to load transactions. Check your connection.',
  },
  'tx_err_amount': {
    'id': 'Isi nominal dengan angka yang benar.',
    'en': 'Enter a valid amount.',
  },
  'tx_updated': {'id': 'Transaksi diperbarui', 'en': 'Transaction updated'},
  'tx_err_42501': {
    'id': 'Tidak punya akses ke workspace ini.',
    'en': 'No access to this workspace.',
  },
  'tx_err_23503': {
    'id': 'Dompet tidak valid. Muat ulang lalu pilih lagi.',
    'en': 'Invalid wallet. Reload and choose again.',
  },
  'tx_err_23514': {
    'id': 'Data tidak lolos validasi server.',
    'en': 'Data failed server validation.',
  },
  'tx_err_23505': {
    'id': 'Transaksi duplikat sudah tercatat.',
    'en': 'Duplicate transaction already recorded.',
  },
  'tx_err_pgrst': {
    'id': 'Gagal {a}: respons server tidak valid.',
    'en': 'Failed to {a}: invalid server response.',
  },
  'tx_err_code': {
    'id': 'Gagal {a} ({c}). Coba lagi.',
    'en': 'Failed to {a} ({c}). Try again.',
  },
  'tx_err_generic': {
    'id': 'Gagal {a}. Coba lagi.',
    'en': 'Failed to {a}. Try again.',
  },
  'tx_err_fx_missing': {
    'id': 'Kurs mata uang ini belum tersedia. Coba lagi saat online, '
        'nominal tidak disimpan sebagai IDR.',
    'en': 'Exchange rate for this currency is not available yet. '
        'Try again when online; the amount was not saved as IDR.',
  },
  'tx_err_fee': {
    'id': 'Biaya admin tidak boleh negatif.',
    'en': 'Admin fee cannot be negative.',
  },
  'tx_err_amount_to': {
    'id': 'Nominal diterima tujuan harus lebih dari 0.',
    'en': 'Received amount must be greater than 0.',
  },
  'tx_err_gone': {
    'id': 'Transaksi ini sudah dihapus di perangkat lain.',
    'en': 'This transaction was already deleted on another device.',
  },
  'tx_act_save': {'id': 'menyimpan', 'en': 'save'},
  'tx_act_del': {'id': 'menghapus', 'en': 'delete'},
  'tx_del_title': {'id': 'Hapus transaksi', 'en': 'Delete transaction'},
  'tx_del_body': {
    'id': 'Hapus transaksi ini? Tidak bisa dibatalkan.',
    'en': 'Delete this transaction? This cannot be undone.',
  },
  'tx_delete': {'id': 'Hapus', 'en': 'Delete'},
  'tx_deleted': {'id': 'Transaksi dihapus', 'en': 'Transaction deleted'},
  'tx_no_org_t': {'id': 'Belum ada workspace', 'en': 'No workspace yet'},
  'tx_no_org_s': {
    'id': 'Pilih atau buat workspace dulu di menu Lainnya.',
    'en': 'Choose or create a workspace under More first.',
  },
  'tx_editing': {'id': 'Mengubah {c}', 'en': 'Editing {c}'},
  'tx_editing_tx': {'id': 'transaksi', 'en': 'transaction'},
  'tx_form_edit': {'id': 'Mengubah transaksi', 'en': 'Editing transaction'},
  'tx_form_add': {'id': 'Catat transaksi', 'en': 'Record transaction'},
  'tx_history': {'id': 'Riwayat {m}', 'en': 'History {m}'},
  'tx_empty_t': {
    'id': 'Belum ada transaksi bulan ini',
    'en': 'No transactions this month yet',
  },
  'tx_empty_s': {
    'id': 'Catat pemasukan atau pengeluaran lewat tombol +.',
    'en': 'Record income or expenses with the + button.',
  },
  'tx_empty_a': {'id': 'Catat sekarang', 'en': 'Record now'},
  // Pencarian & filter advanced (Batch 28, saring client-side)
  'txf_search': {
    'id': 'Cari kategori, catatan, kode...',
    'en': 'Search category, note, code...',
  },
  'txf_filter': {'id': 'Filter', 'en': 'Filter'},
  'txf_type': {'id': 'Jenis', 'en': 'Type'},
  'txf_cat': {'id': 'Kategori', 'en': 'Category'},
  'txf_date': {'id': 'Tanggal', 'en': 'Date'},
  'txf_from': {'id': 'Dari', 'en': 'From'},
  'txf_to': {'id': 'Sampai', 'en': 'To'},
  'txf_amount': {'id': 'Nominal', 'en': 'Amount'},
  'txf_min': {'id': 'Min', 'en': 'Min'},
  'txf_max': {'id': 'Maks', 'en': 'Max'},
  'txf_apply': {'id': 'Terapkan', 'en': 'Apply'},
  'txf_result': {
    'id': '{n} dari {m} transaksi',
    'en': '{n} of {m} transactions',
  },
  'txf_partial': {
    'id': 'Disaring dari {n} yang termuat — gulir untuk muat semua.',
    'en': 'Filtered from {n} loaded — scroll to load more.',
  },
  'txf_empty_t': {'id': 'Tak ada yang cocok', 'en': 'No matches'},
  'txf_empty_s': {
    'id': 'Ubah kata kunci atau reset filter di bawah.',
    'en': 'Change the keyword or reset the filter below.',
  },
  'txf_fav': {'id': 'Favorit', 'en': 'Favorites'},
  'txf_save_fav': {'id': 'Simpan filter', 'en': 'Save filter'},
  'txf_fav_name': {'id': 'Nama filter', 'en': 'Filter name'},
  'txf_fav_full': {
    'id': 'Favorit penuh (10). Hapus yang tak dipakai dulu.',
    'en': 'Favorites are full (10). Delete an unused one first.',
  },
  'txf_fav_saved': {'id': 'Filter favorit tersimpan', 'en': 'Filter saved'},
  'txf_del_body': {
    'id': 'Hapus filter favorit ini?',
    'en': 'Delete this saved filter?',
  },
  'txf_period': {'id': 'Periode', 'en': 'Period'},
  'txf_all_time': {'id': 'Semua Waktu', 'en': 'All time'},
  'txf_nominal_range': {'id': 'Rentang Nominal', 'en': 'Amount Range'},
  'txf_all': {'id': 'Semua', 'en': 'All'},
  'txf_selected': {'id': '{n} dipilih', 'en': '{n} selected'},
  'tx_f_date': {'id': 'Tanggal', 'en': 'Date'},
  'tx_add_time': {'id': 'Tambah jam', 'en': 'Add time'},
  'tx_cancel_edit': {'id': 'Batalkan edit', 'en': 'Cancel editing'},
  'tx_f_nominal': {'id': 'Nominal', 'en': 'Amount'},
  'tx_f_cat': {'id': 'Kategori (misal Makan)', 'en': 'Category (e.g. Food)'},
  'tx_f_note': {'id': 'Catatan', 'en': 'Note'},
  'tx_f_wallet': {'id': 'Dompet', 'en': 'Wallet'},
  'txd_title': {'id': 'Judul', 'en': 'Title'},
  'txd_category': {'id': 'Kategori', 'en': 'Category'},
  'txd_time': {'id': 'Waktu', 'en': 'Time'},
  'txd_idr_in': {'id': 'IDR · Pemasukan', 'en': 'IDR · Income'},
  'txd_idr_out': {'id': 'IDR · Pengeluaran', 'en': 'IDR · Expense'},
  'txd_idr_transfer': {'id': 'IDR · Transfer', 'en': 'IDR · Transfer'},
  'txd_edit': {'id': 'Edit', 'en': 'Edit'},
  'txd_tags': {'id': 'Tag', 'en': 'Tags'},
  'txd_original': {'id': 'Nominal asal', 'en': 'Original amount'},
  'txd_amount_to': {'id': 'Diterima tujuan', 'en': 'Received by destination'},
  'txd_fee': {'id': 'Biaya admin', 'en': 'Admin fee'},
  'beranda_today': {'id': 'Hari ini', 'en': 'Today'},
  'beranda_today_tx': {'id': 'Transaksi hari ini', 'en': "Today's transactions"},
  'beranda_month_in': {'id': 'Pemasukan bulan ini', 'en': "This month's income"},
  'beranda_month_out': {'id': 'Pengeluaran bulan ini', 'en': "This month's expenses"},
  'beranda_empty_day': {'id': 'Belum ada transaksi.', 'en': 'No transactions yet.'},
  'tx_f_towallet': {'id': 'Dompet tujuan', 'en': 'Destination wallet'},
  'tx_towallet_help': {
    'id': 'Penerima, harus beda dari dompet asal',
    'en': 'Recipient, must differ from the source wallet',
  },
  'tx_date_hint': {
    'id': 'Default hari ini, ketuk tanggal untuk ubah',
    'en': 'Defaults to today, tap the date to change',
  },
  'tx_save_edit': {'id': 'Simpan perubahan', 'en': 'Save changes'},
  'tx_save_add': {'id': 'Simpan transaksi', 'en': 'Save transaction'},
  // Wizard catat 2 langkah + scan struk
  'wiz_type_cat': {'id': 'Jenis dan kategori', 'en': 'Type and category'},
  'wiz_need_cat': {'id': 'Pilih kategori dulu', 'en': 'Choose a category first'},
  'wiz_next': {'id': 'Lanjut', 'en': 'Continue'},
  'wiz_back': {'id': 'Kembali', 'en': 'Back'},
  'wiz_change': {'id': 'Ubah', 'en': 'Change'},
  'wiz_step1': {
    'id': 'Langkah 1 · Jenis dan kategori',
    'en': 'Step 1 · Type and category',
  },
  'wiz_step2': {
    'id': 'Langkah 2 · Isi detail',
    'en': 'Step 2 · Fill in the details',
  },
  'rcp_scan': {'id': 'Scan struk', 'en': 'Scan receipt'},
  'rcp_scan_hint': {
    'id': 'Foto struk belanja, hasilnya mengisi form.',
    'en': 'Photograph a shopping receipt, the result fills the form.',
  },
  'rcp_camera': {'id': 'Kamera', 'en': 'Camera'},
  'rcp_gallery': {'id': 'Galeri', 'en': 'Gallery'},
  'rcp_scanning': {'id': 'Membaca struk...', 'en': 'Reading receipt...'},
  'rcp_fail': {
    'id': 'Struk tak terbaca. Isi manual atau foto ulang.',
    'en': 'Receipt unreadable. Fill manually or retake the photo.',
  },
  'rcp_partial': {
    'id': 'Sebagian tak terbaca, periksa lagi sebelum simpan.',
    'en': 'Partially unreadable, check again before saving.',
  },
  'rcp_empty': {
    'id': 'Tak ada teks di foto ini.',
    'en': 'No text found in this photo.',
  },
  'rcp_too_big': {
    'id': 'File terlalu besar (maks 25 MB).',
    'en': 'File too large (max 25 MB).',
  },
  'rcp_raw_title': {
    'id': 'Teks OCR mentah (diagnosis)',
    'en': 'Raw OCR text (diagnostics)',
  },
  'rcp_raw_empty': {
    'id': '(kosong — kamera tak membaca teks apa pun)',
    'en': '(empty — no text was read)',
  },
  'rcp_raw_close': {'id': 'Tutup', 'en': 'Close'},
  'rcp_total': {'id': 'Total', 'en': 'Total'},
  'rcp_warn_title': {'id': 'Perlu dicek', 'en': 'Double-check'},
  'rcp_fx_orig': {'id': 'Total asli', 'en': 'Original total'},
  'ai_scan_settings_title': {
    'id': 'Pengaturan AI Scan',
    'en': 'AI Scan Settings'
  },
  'ai_scan_settings_sub': {
    'id': 'Catatan hasil scan & nama pemilik',
    'en': 'Scan notes & owner name'
  },
  'ai_scan_settings_intro': {
    'id': 'Atur catatan yang dibuat otomatis dari hasil scan struk (Vision maupun OCR).',
    'en': 'Configure the note created automatically from receipt scans (Vision or OCR).'
  },
  'ai_scan_note_enabled': {
    'id': 'Catatan otomatis dari hasil scan',
    'en': 'Automatic note from scans'
  },
  'ai_scan_note_enabled_sub': {
    'id': 'Mati = catatan hasil scan dikosongkan (bisa kamu isi sendiri).',
    'en': 'Off = the scan note is left empty (fill it in yourself).'
  },
  'ai_scan_note_order_title': {
    'id': 'Urutan potongan catatan',
    'en': 'Note piece order'
  },
  'ai_scan_note_order_sub': {
    'id': 'Geser urutan tampil potongan di catatan transaksi.',
    'en': 'Reorder how pieces appear in the transaction note.'
  },
  'ai_scan_move_up': {'id': 'Naikkan', 'en': 'Move up'},
  'ai_scan_move_down': {'id': 'Turunkan', 'en': 'Move down'},
  'ai_scan_owner_label': {'id': 'Nama pemilik', 'en': 'Owner name'},
  'ai_scan_owner_helper': {
    'id': 'Ditulis ke catatan bila nama ini muncul di struk (mis. struk transfer atas nama kamu).',
    'en': 'Written to the note when this name appears on the receipt (e.g. transfer receipts in your name).'
  },
  'scan_err_title': {'id': 'Scan gagal', 'en': 'Scan failed'},
  'scan_err_retry': {
    'id': 'Coba Lagi (foto yang sama)',
    'en': 'Try again (same photo)'
  },
  'scan_err_replace': {'id': 'Ganti Foto', 'en': 'Use another photo'},
  'scan_err_manual': {'id': 'Isi Manual', 'en': 'Enter manually'},
  'scan_status_reading': {
    'id': 'Memindai struk\u2026',
    'en': 'Scanning receipt\u2026'
  },
  'scan_status_analyzing': {
    'id': 'Menganalisis\u2026',
    'en': 'Analyzing\u2026'
  },
  'ai_quota_left': {'id': 'Sisa kuota AI', 'en': 'AI quota left'},
  'rcp_fx_rate': {'id': 'Kurs dipakai', 'en': 'Rate used'},
  'rcp_fx_na': {
    'id': 'Kurs tidak tersedia — nominal masih {c}, sesuaikan manual bila perlu',
    'en': 'Rate unavailable — amount still in {c}, adjust manually if needed'
  },
  'rcp_no': {'id': 'No', 'en': 'No'},
  'rcp_cashier': {'id': 'Kasir', 'en': 'Cashier'},
  'rcp_pay': {'id': 'Bayar', 'en': 'Payment'},
  'rcp_items': {'id': 'Belanjaan', 'en': 'Items'},
  'rcp_discount': {'id': 'Diskon', 'en': 'Discount'},
  'rcp_subtotal': {'id': 'Subtotal', 'en': 'Subtotal'},
  'rcp_check': {
    'id': 'Belum yakin — periksa manual sebelum simpan.',
    'en': 'Unsure — check manually before saving.',
  },
  'txv_amount': {
    'id': 'Nominal harus lebih dari 0',
    'en': 'Amount must be greater than 0',
  },
  'txv_wallet': {'id': 'Pilih dompet', 'en': 'Choose a wallet'},
  'txv_towallet': {
    'id': 'Pilih dompet tujuan',
    'en': 'Choose the destination wallet',
  },
  'txv_same': {
    'id': 'Dompet tujuan sama dengan asal',
    'en': 'Destination is the same as source',
  },
  // SSR entry sheet
  'entry_amount_hint': {'id': 'Masukkan nominal', 'en': 'Enter Amount'},
  'entry_title_hint': {'id': 'Judul', 'en': 'Title'},
  'entry_note_hint': {'id': 'Tambah catatan...', 'en': 'Add a note...'},
  'entry_to_wallet': {'id': 'Ke dompet', 'en': 'To wallet'},
  'entry_tag_reimburse': {'id': 'Reimburse', 'en': 'Reimburse'},
  'entry_tag_split': {'id': 'Bagi tagihan', 'en': 'Split Bill'},
  'entry_tag_cc': {'id': 'CC/Paylater', 'en': 'CC/Paylater'},
  'entry_calc_err': {'id': 'Ekspresi tidak valid', 'en': 'Invalid expression'},
  // SSR entry sheet bersatu (tahap 2)
  'entry_title_new': {'id': 'Catat Transaksi', 'en': 'Record Transaction'},
  'entry_title_edit': {'id': 'Edit Transaksi', 'en': 'Edit Transaction'},
  'entry_title_transfer': {'id': 'Transfer Antar Dompet', 'en': 'Transfer Between Wallets'},
  'entry_subtitle': {'id': 'Satu sheet, semua fitur', 'en': 'One sheet, every feature'},
  'entry_amount_label': {'id': 'NOMINAL', 'en': 'AMOUNT'},
  'entry_save': {'id': 'Simpan', 'en': 'Save'},
  'entry_saving': {'id': 'Menyimpan…', 'en': 'Saving…'},
  'entry_helper_amount': {'id': 'Isi nominal dulu untuk menyimpan', 'en': 'Enter an amount to save'},
  'entry_helper_wallet': {'id': 'Pilih dompet dulu untuk menyimpan', 'en': 'Choose a wallet to save'},
  'entry_helper_towallet': {'id': 'Pilih dompet tujuan dulu', 'en': 'Choose the destination wallet'},
  'entry_helper_same': {'id': 'Dompet asal dan tujuan tidak boleh sama', 'en': 'Source and destination wallets must differ'},
  'entry_no_org': {'id': 'Belum ada workspace aktif. Pilih atau buat workspace dulu, atau masuk mode tamu.', 'en': 'No active workspace. Choose or create one first, or use guest mode.'},
  'entry_no_wallet': {'id': 'Belum ada dompet di workspace ini. Buat dompet dulu dari tab Dompet.', 'en': 'No wallet in this workspace yet. Create one from the Wallets tab.'},
  'entry_quick_hint': {'id': 'Ketik cepat: kopi 20rb gopay', 'en': 'Quick type: coffee 20k gopay'},
  'entry_quick_read': {'id': 'Terbaca: {a}', 'en': 'Read as: {a}'},
  'entry_quick_apply': {'id': 'Pakai', 'en': 'Use'},
  'entry_pick_wallet': {'id': 'Pilih Dompet', 'en': 'Choose Wallet'},
  'entry_pick_wallet_sub': {'id': 'Paling sering dipakai di atas · saldo tampil', 'en': 'Most used first · balances shown'},
  'entry_from_wallet': {'id': 'Dari dompet', 'en': 'From wallet'},
  'entry_fee': {'id': 'Biaya admin', 'en': 'Admin fee'},
  'entry_amount_to': {'id': 'Nominal diterima', 'en': 'Amount received'},
  'entry_pick_category': {'id': 'Pilih Kategori', 'en': 'Choose Category'},
  'entry_sub_label': {'id': 'SUBKATEGORI', 'en': 'SUBCATEGORY'},
  'entry_cat_free': {'id': 'Kategori teks bebas', 'en': 'Free-text category'},
  'entry_cat_free_hint': {'id': 'Ketik kategori sendiri…', 'en': 'Type your own category…'},
  'entry_sub_free_hint': {'id': 'Ketik subkategori sendiri…', 'en': 'Type your own subcategory…'},
  'entry_add_tag': {'id': '+ Tag', 'en': '+ Tag'},
  'entry_tag_hint': {'id': 'Nama tag', 'en': 'Tag name'},
  'entry_delete_title': {'id': 'Hapus transaksi ini?', 'en': 'Delete this transaction?'},
  'entry_delete_body': {'id': '{a} · {b} · {c}. Tindakan ini tidak bisa dibatalkan.', 'en': '{a} · {b} · {c}. This cannot be undone.'},
  'entry_delete_hint': {'id': 'Tipe bisa diganti · jam asli dipertahankan', 'en': 'Type can change · original time is kept'},
  'entry_undo': {'id': 'Urungkan', 'en': 'Undo'},
  'entry_fx_title': {'id': 'Ganti mata uang?', 'en': 'Change currency?'},
  'entry_fx_body': {'id': 'Nominal dikonversi kurs hari ini, bukan ditafsir ulang diam-diam.', 'en': 'The amount is converted at today\'s rate, never silently reinterpreted.'},
  'entry_fx_keep': {'id': 'Tetap Ganti', 'en': 'Change Anyway'},
  'entry_fx_missing_body': {'id': 'Kurs {a} belum tersedia, jadi nominal tidak bisa dikonversi dengan jujur. Periksa koneksi lalu coba lagi.', 'en': 'The {a} rate is unavailable, so the amount cannot be converted honestly. Check your connection and try again.'},
  'entry_warn_balance': {'id': 'Saldo dompet tidak cukup untuk nominal ini. Tetap bisa disimpan.', 'en': 'Wallet balance is not enough for this amount. You can still save.'},
  'entry_warn_future': {'id': 'Tanggal di masa depan. Tetap bisa disimpan.', 'en': 'Date is in the future. You can still save.'},
  'entry_draft_restored': {'id': 'Draft form sebelumnya dipulihkan.', 'en': 'Your previous form draft was restored.'},
  'entry_draft_discard': {'id': 'Buang draft', 'en': 'Discard draft'},
  'entry_scroll_hint': {'id': 'Geser ke bawah untuk dompet', 'en': 'Scroll down for wallet'},
  'entry_date_label': {'id': 'TANGGAL · JAM', 'en': 'DATE · TIME'},
  'entry_title_label': {'id': 'JUDUL', 'en': 'TITLE'},
  'entry_note_label': {'id': 'CATATAN', 'en': 'NOTE'},
  'entry_scan_ocr': {'id': 'Scan OCR (di perangkat)', 'en': 'OCR scan (on device)'},
  'entry_scan_vision': {'id': 'Scan AI', 'en': 'AI scan'},
  'entry_type_changed': {'id': 'Tipe diganti. Kategori transfer disiapkan; field lain dipertahankan.', 'en': 'Type changed. Transfer category prepared; other fields kept.'},
  'entry_split_linked': {'id': 'Terhubung ke Patungan.', 'en': 'Linked to Bill Splits.'},
  // Dompet
  'w_err_name': {
    'id': 'Isi nama dompet dulu.',
    'en': 'Enter a wallet name first.',
  },
  'w_added': {'id': 'Dompet ditambahkan.', 'en': 'Wallet added.'},
  'w_err_save': {
    'id': 'Gagal menyimpan. Periksa koneksi.',
    'en': 'Failed to save. Check your connection.',
  },
  'w_noorg_t': {
    'id': 'Pilih atau buat workspace dulu.',
    'en': 'Choose or create a workspace first.',
  },
  'w_noorg_s': {
    'id': 'Dompet selalu menempel pada satu workspace.',
    'en': 'Wallets always belong to one workspace.',
  },
  'w_total': {'id': 'Total aset', 'en': 'Total assets'},
  'w_empty_t': {'id': 'Belum ada dompet.', 'en': 'No wallets yet.'},
  'w_empty_s': {
    'id': 'Tambah dompet pertama lewat form di bawah.',
    'en': 'Add your first wallet using the form below.',
  },
  'w_empty_a': {'id': 'Isi dompet', 'en': 'Fill wallet'},
  'w_new': {'id': 'Dompet baru', 'en': 'New wallet'},
  'w_f_name': {
    'id': 'Nama dompet (Kas, Dana, Bank)',
    'en': 'Wallet name (Cash, Dana, Bank)',
  },
  'w_f_type': {'id': 'Jenis', 'en': 'Type'},
  'w_f_currency': {'id': 'Mata uang', 'en': 'Currency'},
  'w_cash': {'id': 'Tunai', 'en': 'Cash'},
  'w_ewallet': {'id': 'E-wallet', 'en': 'E-wallet'},
  'w_bank': {'id': 'Bank', 'en': 'Bank'},
  'w_savings': {'id': 'Tabungan', 'en': 'Savings'},
  'w_investment': {'id': 'Investasi', 'en': 'Investment'},
  'comp_title': {'id': 'Komposisi aset', 'en': 'Asset mix'},
  'comp_sub': {'id': 'Posisi saldo per kelompok', 'en': 'Balance by group'},
  'comp_liquid': {'id': 'Likuid', 'en': 'Liquid'},
  'w_save': {'id': 'Simpan dompet', 'en': 'Save wallet'},
  'w_notloaded': {'id': 'Belum termuat', 'en': 'Not loaded'},
  'w_err_recursion': {
    'id': 'Gagal memuat dompet: RLS recursion. Jalankan migration_08 di Supabase.',
    'en':
        'Failed to load wallets: RLS recursion. Run migration_08 in Supabase.',
  },
  'w_err_perm': {
    'id': 'Gagal memuat dompet: izin RLS. Cek membership workspace.',
    'en': 'Failed to load wallets: RLS permission. Check workspace membership.',
  },
  'w_err_load': {
    'id': 'Gagal memuat dompet. Periksa koneksi.',
    'en': 'Failed to load wallets. Check your connection.',
  },
  'wd_err': {
    'id': 'Gagal memuat riwayat. Periksa koneksi.',
    'en': 'Failed to load history. Check your connection.',
  },
  'wd_loading': {
    'id': 'Memuat riwayat dompet...',
    'en': 'Loading wallet history...',
  },
  'wd_empty_t': {
    'id': 'Belum ada transaksi di dompet ini.',
    'en': 'No transactions in this wallet yet.',
  },
  'wd_empty_s': {
    'id': 'Catat atau tunggu pelacakan otomatis mengisinya.',
    'en': 'Record some or wait for auto-tracking to fill it.',
  },
  'wd_count': {
    'id': '{n} transaksi membentuk saldo ini',
    'en': '{n} transactions make up this balance',
  },
  // Kelompok hari
  'day_no_date': {'id': 'Tanpa tanggal', 'en': 'No date'},
  'day_count': {'id': '{n} transaksi', 'en': '{n} transactions'},
  // Bulan panjang
  'm01': {'id': 'Januari', 'en': 'January'},
  'm02': {'id': 'Februari', 'en': 'February'},
  'm03': {'id': 'Maret', 'en': 'March'},
  'm04': {'id': 'April', 'en': 'April'},
  'm05': {'id': 'Mei', 'en': 'May'},
  'm06': {'id': 'Juni', 'en': 'June'},
  'm07': {'id': 'Juli', 'en': 'July'},
  'm08': {'id': 'Agustus', 'en': 'August'},
  'm09': {'id': 'September', 'en': 'September'},
  'm10': {'id': 'Oktober', 'en': 'October'},
  'm11': {'id': 'November', 'en': 'November'},
  'm12': {'id': 'Desember', 'en': 'December'},
  // Bulan pendek
  's01': {'id': 'Jan', 'en': 'Jan'},
  's02': {'id': 'Feb', 'en': 'Feb'},
  's03': {'id': 'Mar', 'en': 'Mar'},
  's04': {'id': 'Apr', 'en': 'Apr'},
  's05': {'id': 'Mei', 'en': 'May'},
  's06': {'id': 'Jun', 'en': 'Jun'},
  's07': {'id': 'Jul', 'en': 'Jul'},
  's08': {'id': 'Agu', 'en': 'Aug'},
  's09': {'id': 'Sep', 'en': 'Sep'},
  's10': {'id': 'Okt', 'en': 'Oct'},
  's11': {'id': 'Nov', 'en': 'Nov'},
  's12': {'id': 'Des', 'en': 'Dec'},
  // Budget
  'b_err_load': {
    'id': 'Gagal memuat budget. Periksa koneksi.',
    'en': 'Failed to load budgets. Check your connection.',
  },
  'b_err_cat': {
    'id': 'Isi nama kategori dulu.',
    'en': 'Enter a category name first.',
  },
  'b_err_limit': {
    'id': 'Batas harus angka lebih dari 0.',
    'en': 'Limit must be greater than 0.',
  },
  'b_err_warn': {
    'id': 'Peringatan harus angka 1–100.',
    'en': 'Warning must be a number 1–100.',
  },
  'b_saved': {'id': 'Budget disimpan.', 'en': 'Budget saved.'},
  'b_updated': {'id': 'Budget diperbarui.', 'en': 'Budget updated.'},
  'b_err_save': {
    'id': 'Gagal menyimpan. Periksa koneksi.',
    'en': 'Failed to save. Check your connection.',
  },
  'b_edit_title': {'id': 'Ubah budget {c}', 'en': 'Edit {c} budget'},
  'b_f_limit': {'id': 'Batas (Rp)', 'en': 'Limit'},
  'b_f_warn': {'id': 'Peringatan (%)', 'en': 'Warning (%)'},
  'b_pin_title': {'id': 'Konfirmasi PIN', 'en': 'Confirm PIN'},
  'b_pin_body': {
    'id': 'Masukkan PIN keamanan untuk menyimpan perubahan.',
    'en': 'Enter your security PIN to save changes.',
  },
  'b_pin_wrong': {'id': 'PIN salah. Coba lagi.', 'en': 'Wrong PIN. Try again.'},
  'b_empty_t': {
    'id': 'Belum ada budget bulan ini.',
    'en': 'No budgets this month yet.',
  },
  'b_empty_s': {
    'id': 'Pasang batas pertama lewat form di bawah.',
    'en': 'Set your first limit using the form below.',
  },
  'b_empty_a': {'id': 'Isi budget', 'en': 'Fill budget'},
  'b_over': {'id': 'Lebih batas', 'en': 'Over limit'},
  'b_form_title': {'id': 'Batas baru', 'en': 'New limit'},
  'b_f_cat': {'id': 'Kategori (misal Makan)', 'en': 'Category (e.g. Food)'},
  'b_save': {'id': 'Simpan budget', 'en': 'Save budget'},
  'b_add': {'id': 'Tambah', 'en': 'Add'},
  'b_add_title': {'id': 'Tambah Budget', 'en': 'Add Budget'},
  'b_days': {'id': 'hari tersisa', 'en': 'days left'},
  'b_others': {'id': 'Kategori lain tanpa budget', 'en': 'Other unbudgeted categories'},
  'b_delete': {'id': 'Hapus', 'en': 'Delete'},
  'b_deleted': {'id': 'Budget dihapus.', 'en': 'Budget deleted.'},
  'b_del_title': {'id': 'Hapus budget {c}', 'en': 'Delete {c} budget'},
  'b_del_body': {
    'id': 'Hapus budget {c} bulan ini? Transaksi tetap ada.',
    'en': 'Delete the {c} budget for this month? Transactions stay.',
  },
  'b_over_alloc': {
    'id': 'Total limit melebihi pemasukan bulan ini.',
    'en': "Total limits exceed this month's income.",
  },
  // Budget alerts: banner + badge (trigger server Task 1)
  'ba_title': {'id': 'Peringatan budget', 'en': 'Budget alerts'},
  'ba_warn': {'id': 'Mendekati batas', 'en': 'Nearing the limit'},
  'ba_breach': {'id': 'Melewati batas', 'en': 'Over the limit'},
  // Tabungan (konvensi kategori, tanpa tabel baru)
  'sv_label': {'id': 'Tabungan', 'en': 'Savings'},
  'sv_of': {'id': 'dari', 'en': 'of'},
  'sv_done': {'id': 'Tercapai', 'en': 'Reached'},
  'sv_wallet_line': {
    'id': 'Ditabung {a} · {n} transaksi',
    'en': 'Saved {a} · {n} transactions',
  },
  'sv_only': {'id': 'Hanya tabungan', 'en': 'Only savings'},
  'sv_pace_need': {
    'id': 'Butuh {m}/hari agar tercapai',
    'en': 'Needs {m}/day to reach it',
  },
  'sv_pace_track': {
    'id': 'Di jalur, proyeksi {m}',
    'en': 'On track, projected {m}',
  },
  // Laporan
  'r_err_load': {
    'id': 'Gagal memuat laporan. Periksa koneksi.',
    'en': 'Failed to load reports. Check your connection.',
  },
  'r_export_ok': {
    'id': 'File {l} siap dibagikan.',
    'en': '{l} file ready to share.',
  },
  'r_export_fail': {
    'id': 'Gagal membuat file. Coba lagi.',
    'en': 'Failed to create file. Try again.',
  },
  'r_empty_t': {
    'id': 'Belum ada transaksi untuk bulan ini.',
    'en': 'No transactions this month yet.',
  },
  'r_empty_s': {
    'id': 'Pilih bulan lain atau catat transaksi dulu.',
    'en': 'Pick another month or record a transaction first.',
  },
  'r_tx_title': {'id': 'Transaksi', 'en': 'Transactions'},
  'r_flow_all': {'id': 'Semua', 'en': 'All'},
  'r_filter_all': {'id': 'Semua dompet', 'en': 'All wallets'},
  'r_filter_wallet': {'id': 'Dompet', 'en': 'Wallet'},
  'r_center': {'id': 'masuk', 'en': 'in'},
  'r_hints': {
    'id': 'Kemungkinan transfer ({n})',
    'en': 'Likely transfers ({n})',
  },
  'r_noflow': {
    'id': 'Tidak ada transaksi jenis ini bulan ini.',
    'en': 'No transactions of this type this month.',
  },
  'r_dl': {'id': 'Unduh {l}', 'en': 'Download {l}'},
  // Laporan: rekap kategori Top-8 + Others + susun section (P2)
  'r_recap': {'id': 'Rekap kategori', 'en': 'Category recap'},
  'r_flow12': {'id': 'Arus Kas 12 Bulan', 'en': '12-Month Cash Flow'},
  'r_see_all': {'id': 'Lihat semua ›', 'en': 'See all ›'},
  'ai_insight_t': {'id': 'Insight Mang AI', 'en': 'Mang AI Insight'},
  'r_others': {'id': 'Lainnya ({n})', 'en': 'Other ({n})'},
  'r_collapse': {'id': 'Sederhanakan', 'en': 'Show less'},
  'r_arrange': {'id': 'Susun', 'en': 'Arrange'},
  'r_arrange_done': {'id': 'Selesai', 'en': 'Done'},
  'r_arrange_hint': {
    'id': 'Ketuk panah untuk menyusun urutan seksi.',
    'en': 'Tap the arrows to arrange section order.',
  },
  'r_arrange_up': {'id': 'Naikkan seksi', 'en': 'Move section up'},
  'r_arrange_down': {'id': 'Turunkan seksi', 'en': 'Move section down'},
  // Tagihan rutin (P2 recurring-bills, saran bukan insert otomatis)
  'rb_title': {'id': 'Tagihan rutin', 'en': 'Recurring bills'},
  'rb_empty_t': {
    'id': 'Belum ada tagihan rutin',
    'en': 'No recurring bills yet',
  },
  'rb_empty_s': {
    'id': 'Tambahkan kos, langganan, atau cicilan agar tak lupa dicatat.',
    'en': 'Add rent, subscriptions, or installments so you never miss one.',
  },
  'rb_add': {'id': 'Tambah tagihan', 'en': 'Add bill'},
  'rb_label': {'id': 'Nama tagihan', 'en': 'Bill name'},
  'rb_amount': {'id': 'Nominal', 'en': 'Amount'},
  'rb_weekly': {'id': 'Mingguan', 'en': 'Weekly'},
  'rb_monthly': {'id': 'Bulanan', 'en': 'Monthly'},
  'rb_anchor': {'id': 'Tanggal tiap bulan', 'en': 'Day each month'},
  'rb_next': {'id': 'Jatuh tempo berikut', 'en': 'Next due'},
  'rb_due_t': {'id': 'Jatuh tempo', 'en': 'Due'},
  'rb_record': {'id': 'Catat', 'en': 'Record'},
  'rb_skip': {'id': 'Lewati', 'en': 'Skip'},
  'rb_wallet_gone': {
    'id': 'Dompet tagihan ini sudah dihapus. Aktifkan lagi setelah pilih dompet baru.',
    'en': 'This bill\'s wallet was deleted. Re-enable it after picking a new wallet.',
  },
  'rb_paid': {'id': 'Terbayar {n}x', 'en': 'Paid {n}x'},
  'rb_history': {'id': 'Riwayat bayar', 'en': 'Payment history'},
  'rb_history_empty': {
    'id': 'Belum ada pembayaran tercatat.',
    'en': 'No payments recorded yet.',
  },
  'rb_del_t': {'id': 'Hapus tagihan', 'en': 'Delete bill'},
  'rb_del_s': {
    'id': 'Hapus tagihan ini? Riwayat transaksi tetap ada.',
    'en': 'Delete this bill? Transaction history stays.',
  },
  // Pelacak langganan (Batch 11, pola lokal tanpa server)
  'sub_title': {'id': 'Langganan terdeteksi', 'en': 'Detected subscriptions'},
  'sub_sub': {
    'id': 'Pola bayar berulang dari riwayatmu.',
    'en': 'Recurring payment patterns from your history.',
  },
  'sub_empty_t': {
    'id': 'Belum ada pola langganan',
    'en': 'No subscription patterns yet',
  },
  'sub_empty_s': {
    'id': 'Butuh minimal 2 pembayaran sama (nama + nominal) berjarak sekitar sebulan.',
    'en': 'Needs at least 2 matching payments (name + amount) about a month apart.',
  },
  'sub_total': {'id': 'Total per bulan', 'en': 'Total per month'},
  'sub_count': {'id': '{n} langganan', 'en': '{n} subscriptions'},
  'sub_sure': {'id': 'Pasti', 'en': 'Certain'},
  'sub_maybe': {'id': 'Mungkin', 'en': 'Likely'},
  'sub_new': {'id': 'Baru', 'en': 'New'},
  'sub_auto': {'id': 'Otomatis', 'en': 'Auto'},
  'sub_every': {'id': 'tiap {n} hari', 'en': 'every {n} days'},
  'sub_last': {'id': 'Terakhir {d}', 'en': 'Last {d}'},
  'sub_make': {'id': 'Jadikan tagihan', 'en': 'Make a bill'},
  'sub_made': {
    'id': 'Tersimpan jadi tagihan rutin',
    'en': 'Saved as a recurring bill',
  },
  'sub_ignore': {'id': 'Abaikan', 'en': 'Ignore'},
  'sub_unignore': {'id': 'Batal abaikan', 'en': 'Unignore'},
  'sub_show_ignored': {
    'id': 'Tampilkan yang diabaikan ({n})',
    'en': 'Show ignored ({n})',
  },
  'sub_hide_ignored': {
    'id': 'Sembunyikan yang diabaikan',
    'en': 'Hide ignored',
  },
  'sub_full': {
    'id': 'Tagihan rutin penuh (30). Hapus yang tak dipakai dulu.',
    'en': 'Recurring bills are full (30). Delete an unused one first.',
  },
  // Patungan (Batch 12, simpan prefs lokal, lunas = status)
  'bs_title': {'id': 'Patungan', 'en': 'Bill splits'},
  'bs_sub': {
    'id': 'Bagi tagihan ke anggota workspace.',
    'en': 'Split bills with workspace members.',
  },
  'bs_empty_t': {'id': 'Belum ada patungan', 'en': 'No bill splits yet'},
  'bs_empty_s': {
    'id': 'Pilih transaksi lalu bagi rata atau custom ke anggota.',
    'en': 'Pick a transaction, then split it equally or custom.',
  },
  'bs_new': {'id': 'Patungan baru', 'en': 'New split'},
  'bs_pick_tx': {'id': 'Pilih transaksi', 'en': 'Pick a transaction'},
  'bs_tx_title': {'id': 'Judul', 'en': 'Title'},
  'bs_members': {'id': 'Peserta', 'en': 'Participants'},
  'bs_payer': {'id': 'Dibayar dulu oleh', 'en': 'Paid first by'},
  'bs_equal': {'id': 'Rata', 'en': 'Equal'},
  'bs_custom': {'id': 'Custom', 'en': 'Custom'},
  'bs_next': {'id': 'Lanjut', 'en': 'Next'},
  'bs_save': {'id': 'Simpan patungan', 'en': 'Save split'},
  'bs_need_two': {
    'id': 'Pilih minimal 2 peserta.',
    'en': 'Pick at least 2 participants.',
  },
  'bs_err_number': {
    'id': 'Isi semua porsi dengan angka.',
    'en': 'Fill every share with a number.',
  },
  'bs_err_mismatch': {
    'id': 'Jumlah porsi harus pas dengan total.',
    'en': 'Shares must add up to the total.',
  },
  'bs_paid': {'id': 'Lunas {n}/{m}', 'en': 'Settled {n}/{m}'},
  'bs_done': {'id': 'Lunas semua', 'en': 'All settled'},
  'bs_owes': {
    'id': '{a} berutang {m} ke {b}',
    'en': '{a} owes {m} to {b}',
  },
  'bs_me': {'id': 'Saya', 'en': 'Me'},
  'bs_settle': {'id': 'Tandai lunas', 'en': 'Mark settled'},
  'bs_unsettle': {'id': 'Batalkan', 'en': 'Reopen'},
  'bs_del_t': {'id': 'Hapus patungan', 'en': 'Delete split'},
  'bs_del_s': {
    'id': 'Hapus patungan ini? Transaksi asli tetap ada.',
    'en': 'Delete this split? The original transaction stays.',
  },
  'bs_saved': {'id': 'Patungan tersimpan', 'en': 'Split saved'},
  'bs_full': {
    'id': 'Patungan penuh (30). Hapus yang tak dipakai dulu.',
    'en': 'Bill splits are full (30). Delete an unused one first.',
  },
  // Utang-piutang (Batch 13 revisi, simpan prefs lokal)
  'db_title': {'id': 'Utang & Piutang', 'en': 'Debts & Receivables'},
  'db_sub': {
    'id': 'Catat siapa berutang ke siapa.',
    'en': 'Track who owes whom.',
  },
  'db_empty_t': {'id': 'Belum ada catatan', 'en': 'No records yet'},
  'db_empty_s': {
    'id': 'Catat utangmu ke orang atau piutang orang ke kamu.',
    'en': 'Record what you owe others or what they owe you.',
  },
  'db_new': {'id': 'Catatan baru', 'en': 'New record'},
  'db_debt': {'id': 'Utang', 'en': 'Debt'},
  'db_receivable': {'id': 'Piutang', 'en': 'Receivable'},
  'db_debt_h': {
    'id': 'Kamu berutang — kamu yang membayar.',
    'en': 'You owe — you pay.',
  },
  'db_receivable_h': {
    'id': 'Orang berutang — kamu yang menerima.',
    'en': 'They owe — you receive.',
  },
  'db_name': {'id': 'Nama orang', 'en': 'Person name'},
  'db_note': {'id': 'Catatan (opsional)', 'en': 'Note (optional)'},
  'db_total_debt': {'id': 'Sisa utang', 'en': 'Debts owed'},
  'db_total_rec': {'id': 'Sisa piutang', 'en': 'Receivables'},
  'db_paid': {'id': 'Sudah bayar {m}', 'en': 'Paid {m}'},
  'db_rest': {'id': 'Sisa {m}', 'en': 'Left {m}'},
  'db_done': {'id': 'Lunas', 'en': 'Settled'},
  'db_pay': {'id': 'Bayar', 'en': 'Pay'},
  'db_pay_hint': {'id': 'Nominal ≤ sisa.', 'en': 'Amount ≤ remaining.'},
  'db_err_over': {'id': 'Melebihi sisa {m}.', 'en': 'Exceeds remaining {m}.'},
  'db_saved': {'id': 'Catatan tersimpan', 'en': 'Record saved'},
  'db_paid_ok': {'id': 'Pembayaran tercatat', 'en': 'Payment recorded'},
  'db_del_t': {'id': 'Hapus catatan', 'en': 'Delete record'},
  'db_del_s': {
    'id': 'Hapus catatan ini? Riwayat bayar ikut hilang.',
    'en': 'Delete this record? Payment history goes too.',
  },
  'db_empty_pay': {'id': 'Belum ada pembayaran.', 'en': 'No payments yet.'},
  'db_full': {
    'id': 'Catatan penuh (50). Hapus yang tak dipakai dulu.',
    'en': 'Records are full (50). Delete an unused one first.',
  },
  // Pengingat jatuh tempo (Batch 27, H-3 & H-1)
  'due_debt_t': {'id': 'Utang jatuh tempo', 'en': 'Debt due'},
  'due_debt_b': {
    'id': 'Bayar ke {n} {m}, tenggat {d}.',
    'en': 'Pay {n} {m}, due {d}.',
  },
  'due_recv_t': {'id': 'Piutang jatuh tempo', 'en': 'Receivable due'},
  'due_recv_b': {
    'id': 'Tagih ke {n} {m}, tenggat {d}.',
    'en': 'Collect from {n} {m}, due {d}.',
  },
  'due_bill_t': {'id': 'Tagihan jatuh tempo', 'en': 'Bill due'},
  'due_bill_b': {
    'id': '{n} {m}, tenggat {d}.',
    'en': '{n} {m}, due {d}.',
  },
  'due_upcoming': {'id': 'Segera jatuh tempo', 'en': 'Due soon'},
  'due_in_days': {'id': '{n} hari lagi', 'en': 'in {n} days'},
  'due_today': {'id': 'Hari ini', 'en': 'Today'},
  'due_overdue': {'id': 'Terlewat {n} hari', 'en': '{n} days overdue'},
  'due_deadline': {'id': 'Tenggat (opsional)', 'en': 'Due date (optional)'},
  'due_no_deadline': {'id': 'Tanpa tenggat', 'en': 'No due date'},
  // Anggota keluarga (Batch 24, ringkasan per anggota)
  'fam_title': {'id': 'Anggota', 'en': 'Members'},
  'fam_sub': {
    'id': 'Belanja per anggota bulan ini.',
    'en': 'Per-member spending this month.',
  },
  'fam_notx': {'id': 'Belum ada transaksi', 'en': 'No transactions yet'},
  'fam_empty_t': {'id': 'Belum ada anggota', 'en': 'No members yet'},
  'fam_empty_s': {
    'id': 'Undang keluarga lewat kode undangan.',
    'en': 'Invite family with an invite code.',
  },
  'fam_kick_fail': {
    'id': 'Gagal mengeluarkan anggota.',
    'en': 'Failed to remove member.',
  },
  // Voice input (Batch 18, isi kolom ketik-cepat)
  'vc_mic': {'id': 'Isi dengan suara', 'en': 'Fill by voice'},
  'vc_listening': {
    'id': 'Mendengarkan... ketuk mic untuk berhenti.',
    'en': 'Listening... tap mic to stop.',
  },
  'vc_denied': {
    'id': 'Izin mic ditolak. Nyalakan di Pengaturan HP.',
    'en': 'Mic permission denied. Enable it in phone Settings.',
  },
  'vc_error': {
    'id': 'Gagal mulai mic. Coba lagi.',
    'en': 'Failed to start mic. Try again.',
  },
  'vc_error_detail': {
    'id': 'Gagal mulai mic ({d}). Coba lagi.',
    'en': 'Failed to start mic ({d}). Try again.',
  },
  'vc_hear': {
    'id': 'Tak terdengar jelas. Coba lagi.',
    'en': 'Not heard clearly. Try again.',
  },
  'vc_offline': {
    'id': 'Butuh internet untuk voice input.',
    'en': 'Voice input needs internet.',
  },
  'vc_init_fail': {
    'id': 'Mic gagal siap ({n} bahasa terdeteksi). Update aplikasi Google.',
    'en': 'Mic failed to ready ({n} locales). Update the Google app.',
  },
  // Voice mode gaya SSR (Batch 2.80)
  'voice_listen_title': {'id': 'Mendengarkan...', 'en': 'Listening...'},
  'voice_listen_hint': {
    'id': 'Ucapkan transaksimu, mis. makan siang 25rb pakai GoPay',
    'en': 'Say your transaction, e.g. lunch 25k with GoPay',
  },
  'voice_input_lang': {
    'id': 'Bahasa Input Suara: Bahasa Indonesia',
    'en': 'Voice Input Language: Indonesian',
  },
  'voice_stop': {'id': 'Stop & Proses', 'en': 'Stop & Process'},
  'voice_processing': {'id': 'Memproses suara...', 'en': 'Processing voice...'},
  'voice_source': {'id': 'Sumber hasil', 'en': 'Result source'},
  'voice_source_ai': {'id': 'AI', 'en': 'AI'},
  'voice_source_device': {'id': 'Perangkat', 'en': 'Device'},
  'voice_retry': {'id': 'Coba Lagi', 'en': 'Try Again'},
  'voice_err_empty': {
    'id': 'Tidak terdengar jelas, coba lagi',
    'en': "Couldn't hear you clearly, try again",
  },
  'voice_record_status': {
    'id': 'Berhenti otomatis saat Anda selesai bicara, '
        'atau ketuk Stop & Proses.',
    'en': 'Stops automatically when you finish speaking, '
        'or tap Stop & Process.',
  },
  'voice_err_ai': {
    'id': 'Suara Anda terekam, tapi AI gagal memprosesnya. '
        'Periksa koneksi lalu coba lagi.',
    'en': 'Your voice was recorded, but AI failed to process it. '
        'Check your connection and try again.',
  },
  'voice_draft_title': {'id': 'Draft Siap', 'en': 'Draft Ready'},
  'voice_d_title': {'id': 'Judul', 'en': 'Title'},
  'voice_d_amount': {'id': 'Nominal', 'en': 'Amount'},
  'voice_d_datetime': {'id': 'Tanggal', 'en': 'Date Time'},
  'voice_d_wallet': {'id': 'Dompet', 'en': 'Wallet'},
  'voice_d_category': {'id': 'Kategori', 'en': 'Category'},
  'voice_d_subcategory': {'id': 'Subkategori', 'en': 'Subcategory'},
  'voice_d_type': {'id': 'Tipe', 'en': 'Type'},
  'voice_d_note': {'id': 'Catatan', 'en': 'Note'},
  'voice_d_edit': {'id': 'Edit', 'en': 'Edit'},
  'voice_d_save': {'id': 'Simpan', 'en': 'Save'},
  // Dashboard Beranda (Batch 16, kartu bisa disusun)
  'dash_title': {'id': 'Dashboard', 'en': 'Dashboard'},
  'dash_arrange': {'id': 'Susun', 'en': 'Arrange'},
  'dash_done': {'id': 'Selesai', 'en': 'Done'},
  'dash_show': {'id': 'Tampilkan kartu', 'en': 'Show card'},
  'dash_hide': {'id': 'Sembunyikan kartu', 'en': 'Hide card'},
  'dash_make_budget': {'id': 'Buat budget', 'en': 'Create budget'},
  'dash_budget': {'id': 'Status budget', 'en': 'Budget status'},
  'dash_feature': {'id': 'Fitur', 'en': 'Features'},
  'dash_debt': {'id': 'Utang ringkas', 'en': 'Debts at a glance'},
  'dash_allow': {'id': 'Jatah harian', 'en': 'Daily allowance'},
  'dash_allow_per': {'id': 'per hari', 'en': 'per day'},
  'dash_allow_days': {'id': '{n} hari lagi', 'en': '{n} days left'},
  // Kekayaan bersih (Batch 23, piutang = aset)
  'nw_title': {'id': 'Kekayaan bersih', 'en': 'Net worth'},
  'nw_assets': {'id': 'Aset', 'en': 'Assets'},
  'nw_debt': {'id': 'Utang', 'en': 'Debts'},
  'nw_liquid': {'id': 'Likuid', 'en': 'Liquid'},
  'nw_savings': {'id': 'Tabungan', 'en': 'Savings'},
  'nw_invest': {'id': 'Investasi', 'en': 'Investments'},
  'nw_rec': {'id': 'Piutang', 'en': 'Receivables'},
  'nw_trend': {'id': 'Tren 6 bulan', 'en': '6-month trend'},
  'nw_est': {
    'id': 'Estimasi dari arus kas; utang dianggap konstan.',
    'en': 'Cash-flow estimate; debts assumed constant.',
  },
  // Subkategori + meta (P2 subcategory-picker)
  'sub_hint': {'id': 'Subkategori (opsional)', 'en': 'Subcategory (optional)'},
  'sub_add': {'id': 'Tambah subkategori', 'en': 'Add subcategory'},
  'rcp_origin_from': {'id': 'Dari struk', 'en': 'From receipt'},
  'rcp_kind_mini': {'id': 'Minimarket', 'en': 'Minimarket'},
  'rcp_kind_food': {'id': 'Kuliner', 'en': 'Dining'},
  'sub_color': {'id': 'Warna', 'en': 'Color'},
  'sub_icon': {'id': 'Ikon', 'en': 'Icon'},
  'sub_sep_err': {
    'id': 'Nama tak boleh mengandung tanda >.',
    'en': 'Name must not contain >.',
  },
  // Widget hari ini (P2 widget-qs-tile)
  'wg_open': {'id': 'Aktifkan di Pengaturan', 'en': 'Turn on in Settings'},
  'wg_out_today': {
    'id': 'Keluar hari ini {m}',
    'en': 'Out today {m}',
  },
  'wg_budget_left': {
    'id': 'Sisa budget {m}',
    'en': 'Budget left {m}',
  },
  'wg_budget_title': {'id': 'Budget', 'en': 'Budget'},
  'wg_balance_title': {'id': 'Saldo', 'en': 'Balance'},
  'wg_balance_total': {
    'id': 'Total saldo {m}',
    'en': 'Total balance {m}',
  },
  'wg_balance_meta': {
    'id': '{n} dompet · {d}',
    'en': '{n} wallets · {d}',
  },
  'wg_total_balance': {'id': 'TOTAL SALDO', 'en': 'TOTAL BALANCE'},
  'wg_budget_left_label': {'id': 'SISA BUDGET', 'en': 'BUDGET LEFT'},
  'wg_out_today_label': {'id': 'KELUAR HARI INI', 'en': 'OUT TODAY'},
  'wg_today_short': {'id': 'HARI INI', 'en': 'TODAY'},
  'wg_budget_short': {'id': 'BUDGET', 'en': 'BUDGET'},
  'wg_balance_short': {'id': 'SALDO', 'en': 'BALANCE'},
  'wg_wallet_active': {
    'id': '{n} dompet aktif',
    'en': '{n} active wallets',
  },
  'wg_no_budget': {'id': 'Belum ada budget', 'en': 'No budget yet'},
  'wg_status_safe': {'id': 'Aman bulan ini', 'en': 'Safe this month'},
  'wg_status_danger': {'id': 'Perlu perhatian', 'en': 'Needs attention'},
  'wg_chart_7d': {'id': 'Keluar 7 hari', 'en': 'Out · 7 days'},
  'wg_share_first': {
    'id': 'Hanya gambar pertama yang diproses.',
    'en': 'Only the first image is processed.',
  },
  'wg_locked_queued': {
    'id': 'Belum siap — antrean dibuka setelah siap.',
    'en': 'Not ready yet — the queue opens when ready.',
  },
  'ql_invalid_ignored': {
    'id': 'Tautan tak dikenal, diabaikan.',
    'en': 'Unknown link, ignored.',
  },
  // Lainnya
  'o_logout_t': {'id': 'Keluar dari akun?', 'en': 'Log out of your account?'},
  'o_logout': {'id': 'Keluar', 'en': 'Log out'},
  'o_backup_ok': {
    'id': 'File cadangan siap dibagikan.',
    'en': 'Backup file ready to share.',
  },
  'o_backup_fail': {
    'id': 'Gagal membuat cadangan. Coba lagi.',
    'en': 'Failed to create backup. Try again.',
  },
  'o_sec_workspace': {'id': 'Workspace', 'en': 'Workspace'},
  'o_switch': {'id': 'Ganti workspace', 'en': 'Switch workspace'},
  'o_invite': {'id': 'Undang anggota', 'en': 'Invite members'},
  'o_invite_s': {
    'id': 'Bagikan kode untuk gabung workspace',
    'en': 'Share a code to join the workspace',
  },
  'o_wallets': {'id': 'Dompet', 'en': 'Wallets'},
  'o_sec_tracking': {'id': 'Pelacakan', 'en': 'Tracking'},
  'o_tracking': {'id': 'Pelacakan otomatis', 'en': 'Auto-tracking'},
  'o_tracking_s': {
    'id': 'Notifikasi bank jadi transaksi',
    'en': 'Bank notifications become transactions',
  },
  'o_sec_data': {'id': 'Data', 'en': 'Data'},
  'o_backup': {'id': 'Cadangkan data', 'en': 'Back up data'},
  'o_backup_s': {
    'id': 'Ekspor seluruh workspace ke CSV',
    'en': 'Export the whole workspace to CSV',
  },
  'o_clearcache_t': {'id': 'Hapus cache lokal', 'en': 'Clear local cache'},
  'o_clearcache_done': {
    'id': 'Cache lokal dibersihkan.',
    'en': 'Local cache cleared.',
  },
  'nt_saved_title': {'id': 'Transaksi tercatat', 'en': 'Transaction saved'},
  'td_title': {'id': 'Detail transaksi', 'en': 'Transaction details'},
  'td_wallet': {'id': 'Dompet', 'en': 'Wallet'},
  'td_towallet': {'id': 'Dompet tujuan', 'en': 'Destination wallet'},
  'td_view': {'id': 'Lihat di Transaksi', 'en': 'View in Transactions'},
  'td_close': {'id': 'Tutup', 'en': 'Close'},
  'o_cats': {'id': 'Kategori', 'en': 'Categories'},
  'o_cats_s': {
    'id': 'Atur daftar kategori transaksi',
    'en': 'Manage transaction categories',
  },
  'c_add_hint': {'id': 'Kategori baru', 'en': 'New category'},
  'c_add': {'id': 'Tambah', 'en': 'Add'},
  'c_saved': {'id': 'Daftar kategori disimpan.', 'en': 'Category list saved.'},
  'c_min_one': {'id': 'Minimal 1 kategori.', 'en': 'At least 1 category.'},
  'c_dupe': {
    'id': 'Kategori itu sudah ada.',
    'en': 'That category already exists.',
  },
  'c_reset': {'id': 'Kembalikan bawaan', 'en': 'Reset to defaults'},
  'o_sec_display': {'id': 'Tampilan', 'en': 'Display'},
  'o_mask': {'id': 'Samarkan nominal', 'en': 'Mask amounts'},
  'o_mask_s': {
    'id': 'Sembunyikan saldo & nominal transaksi',
    'en': 'Hide balances & transaction amounts',
  },
  'o_settings_s': {
    'id': 'Bahasa, kurs, huruf, PIN',
    'en': 'Language, currency, font, PIN',
  },
  'o_sec_account': {'id': 'Akun', 'en': 'Account'},
  'o_billing': {'id': 'Billing', 'en': 'Billing'},
  'o_plan': {'id': 'Paket {p}', 'en': '{p} plan'},
  'o_pro': {'id': 'Pro', 'en': 'Pro'},
  'o_free': {'id': 'Gratis', 'en': 'Free'},
  // Kuota
  'q_ws': {
    'id': 'Paket Gratis maks {n} workspace.',
    'en': 'Free plan allows {n} workspaces max.',
  },
  'q_members': {
    'id': 'Paket Gratis maks {n} anggota per workspace.',
    'en': 'Free plan allows {n} members per workspace max.',
  },
  'q_pdf': {
    'id': 'Export PDF khusus paket Pro.',
    'en': 'PDF export is a Pro feature.',
  },
  'q_auto': {
    'id': 'Batas auto-track Gratis ({n}/bln). Naik ke Pro.',
    'en': 'Free auto-track limit ({n}/mo). Upgrade to Pro.',
  },
  'q_pro': {
    'id': 'Naik ke Pro untuk batas lebih longgar.',
    'en': 'Upgrade to Pro for higher limits.',
  },
  // Pengaturan
  'st_title': {'id': 'Pengaturan', 'en': 'Settings'},
  'st_group_ai': {'id': 'Mang AI', 'en': 'Mang AI'},
  'st_group_data': {'id': 'Data', 'en': 'Data'},
  'st_group_display': {'id': 'Tampilan', 'en': 'Appearance'},
  'st_group_reminder': {'id': 'Pengingat', 'en': 'Reminders'},
  'st_group_security': {'id': 'Keamanan', 'en': 'Security'},
  'st_group_about': {'id': 'Tentang', 'en': 'About'},
  'st_version': {'id': 'Versi', 'en': 'Version'},
  'st_lang': {'id': 'Bahasa', 'en': 'Language'},
  'st_currency': {'id': 'Mata uang tampilan', 'en': 'Display currency'},
  'st_fx_refresh': {'id': 'Perbarui kurs', 'en': 'Refresh rates'},
  'st_fx_ok': {'id': 'Kurs diperbarui.', 'en': 'Rates updated.'},
  'st_fx_fail': {
    'id': 'Gagal perbarui kurs. Pakai cache.',
    'en': 'Failed to refresh rates. Using cache.',
  },
  'st_fx_cache': {'id': 'Kurs per {d}', 'en': 'Rates as of {d}'},
  'st_fx_none': {
    'id': 'Belum ada kurs. IDR dipakai.',
    'en': 'No rates yet. Using IDR.',
  },
  'st_font': {'id': 'Ukuran huruf', 'en': 'Font size'},
  'st_pin': {'id': 'PIN keamanan', 'en': 'Security PIN'},
  'st_pin_send': {
    'id': 'Kirim link verifikasi ke email',
    'en': 'Send verification link to email',
  },
  'st_pin_sent_link': {
    'id': 'Link dikirim ke {e}. Buka email lalu ketuk linknya — app terbuka otomatis.',
    'en': 'Link sent to {e}. Open your email and tap the link — the app opens automatically.',
  },
  'st_pin_wait': {
    'id': 'Menunggu ketuk link di email (berlaku 1 jam).',
    'en': 'Waiting for the email link tap (valid for 1 hour).',
  },
  'st_pin_resend': {'id': 'Kirim ulang link', 'en': 'Resend link'},
  'st_pin_new': {'id': 'PIN baru (6 digit)', 'en': 'New PIN (6 digits)'},
  'st_pin_new2': {'id': 'Ulangi PIN baru', 'en': 'Repeat new PIN'},
  'st_pin_save': {'id': 'Simpan PIN', 'en': 'Save PIN'},
  'st_pin_changed': {'id': 'PIN diganti.', 'en': 'PIN changed.'},
  'st_pin_mismatch': {'id': 'PIN tidak sama.', 'en': 'PINs do not match.'},
  'st_pin_short': {
    'id': 'PIN minimal 4 digit.',
    'en': 'PIN must be at least 4 digits.',
  },
  'st_pin_noemail': {
    'id': 'Email user tidak ditemukan.',
    'en': 'User email not found.',
  },
  'st_pin_old': {'id': 'PIN lama (6 digit)', 'en': 'Old PIN (6 digits)'},
  'st_pin_next': {'id': 'Lanjut', 'en': 'Continue'},
  'st_pin_forgot': {
    'id': 'Lupa PIN? Kirim link ke email',
    'en': 'Forgot PIN? Send link to email',
  },
  // Auth & sesi
  'sp_tagline': {
    'id': 'Simple. Secure. Reliable.\nYour Finance Space.',
    'en': 'Simple. Secure. Reliable.\nYour Finance Space.',
  },
  'sp_loading': {
    'id': 'Menyiapkan buku kas...',
    'en': 'Preparing your ledger...',
  },
  'sp_err': {
    'id': 'Gagal menyiapkan buku kas. Periksa koneksi lalu coba lagi.',
    'en': 'Failed to prepare your ledger. Check your connection and try again.',
  },
  'au_title': {'id': 'SSR SPACE', 'en': 'SSR SPACE'},
  // Pintu masuk (P0-3): sambutan 1 layar + mode tamu
  'wl_title': {
    'id': 'Catat uang, tanpa ribet.',
    'en': 'Track money, no fuss.',
  },
  'wl_v1': {
    'id': 'Catat pemasukan & pengeluaran dalam hitungan detik.',
    'en': 'Log income & expenses in seconds.',
  },
  'wl_v2': {
    'id': 'Notifikasi bank & e-wallet terbaca jadi transaksi otomatis.',
    'en': 'Bank & e-wallet notifications become transactions automatically.',
  },
  'wl_v3': {
    'id': 'Budget, tagihan, dan laporan rapi dalam satu ruang.',
    'en': 'Budgets, bills, and reports in one tidy space.',
  },
  'wl_consent': {
    'id': 'Saya setuju dengan syarat layanan & kebijakan privasi.',
    'en': 'I agree to the terms of service & privacy policy.',
  },
  'wl_start': {'id': 'Mulai catat', 'en': 'Start logging'},
  'wl_start_hint': {
    'id': 'Tanpa daftar. Data tersimpan di HP ini dulu.',
    'en': 'No sign-up. Data stays on this phone for now.',
  },
  'wl_login': {'id': 'Sudah punya akun? Masuk', 'en': 'Have an account? Sign in'},
  'gs_title': {'id': 'Mode tamu', 'en': 'Guest mode'},
  'gs_banner': {
    'id': 'Data tamu tersimpan di HP ini saja. Daftar biar tersinkron & aman, catatanmu ikut pindah.',
    'en': 'Guest data lives only on this phone. Sign up to sync & keep it safe — your records move with you.',
  },
  'gs_register': {'id': 'Daftar / Masuk', 'en': 'Sign up / Sign in'},
  'gs_balance': {'id': 'Saldo Kas & dompet tamu', 'en': 'Guest wallet balance'},
  'gs_empty_t': {'id': 'Belum ada catatan', 'en': 'No records yet'},
  'gs_empty_s': {
    'id': 'Ketuk tombol + untuk catat transaksi pertamamu.',
    'en': 'Tap + to log your first transaction.',
  },
  'gs_first_done': {
    'id': 'Catatan pertama tersimpan. Daftar untuk mengamankannya dengan sinkronisasi & PIN.',
    'en': 'First record saved. Sign up to protect it with sync & a PIN.',
  },
  'gs_migrate_t': {'id': 'Pindahkan catatan tamu?', 'en': 'Move guest records?'},
  'gs_migrate_s': {
    'id': '{n} catatan tamu akan dipindahkan ke akun ini. Data tamu di HP ini lalu dibersihkan.',
    'en': '{n} guest records will move into this account. Guest data on this phone is then cleared.',
  },
  'gs_migrate_yes': {'id': 'Pindahkan', 'en': 'Move them'},
  'gs_migrate_no': {'id': 'Nanti saja', 'en': 'Not now'},
  'gs_migrated': {
    'id': '{n} catatan tamu berhasil dipindahkan.',
    'en': '{n} guest records moved successfully.',
  },
  'gs_migrate_err': {
    'id': 'Pemindahan belum tuntas. Catatan tamu tetap aman di HP ini, coba lagi nanti.',
    'en': 'Move not finished. Guest records stay safe on this phone, try again later.',
  },
  'pin_offer': {
    'id': 'Amankan aplikasi dengan PIN di Profil > Keamanan.',
    'en': 'Protect the app with a PIN in Profile > Security.',
  },
  'au_sub': {
    'id': 'Masuk untuk lanjut catat harian.',
    'en': 'Sign in to continue your daily log.',
  },
  'au_email': {'id': 'Email', 'en': 'Email'},
  'au_pass': {'id': 'Password', 'en': 'Password'},
  'au_login': {'id': 'Masuk', 'en': 'Sign in'},
  'au_register': {'id': 'Daftar', 'en': 'Sign up'},
  'au_to_register': {
    'id': 'Belum punya akun? Daftar',
    'en': "Don't have an account? Sign up",
  },
  'au_to_login': {
    'id': 'Sudah punya akun? Masuk',
    'en': 'Already have an account? Sign in',
  },
  'au_resend': {'id': 'Kirim ulang verifikasi', 'en': 'Resend verification'},
  'au_err_server': {
    'id': 'Tidak bisa menghubungi server ({h}). Cek internet / matikan VPN-adblock, lalu Coba Lagi.',
    'en': 'Cannot reach the server ({h}). Check internet / disable VPN-adblock, then Try Again.',
  },
  'au_err_net': {
    'id': 'Jaringan bermasalah. Cek internet lalu Coba Lagi.',
    'en': 'Network trouble. Check internet then Try Again.',
  },
  'au_err_unconfirmed': {
    'id': 'Email belum verifikasi. Cek inbox lalu klik link, atau kirim ulang di bawah.',
    'en': 'Email not verified. Check your inbox and click the link, or resend below.',
  },
  'au_err_empty': {
    'id': 'Masuk gagal, sesi kosong. Kalau baru daftar, verifikasi email dulu.',
    'en': 'Sign-in failed, empty session. If you just registered, verify your email first.',
  },
  'au_created': {
    'id': 'Akun dibuat. Cek email, klik link verifikasi, lalu Masuk.',
    'en': 'Account created. Check your email, click the verification link, then Sign in.',
  },
  'au_resent': {
    'id': 'Link verifikasi dikirim ulang. Cek inbox/spam.',
    'en': 'Verification link resent. Check inbox/spam.',
  },
  'au_try_again': {'id': 'Coba Lagi', 'en': 'Try Again'},
  'au_forgot': {'id': 'Lupa password?', 'en': 'Forgot password?'},
  'au_need_email': {
    'id': 'Isi email dulu, link reset dikirim ke sana.',
    'en': 'Enter your email first, the reset link goes there.',
  },
  'au_reset_sent': {
    'id': 'Link reset dikirim. Cek email, ketuk linknya, lalu buat password baru.',
    'en': 'Reset link sent. Check your email, tap the link, then make a new password.',
  },
  'au_google': {'id': 'Masuk dengan Google', 'en': 'Sign in with Google'},
  'lk_bio': {'id': 'Buka dengan sidik jari', 'en': 'Unlock with fingerprint'},
  'bio_t': {'id': 'Sidik jari', 'en': 'Fingerprint'},
  'bio_s': {
    'id': 'Buka kunci tanpa ketik PIN. PIN tetap bisa dipakai kapan saja.',
    'en': 'Unlock without typing PIN. PIN still works anytime.',
  },
  'bio_unsupported': {
    'id': 'HP ini tak punya sidik jari terdaftar.',
    'en': 'This phone has no enrolled fingerprint.',
  },
  'bio_failed': {
    'id': 'Sidik jari gagal ({c}). Coba PIN atau periksa pengaturan HP.',
    'en': 'Fingerprint failed ({c}). Try PIN or check phone settings.',
  },
  'np_title': {'id': 'Password baru', 'en': 'New password'},
  'np_sub': {
    'id': 'Buat password pengganti yang minimal 6 karakter.',
    'en': 'Make a replacement password, at least 6 characters.',
  },
  'np_pass1': {'id': 'Password baru', 'en': 'New password'},
  'np_pass2': {'id': 'Ulangi password', 'en': 'Repeat password'},
  'np_mismatch': {
    'id': 'Password tidak sama. Ulangi dengan teliti.',
    'en': 'Passwords do not match. Repeat carefully.',
  },
  'np_short': {
    'id': 'Password minimal 6 karakter.',
    'en': 'Password must be at least 6 characters.',
  },
  'np_save': {'id': 'Simpan password', 'en': 'Save password'},
  'lk_lockout': {
    'id': 'Terlalu banyak salah. Tunggu 60 detik lalu coba lagi.',
    'en': 'Too many attempts. Wait 60 seconds then try again.',
  },
  'lk_wrong': {'id': 'PIN salah. Coba lagi.', 'en': 'Wrong PIN. Try again.'},
  'lk_eyebrow': {'id': 'KEAMANAN', 'en': 'SECURITY'},
  'lk_title': {'id': 'Terkunci', 'en': 'Locked'},
  'lk_sub': {
    'id': 'Masukkan PIN untuk buka sesi',
    'en': 'Enter your PIN to unlock',
  },
  'lk_open': {'id': 'Buka', 'en': 'Unlock'},
  'ob_name_err': {'id': 'Nama wajib diisi.', 'en': 'Name is required.'},
  'ob_pin_err': {
    'id': 'PIN minimal 4 digit.',
    'en': 'PIN must be at least 4 digits.',
  },
  'ob_pin2_err': {'id': 'PIN tidak sama.', 'en': 'PINs do not match.'},
  'ob_welcome': {
    'id': 'Selamat datang di SSR SPACE',
    'en': 'Welcome to SSR SPACE',
  },
  'ob_sub': {
    'id': 'Isi profil lalu buat PIN untuk mulai mencatat.',
    'en': 'Fill your profile then create a PIN to start recording.',
  },
  'ob_profile': {'id': 'Profil', 'en': 'Profile'},
  'ob_name': {'id': 'Nama', 'en': 'Name'},
  'ob_pin': {'id': 'PIN keamanan (6 digit)', 'en': 'Security PIN (6 digits)'},
  'ob_start': {'id': 'Mulai', 'en': 'Start'},
  // Intro
  'in_brand_sub': {
    'id': 'Buku kas harian yang tenang, rapi, dan bisa dipercaya.',
    'en': 'A calm, tidy, trustworthy daily ledger.',
  },
  'in_values_t': {
    'id': 'Semua urusan uang, satu ruang',
    'en': 'All money matters, one space',
  },
  'in_values_s': {
    'id': 'Tiga hal yang bikin catatan harian terasa ringan.',
    'en': 'Three things that make daily logging feel light.',
  },
  'in_auto_t': {
    'id': 'Catatan otomatis dari notifikasi',
    'en': 'Automatic notes from notifications',
  },
  'in_auto_s': {
    'id': 'Notifikasi bank dan e-wallet terbaca jadi transaksi. Kamu tinggal cek, bukan ketik ulang.',
    'en': 'Bank and e-wallet notifications turn into transactions. You just review, not retype.',
  },
  'in_wallets_t': {'id': 'Dompet multi', 'en': 'Multiple wallets'},
  'in_wallets_s': {
    'id': 'Kas, bank, dan e-wallet. Tiap dompet punya saldo sendiri, semuanya rapi dalam satu buku kas.',
    'en': 'Cash, banks, and e-wallets. Each wallet has its own balance, all tidy in one ledger.',
  },
  'in_org_t': {'id': 'Workspace bersama', 'en': 'Shared workspace'},
  'in_org_s': {
    'id': 'Satu buku kas bisa dipakai bareng pasangan atau tim, lewat undangan aman.',
    'en': 'One ledger can be shared with a partner or team via secure invites.',
  },
  'in_mind_t': {
    'id': 'Kelola keuangan dengan sadar',
    'en': 'Manage money mindfully',
  },
  'in_mind_s1': {
    'id': 'SSR SPACE mencatat, kamu yang memutuskan.',
    'en': 'SSR SPACE records, you decide.',
  },
  'in_mind_s2': {
    'id': 'Aplikasi ini membantu kamu melihat ke mana uangmu pergi. Setiap angka berasal dari catatanmu sendiri, jadi keputusan tetap di tanganmu. Data yang jujur hari ini jadi laporan yang akurat bulan depan.',
    'en': 'This app helps you see where your money goes. Every figure comes from your own records, so decisions stay yours. Honest data today becomes accurate reports next month.',
  },
  'in_terms_t': {'id': 'Syarat & persetujuan', 'en': 'Terms & consent'},
  'in_terms_s': {
    'id': 'Baca sekali, setujui untuk mulai mencatat.',
    'en': 'Read once, agree to start recording.',
  },
  'in_agree': {'id': 'Saya paham dan setuju', 'en': 'I understand and agree'},
  'in_go': {'id': 'Setuju & mulai', 'en': 'Agree & start'},
  'in_next': {'id': 'Lanjut', 'en': 'Next'},
  'in_save_fail': {
    'id': 'Gagal menyimpan persetujuan. Coba lagi.',
    'en': 'Failed to save consent. Try again.',
  },
  'in_term_1': {
    'id': 'SSR SPACE alat pencatat. Tanggung jawab keputusan keuangan tetap di tanganmu.',
    'en': 'SSR SPACE is a recording tool. Financial decisions remain your responsibility.',
  },
  'in_term_2': {
    'id': 'Data disimpan aman di cloud dan hanya bisa diakses dalam workspace-mu.',
    'en': 'Data is stored securely in the cloud and only accessible within your workspace.',
  },
  'in_term_3': {
    'id': 'Pelacakan otomatis butuh izin akses notifikasi. Kamu bisa mematikannya kapan saja.',
    'en':
        'Auto-tracking needs notification access. You can turn it off anytime.',
  },
  'in_term_4': {
    'id': 'PIN dan password adalah tanggung jawabmu. Jangan dibagikan ke siapa pun.',
    'en': 'Your PIN and password are your responsibility. Never share them.',
  },
  'in_term_5': {
    'id': 'Aplikasi ini bukan nasihat keuangan atau kebijakan investasi.',
    'en': 'This app is not financial advice or investment policy.',
  },
  'tx_nocode': {'id': 'Tanpa kode', 'en': 'No code'},
  // PDF
  'pdf_title': {'id': 'Laporan Keuangan', 'en': 'Financial Report'},
  'pdf_made': {'id': 'Dibuat {d}', 'en': 'Generated {d}'},
  'pdf_page': {'id': 'Halaman {p} dari {t}', 'en': 'Page {p} of {t}'},
  'pdf_txs': {'id': 'Transaksi ({n})', 'en': 'Transactions ({n})'},
  'pdf_empty': {
    'id': 'Belum ada transaksi bulan ini.',
    'en': 'No transactions this month.',
  },
  'pdf_cats': {'id': 'Keluar per kategori', 'en': 'Expenses by category'},
  'pdf_diff': {'id': 'Selisih', 'en': 'Net'},
  // Billing
  'bl_err_load': {
    'id': 'Gagal memuat paket. Periksa koneksi.',
    'en': 'Failed to load plan. Check your connection.',
  },
  'bl_req_ok': {
    'id': 'Permintaan Pro tercatat. Aktivasi menyusul setelah pembayaran terkonfirmasi.',
    'en':
        'Pro request recorded. Activation follows after payment confirmation.',
  },
  'bl_req_fail': {
    'id': 'Gagal mengirim permintaan. Coba lagi nanti.',
    'en': 'Failed to send request. Try again later.',
  },
  'bl_loading': {'id': 'Memuat paket...', 'en': 'Loading plan...'},
  'bl_active': {'id': 'Paket aktif: {p}', 'en': 'Active plan: {p}'},
  'bl_free': {'id': 'Gratis', 'en': 'Free'},
  'bl_pro': {'id': 'Pro', 'en': 'Pro'},
  'bl_active_chip': {'id': 'Paket aktif', 'en': 'Active plan'},
  'bl_upgrade_chip': {'id': 'Upgrade', 'en': 'Upgrade'},
  'bl_f_free1': {'id': 'Catat transaksi', 'en': 'Record transactions'},
  'bl_f_free2': {'id': '{n} workspace', 'en': '{n} workspaces'},
  'bl_f_pro1': {'id': 'Workspace banyak', 'en': 'Many workspaces'},
  'bl_f_pro2': {'id': 'Export laporan', 'en': 'Report export'},
  'bl_f_pro3': {'id': 'Tanpa batas', 'en': 'No limits'},
  'bl_benefit_title': {
    'id': 'Semua paket Pro termasuk:',
    'en': 'All Pro plans include:',
  },
  'bl_ben1': {
    'id': 'Workspace tanpa batas (Gratis maks 2)',
    'en': 'Unlimited workspaces (Free max 2)',
  },
  'bl_ben2': {
    'id': 'Anggota workspace tanpa batas (Gratis maks 3)',
    'en': 'Unlimited workspace members (Free max 3)',
  },
  'bl_ben3': {
    'id': 'Auto-track notifikasi tanpa batas (Gratis 150/bulan)',
    'en': 'Unlimited auto-track notifications (Free 150/month)',
  },
  'bl_ben4': {
    'id': 'Dompet tanpa batas (Gratis maks 7)',
    'en': 'Unlimited wallets (Free max 7)',
  },
  'bl_ben5': {
    'id': 'Budget tanpa batas (Gratis 7/bulan)',
    'en': 'Unlimited budgets (Free 7/month)',
  },
  'bl_ben6': {
    'id': 'Mang AI 1.000 panggilan/bulan (Gratis 30/bulan)',
    'en': 'Mang AI 1,000 calls/month (Free 30/month)',
  },
  'bl_ben7': {
    'id': 'Target nabung tanpa batas (Gratis maks 3)',
    'en': 'Unlimited savings goals (Free max 3)',
  },
  'bl_ben8': {
    'id': 'Utang-piutang & tagihan rutin tanpa batas (Gratis maks 5)',
    'en': 'Unlimited debts & recurring bills (Free max 5)',
  },
  'bl_ben9': {
    'id': 'Export laporan PDF (Gratis cuma CSV)',
    'en': 'PDF report export (Free CSV only)',
  },
  'bl_sent': {'id': 'Permintaan terkirim', 'en': 'Request sent'},
  'bl_failed': {'id': 'Gagal', 'en': 'Failed'},
  'bl_cta': {'id': 'Naik ke Pro', 'en': 'Upgrade to Pro'},
  'bl_soon': {'id': 'Segera hadir', 'en': 'Coming soon'},
  'bl_soon_s': {
    'id': 'Pembayaran Pro dalam persiapan. Kuota Gratis tetap berlaku dan kini ditegakkan server.',
    'en': 'Pro payments are being prepared. Free quotas still apply and are now enforced server-side.',
  },
  'bl_pro_until': {'id': 'Pro sampai {d}', 'en': 'Pro until {d}'},
  'bl_pro_permanent_note': {
    'id': 'Kamu sudah Pro permanen — semua fitur tanpa batas sudah aktif, tidak perlu membeli lagi.',
    'en': 'You\'re already on permanent Pro — every unlimited feature is active, no purchase needed.',
  },
  'bl_vip_title': {'id': 'Masukkan kode VIP', 'en': 'Enter VIP code'},
  'bl_vip_hint': {
    'id': 'Tulis kode persis seperti yang diberikan.',
    'en': 'Type the code exactly as given.',
  },
  'bl_vip_redeem': {'id': 'Tukar', 'en': 'Redeem'},
  'bl_vip_ok': {
    'id': 'Kode VIP diterima. Paket Pro aktif.',
    'en': 'VIP code accepted. Pro plan is active.',
  },
  'bl_vip_invalid': {
    'id': 'Kode VIP tidak dikenal. Periksa lagi.',
    'en': 'Unknown VIP code. Check again.',
  },
  'bl_vip_exhausted': {
    'id': 'Kode VIP sudah habis dipakai.',
    'en': 'VIP code is already fully used.',
  },
  'bl_limit_wallets': {'id': 'Maks 7 dompet', 'en': 'Max 7 wallets'},
  'bl_limit_budgets': {
    'id': 'Maks 7 budget per bulan',
    'en': 'Max 7 budgets per month',
  },
  'bl_limit_ai': {
    'id': '30 panggilan AI per bulan',
    'en': '30 AI calls per month',
  },
  'bl_limit_goals': {
    'id': 'Maks 3 target nabung',
    'en': 'Max 3 saving goals',
  },
  'bl_limit_debts': {
    'id': 'Maks 5 utang & piutang',
    'en': 'Max 5 debts & receivables',
  },
  'bl_limit_bills': {
    'id': 'Maks 5 tagihan berulang',
    'en': 'Max 5 recurring bills',
  },
  // Seksi pembayaran QRIS di Billing (Batch 2b, 2.82.9+276).
  'bl_qris_title': {'id': 'Bayar Pro via QRIS', 'en': 'Pay for Pro via QRIS'},
  'bl_qris_sub': {
    'id': 'Scan QR pakai e-wallet atau m-banking apa pun.',
    'en': 'Scan the QR with any e-wallet or mobile banking app.',
  },
  'bl_qris_pay': {'id': 'Bayar QRIS', 'en': 'Pay with QRIS'},
  'bl_qris_perm': {'id': 'Permanen', 'en': 'Lifetime'},
  'bl_qris_days': {'id': '{n} hari', 'en': '{n} days'},
  'bl_qris_creating': {
    'id': 'Membuat kode QR...',
    'en': 'Creating QR code...',
  },
  'bl_qris_scan_hint': {
    'id': 'Scan kode QR ini untuk membayar.',
    'en': 'Scan this QR code to pay.',
  },
  'bl_qris_exact': {
    'id':
        'Bayar tepat sampai 3 digit terakhir agar pembayaran terverifikasi otomatis.',
    'en':
        'Pay the exact amount down to the last 3 digits so your payment verifies automatically.',
  },
  'bl_qris_expires_in': {'id': 'Sisa waktu {t}', 'en': 'Time left {t}'},
  'bl_qris_paid_btn': {'id': 'Saya sudah bayar', 'en': "I've paid"},
  'bl_qris_waiting': {
    'id': 'Menunggu verifikasi pembayaran...',
    'en': 'Waiting for payment verification...',
  },
  'bl_qris_success': {
    'id': 'Pembayaran berhasil! Paket Pro sekarang aktif.',
    'en': 'Payment successful! Your Pro plan is now active.',
  },
  'bl_qris_expired': {'id': 'Kode QR kedaluwarsa', 'en': 'QR code expired'},
  'bl_qris_new_qr': {'id': 'Buat QR baru', 'en': 'Create new QR'},
  'bl_qris_rejected': {'id': 'Pembayaran ditolak', 'en': 'Payment rejected'},
  'bl_qris_status_pending': {
    'id': 'Menunggu pembayaran',
    'en': 'Waiting for payment',
  },
  'bl_qris_err': {
    'id': 'Terjadi kendala. Silakan coba lagi.',
    'en': 'Something went wrong. Please try again.',
  },
  'bl_qris_load_err': {
    'id': 'Paket QRIS belum bisa dimuat.',
    'en': 'QRIS plans could not be loaded.',
  },
  'bl_qris_done': {'id': 'Selesai', 'en': 'Done'},
  // Paywall skema A + trial 14 hari (P2-7, 2.88.11+331).
  'bl_require_pro_suffix': {
    'id': 'Naik ke Pro untuk batas lebih longgar.',
    'en': 'Upgrade to Pro for roomier limits.',
  },
  'bl_per_month': {'id': '{p}/bulan', 'en': '{p}/month'},
  'bl_save_pct': {'id': 'Hemat {n}%', 'en': 'Save {n}%'},
  'bl_once': {'id': 'Sekali bayar', 'en': 'One-time payment'},
  'bl_dur_6m': {'id': 'Pro 6 bulan', 'en': 'Pro for 6 months'},
  'bl_dur_12m': {'id': 'Pro 1 tahun', 'en': 'Pro for 1 year'},
  'bl_dur_perm': {'id': 'Pro permanen', 'en': 'Pro forever'},
  'bl_price_fallback_note': {
    'id': 'Harga di bawah harga resmi saat ini; koneksi ke server sedang gagal, jadi harga bisa berubah saat online. Nominal QRIS selalu mengikuti harga server.',
    'en': 'Prices below are the current official prices; the server could not be reached, so they may change once you are online. The QRIS amount always follows the server price.',
  },
  'bl_trial_title': {
    'id': 'Coba Pro gratis 14 hari',
    'en': 'Try Pro free for 14 days',
  },
  'bl_trial_sub': {
    'id': 'Semua fitur Pro terbuka penuh. Tanpa kartu, tanpa pembayaran otomatis. Sekali per akun.',
    'en': 'Every Pro feature fully unlocked. No card, no auto-charge. Once per account.',
  },
  'bl_trial_cta': {'id': 'Mulai trial gratis', 'en': 'Start free trial'},
  'bl_trial_confirm_t': {
    'id': 'Mulai trial Pro 14 hari?',
    'en': 'Start your 14-day Pro trial?',
  },
  'bl_trial_confirm_b': {
    'id': 'Trial mulai sekarang dan berakhir {d}. Sesudah itu paket kembali ke Gratis dan semua data Anda tetap aman. Tidak ada pembayaran otomatis.',
    'en': 'The trial starts now and ends {d}. After that your plan returns to Free and all your data stays safe. There is no auto-charge.',
  },
  'bl_trial_start': {'id': 'Mulai sekarang', 'en': 'Start now'},
  'bl_trial_ok': {
    'id': 'Trial Pro aktif. Sisa {n} hari, selamat mencoba!',
    'en': 'Pro trial active. {n} days left, enjoy!',
  },
  'bl_trial_active': {
    'id': 'Trial Pro aktif — sisa {n} hari (sampai {d}). Sesudah habis paket kembali ke Gratis, data tetap aman.',
    'en': 'Pro trial active — {n} days left (until {d}). When it ends your plan returns to Free and your data stays safe.',
  },
  'bl_trial_label': {
    'id': 'Trial Pro · sisa {n} hari',
    'en': 'Pro trial · {n} days left',
  },
  'bl_trial_used': {
    'id': 'Trial gratis sudah pernah dipakai akun ini, jadi tidak bisa diulang.',
    'en': 'This account has already used its free trial, so it cannot be repeated.',
  },
  'bl_trial_not_owner': {
    'id': 'Trial hanya bisa dimulai dari workspace milik Anda sendiri.',
    'en': 'The trial can only be started from a workspace you own.',
  },
  'bl_trial_unavailable': {
    'id': 'Trial belum tersedia di server. Coba lagi nanti.',
    'en': 'The trial is not available on the server yet. Try again later.',
  },
  'bl_trial_fail': {
    'id': 'Gagal memulai trial. Periksa koneksi lalu coba lagi.',
    'en': 'Could not start the trial. Check your connection and try again.',
  },
  'q_ai_exceeded': {
    'id': 'Batas AI Gratis (30/bln). Naik ke Pro.',
    'en': 'Free AI limit (30/mo). Upgrade to Pro.',
  },
  'q_wallet_exceeded': {
    'id': 'Paket Gratis maks 7 dompet.',
    'en': 'Free plan allows 7 wallets max.',
  },
  'q_budget_exceeded': {
    'id': 'Paket Gratis maks 7 budget per bulan.',
    'en': 'Free plan allows 7 budgets per month max.',
  },
  'iv_quota': {
    'id': 'Anggota workspace penuh (maksimal 3 di paket Gratis).',
    'en': 'Workspace members full (maximum 3 on the Free plan).',
  },
  // Undang anggota
  'iv_err_create': {
    'id': 'Gagal membuat undangan. Coba lagi.',
    'en': 'Failed to create invite. Try again.',
  },
  'iv_code': {'id': 'Kode undangan', 'en': 'Invite code'},
  'iv_copied': {'id': 'Kode disalin.', 'en': 'Code copied.'},
  'iv_copy': {'id': 'Salin', 'en': 'Copy'},
  'iv_share': {'id': 'Bagikan', 'en': 'Share'},
  'iv_done': {'id': 'Selesai', 'en': 'Done'},
  'iv_revoke_t': {'id': 'Cabut undangan?', 'en': 'Revoke invite?'},
  'iv_revoke_b': {
    'id': 'Kode yang sudah dicabut tidak bisa dipakai lagi.',
    'en': 'A revoked code cannot be used anymore.',
  },
  'iv_revoke': {'id': 'Cabut', 'en': 'Revoke'},
  'iv_revoke_fail': {
    'id': 'Gagal mencabut. Coba lagi.',
    'en': 'Failed to revoke. Try again.',
  },
  'iv_noorg_t': {'id': 'Belum ada workspace.', 'en': 'No workspace yet.'},
  'iv_noorg_s': {
    'id': 'Pilih atau buat workspace dulu untuk mengundang.',
    'en': 'Choose or create a workspace first to invite.',
  },
  'iv_notadmin_t': {
    'id': 'Hanya admin workspace yang bisa mengundang anggota.',
    'en': 'Only workspace admins can invite members.',
  },
  'iv_notadmin_s': {
    'id': 'Minta owner atau admin membuat kode undangan.',
    'en': 'Ask an owner or admin to create an invite code.',
  },
  'iv_role': {'id': 'Peran anggota', 'en': 'Member role'},
  'iv_member': {'id': 'Anggota', 'en': 'Member'},
  'iv_admin': {'id': 'Admin', 'en': 'Admin'},
  'iv_create': {'id': 'Buat undangan', 'en': 'Create invite'},
  'iv_st_active': {'id': 'Aktif', 'en': 'Active'},
  'iv_st_used': {'id': 'Habis', 'en': 'Used up'},
  'iv_st_revoked': {'id': 'Dicabut', 'en': 'Revoked'},
  'iv_st_expired': {'id': 'Kedaluwarsa', 'en': 'Expired'},
  'iv_expired': {
    'id': 'Kode undangan kedaluwarsa.',
    'en': 'Invite code expired.',
  },
  'iv_exhausted': {
    'id': 'Kode undangan sudah habis.',
    'en': 'Invite code is used up.',
  },
  'iv_invalid': {
    'id': 'Kode undangan tidak valid.',
    'en': 'Invalid invite code.',
  },
  'iv_ratelimited': {
    'id': 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.',
    'en': 'Too many attempts. Wait a moment and try again.',
  },
  'iv_already_member': {
    'id': 'Kamu sudah menjadi anggota workspace ini.',
    'en': 'You are already a member of this workspace.',
  },
  'iv_needlogin': {
    'id': 'Masuk dulu ke aplikasi.',
    'en': 'Sign in to the app first.',
  },
  'iv_joinfail': {
    'id': 'Gagal bergabung. Coba lagi.',
    'en': 'Failed to join. Try again.',
  },
  'iv_adminonly': {
    'id': 'Hanya admin workspace yang bisa mengundang.',
    'en': 'Only workspace admins can invite.',
  },
  // Pilih workspace
  'org_err_load': {
    'id': 'Gagal memuat workspace. Periksa koneksi lalu coba lagi.',
    'en': 'Failed to load workspaces. Check your connection and try again.',
  },
  'org_err_name': {
    'id': 'Nama workspace wajib diisi.',
    'en': 'Workspace name is required.',
  },
  'org_err_create': {
    'id': 'Gagal membuat workspace. Periksa nama dan koneksi.',
    'en': 'Failed to create workspace. Check the name and connection.',
  },
  'org_err_code': {
    'id': 'Tempel kode undangan dulu.',
    'en': 'Paste an invite code first.',
  },
  'org_joined': {
    'id': 'Berhasil bergabung ke workspace.',
    'en': 'Joined the workspace.',
  },
  'org_err_join': {
    'id': 'Gagal bergabung. Periksa koneksi.',
    'en': 'Failed to join. Check your connection.',
  },
  'org_loading': {'id': 'Memuat workspace...', 'en': 'Loading workspaces...'},
  'org_title': {'id': 'Workspace', 'en': 'Workspace'},
  'org_pick': {
    'id': 'Ruang keuanganmu',
    'en': 'Your financial spaces',
  },
  'org_empty_t': {'id': 'Belum ada workspace.', 'en': 'No workspaces yet.'},
  'org_empty_s': {
    'id': 'Buat workspace pertama di bawah untuk mulai mencatat.',
    'en': 'Create your first workspace below to start recording.',
  },
  'org_empty_a': {'id': 'Buat workspace', 'en': 'Create workspace'},
  'org_owner': {'id': 'Pemilik', 'en': 'Owner'},
  'org_admin': {'id': 'Admin', 'en': 'Admin'},
  'org_member': {'id': 'Anggota', 'en': 'Member'},
  'org_new': {'id': 'Buat workspace baru', 'en': 'Create new workspace'},
  'org_f_name': {'id': 'Nama workspace', 'en': 'Workspace name'},
  'org_create': {'id': 'Buat', 'en': 'Create'},
  'org_f_code': {'id': 'Kode undangan', 'en': 'Invite code'},
  'org_join': {'id': 'Gabung', 'en': 'Join'},
  'org_privacy': {
    'id':
        'Data antar-workspace terpisah penuh — anggota satu ruang tidak bisa melihat ruang lain.',
    'en':
        'Data is fully separated between workspaces — members of one space cannot see another space.',
  },
  // Detail workspace
  'wsm_members': {'id': 'Anggota', 'en': 'Members'},
  'wsm_you': {'id': 'Kamu', 'en': 'You'},
  'wsm_kick': {'id': 'Keluarkan', 'en': 'Remove'},
  'wsm_kick_title': {'id': 'Keluarkan anggota?', 'en': 'Remove member?'},
  'wsm_kick_body': {
    'id': 'Aksesnya ke buku kas ini langsung putus.',
    'en': 'Their access to this ledger ends immediately.',
  },
  'wsm_kick_last': {
    'id': 'Tak bisa keluarkan pemilik terakhir.',
    'en': 'Cannot remove the last owner.',
  },
  'wsm_kick_denied': {
    'id': 'Hanya pemilik/admin.',
    'en': 'Owners/admins only.',
  },
  'wsm_danger': {'id': 'Zona berbahaya', 'en': 'Danger zone'},
  'wsm_delete': {'id': 'Hapus workspace', 'en': 'Delete workspace'},
  'wsm_delete_body': {
    'id': 'Semua dompet, transaksi, dan data ikut terhapus. Ketik nama workspace untuk konfirmasi.',
    'en': 'All wallets, transactions, and data go with it. Type the workspace name to confirm.',
  },
  'wsm_delete_hint': {
    'id': 'Ketik nama workspace',
    'en': 'Type workspace name',
  },
  'wsm_delete_denied': {
    'id': 'Hanya pemilik yang bisa hapus workspace.',
    'en': 'Only owners can delete the workspace.',
  },
  'wsm_nomigration': {
    'id': 'Butuh migration_14: jalankan di Supabase SQL Editor.',
    'en': 'Requires migration_14: run it in the Supabase SQL editor.',
  },
  'wsm_err': {
    'id': 'Gagal. Periksa koneksi.',
    'en': 'Failed. Check your connection.',
  },
  'wsm_detail': {'id': 'Kelola', 'en': 'Manage'},
  'wsm_invite_active': {
    'id': 'Aktifkan workspace ini dulu untuk mengundang anggota.',
    'en': 'Activate this workspace first to invite members.',
  },
  // Pelacakan otomatis
  'nt_title': {'id': 'Pelacakan otomatis', 'en': 'Auto-tracking'},
  'nt_sub': {
    'id': 'Mati = tidak ada yang dicatat',
    'en': 'Off = nothing is recorded',
  },
  'nt_card_status': {'id': 'Status pelacakan', 'en': 'Tracking status'},
  'nt_on': {'id': 'Menyala', 'en': 'On'},
  'nt_off': {'id': 'Mati', 'en': 'Off'},
  'nt_active': {'id': 'Aktif', 'en': 'Active'},
  'nt_bg': {'id': 'Pemantauan latar', 'en': 'Background monitoring'},
  'nt_bg_on': {
    'id': 'Transaksi tetap tercatat walau app ditutup',
    'en': 'Transactions keep recording even with the app closed',
  },
  'nt_bg_off': {
    'id': 'Buka app agar pelacakan berjalan',
    'en': 'Open the app to keep tracking running',
  },
  'nt_perm': {'id': 'Izin baca notifikasi', 'en': 'Notification access'},
  'nt_notready': {'id': 'Belum siap', 'en': 'Not ready'},
  'nt_notactive': {'id': 'Belum aktif', 'en': 'Not active'},
  'nt_recheck': {'id': 'Cek lagi', 'en': 'Check again'},
  'nt_enable': {'id': 'Aktifkan', 'en': 'Enable'},
  'nt_svc': {'id': 'Service listener', 'en': 'Listener service'},
  'nt_reconnect': {'id': 'Sambung', 'en': 'Reconnect'},
  'nt_conn': {'id': 'Terhubung', 'en': 'Connected'},
  'nt_disconn': {'id': 'Terputus', 'en': 'Disconnected'},
  'nt_banks': {'id': 'Bank & dompet', 'en': 'Banks & wallets'},
  'nt_wallet_unset': {'id': 'belum cocok', 'en': 'not matched'},
  'nt_wallet': {'id': 'Dompet: {w}', 'en': 'Wallet: {w}'},
  'nt_cat': {'id': 'Kategori: {c}', 'en': 'Category: {c}'},
  'nt_nowallet': {
    'id': 'Belum ada dompet. Buat dulu di menu Lainnya, lalu Dompet, lalu petakan di sini.',
    'en': 'No wallets yet. Create one under More, then Wallets, then map it here.',
  },
  'nt_scan_hint': {
    'id': 'Pindai notifikasi yang masih ada di panel HP.',
    'en': 'Scan notifications still present in the phone shade.',
  },
  'nt_scanning': {'id': 'Memindai...', 'en': 'Scanning...'},
  'nt_scan': {
    'id': 'Pindai notifikasi aktif sekarang',
    'en': 'Scan active notifications now',
  },
  'nt_recent_none': {
    'id': 'Belum ada notifikasi keuangan tertangkap sesi ini.',
    'en': 'No financial notifications caught this session yet.',
  },
  'nt_save': {'id': 'Simpan', 'en': 'Save'},
  'nt_saving': {'id': 'Simpan...', 'en': 'Saving...'},
  'nt_in': {'id': 'Masuk (pemasukan)', 'en': 'Income'},
  'nt_out': {'id': 'Keluar (pengeluaran)', 'en': 'Expense'},
  'nt_type_t': {
    'id': 'Jenis transaksi untuk {a}',
    'en': 'Transaction type for {a}',
  },
  'bt_wallet': {'id': 'Masuk ke dompet', 'en': 'Into wallet'},
  'bt_auto': {'id': 'Otomatis / ikut nama', 'en': 'Automatic / match name'},
  'bt_cat': {'id': 'Kategori', 'en': 'Category'},
  // Status service pelacakan
  'svc_scan_unavail': {
    'id': 'Service listener tidak nyambung. Izin aktif tapi service mati.',
    'en': 'Listener service not connected. Permission is on but the service is dead.',
  },
  'svc_rebind': {
    'id': 'Gagal sambung ulang service listener',
    'en': 'Failed to rebind the listener service',
  },
  'svc_apilevel': {
    'id': 'Perangkat terlalu lama untuk sambung ulang otomatis',
    'en': 'Device too old for automatic rebind',
  },
  'svc_scanfail': {'id': 'Gagal memindai: {m}', 'en': 'Scan failed: {m}'},
  'svc_noperm': {
    'id': 'Izin baca notifikasi belum aktif',
    'en': 'Notification access is not enabled',
  },
  'svc_disconnected': {
    'id': 'Izin aktif, service terputus. Pindai untuk sambung ulang.',
    'en': 'Permission on, service disconnected. Scan to reconnect.',
  },
  'svc_connected': {'id': 'Service terhubung', 'en': 'Service connected'},
  'svc_rate': {
    'id': 'Dibatasi, terlalu banyak. Coba lagi.',
    'en': 'Rate limited, too many. Try again.',
  },
  'svc_dup': {'id': 'Sudah pernah dicatat', 'en': 'Already recorded'},
  'svc_savefail': {'id': 'Gagal simpan: {c}', 'en': 'Save failed: {c}'},
  'svc_notandroid': {'id': 'Bukan Android', 'en': 'Not Android'},
  'svc_scan_active_none': {
    'id': 'Tidak ada notifikasi aktif di shade',
    'en': 'No active notifications in the shade',
  },
  'svc_scan_found': {
    'id': 'Memindai {n} notifikasi aktif',
    'en': 'Scanning {n} active notifications',
  },
  'svc_scan_fail': {
    'id': 'Gagal memindai notifikasi aktif',
    'en': 'Failed to scan active notifications',
  },
  'svc_scan_recent': {
    'id': 'Baru dipindai kurang dari 1 menit lalu',
    'en': 'Scanned less than a minute ago',
  },
  'nt_wallet_conflict': {
    'id': 'Dompet ini dipakai 2 app — pilih dompet berbeda',
    'en': 'This wallet is used by 2 apps — pick a different wallet',
  },
  'st_notwatched': {'id': 'Bukan app terpantau', 'en': 'Not a watched app'},
  'st_masteroff': {
    'id': 'Master pelacakan mati',
    'en': 'Tracking master is off',
  },
  'st_toggleoff': {'id': 'Toggle {a} mati', 'en': '{a} toggle is off'},
  'st_nologin': {
    'id': 'Belum masuk di aplikasi',
    'en': 'Not signed in to the app',
  },
  'st_noorg': {'id': 'Workspace belum dipilih', 'en': 'No workspace selected'},
  'st_unread': {
    'id': 'Nominal atau jenis tidak terbaca',
    'en': 'Amount or type unreadable',
  },
  'st_saved_nowallet': {
    'id': 'Tersimpan (dompet belum cocok)',
    'en': 'Saved (wallet not matched)',
  },
  'st_need_wallet': {
    'id': 'Dompet belum dipetakan — atur di Pelacakan otomatis lalu Simpan manual',
    'en': 'Wallet not mapped — set it in Auto-tracking then Save manually',
  },
  'st_pending_settle': {
    'id': 'Menunggu cair — Simpan manual saat dana masuk',
    'en': 'Pending settlement — save manually once funds arrive',
  },
  'st_promo_offer': {
    'id': 'Penawaran promo — tidak dicatat otomatis',
    'en': 'Promo offer — not auto-recorded',
  },
  'st_too_small': {
    'id': 'Nominal terlalu kecil — Simpan manual bila sungguhan',
    'en': 'Amount too small — save manually if real',
  },
  'st_saved': {'id': 'Tersimpan', 'en': 'Saved'},
  'nt_auto_from': {'id': 'Otomatis dari {a}', 'en': 'Auto from {a}'},
  'nt_automerge': {
    'id': 'Otomatis digabung sebagai transfer',
    'en': 'Auto-merged as a transfer',
  },
  'fg_notandroid': {'id': 'Bukan Android', 'en': 'Not Android'},
  'fg_off': {'id': 'Pelacakan mati', 'en': 'Tracking off'},
  'fg_nologin': {'id': 'Belum masuk', 'en': 'Not signed in'},
  'nt_lastseen': {'id': 'Terakhir terlihat', 'en': 'Last seen'},
  'nt_skipped': {'id': 'Melewati filter', 'en': 'Skipped by filters'},
  'iv_remaining': {'id': 'sisa pemakaian {n}', 'en': '{n} uses left'},
  'iv_unrevoke': {'id': 'Cabut undangan', 'en': 'Revoke invite'},
  'mt_show': {'id': 'Tampilkan nominal', 'en': 'Show amounts'},
  'mp_prev': {'id': 'Bulan lalu', 'en': 'Previous month'},
  'mp_next': {'id': 'Bulan depan', 'en': 'Next month'},
  'tx_auto': {'id': 'Otomatis', 'en': 'Auto'},
  'es_banner': {
    'id': '{n} target/utang/tagihan/patungan menunggu sinkron — tersimpan aman di HP, terkirim otomatis saat online.',
    'en': '{n} goals/debts/bills/splits waiting to sync — saved safely on this phone, sent automatically when online.',
  },
  'es_banner_failed': {
    'id': 'Sinkron target/utang/tagihan/patungan gagal. Data di HP aman. Ketuk untuk coba lagi.',
    'en': 'Syncing goals/debts/bills/splits failed. Data on this phone is safe. Tap to retry.',
  },
  'ob_pending': {'id': 'Menunggu sinkron', 'en': 'Waiting to sync'},
  'ob_failed': {'id': 'Gagal sinkron', 'en': 'Sync failed'},
  'ob_banner': {
    'id': '{n} catatan menunggu sinkron — tersimpan aman di HP, terkirim otomatis saat online.',
    'en': '{n} entries waiting to sync — saved safely on this phone, sent automatically when online.',
  },
  'ob_banner_failed': {
    'id': '{n} catatan gagal sinkron. Ketuk untuk coba lagi atau buang.',
    'en': '{n} entries failed to sync. Tap to retry or discard.',
  },
  'ob_retry': {'id': 'Coba lagi', 'en': 'Retry'},
  'ob_discard': {'id': 'Buang', 'en': 'Discard'},
  'ob_failed_t': {'id': 'Gagal sinkron', 'en': 'Failed to sync'},
  'ob_failed_s': {
    'id': 'Catatan ini ditolak server (mis. dompet sudah dihapus). Data tidak hilang sampai Anda membuangnya sendiri.',
    'en': 'The server rejected this entry (e.g. its wallet was deleted). Nothing is lost until you discard it yourself.',
  },
  'tx_nowallet': {'id': 'Tanpa dompet', 'en': 'No wallet'},
  'tx_nowallet_banner': {
    'id': '{n} tanpa dompet · {a} tak masuk total aset',
    'en': '{n} without a wallet · {a} excluded from totals',
  },
  'tx_nowallet_only': {'id': 'Hanya tanpa dompet', 'en': 'Only missing wallet'},
  'tx_show_all': {'id': 'Tampilkan semua', 'en': 'Show all'},
  'cat_other': {'id': 'Lainnya', 'en': 'Other'},
  'iv_err_load': {
    'id': 'Gagal memuat undangan. Periksa koneksi.',
    'en': 'Failed to load invites. Check your connection.',
  },
  'iv_share_once': {
    'id': 'Bagikan kode ini sekali. Kode tidak bisa dilihat lagi setelah dialog ditutup.',
    'en': 'Share this code once. It cannot be viewed again after the dialog closes.',
  },
  'iv_share_hint': {
    'id': 'Bagikan kode agar anggota lain bisa masuk ke buku kas ini.',
    'en': 'Share the code so other members can join this ledger.',
  },
  'iv_to': {'id': 'Ke {n}', 'en': 'To {n}'},
  'iv_list_empty': {
    'id':
        'Belum ada undangan aktif. Buat kode di atas untuk mengundang anggota.',
    'en': 'No active invites. Create a code above to invite members.',
  },
  'iv_share_text': {
    'id': 'Gabung workspace di SSR SPACE dengan kode: {c}',
    'en': 'Join the SSR SPACE workspace with code: {c}',
  },
  'r_share_csv': {
    'id': 'Laporan SSR SPACE (CSV)',
    'en': 'SSR SPACE report (CSV)',
  },
  'r_share_pdf': {
    'id': 'Laporan SSR SPACE (PDF)',
    'en': 'SSR SPACE report (PDF)',
  },
  'r_share_xlsx': {
    'id': 'Laporan SSR SPACE (Excel)',
    'en': 'SSR SPACE report (Excel)',
  },
  'r_xlsx_meta': {
    'id': '{p} · diekspor {d}',
    'en': '{p} · exported {d}',
  },
  // Prakiraan kas (Batch 17, skenario waspada)
  'cf_title': {'id': 'Prakiraan 30 hari', 'en': '30-day forecast'},
  'cf_sub': {
    'id': 'Skenario waspada: rata-rata + tagihan terjadwal. Seluruh dompet.',
    'en': 'Cautious scenario: averages + scheduled bills. All wallets.',
  },
  'cf_end': {'id': 'Akhir bulan {m}', 'en': 'Month end {m}'},
  'cf_warn': {
    'id': 'Diprediksi minus {m}, {n} hari lagi',
    'en': 'Predicted negative {m} in {n} days',
  },
  'pdf_filter': {
    'id': 'Dompet: {w} • Jenis: {t}',
    'en': 'Wallet: {w} • Type: {t}',
  },
  'pdf_h_wallet': {'id': 'Dompet', 'en': 'Wallet'},
  'pdf_all': {'id': 'Semua', 'en': 'All'},
  'exp_saved_title': {'id': 'File tersimpan', 'en': 'File saved'},
  'exp_saved_body': {
    'id': '{f} tersimpan di Dokumen/ssr-space.',
    'en': '{f} saved to Documents/ssr-space.',
  },
  'exp_share': {'id': 'Bagikan', 'en': 'Share'},
  'exp_noperm': {
    'id': 'Izin penyimpanan ditolak, file dibagikan saja.',
    'en': 'Storage permission denied, sharing file instead.',
  },
  'ab_credits': {
    'id': 'Ikon: Coolicons oleh Kryston Schwarze (CC BY 4.0).',
    'en': 'Icons: Coolicons by Kryston Schwarze (CC BY 4.0).',
  },
  // Profil: judul seksi katalog
  'pf_data': {'id': 'Data', 'en': 'Data'},
  'pf_tracking': {'id': 'Pelacakan', 'en': 'Tracking'},
  'pf_backup': {'id': 'Data dan cadangan', 'en': 'Data and backup'},
  'pf_workspace': {'id': 'Workspace', 'en': 'Workspace'},
  'pf_appearance': {'id': 'Tampilan', 'en': 'Appearance'},
  'pf_langmoney': {'id': 'Bahasa dan mata uang', 'en': 'Language and currency'},
  'pf_reminder': {'id': 'Pengingat', 'en': 'Reminders'},
  'pf_security': {'id': 'Keamanan', 'en': 'Security'},
  'pf_about': {'id': 'Tentang', 'en': 'About'},
  // Pengaturan: katalog tampilan dan pengingat
  'st_def_currency': {'id': 'Mata uang bawaan', 'en': 'Default currency'},
  'st_topn': {
    'id': 'Top 8 + Lainnya di laporan',
    'en': 'Top 8 + Other in reports',
  },
  'st_topn_sub': {
    'id': 'Batasi kategori terbanyak di laporan',
    'en': 'Limit top categories in reports',
  },
  'st_list_style': {'id': 'Gaya daftar', 'en': 'List style'},
  'st_list_compact': {'id': 'Rapat', 'en': 'Compact'},
  'st_list_comfortable': {'id': 'Lega', 'en': 'Comfortable'},
  'st_card_theme': {'id': 'Tema kartu saldo', 'en': 'Balance card theme'},
  'st_card_navy': {'id': 'Navy (bawaan)', 'en': 'Navy (default)'},
  'st_card_ocean': {'id': 'Ocean', 'en': 'Ocean'},
  'st_card_midnight': {'id': 'Midnight', 'en': 'Midnight'},
  'st_card_steel': {'id': 'Steel', 'en': 'Steel'},
  'st_font_family': {'id': 'Font aplikasi', 'en': 'App font'},
  'st_font_system': {'id': 'Sistem perangkat', 'en': 'System default'},
  'st_font_anton_warn': {
    'id': 'Anton padat — teks kecil bisa kurang terbaca',
    'en': 'Anton is condensed — small text may be hard to read',
  },
  'st_home_view': {'id': 'Tampilan Beranda', 'en': 'Home view'},
  'st_balance_format': {'id': 'Format Saldo', 'en': 'Balance format'},
  'st_balance_format_sub': {'id': 'Tampilkan angka desimal',
      'en': 'Show decimal digits'},
  'st_theme': {'id': 'Tema', 'en': 'Theme'},
  'th_auto': {'id': 'Otomatis', 'en': 'Automatic'},
  'th_terang': {'id': 'Terang', 'en': 'Light'},
  'th_gelap': {'id': 'Gelap', 'en': 'Dark'},
  'th_theme_desc': {
    'id': 'Pilih tampilan aplikasi.',
    'en': 'Choose how the app looks.',
  },
  'th_day_start': {
    'id': 'Jam mulai mode terang',
    'en': 'Light mode start',
  },
  'th_night_start': {
    'id': 'Jam mulai mode gelap',
    'en': 'Dark mode start',
  },
  'st_reminder_time': {'id': 'Jam pengingat', 'en': 'Reminder time'},
  'st_reminder_on': {'id': 'Pengingat harian', 'en': 'Daily reminder'},
  'st_weekly_on': {'id': 'Pengingat mingguan', 'en': 'Weekly reminder'},
  'st_weekly_time': {
    'id': 'Waktu pengingat mingguan',
    'en': 'Weekly reminder time',
  },
  'st_weekly_day': {'id': 'Hari', 'en': 'Day'},
  'wd_1': {'id': 'Senin', 'en': 'Monday'},
  'wd_2': {'id': 'Selasa', 'en': 'Tuesday'},
  'wd_3': {'id': 'Rabu', 'en': 'Wednesday'},
  'wd_4': {'id': 'Kamis', 'en': 'Thursday'},
  'wd_5': {'id': 'Jumat', 'en': 'Friday'},
  'wd_6': {'id': 'Sabtu', 'en': 'Saturday'},
  'wd_7': {'id': 'Minggu', 'en': 'Sunday'},
  'st_widget_today': {'id': 'Widget hari ini', 'en': 'Today widget'},
  'st_widget_sub': {
    'id': 'Widget layar utama menampilkan data. Matikan untuk menyembunyikan angka.',
    'en': 'Home-screen widgets show data. Turn off to hide the numbers.',
  },
  // Impor CSV
  'imp_title': {'id': 'Impor CSV', 'en': 'Import CSV'},
  'imp_pick': {'id': 'Tempel CSV', 'en': 'Paste CSV'},
  'imp_map_date': {'id': 'Kolom tanggal', 'en': 'Date column'},
  'imp_map_amount': {'id': 'Kolom nominal', 'en': 'Amount column'},
  'imp_map_type': {'id': 'Kolom jenis', 'en': 'Type column'},
  'imp_map_wallet': {'id': 'Kolom dompet', 'en': 'Wallet column'},
  'imp_map_towallet': {
    'id': 'Kolom dompet tujuan',
    'en': 'Destination wallet column',
  },
  'imp_map_cat': {'id': 'Kolom kategori', 'en': 'Category column'},
  'imp_map_note': {'id': 'Kolom catatan', 'en': 'Note column'},
  'imp_preview': {'id': 'Pratinjau', 'en': 'Preview'},
  'imp_errors': {'id': 'Baris bermasalah ({n})', 'en': 'Problem rows ({n})'},
  'imp_import': {'id': 'Impor', 'en': 'Import'},
  'imp_done': {
    'id': 'Impor selesai: {n} transaksi.',
    'en': 'Import done: {n} transactions.',
  },
  'imp_need_wallet': {
    'id': 'Pilih workspace dan buat minimal 1 dompet dulu, baru bisa impor.',
    'en': 'Pick a workspace and create at least 1 wallet first, then import.',
  },
  'imp_pick_file': {'id': 'Pilih file CSV', 'en': 'Pick CSV file'},
  'imp_file_fail': {
    'id': 'File tidak terbaca. Coba file CSV lain.',
    'en': 'File could not be read. Try another CSV file.',
  },
  'imp_summary': {
    'id': '{v} baris valid • {e} bermasalah • {d} duplikat (dilewati)',
    'en': '{v} valid rows • {e} problem rows • {d} duplicates (skipped)',
  },
  'imp_dup_skipped': {
    'id': '{n} baris duplikat dilewati (sudah ada).',
    'en': '{n} duplicate rows skipped (already exist).',
  },
  // Tentang
  'ab_about': {'id': 'Tentang SSR SPACE', 'en': 'About SSR SPACE'},
  'ab_changelog': {'id': 'Catatan perubahan', 'en': 'Changelog'},
  'ab_help': {'id': 'Bantuan', 'en': 'Help'},
  'ab_help_body': {
    'id': 'Periksa koneksi lalu coba lagi. Bila masih gagal, catat pesan galat yang muncul.',
    'en': 'Check your connection and try again. If it still fails, note the error message shown.',
  },
  'pf_avatar_title': {'id': 'Foto profil', 'en': 'Profile photo'},
  'pf_avatar_upload': {
    'id': 'Unggah foto pribadi',
    'en': 'Upload personal photo',
  },
  'pf_avatar_initial': {'id': 'Pakai inisial', 'en': 'Use initial'},
  'pf_avatar_denied': {
    'id': 'Tidak bisa membuka galeri. Periksa izin foto lalu coba lagi.',
    'en': 'Could not open the gallery. Check photo permission and try again.',
  },
  'ab_feedback': {'id': 'Kirim masukan', 'en': 'Send feedback'},
  'ab_share': {'id': 'Bagikan aplikasi', 'en': 'Share the app'},
  'ab_privacy': {'id': 'Privasi', 'en': 'Privacy'},
  'ab_privacy_body': {
    'id': 'Data tersimpan aman di cloud dan hanya bisa diakses dalam workspace-mu.',
    'en': 'Data is stored securely in the cloud and only accessible within your workspace.',
  },
  // Pengumuman & roadmap (Fase 4)
  'an_title': {'id': 'Pengumuman', 'en': 'Announcements'},
  'an_new': {'id': 'Baru', 'en': 'New'},
  'an_empty': {'id': 'Belum ada pengumuman.', 'en': 'No announcements yet.'},
  'an_kind_info': {'id': 'Info', 'en': 'Info'},
  'an_kind_promo': {'id': 'Promo', 'en': 'Promo'},
  'an_kind_update': {'id': 'Pembaruan', 'en': 'Update'},
  'an_fallback_note': {
    'id': 'Menampilkan bawaan — sambungkan internet untuk kabar terbaru.',
    'en': 'Showing built-in — connect to the internet for the latest news.',
  },
  'an_notif_title': {'id': 'Pengumuman baru', 'en': 'New announcement'},
  'an_notif_body': {
    'id': 'Ada kabar terbaru. Ketuk untuk membuka.',
    'en': 'There is something new. Tap to open.',
  },
  'rm_title': {'id': 'Roadmap', 'en': 'Roadmap'},
  'rm_planned': {'id': 'Direncanakan', 'en': 'Planned'},
  'rm_progress': {'id': 'Sedang dikerjakan', 'en': 'In progress'},
  'rm_done': {'id': 'Selesai', 'en': 'Done'},
  'rm_empty': {'id': 'Belum ada rencana.', 'en': 'Nothing planned yet.'},
  'ul_installed': {'id': 'Versi terpasang', 'en': 'Installed version'},
  'tx_quick_hint': {
    'id': 'Ketik cepat: "makan siang 35rb"',
    'en': 'Quick type: "lunch 35k"',
  },
  'tx_quick_no': {
    'id': 'Tak dikenali, isi manual saja',
    'en': 'Not recognized, fill in manually',
  },
  // Bantuan: tutorial + tanya jawab
  'hp_title': {'id': 'Bantuan', 'en': 'Help'},
  'hp_guide': {'id': 'Cara memakai', 'en': 'How to use'},
  'hp_faq': {'id': 'Tanya jawab', 'en': 'FAQ'},
  'hp_start_t': {'id': 'Mulai: workspace dan dompet', 'en': 'Start: workspace and wallets'},
  'hp_start_b': {
    'id': 'Daftar lalu verifikasi email. Buat atau pilih workspace, tambah dompet (Kas, DANA, Bank), lalu catat pertama lewat tombol +.',
    'en': 'Sign up then verify your email. Create or pick a workspace, add wallets (cash, e-wallet, bank), then record your first entry with the + button.',
  },
  'hp_record_t': {'id': 'Mencatat transaksi', 'en': 'Recording transactions'},
  'hp_record_b': {
    'id': 'Tombol + tengah: ketik nominal di numpad, pilih Masuk, Keluar, atau Transfer. Dompet wajib diisi; tanggal default hari ini, jam opsional. Ketuk baris untuk ubah atau hapus.',
    'en': 'Middle + button: type the amount on the numpad, pick Income, Expense, or Transfer. Wallet is required; date defaults to today, time optional. Tap a row to edit or delete.',
  },
  'hp_track_t': {'id': 'Pelacakan otomatis', 'en': 'Auto tracking'},
  'hp_track_b': {
    'id': 'Profil, Pelacakan otomatis: beri izin akses notifikasi, nyalakan master, petakan tiap bank ke dompet. Transaksi masuk otomatis berlabel Otomatis; benarkan kategori lewat overlay atau sheet koreksi.',
    'en': 'Profile, Auto tracking: grant notification access, turn the master on, map each bank to a wallet. Entries arrive automatically labeled Otomatis; fix the category via the overlay or correction sheet.',
  },
  'hp_budget_t': {'id': 'Budget dan tabungan', 'en': 'Budgets and savings'},
  'hp_budget_b': {
    'id': 'Budget per kategori per bulan; cincin penuh berarti jebol. Kategori Tabungan jadi target emas lengkap dengan laju per hari.',
    'en': 'Monthly budget per category; a full ring means over budget. The Savings category becomes a gold target with a per-day pace.',
  },
  'hp_report_t': {'id': 'Laporan dan cadangan', 'en': 'Reports and backup'},
  'hp_report_b': {
    'id': 'Laporan: saring per bulan dan per dompet, ekspor CSV (bisa ditempel balik di Impor CSV) atau PDF. Cadangan 3 CSV tersedia dari Profil.',
    'en': 'Reports: filter by month and wallet, export CSV (can be pasted back into CSV Import) or PDF. A 3-file CSV backup is available from Profile.',
  },
  'hp_pin_t': {'id': 'PIN dan keamanan', 'en': 'PIN and security'},
  'hp_pin_b': {
    'id': 'PIN 6 digit; 5x salah dikunci 60 detik; app mengunci otomatis setelah 5 menit. Ganti PIN cukup verifikasi PIN lama; lupa PIN pakai link email.',
    'en': '6-digit PIN; 5 wrong tries lock for 60 seconds; the app auto-locks after 5 minutes. Changing PIN only needs the old PIN; forgot it, use the email link.',
  },
  'hp_q1': {'id': 'Saldo dompet beda dengan Beranda?', 'en': 'Wallet balance differs from Home?'},
  'hp_a1': {
    'id': 'Beranda menampilkan arus bulan berjalan, Dompet menampilkan total sepanjang waktu. Transfer diabaikan Beranda, dan transaksi tanpa dompet tak masuk total aset.',
    'en': 'Home shows this month flow, Wallets show the all-time total. Home ignores transfers, and wallet-less entries never join total assets.',
  },
  'hp_q2': {'id': 'Notifikasi bank tak tercatat?', 'en': 'Bank notification not recorded?'},
  'hp_a2': {
    'id': 'Cek master pelacakan ON, izin akses notifikasi, dan service hidup. Sebagian bank menaruh isi di kolom khusus; pakai Pindai lalu Simpan manual bila perlu.',
    'en': 'Check tracking master is ON, notification access granted, and the service alive. Some banks hide content in a special field; use Scan then manual Save if needed.',
  },
  'hp_q3': {'id': 'Impor CSV gagal?', 'en': 'CSV import failed?'},
  'hp_a3': {
    'id': 'Header wajib ada tanggal, nominal, dan jenis. Format Indonesia (1.234,50) didukung. Hasil ekspor aplikasi bisa ditempel balik langsung.',
    'en': 'Headers must include date, amount, and type. Indonesian format (1.234,50) is supported. The app export output can be pasted straight back.',
  },
  'hp_q4': {'id': 'Lupa PIN?', 'en': 'Forgot PIN?'},
  'hp_a4': {
    'id': 'Di Pengaturan, PIN keamanan, ketuk Lupa PIN? Kirim link ke email. Buka email, ketuk link, app terbuka dan PIN baru bisa disimpan.',
    'en': 'In Settings, Security PIN, tap Forgot PIN? Send link to email. Open the email, tap the link, the app opens and a new PIN can be saved.',
  },
  'hp_q5': {'id': 'Ganti HP, data hilang?', 'en': 'New phone, data lost?'},
  'hp_a5': {
    'id': 'Tidak. Data tersimpan di cloud per workspace: masuk dengan akun yang sama lalu pilih workspace-mu. CSV cadangan hanya untuk arsip pribadi.',
    'en': 'No. Data lives in the cloud per workspace: sign in with the same account then pick your workspace. The CSV backup is only for personal archive.',
  },
  'hp_q6': {'id': 'Pengaturan seolah tak berubah?', 'en': 'Setting seems unchanged?'},
  'hp_a6': {
    'id': 'Tutup lalu buka lagi layarnya; sebagian kartu butuh rebuild. Pastikan memakai versi terbaru (lihat Tentang di Profil).',
    'en': 'Close and reopen the screen; some cards need a rebuild. Make sure you run the latest version (see About in Profile).',
  },
  // Cari + penanda tahap
  'search_settings_hint': {
    'id': 'Cari pengaturan...',
    'en': 'Search settings...',
  },
  'search_no_result': {
    'id': 'Tidak ada pengaturan yang cocok. Coba kata lain.',
    'en': 'No matching settings. Try another keyword.',
  },
  'msg_p2': {
    'id': 'Bagian ini tahap P2. Pengaturan tetap tersimpan bila sudah ada.',
    'en':
        'This section is phase P2. Settings stay saved where already present.',
  },
  // Pengingat: varian copy harian (P2 reminder-copy, rotasi deterministik)
  'rmc_m1': {
    'id': 'Luangkan sejenak merapikan catatan kemarin.',
    'en': "Take a moment to tidy yesterday's notes.",
  },
  'rmc_m2': {
    'id': 'Pagi yang tenang untuk mengecek kas.',
    'en': 'A calm morning to check your cash.',
  },
  'rmc_m3': {
    'id': 'Satu menit menutup catatan kemarin.',
    'en': "One minute to close yesterday's log.",
  },
  'rmc_m4': {
    'id': 'Lihat kembali arus kemarin dengan santai.',
    'en': "Glance back at yesterday's flow, calmly.",
  },
  'rmc_m5': {
    'id': 'Rapikan awal hari dengan satu catatan.',
    'en': 'Start the day tidy with one entry.',
  },
  'rmc_m6': {
    'id': 'Cek sisa kemarin sebelum lanjut hari ini.',
    'en': "Review yesterday's remainder before today.",
  },
  'rmc_e1': {
    'id': 'Tutup hari dengan satu catatan singkat.',
    'en': 'End the day with one short entry.',
  },
  'rmc_e2': {
    'id': 'Refleksi singkat: apa yang keluar hari ini?',
    'en': 'A brief reflection: what went out today?',
  },
  'rmc_e3': {
    'id': 'Sejenak menengok buku kas malam ini.',
    'en': "Take a peek at tonight's ledger.",
  },
  'rmc_e4': {
    'id': 'Catat yang tertinggal, lalu istirahat.',
    'en': "Log what's left, then rest.",
  },
  'rmc_e5': {
    'id': 'Satu baris penutup untuk hari ini.',
    'en': 'One closing line for today.',
  },
  'rmc_e6': {
    'id': 'Tenang, cukup catat yang kamu ingat.',
    'en': 'Calmly, just log what you remember.',
  },
  'rmc_b1': {
    'id': 'Akhir bulan: rapikan sisa catatan bulan ini.',
    'en': "Month-end: tidy this month's remaining notes.",
  },
  'rmc_b2': {
    'id': 'Siapkan tutup bulan dengan satu cek singkat.',
    'en': 'Prepare month close with one quick check.',
  },
  // Beranda: calm streak 8 minggu (P2, tanpa angka/API)
  'calm_title': {'id': 'Catatan 8 minggu terakhir', 'en': 'Last 8 weeks'},
  'calm_sub': {
    'id': 'Titik penuh = minggu dengan catatan.',
    'en': 'Filled dot = week with an entry.',
  },
  // NFC e-money
  'nfc_title': {'id': 'E-Money NFC', 'en': 'E-Money NFC'},
  'nfc_sub': {'id': 'Tempel kartu, baca saldo', 'en': 'Tap card, read balance'},
  'nfc_tap': {'id': 'Tempel kartu & baca', 'en': 'Tap card & read'},
  'nfc_scanning': {
    'id': 'Tempelkan kartu ke HP, jangan dilepas…',
    'en': 'Hold the card to the phone…',
  },
  'nfc_stop': {'id': 'Stop', 'en': 'Stop'},
  'nfc_lib_ready': {'id': 'Siap membaca kartu', 'en': 'Ready to read cards'},
  'nfc_no_nfc': {
    'id': 'HP ini tidak mendukung NFC.',
    'en': 'This phone has no NFC support.',
  },
  'nfc_balance': {'id': 'Saldo', 'en': 'Balance'},
  'nfc_card_history': {'id': 'Riwayat kartu', 'en': 'Card history'},
  'nfc_link': {'id': 'Tautkan ke dompet', 'en': 'Link to wallet'},
  'nfc_no_wallet': {'id': 'Tanpa dompet', 'en': 'No wallet'},
  'nfc_save': {'id': 'Simpan kartu', 'en': 'Save card'},
  'nfc_saved': {'id': 'Kartu tersimpan', 'en': 'Card saved'},
  'nfc_checks': {'id': 'Cek terakhir', 'en': 'Recent checks'},
  'nfc_empty': {
    'id': 'Belum ada kartu. Tempel kartu untuk mulai.',
    'en': 'No cards yet. Tap a card to start.',
  },
  'nfc_in': {'id': 'Masuk', 'en': 'In'},
  'nfc_out': {'id': 'Keluar', 'en': 'Out'},
  'nfc_other': {'id': 'Lainnya', 'en': 'Other'},
  'nfc_read_fail': {
    'id': 'Gagal baca kartu. Tempel ulang.',
    'en': 'Card read failed. Tap again.',
  },
  'nfc_delete': {'id': 'Hapus kartu ini?', 'en': 'Delete this card?'},
  // NFC: gate ketersediaan
  'nfc_no_hw': {
    'id': 'HP ini tidak mendukung pembacaan NFC.',
    'en': 'This phone cannot read NFC.',
  },
  'nfc_off': {'id': 'NFC mati', 'en': 'NFC is off'},
  'nfc_off_steps': {
    'id': 'Nyalakan NFC di Pengaturan → Koneksi, lalu Coba lagi.',
    'en': 'Turn on NFC in Settings → Connections, then Retry.',
  },
  'nfc_retry': {'id': 'Coba lagi', 'en': 'Retry'},
  // Dompet: kelola
  'w_rename_t': {'id': 'Ubah dompet', 'en': 'Edit wallet'},
  'w_has_tx': {
    'id': 'Dompet berisi transaksi — hapus tidak bisa. Ubah nama bila perlu.',
    'en': 'Wallet has transactions — cannot delete. Rename if needed.',
  },
  'w_deleted': {'id': 'Dompet dihapus', 'en': 'Wallet deleted'},
  'w_del_confirm': {
    'id': 'Hapus dompet ini? Tindakan tak bisa dibatalkan.',
    'en': 'Delete this wallet? Cannot be undone.',
  },
  'w_opening': {'id': 'Saldo awal (opsional)', 'en': 'Opening balance (optional)'},
  'w_renamed': {'id': 'Dompet diperbarui', 'en': 'Wallet updated'},
  // NFC: taut dompet
  'nfc_make_wallet': {'id': 'Jadikan dompet', 'en': 'Make wallet'},
  'nfc_wallet_made': {
    'id': 'Dompet dibuat + saldo awal tercatat',
    'en': 'Wallet created with opening balance',
  },
  'nfc_matched': {'id': 'Sudah cocok dengan buku', 'en': 'Matches the books'},
  'nfc_diff': {'id': 'Selisih {m}', 'en': 'Difference {m}'},
  'nfc_auto_record': {'id': 'Catat selisih otomatis', 'en': 'Auto-record difference'},
  'nfc_auto_record_sub': {
    'id': 'Saldo kartu langsung jadi penyesuaian, tanpa konfirmasi',
    'en': 'Card balance becomes an adjustment right away, no confirmation',
  },
  'nfc_auto_recorded': {
    'id': 'Selisih {m} tercatat otomatis',
    'en': 'Difference {m} auto-recorded',
  },
  // We Space: mode + aktivitas
  'sp_mode': {'id': 'Mode Space', 'en': 'Space mode'},
  'sp_mode_desc': {
    'id':
        'Bebas: semua anggota bisa catat. Bendahara: hanya owner/admin yang catat, anggota lain melihat.',
    'en':
        'Open: every member can record. Treasurer: only owners/admins record, others view.',
  },
  'sp_bebas': {'id': 'Bebas', 'en': 'Open'},
  'sp_bendahara': {'id': 'Bendahara', 'en': 'Treasurer'},
  'sp_bendahara_hint': {
    'id': 'Anggota baru hanya bisa melihat.',
    'en': 'New members can only view.',
  },
  'sp_activity': {'id': 'Aktivitas Space', 'en': 'Space activity'},
  'sp_new': {'id': 'baru', 'en': 'new'},
  'sp_only_treasurer': {
    'id': 'Hanya bendahara yang bisa catat di Space ini.',
    'en': 'Only treasurers can record in this Space.',
  },
  'sp_adminonly': {
    'id': 'Hanya owner/admin yang bisa ganti mode.',
    'en': 'Only owners/admins can change the mode.',
  },
  'sp_badmode': {'id': 'Mode tidak dikenal.', 'en': 'Unknown mode.'},
  'close': {'id': 'Tutup', 'en': 'Close'},
  'sp_by_you': {'id': 'Kamu', 'en': 'You'},
  'sp_by_member': {'id': 'Anggota •{s}', 'en': 'Member •{s}'},
  // LOOP 1: Daily Touch (streak, health score, pace budget)
  'streak_title': {'id': 'Streak catat', 'en': 'Logging streak'},
  'streak_empty': {
    'id': 'Belum ada streak. Catat hari ini buat mulai.',
    'en': 'No streak yet. Log today to start.',
  },
  'streak_today': {
    'id': 'Udah catat hari ini. Besok balik lagi ya.',
    'en': 'Logged today. Come back tomorrow.',
  },
  'streak_grace': {
    'id': 'Kemarin bolong, tapi streak aman. Catat hari ini biar lanjut.',
    'en': 'Yesterday slipped, streak still safe. Log today to keep it.',
  },
  'streak_next': {
    'id': 'Lagi {n} hari ke {m} hari. Gas.',
    'en': '{n} more days to {m}. Keep going.',
  },
  'streak_hit': {
    'id': '{m} hari beruntun. Keren.',
    'en': '{m} days in a row. Nice.',
  },
  'streak_days': {'id': '{n} hari', 'en': '{n} days'},
  'health_title': {'id': 'Skor keuangan', 'en': 'Money score'},
  'health_detail': {'id': 'Lihat rincian', 'en': 'See details'},
  'health_vs': {'id': '{p} poin vs kemarin', 'en': '{p} pts vs yesterday'},
  'health_vs_period': {
    'id': '{p} poin vs {q}',
    'en': '{p} pts vs {q}',
  },
  'health_c_budget': {'id': 'Patuh budget', 'en': 'Budget discipline'},
  'health_c_saving': {'id': 'Nabung', 'en': 'Saving'},
  'health_c_trend': {'id': 'Tren belanja', 'en': 'Spending trend'},
  'health_c_streak': {'id': 'Streak', 'en': 'Streak'},
  'pace_safe': {'id': 'Aman sampai akhir bulan', 'en': 'Safe until month end'},
  'pace_warn': {
    'id': 'Pace ini habis sekitar {d}',
    'en': 'At this pace, out around {d}',
  },
  'pace_danger': {
    'id': 'Jebol atau habis dalam 7 hari',
    'en': 'Over or out within 7 days',
  },
  'pace_summary': {
    'id': '{w} waspada, {b} bahaya. Cek layar Budget.',
    'en': '{w} warning, {b} danger. Check Budget.',
  },
  // LOOP 2: Smart Nudges (casual, tidak menghakimi)
  'nudge_title': {'id': 'Ngebut nih', 'en': 'Spending fast'},
  'nudge_line': {
    'id': 'Belanja {c} ngebut, habis sekitar {d} kalau gini terus.',
    'en': '{c} spending is fast, out around {d} at this pace.',
  },
  'ins_title': {'id': 'Kilasan minggu lalu', 'en': 'Last week recap'},
  'ins_total': {
    'id': 'Keluar {m} minggu lalu',
    'en': 'Spent {m} last week',
  },
  'ins_vs': {
    'id': '{p}% dibanding rata-rata',
    'en': '{p}% vs average',
  },
  'ins_avg': {
    'id': 'Rata-rata {a} per minggu',
    'en': 'Average {a} per week',
  },
  'ins_top': {
    'id': '{c} paling naik ({p}%)',
    'en': '{c} rose the most ({p}%)',
  },
  'ins_new': {
    'id': '{c} paling gede minggu lalu ({m})',
    'en': '{c} was biggest last week ({m})',
  },
  'ins_tip': {
    'id': 'Coba kurangi {c} {w} per minggu, hematnya {m} per bulan.',
    'en': 'Try cutting {c} by {w} a week, saves {m} a month.',
  },
  'ins_day': {
    'id': '{d} paling boros ({m})',
    'en': '{d} spent most ({m})',
  },
  'ins_anom_t': {'id': 'Transaksi janggal', 'en': 'Odd transactions'},
  'ins_anom': {
    'id': '{c} {m} (rata-rata {a})',
    'en': '{c} {m} (avg {a})',
  },
  'ins_anom_tip': {
    'id': 'Periksa {n} transaksi di atas wajar.',
    'en': 'Check {n} above-normal transactions.',
  },
  'cmp_title': {'id': 'Bulan ini vs bulan lalu', 'en': 'This vs last month'},
  'cmp_new': {'id': 'Baru', 'en': 'New'},
  'cmp_empty': {
    'id': 'Belum ada data bulan lalu buat dibandingin.',
    'en': 'No last-month data to compare yet.',
  },
  // Perluasan pengaturan (referensi Money Lover/Wallet/YNAB)
  'st_numformat': {'id': 'Format angka', 'en': 'Number format'},
  'st_def_wallet': {'id': 'Dompet default', 'en': 'Default wallet'},
  'st_def_wallet_none': {'id': 'Tanpa default', 'en': 'No default'},
  'st_weekstart': {'id': 'Awal minggu', 'en': 'Week start'},
  'st_weekstart_sub': {
    'id': 'Mempengaruhi kilasan mingguan dan tantangan.',
    'en': 'Affects weekly recap and challenges.',
  },
  'st_lock_timeout': {'id': 'Kunci otomatis', 'en': 'Auto-lock'},
  'st_lock_sub': {
    'id': 'Kunci PIN setelah app di background.',
    'en': 'PIN lock after app goes to background.',
  },
  'st_lock_min': {'id': '{n} mnt', 'en': '{n} min'},
  'back_exit_hint': {
    'id': 'Tekan sekali lagi untuk keluar',
    'en': 'Press back again to exit',
  },
  'st_reminder_next': {
    'id': 'Berikutnya pukul {t}',
    'en': 'Next at {t}',
  },
  'st_reminder_off_hint': {
    'id': 'Mati — nyalakan untuk diingatkan mencatat',
    'en': 'Off — turn on to get a recording reminder',
  },
  'st_reminder_failed': {
    'id': 'Pengingat gagal dijadwalkan, coba lagi',
    'en': 'Reminder could not be scheduled, try again',
  },
  'st_notif_denied': {
    'id':
        'Izin notif ditolak HP, pengingat tak bisa bunyi. Nyalakan di Pengaturan HP.',
    'en':
        'Notification permission denied, reminders cannot fire. Enable it in phone Settings.',
  },
  // Batch 2: wizard auto-track 3 langkah
  'wz_title': {'id': 'Panduan pelacakan', 'en': 'Tracking guide'},
  'wz_step': {'id': 'Langkah {n} dari 3', 'en': 'Step {n} of 3'},
  'wz_skip': {'id': 'Lewati', 'en': 'Skip'},
  'wz_next': {'id': 'Lanjut', 'en': 'Next'},
  'wz_back': {'id': 'Kembali', 'en': 'Back'},
  'wz_done': {'id': 'Selesai', 'en': 'Done'},
  'wz_s1_t': {'id': '1. Izinkan baca notifikasi', 'en': '1. Allow reading notifications'},
  'wz_s1_s': {
    'id': 'Tanpa izin ini tak ada yang tercatat. Buka pengaturan HP, nyalakan akses notifikasi untuk SSR SPACE, lalu kembali dan cek lagi.',
    'en': 'Without this permission nothing is recorded. Open phone settings, enable notification access for SSR SPACE, then come back and recheck.',
  },
  'wz_s1_open': {'id': 'Buka pengaturan', 'en': 'Open settings'},
  'wz_s1_recheck': {'id': 'Cek lagi', 'en': 'Recheck'},
  'wz_s2_t': {'id': '2. Nyalakan pelacakan', 'en': '2. Turn tracking on'},
  'wz_s2_s': {
    'id': 'Satu tombol untuk semua bank dan dompet. App menjaga pemantauan tetap hidup di latar.',
    'en': 'One switch for all banks and wallets. The app keeps monitoring alive in the background.',
  },
  'wz_s3_t': {'id': '3. Petakan ke dompet', 'en': '3. Map to wallets'},
  'wz_s3_s': {
    'id': 'Tiap aplikasi uang masuk ke dompet mana? Yang belum dipetakan ikut tebakan nama — ketuk untuk betulkan.',
    'en': 'Which wallet does each money app go to? Unmapped ones follow name guesses — tap to fix.',
  },
  'wz_cta': {'id': 'Panduan 3 langkah', 'en': '3-step guide'},
  'wz_offer_t': {'id': 'Belum mencatat otomatis?', 'en': 'Not auto-recording yet?'},
  'wz_offer_s': {
    'id': 'Tiga langkah cepat: izin, nyalakan, petakan dompet. Mulai sekarang?',
    'en': 'Three quick steps: permission, switch on, map wallets. Start now?',
  },
  'wz_start': {'id': 'Mulai', 'en': 'Start'},
  'wz_later': {'id': 'Nanti', 'en': 'Later'},
  // Batch 2: pagination riwayat
  'tx_partial': {
    'id': 'Menampilkan {n} pertama — gulir ke bawah untuk muat semua.',
    'en': 'Showing first {n} — scroll down to load all.',
  },
  'tx_all_shown': {
    'id': 'Semua {n} transaksi tampil.',
    'en': 'All {n} transactions shown.',
  },
  // Batch 8: cache offline
  'off_s': {
    'id': 'Kamu offline — menampilkan data terakhir tersimpan.',
    'en': 'You are offline — showing last saved data.',
  },
  'off_retry': {'id': 'Muat ulang', 'en': 'Reload'},
  // Batch 9: cadangan JSON + pulihkan
  'bx_title': {'id': 'Cadangan JSON', 'en': 'JSON backup'},
  'bx_sub': {
    'id': 'Satu file utuh yang bisa dipulihkan.',
    'en': 'One complete file that can be restored.',
  },
  'bx_share': {
    'id': 'Cadangan data SSR SPACE (JSON)',
    'en': 'SSR SPACE data backup (JSON)',
  },
  'bx_backup_t': {'id': 'Cadangkan', 'en': 'Back up'},
  'bx_backup_s': {
    'id': 'Simpan dompet, transaksi, budget, target, utang, tagihan, dan patungan ke satu file JSON.',
    'en': 'Save wallets, transactions, budgets, goals, debts, bills, and splits to one JSON file.',
  },
  'bx_backup_btn': {'id': 'Buat cadangan', 'en': 'Make backup'},
  'bx_backup_ok': {
    'id': 'Cadangan {n} transaksi + {l} data lokal tersimpan + dibagikan.',
    'en': 'Backup of {n} transactions + {l} local items saved + shared.',
  },
  'bx_backup_leftout': {
    'id': 'Catatan: {n} transaksi terlama tidak ikut (batas 20.000 per backup).',
    'en': 'Note: {n} oldest transactions left out (20,000 per backup limit).',
  },
  'bx_progress': {
    'id': '{d} dari {t} transaksi…',
    'en': '{d} of {t} transactions…',
  },
  'bx_backup_capped': {
    'id': 'Catatan: mencapai batas {n} transaksi per backup.',
    'en': 'Note: reached the {n}-transaction backup limit.',
  },
  'bx_backup_fail': {
    'id': 'Cadangan gagal. Cek internet lalu coba lagi.',
    'en': 'Backup failed. Check internet and try again.',
  },
  'bx_restore_t': {'id': 'Pulihkan', 'en': 'Restore'},
  'bx_restore_s': {
    'id': 'Tempel isi file cadangan JSON. Dompet dicocokkan per nama (hilang = dibuat). Memulihkan file yang sama dua kali tidak menggandakan data.',
    'en': 'Paste a JSON backup file content. Wallets match by name (missing = created). Restoring the same file twice does not duplicate data.',
  },
  'bx_restore_btn': {'id': 'Tempel JSON', 'en': 'Paste JSON'},
  'bx_paste_t': {'id': 'Tempel cadangan', 'en': 'Paste backup'},
  'bx_paste_ok': {'id': 'Lanjut', 'en': 'Continue'},
  'bx_pick_fail': {
    'id': 'File tak terbaca atau bukan cadangan SSR SPACE.',
    'en': 'File unreadable or not an SSR SPACE backup.',
  },
  'bx_preview': {
    'id': '{t} transaksi siap • {w} dompet baru • {b} budget • {l} data lokal • {s} dilewati.',
    'en': '{t} transactions ready • {w} new wallets • {b} budgets • {l} local items • {s} skipped.',
  },
  'bx_capped': {
    'id': '{n} transaksi tidak ikut (batas 20.000 per pulihkan).',
    'en': '{n} transactions left out (20,000 per restore limit).',
  },
  'bx_confirm': {'id': 'Pulihkan sekarang', 'en': 'Restore now'},
  'bx_result': {
    'id': 'Selesai: {o} transaksi masuk, {d} sudah ada, {s} dilewati, {f} gagal, {w} dompet dibuat, {b} budget, {l} data lokal pulih.',
    'en': 'Done: {o} transactions added, {d} already existed, {s} skipped, {f} failed, {w} wallets created, {b} budgets, {l} local items restored.',
  },
  'bx_restore_fail': {
    'id': 'Pulihkan gagal. Cek internet lalu coba lagi.',
    'en': 'Restore failed. Check internet and try again.',
  },
  'bx_enc_btn': {
    'id': 'Buat cadangan terenkripsi',
    'en': 'Make encrypted backup'
  },
  'bx_enc_s': {
    'id':
        'Disarankan: file diproteksi password (AES-256). Jangan sampai lupa — password hilang = tak bisa dipulihkan.',
    'en':
        'Recommended: password-protected file (AES-256). Keep it safe — a forgotten password means unrecoverable.',
  },
  'bx_enc_pass_t': {'id': 'Password cadangan', 'en': 'Backup password'},
  'bx_enc_pass_hint': {'id': 'Min. 8 karakter', 'en': 'Min. 8 characters'},
  'bx_enc_pass2_hint': {'id': 'Ulangi password', 'en': 'Repeat password'},
  'bx_enc_pass_short': {
    'id': 'Password minimal 8 karakter.',
    'en': 'Password needs at least 8 characters.'
  },
  'bx_enc_pass_mismatch': {
    'id': 'Password tidak sama, coba lagi.',
    'en': 'Passwords do not match, try again.'
  },
  'bx_enc_wrong': {
    'id': 'Password salah atau file rusak.',
    'en': 'Wrong password or corrupted file.'
  },
  'bx_enc_ok': {
    'id': 'Cadangan terenkripsi {n} transaksi + {l} data lokal dibagikan.',
    'en': 'Encrypted backup of {n} transactions + {l} local items shared.',
  },
  // Batch 10: notifikasi lokal alert budget
  'ba_n_warn_t': {'id': 'Budget hampir habis', 'en': 'Budget almost spent'},
  'ba_n_breach_t': {'id': 'Budget jebol', 'en': 'Budget exceeded'},
  'ba_n_multi_t': {'id': 'Peringatan budget', 'en': 'Budget warnings'},
  'ba_n_multi_s': {
    'id': '{n} kategori menyentuh batas budget. Buka Budget untuk rincian.',
    'en': '{n} categories hit budget limits. Open Budget for details.',
  },
  // LOOP 3: Goals (casual, tidak menghakimi)
  'goal_title': {'id': 'Target nabung', 'en': 'Saving goals'},
  'goal_sub': {
    'id': 'Nabung biar ada tujuannya',
    'en': 'Save with a purpose',
  },
  'goal_empty_t': {'id': 'Belum ada target', 'en': 'No goals yet'},
  'goal_empty_s': {
    'id': 'Bikin satu biar nabung ada tujuannya.',
    'en': 'Create one to give saving a purpose.',
  },
  'goal_empty_a': {'id': 'Bikin target', 'en': 'Create goal'},
  'goal_add': {'id': 'Target baru', 'en': 'New goal'},
  'goal_name': {'id': 'Buat apa nabungnya', 'en': 'What are you saving for'},
  'goal_target': {'id': 'Target nominal', 'en': 'Target amount'},
  'goal_deadline': {'id': 'Deadline (opsional)', 'en': 'Deadline (optional)'},
  'goal_deadline_hint': {
    'id': 'cth 2026-12-31, kosongkan bila santai',
    'en': 'e.g. 2026-12-31, leave empty if relaxed',
  },
  'goal_mode_auto': {
    'id': 'Ikut kategori Tabungan',
    'en': 'Follow Savings category',
  },
  'goal_mode_manual': {
    'id': 'Setor manual saja',
    'en': 'Manual deposits only',
  },
  'goal_deposit': {'id': 'Setor', 'en': 'Deposit'},
  'goal_deposit_hint': {
    'id': 'Catat progres saja, bukan transaksi.',
    'en': 'Progress note only, not a transaction.',
  },
  'goal_of': {'id': '{s} dari {t}', 'en': '{s} of {t}'},
  'goal_days_left': {'id': '{n} hari lagi', 'en': '{n} days left'},
  'goal_overdue': {'id': 'Lewat {n} hari', 'en': '{n} days overdue'},
  'goal_done': {'id': 'Kecapai. Keren.', 'en': 'Reached. Nice.'},
  'goal_proj': {
    'id': 'Kecapai sekitar {m}',
    'en': 'On track around {m}',
  },
  'goal_noproj': {
    'id': 'Belum bisa diproyeksi, nabung dulu yuk.',
    'en': 'Cannot project yet, save a bit first.',
  },
  'goal_need': {
    'id': 'Butuh {m} per bulan biar pas deadline.',
    'en': 'Needs {m} a month to hit the deadline.',
  },
  'goal_extra': {
    'id': 'Tambah {m} per bulan biar pas deadline.',
    'en': 'Add {m} a month to hit the deadline.',
  },
  'goal_delete': {'id': 'Hapus target ini?', 'en': 'Delete this goal?'},
  'goal_del_yes': {'id': 'Ya, hapus', 'en': 'Yes, delete'},
  'goal_icon': {
    'id': 'Ikon (nama kategori)',
    'en': 'Icon (category name)',
  },
  'goal_deleted': {'id': 'Target dihapus', 'en': 'Goal deleted'},
  'goal_saved': {'id': 'Target tersimpan', 'en': 'Goal saved'},
  'goal_deposited': {'id': 'Setoran tercatat', 'en': 'Deposit recorded'},
  'goal_err': {
    'id': 'Belum bisa simpan. Cek lagi isianmu.',
    'en': 'Cannot save yet. Check your inputs.',
  },
  'em_title': {'id': 'Dana darurat', 'en': 'Emergency fund'},
  'em_unsafe': {'id': 'Belum aman', 'en': 'Not safe yet'},
  'em_progress': {'id': 'Progres', 'en': 'In progress'},
  'em_safe': {'id': 'Aman', 'en': 'Safe'},
  'em_range': {
    'id': 'Target {a} sampai {b} (3-6x belanja).',
    'en': 'Target {a} to {b} (3-6x spending).',
  },
  // LOOP 4: Gamifikasi (casual)
  'game_title': {'id': 'Pencapaian', 'en': 'Achievements'},
  'game_sub': {
    'id': 'Badge, tantangan, level',
    'en': 'Badges, challenges, levels',
  },
  'game_level': {'id': 'Lv.{n} {t}', 'en': 'Lv.{n} {t}'},
  'game_xp_left': {
    'id': '{n} XP lagi ke {t}.',
    'en': '{n} XP to {t}.',
  },
  'game_max': {
    'id': 'Level mentok. Sungkem.',
    'en': 'Max level. Respect.',
  },
  'lvl_1': {'id': 'Baru Mulai', 'en': 'Fresh Start'},
  'lvl_2': {'id': 'Sadar Duit', 'en': 'Money Aware'},
  'lvl_3': {'id': 'Tukang Catat', 'en': 'Habit Logger'},
  'lvl_4': {'id': 'Penjaga Budget', 'en': 'Budget Guard'},
  'lvl_5': {'id': 'Penabung Rajin', 'en': 'Diligent Saver'},
  'lvl_6': {'id': 'Sultan Mini', 'en': 'Mini Sultan'},
  'lvl_7': {'id': 'Legenda Ledger', 'en': 'Ledger Legend'},
  'game_badges': {'id': 'Badge', 'en': 'Badges'},
  'game_new': {'id': 'Baru', 'en': 'New'},
  'b_streak3_t': {'id': '3 Hari Beruntun', 'en': '3-Day Streak'},
  'b_streak3_d': {
    'id': 'Catat 3 hari beruntun.',
    'en': 'Log 3 days in a row.',
  },
  'b_streak7_t': {'id': 'Seminggu Konsisten', 'en': 'Consistent Week'},
  'b_streak7_d': {
    'id': 'Catat 7 hari beruntun.',
    'en': 'Log 7 days in a row.',
  },
  'b_streak14_t': {'id': '2 Minggu Beruntun', 'en': '2-Week Streak'},
  'b_streak14_d': {
    'id': 'Catat 14 hari beruntun.',
    'en': 'Log 14 days in a row.',
  },
  'b_streak30_t': {'id': 'Sebulan Penuh', 'en': 'Full Month'},
  'b_streak30_d': {
    'id': 'Catat 30 hari beruntun.',
    'en': 'Log 30 days in a row.',
  },
  'b_streak100_t': {'id': 'Seratus Hari', 'en': 'Hundred Days'},
  'b_streak100_d': {
    'id': 'Catat 100 hari beruntun.',
    'en': 'Log 100 days in a row.',
  },
  'b_save1m_t': {'id': 'Jutawan Mini', 'en': 'Mini Millionaire'},
  'b_save1m_d': {
    'id': 'Total nabung tembus 1 juta.',
    'en': 'Total savings hit 1 million.',
  },
  'b_clean30_t': {'id': 'Bulan Bersih', 'en': 'Clean Month'},
  'b_clean30_d': {
    'id': 'Sebulan tanpa budget jebol.',
    'en': 'A month with no broken budget.',
  },
  'b_goal1_t': {'id': 'Mimpi Kecapai', 'en': 'Dream Reached'},
  'b_goal1_d': {
    'id': 'Satu target nabung tercapai.',
    'en': 'One saving goal reached.',
  },
  'b_tx100_t': {'id': 'Seratus Catatan', 'en': 'Hundred Notes'},
  'b_tx100_d': {
    'id': '100+ transaksi tercatat.',
    'en': '100+ transactions logged.',
  },
  'b_emsafe_t': {'id': 'Dana Aman', 'en': 'Fund Safe'},
  'b_emsafe_d': {
    'id': 'Dana darurat sudah aman.',
    'en': 'Emergency fund is safe.',
  },
  'b_save30_t': {'id': 'Hemat 30 Hari', 'en': '30-Day Saver'},
  'b_save30_d': {
    'id': 'Selesaikan tantangan hemat 30 hari.',
    'en': 'Finish the 30-day saving challenge.',
  },
  'game_challenges': {'id': 'Tantangan', 'en': 'Challenges'},
  'ch_nospend3_t': {'id': 'Puasa Belanja', 'en': 'No-Spend Days'},
  'ch_nospend3_d': {
    'id': '3 hari tanpa belanja minggu ini.',
    'en': '3 days with no spending this week.',
  },
  'ch_jajan50_t': {'id': 'Jajan Kalem', 'en': 'Calm Snacking'},
  'ch_jajan50_d': {
    'id': 'Jajan di bawah 50rb minggu ini.',
    'en': 'Snacks under 50k this week.',
  },
  'ch_log7_t': {'id': 'Rajin Absen', 'en': 'Daily Check-in'},
  'ch_log7_d': {
    'id': 'Catat tiap hari selama 7 hari.',
    'en': 'Log every day for 7 days.',
  },
  'ch_take': {'id': 'Ikut', 'en': 'Join'},
  'ch_done': {'id': 'Selesai +50 XP', 'en': 'Done +50 XP'},
  'ch_failed': {
    'id': 'Gagal, coba lagi minggu depan.',
    'en': 'Failed, try again next week.',
  },
  'ch_progress': {'id': '{p} dari {t}', 'en': '{p} of {t}'},
  // Tantangan hemat 30 hari (Batch 29, prefs lokal + notif sendiri)
  'sv30_title': {'id': 'Tantangan 30 Hari', 'en': '30-Day Challenge'},
  'sv30_sub': {
    'id': 'Belanja di bawah target, 30 hari.',
    'en': 'Spend under target for 30 days.',
  },
  'sv30_target': {'id': 'Target belanja harian', 'en': 'Daily spending target'},
  'sv30_start': {'id': 'Mulai tantangan', 'en': 'Start challenge'},
  'sv30_empty_t': {'id': 'Belum ada tantangan', 'en': 'No challenge yet'},
  'sv30_empty_s': {
    'id': 'Tentukan target harian lalu mulai 30 harimu.',
    'en': 'Set a daily target, then start your 30 days.',
  },
  'sv30_day': {'id': 'Hari {n}/30', 'en': 'Day {n}/30'},
  'sv30_good': {'id': '{n} hari hemat', 'en': '{n} thrifty days'},
  'sv30_streak': {'id': 'Streak {n} hari', 'en': '{n}-day streak'},
  'sv30_spent': {'id': 'Belanja {m} dari {t}', 'en': 'Spent {m} of {t}'},
  'sv30_stop': {'id': 'Berhenti', 'en': 'Stop'},
  'sv30_stop_body': {
    'id': 'Berhenti sekarang? Progres tercatat di riwayat.',
    'en': 'Stop now? Progress goes to history.',
  },
  'sv30_suggest': {'id': 'Bisa dihemat', 'en': 'Save here'},
  'sv30_history': {'id': 'Riwayat', 'en': 'History'},
  'sv30_hist_empty': {
    'id': 'Belum ada yang selesai. Riwayat muncul di sini.',
    'en': 'Nothing finished yet. History shows up here.',
  },
  'sv30_success': {'id': 'Berhasil', 'en': 'Success'},
  'sv30_failed': {'id': 'Belum berhasil', 'en': 'Not yet'},
  'sv30_mile_t': {'id': 'Milestone hemat!', 'en': 'Saving milestone!'},
  'sv30_mile': {
    'id': '{n} hari hemat. Pertahankan!',
    'en': '{n} thrifty days. Keep going!',
  },
  'sv30_remind_t': {
    'id': 'Tantangan hemat hari {n}',
    'en': 'Saving challenge day {n}',
  },
  'sv30_remind_b': {
    'id': 'Hari {n}/30 — buka app untuk lihat progres hematmu.',
    'en': 'Day {n}/30 — open the app to see your saving progress.',
  },
  // AI Parser struk: PRIMER kunci Gemini (REST langsung, bypass kuota
  // Firebase), CADANGAN Firebase (perlu login). Kunci di Keystore.
  'ai_title': {'id': 'AI Parser', 'en': 'AI Parser'},
  'ai_sub': {
    'id': 'Cadangan cerdas bila struk tak terbaca aturan biasa.',
    'en': 'Smart fallback when rules cannot read a receipt.',
  },
  'ai_enable': {'id': 'Nyalakan AI Parser', 'en': 'Enable AI Parser'},
  'ai_zen_hint': {
    'id': 'Tempel kunci OpenCode API',
    'en': 'Paste OpenCode API key',
  },
  'ai_zen_saved': {
    'id': 'Kunci Zen tersimpan aman (***).',
    'en': 'Zen key stored securely (***).',
  },
  'ai_zen_where': {
    'id': 'Ambil di https://opencode.ai/settings',
    'en': 'Get it at https://opencode.ai/settings',
  },
  'ai_need_zenkey': {
    'id': 'Belum ada kunci Zen (jalan anonim).',
    'en': 'No Zen key yet (anonymous mode).',
  },
  'ai_save': {'id': 'Simpan kunci', 'en': 'Save key'},
  'ai_clear': {'id': 'Hapus kunci', 'en': 'Delete key'},
  'ai_saved': {'id': 'Kunci tersimpan aman.', 'en': 'Key stored securely.'},
  'ai_cleared': {'id': 'Kunci dihapus.', 'en': 'Key deleted.'},
  'ai_test': {'id': 'Tes AI', 'en': 'Test AI'},
  'ai_prov_t': {'id': 'Provider AI', 'en': 'AI provider'},
  'ai_prov_nine': {'id': '9router', 'en': '9router'},
  'ai_prov_nine_short': {'id': '9router', 'en': '9router'},
  'ai_prov_server_short': {'id': 'Server', 'en': 'Server'},
  'ai_prov_zen_short': {'id': 'Zen', 'en': 'Zen'},
  'ai_nine_hint': {
    'id': 'Opsional: tempel kunci 9router sendiri untuk jalur manual. '
        'Tanpa kunci, Mang AI Server sudah jalan dengan model yang sama.',
    'en': 'Optional: paste your own 9router key for the manual route. '
        'Without a key, Mang AI Server already runs the same model.',
  },
  'ai_nine_key': {'id': 'API key 9router', 'en': '9router API key'},
  'ai_nine_key_hint': {
    'id': 'Sudah tersimpan \u2014 kosongkan bila tak ingin ganti.',
    'en': 'Already stored \u2014 leave empty to keep it.',
  },
  'ai_nine_key_default_hint': {
    'id': 'Kosong = pakai Mang AI Server, tanpa kunci.',
    'en': 'Empty = use Mang AI Server, no key needed.',
  },
  'ai_nine_base': {'id': 'Base URL', 'en': 'Base URL'},
  'ai_nine_model': {'id': 'Model', 'en': 'Model'},
  'ai_nine_need_key': {
    'id': 'Isi API key 9router dulu.',
    'en': 'Enter the 9router API key first.',
  },
  'ai_nine_clear': {'id': 'Hapus API key', 'en': 'Delete API key'},
  'ai_prov_zen': {'id': 'Zen API', 'en': 'Zen API'},
  'ai_prov_server': {
    'id': 'Mang AI Server (tanpa kunci)',
    'en': 'Mang AI Server (no key needed)',
  },
  'ai_prov_local': {'id': 'OpenCode lokal', 'en': 'Local OpenCode'},
  'ai_prov_url': {
    'id': 'Base URL (cth. http://127.0.0.1:4096)',
    'en': 'Base URL (e.g. http://127.0.0.1:4096)',
  },
  'ai_prov_pass': {
    'id': 'Password opencode serve',
    'en': 'opencode serve password',
  },
  'ai_prov_hint': {
    'id': 'Password tersimpan terenkripsi, hanya dikirim ke server lokal.',
    'en': 'Password stored encrypted, only sent to your local server.',
  },
  'ai_prov_save': {'id': 'Simpan', 'en': 'Save'},
  'ai_prov_saved': {
    'id': 'Pengaturan provider tersimpan.',
    'en': 'Provider settings saved.',
  },
  'ai_prov_save_fail': {
    'id': 'Gagal menyimpan. Coba lagi.',
    'en': 'Could not save. Try again.',
  },
  'ai_prov_clear': {'id': 'Hapus password', 'en': 'Delete password'},
  'mode_title': {'id': 'Mode Input', 'en': 'Input Mode'},
  'mode_live': {'id': 'Input Live', 'en': 'Live Input'},
  'mode_live_s': {
    'id': 'Catat langsung lengkap.',
    'en': 'Full manual entry.',
  },
  'mode_scan': {'id': 'Scan Manual (OCR)', 'en': 'Manual Scan (OCR)'},
  'mode_scan_s': {
    'id': 'Foto struk dibaca OCR.',
    'en': 'Photo receipt read by OCR.',
  },
  'mode_vision': {'id': 'Scan AI (Vision)', 'en': 'AI Scan (Vision)'},
  'mode_vision_s': {
    'id': 'Foto dibaca AI langsung, tanpa OCR.',
    'en': 'Photo read by AI directly, no OCR.',
  },
  'mode_voice': {'id': 'Mode Voice', 'en': 'Voice Mode'},
  'mode_voice_s': {
    'id': 'Ucapkan transaksi.',
    'en': 'Speak your transaction.',
  },
  'chat_title': {'id': 'Mang AI', 'en': 'Mang AI'},
  'ai_mode_catat': {'id': 'Catat', 'en': 'Record'},
  'ai_mode_asisten': {'id': 'Asisten', 'en': 'Assistant'},
  'ai_viz_saldo': {'id': 'Saldo dompet', 'en': 'Wallet balances'},
  'ai_viz_kategori': {'id': 'Pengeluaran per kategori', 'en': 'Spending by category'},
  'ai_viz_tren': {'id': 'Arus 7 hari terakhir', 'en': 'Last 7 days flow'},
  'ai_viz_total': {'id': 'Total', 'en': 'Total'},
  'ai_viz_banding': {'id': 'Bulan ini vs bulan lalu', 'en': 'This month vs last month'},
  'ai_viz_tren30': {'id': 'Tren 30 hari', 'en': '30-day trend'},
  'ai_viz_merchant': {'id': 'Merchant teratas bulan ini', 'en': 'Top merchants this month'},
  'ai_viz_target': {'id': 'Progres target nabung', 'en': 'Savings goal progress'},
  'ai_viz_ini': {'id': 'Bulan ini', 'en': 'This month'},
  'ai_viz_lalu': {'id': 'Bulan lalu', 'en': 'Last month'},
  'ai_viz_masuk': {'id': 'Masuk', 'en': 'In'},
  'ai_viz_keluar': {'id': 'Keluar', 'en': 'Out'},
  'ai_fb_up': {'id': 'Jawaban membantu', 'en': 'Helpful answer'},
  'ai_fb_down': {'id': 'Jawaban kurang membantu', 'en': 'Unhelpful answer'},
  'ai_state_quota_t': {'id': 'Kuota AI bulan ini habis', 'en': 'AI quota used up'},
  'ai_state_quota_s': {
    'id': 'Kuota baru mulai tanggal 1 bulan depan. Naik ke Pro untuk kuota 1.000 panggilan/bulan.',
    'en': 'New quota starts on the 1st of next month. Upgrade to Pro for 1,000 calls/month.',
  },
  'ai_state_rate_t': {'id': 'AI sedang ramai', 'en': 'AI is busy'},
  'ai_state_rate_s': {
    'id': 'Batas pemakaian sesaat tercapai. Tunggu sebentar, lalu coba lagi.',
    'en': 'A short-term usage limit was hit. Wait a moment, then retry.',
  },
  'ai_state_net_t': {'id': 'Koneksi bermasalah', 'en': 'Connection problem'},
  'ai_state_net_s': {
    'id': 'Periksa koneksi internet kamu, lalu coba lagi.',
    'en': 'Check your internet connection, then retry.',
  },
  'ai_state_server_t': {'id': 'Server AI tidak tersedia', 'en': 'AI server unavailable'},
  'ai_state_server_s': {
    'id': 'Server sedang tidak bisa dihubungi. Coba lagi sebentar.',
    'en': 'The server cannot be reached right now. Try again shortly.',
  },
  'ai_state_retry': {'id': 'Coba lagi', 'en': 'Retry'},
  'ai_typing_1': {'id': 'Mang AI lagi mikir…', 'en': 'Mang AI is thinking…'},
  'ai_typing_2': {
    'id': 'Masih mikir, model lagi lambat…',
    'en': 'Still thinking, the model is slow…'
  },
  'ai_typing_3': {
    'id': 'Lama banget — sebentar lagi muncul hasil atau tombol coba lagi.',
    'en': 'Taking very long — a result or retry button will appear shortly.'
  },
  'ai_typing_fallback': {
    'id': 'Model utama lambat — nyoba model lain…',
    'en': 'Main model is slow — trying another model…'
  },
  'ai_state_plan': {'id': 'Lihat Plan', 'en': 'View plans'},
  'ai_aset_title': {'id': 'Pengaturan Asisten', 'en': 'Assistant settings'},
  'ai_aset_data': {
    'id': 'Izinkan Asisten membaca data keuangan',
    'en': 'Allow Assistant to read finance data',
  },
  'ai_aset_data_s': {
    'id': 'Saldo, transaksi, tagihan, dan target dipakai sebagai konteks jawaban dan kartu visual.',
    'en': 'Balances, transactions, bills, and goals are used as reply context and visual cards.',
  },
  'ai_set_title': {'id': 'Personalisasi Mang AI', 'en': 'Mang AI personalization'},
  'ai_set_sub': {'id': 'Persona, panggilan, dan instruksi kustom', 'en': 'Persona, nickname, and custom instructions'},
  'ai_set_persona': {'id': 'Persona (gaya jawab)', 'en': 'Persona (reply style)'},
  'ai_persona_santai': {'id': 'Santai', 'en': 'Casual'},
  'ai_persona_formal': {'id': 'Formal', 'en': 'Formal'},
  'ai_persona_ringkas': {'id': 'Ringkas', 'en': 'Brief'},
  'ai_persona_detail': {'id': 'Detail', 'en': 'Detailed'},
  'ai_set_nickname': {'id': 'Nama panggilan', 'en': 'Nickname'},
  'ai_set_custom': {'id': 'Instruksi kustom', 'en': 'Custom instruction'},
  'ai_set_empty': {'id': '(belum diisi)', 'en': '(not set)'},
  'chat_mang': {'id': 'Mang AI', 'en': 'Mang AI'},
  'ai_data_t': {'id': 'Izinkan akses data?', 'en': 'Allow data access?'},
  'ai_data_s': {
    'id': 'Mang AI bisa membaca saldo, transaksi, tagihan, dan budget agar jawabannya akurat. Tanpa izin, chat tetap jalan tanpa data. Tulis & hapus data tetap butuh ketukan kamu.',
    'en': 'Mang AI can read balances, transactions, bills, and budgets for accurate answers. Without permission, chat still works data-free. Writes & deletes always need your tap.',
  },
  'ai_allow': {'id': 'Izinkan', 'en': 'Allow'},
  'ai_deny': {'id': 'Jangan', 'en': 'Deny'},
  'mode_bill_s': {
    'id': 'Tagihan rutin bulanan.',
    'en': 'Monthly recurring bill.',
  },
  'mode_budget_s': {
    'id': 'Target budget kategori.',
    'en': 'Category budget target.',
  },
  'chat_hint': {'id': 'Tanya apa saja...', 'en': 'Ask anything...'},
  'chat_thinking': {'id': 'Mengetik...', 'en': 'Typing...'},
  'chat_reset': {'id': 'Reset sesi', 'en': 'Reset session'},
  'chat_empty': {
    'id': 'Mulai percakapan dengan AI.',
    'en': 'Start a conversation with AI.',
  },
  'chat_attach': {'id': 'Lampirkan gambar', 'en': 'Attach image'},
  'chat_mem_t': {'id': 'Memori AI', 'en': 'AI memory'},
  'chat_mem_empty': {
    'id': 'Belum ada yang diingat.',
    'en': 'Nothing remembered yet.',
  },
  'chat_mem_clear': {'id': 'Hapus semua', 'en': 'Clear all'},
  'chat_mem_facts_t': {'id': 'Fakta tentang kamu', 'en': 'Facts about you'},
  'chat_mem_alias_t': {'id': 'Kebiasaan merchant', 'en': 'Merchant habits'},
  'chat_mem_alias_s': {
    'id':
        'Mang AI mengingat kategori dan dompet pilihanmu untuk merchant ini, lalu memakainya sebagai saran awal saat scan struk, suara, dan chat. Kamu tetap bisa mengubahnya sebelum menyimpan.',
    'en':
        'Mang AI remembers your chosen category and wallet for these merchants and uses them as a starting suggestion for receipt scans, voice, and chat. You can still change them before saving.',
  },
  'chat_mem_alias_empty': {
    'id': 'Belum ada kebiasaan merchant yang diingat.',
    'en': 'No merchant habits remembered yet.',
  },
  'chat_mem_alias_del_t': {
    'id': 'Hapus kebiasaan ini?',
    'en': 'Delete this habit?',
  },
  'chat_mem_alias_del_s': {
    'id':
        'Mang AI akan melupakan kategori dan dompet untuk "{m}". Saran otomatisnya berhenti dipakai.',
    'en':
        'Mang AI will forget the category and wallet for "{m}". The automatic suggestion will stop being used.',
  },
  'ai_prof_t': {'id': 'Profil keuangan', 'en': 'Finance profile'},
  'ai_prof_s': {
    'id':
        'Isi seperlunya saja — semua opsional. Profil ini membantu Mang AI memberi saran yang nyambung, misalnya mengingatkan dekat tanggal gajian atau menilai progres target nabungmu. Tanpa nomor rekening dan tanpa nominal gaji.',
    'en':
        'Fill in only what you like — everything is optional. This profile helps Mang AI give advice that fits you, like a heads-up near payday or checking your savings target progress. No account numbers and no salary amount.',
  },
  'ai_prof_empty': {
    'id': 'Profil masih kosong. Ketuk bidang di bawah untuk mulai mengisi.',
    'en': 'Your profile is still empty. Tap a field below to start filling it in.',
  },
  'ai_prof_payday': {'id': 'Tanggal gajian', 'en': 'Payday'},
  'ai_prof_payday_end': {'id': 'Akhir bulan', 'en': 'End of month'},
  'ai_prof_payday_day': {'id': 'Tanggal {d}', 'en': 'Day {d}'},
  'ai_prof_income': {'id': 'Pola pemasukan', 'en': 'Income pattern'},
  'ai_prof_income_tetap': {'id': 'Tetap', 'en': 'Fixed'},
  'ai_prof_income_tidak': {'id': 'Tidak tetap', 'en': 'Irregular'},
  'ai_prof_target': {'id': 'Target menabung', 'en': 'Savings target'},
  'ai_prof_target_amount': {'id': 'Nominal / bulan', 'en': 'Amount / month'},
  'ai_prof_target_percent': {'id': 'Persen pemasukan', 'en': 'Percent of income'},
  'ai_prof_target_hint': {
    'id': 'Contoh: 500000 atau 20',
    'en': 'Example: 500000 or 20',
  },
  'ai_prof_budget': {'id': 'Gaya budget', 'en': 'Budget style'},
  'ai_prof_budget_ketat': {'id': 'Ketat', 'en': 'Strict'},
  'ai_prof_budget_santai': {'id': 'Santai', 'en': 'Relaxed'},
  'ai_prof_budget_lihat': {'id': 'Lihat dulu', 'en': 'See how it goes'},
  'ai_prof_fixed': {
    'id': 'Pengeluaran tetap utama',
    'en': 'Main fixed expenses',
  },
  'ai_prof_fixed_hint': {
    'id': 'Contoh: kos, cicilan motor',
    'en': 'Example: rent, motorcycle installment',
  },
  'ai_prof_wallet_s': {
    'id':
        'Mengikuti dompet default yang sudah kamu atur di Pengaturan. Mang AI menyebutnya sebagai dompet utamamu.',
    'en':
        'Follows the default wallet you already set in Settings. Mang AI refers to it as your main wallet.',
  },
  'ai_prof_clear_field': {'id': 'Kosongkan bidang ini', 'en': 'Clear this field'},
  'ai_prof_delete': {'id': 'Hapus profil', 'en': 'Delete profile'},
  'ai_prof_delete_t': {'id': 'Hapus profil keuangan?', 'en': 'Delete finance profile?'},
  'ai_prof_delete_s': {
    'id':
        'Mang AI akan melupakan profil keuanganmu di HP ini dan HP lain yang tersinkron. Data transaksi dan dompet tidak ikut terhapus.',
    'en':
        'Mang AI will forget your finance profile on this phone and your other synced phones. Transactions and wallets are not deleted.',
  },
  'ai_prof_confirm_t': {
    'id': 'Simpan ke profil keuangan?',
    'en': 'Save to your finance profile?',
  },
  'ai_prof_unset': {'id': '(belum diisi)', 'en': '(not set)'},
  'chat_mem_sum_t': {
    'id': 'Ringkasan percakapan',
    'en': 'Conversation summaries',
  },
  'chat_mem_edit': {'id': 'Ubah ingatan', 'en': 'Edit memory'},
  'chat_mem_save': {'id': 'Simpan', 'en': 'Save'},
  'chat_mem_sync_s': {
    'id':
        'Memori Mang AI (fakta, ringkasan, persona, profil keuangan, dan kebiasaan merchant) tersinkron antar HP untuk akun yang sama. Menghapus memori di satu HP ikut menghapusnya di HP lain, termasuk bila dihapus saat offline. Riwayat chat tetap tersimpan lokal di HP ini saja.',
    'en':
        'Mang AI memory (facts, summaries, persona, finance profile, and merchant habits) syncs across phones on the same account. Deleting memory on one phone also deletes it on your other phones, including deletions made offline. Chat history stays stored locally on this phone only.',
  },
  'ai_run': {'id': 'Jalankan', 'en': 'Run'},
  'ai_key_invalid': {
    'id': 'Kunci API tidak valid, cek di Pengaturan.',
    'en': 'API key is invalid, check Settings.',
  },
  'ai_rescan': {'id': 'Scan ulang', 'en': 'Rescan'},
  'ai_scan_title': {'id': 'AI Struk', 'en': 'AI Receipt'},
  'scan_mode_ocr': {'id': 'OCR', 'en': 'OCR'},
  'scan_mode_ocr_s': {'id': 'Hanya OCR', 'en': 'OCR only'},
  'scan_mode_vision': {'id': 'AI Vision', 'en': 'AI Vision'},
  'scan_mode_vision_s': {'id': 'Tanpa OCR', 'en': 'No OCR'},
  'ai_busy': {
    'id': 'Model AI lagi sibuk, coba lagi sebentar.',
    'en': 'The AI model is busy, retry in a moment.',
  },
  'ai_err_local_down': {
    'id':
        'Server OpenCode lokal tidak jalan. Jalankan `opencode serve` di Termux, lalu coba lagi.',
    'en':
        'The local OpenCode server is not running. Start `opencode serve` in Termux, then retry.',
  },
  'ai_err_timeout': {
    'id': 'AI terlalu lama merespons. Coba lagi dengan kalimat lebih pendek.',
    'en': 'The AI took too long to respond. Retry with a shorter message.',
  },
  'ai_err_local_pass': {
    'id':
        'Belum ada password OpenCode lokal. Ketuk ikon kunci di Mang AI untuk mengisinya.',
    'en':
        'No local OpenCode password yet. Tap the key icon in Mang AI to fill it in.',
  },
  'ai_err_bad_response': {
    'id': 'Respons AI tidak valid. Coba lagi.',
    'en': 'Invalid AI response. Please retry.',
  },
  'ai_err_rate_limit': {
    'id': 'Batas pemakaian AI tercapai. Tunggu sebentar, lalu coba lagi.',
    'en': 'AI usage limit reached. Wait a moment, then retry.',
  },
  'ai_err_server': {
    'id': 'Server AI sedang bermasalah. Coba lagi sebentar.',
    'en': 'The AI server is having trouble. Try again shortly.',
  },
  'ai_cancel': {'id': 'Batal', 'en': 'Cancel'},
  'ai_open': {'id': 'Buka', 'en': 'Open'},
  'ai_nav_nfc': {'id': 'E-Money NFC', 'en': 'NFC E-Money'},
  'ai_nav_laporan': {'id': 'Laporan', 'en': 'Reports'},
  'ai_nav_billing': {'id': 'Billing', 'en': 'Billing'},
  'ai_nav_dompet': {'id': 'Dompet', 'en': 'Wallets'},
  'ai_nav_kategori': {'id': 'Kategori', 'en': 'Categories'},
  'ai_nav_anggaran': {'id': 'Anggaran', 'en': 'Budgets'},
  'ai_nav_tagihan': {'id': 'Tagihan Rutin', 'en': 'Recurring Bills'},
  'ai_nav_profil': {'id': 'Profil & Pengaturan', 'en': 'Profile & Settings'},
  'ai_cmd_add_wallet': {'id': 'Tambah dompet', 'en': 'Add wallet'},
  'ai_cmd_add_category': {'id': 'Tambah kategori', 'en': 'Add category'},
  'ai_opening_balance': {'id': 'Saldo awal', 'en': 'Opening balance'},
  'ai_wallet_exists': {
    'id': 'Dompet dengan nama itu sudah ada.',
    'en': 'A wallet with that name already exists.',
  },
  'ai_cat_exists': {
    'id': 'Kategori itu sudah ada.',
    'en': 'That category already exists.',
  },
  'ai_cmd_edit_last': {
    'id': 'Ubah transaksi terakhir',
    'en': 'Edit last transaction',
  },
  'ai_cmd_delete_last': {
    'id': 'Hapus transaksi terakhir',
    'en': 'Delete last transaction',
  },
  'ai_cmd_no_last': {
    'id': 'Belum ada transaksi yang dicatat lewat chat pada sesi ini.',
    'en': 'No transaction has been recorded via chat in this session yet.',
  },
  'ai_del_last_t': {
    'id': 'Hapus transaksi terakhir?',
    'en': 'Delete last transaction?',
  },
  'ai_del_last_m': {
    'id': 'Transaksi terakhir yang dicatat lewat chat akan dihapus permanen.',
    'en': 'The last transaction recorded via chat will be permanently deleted.',
  },
  'ai_del_ok': {'id': 'Hapus', 'en': 'Delete'},
  'ai_tx_save': {'id': 'Simpan', 'en': 'Save'},
  'ai_save_fail': {'id': 'Gagal menyimpan.', 'en': 'Failed to save.'},
  'ai_save_no_org': {
    'id': 'Belum ada organisasi aktif.',
    'en': 'No active organization.',
  },
  'chat_menu': {'id': 'Opsi percakapan', 'en': 'Conversation options'},
  'chat_new': {
    'id': 'Mulai percakapan baru',
    'en': 'Start new conversation',
  },
  'chat_new_t': {'id': 'Mulai baru?', 'en': 'Start new?'},
  'chat_new_m': {
    'id': 'Percakapan saat ini akan dihapus dari layar.',
    'en': 'The current conversation will be cleared from the screen.',
  },
  'chat_new_ok': {'id': 'Mulai baru', 'en': 'Start new'},
  'ai_quota_info': {
    'id': 'Paket gratis AI terbatas (±20 permintaan); hemat dengan scan seperlunya.',
    'en': 'Free AI quota is limited (±20 requests); scan only as needed.',
  },
  'ai_quota_last': {
    'id': 'Terakhir kehabisan kuota:',
    'en': 'Quota last exhausted:',
  },
  'ai_working': {'id': 'Meminta AI...', 'en': 'Asking AI...'},
  'ai_fail': {
    'id': 'AI gagal. Isi manual seperti biasa.',
    'en': 'AI failed. Fill in manually as usual.',
  },
  'ai_retry': {'id': 'Coba AI', 'en': 'Try AI'},
  'ai_review_t': {'id': 'Review draft AI', 'en': 'Review AI draft'},
  'ai_use': {'id': 'Pakai draft', 'en': 'Use draft'},
  'ai_discard': {'id': 'Buang', 'en': 'Discard'},
  'ai_time': {'id': 'Jam (HH:mm)', 'en': 'Time (HH:mm)'},
  'scan_drafts': {'id': 'Draft scan', 'en': 'Scan drafts'},
  'scan_draft_save': {'id': 'Simpan draft', 'en': 'Save draft'},
  'scan_draft_saved': {'id': 'Draft scan tersimpan', 'en': 'Scan draft saved'},
  'scan_draft_empty': {
    'id': 'Belum ada draft scan tersimpan.',
    'en': 'No saved scan drafts yet.'
  },
  'scan_draft_delete': {'id': 'Hapus draft', 'en': 'Delete draft'},
  'ai_merchant': {'id': 'Gerai', 'en': 'Merchant'},
  'ai_date': {'id': 'Tanggal (TTTT-BB-HH)', 'en': 'Date (YYYY-MM-DD)'},
  'ai_items': {'id': 'Belanjaan', 'en': 'Items'},
  'ai_add_item': {'id': 'Tambah baris', 'en': 'Add row'},
  'ai_payment': {'id': 'Bayar', 'en': 'Payment'},
  'ai_tax': {'id': 'Pajak', 'en': 'Tax'},
  'fi_skip': {'id': 'Lewati', 'en': 'Skip'},
  'fi_next': {'id': 'Lanjut', 'en': 'Next'},
  'fi_done': {'id': 'Mulai', 'en': 'Start'},
  'fi_t1': {'id': 'Arus kas sekilas', 'en': 'Cash flow at a glance'},
  'fi_s1': {
    'id': 'Donut biru-navy-oranye: masuk, belanja, tabungan.',
    'en': 'Blue-navy-orange donut: income, spending, savings.',
  },
  'fi_t2': {'id': 'Budget terkendali', 'en': 'Budgets under control'},
  'fi_s2': {
    'id': 'Bar progres tiap kategori, persen jelas.',
    'en': 'Progress bar per category, clear percent.',
  },
  'fi_t3': {'id': 'Tanya Mang AI', 'en': 'Ask Mang AI'},
  'fi_s3': {
    'id': 'Chat mencatat transaksi, bisa pakai AI lokal.',
    'en': 'Chat records transactions, can use local AI.',
  },
  'fi_t4': {'id': 'Hapus pakai geser', 'en': 'Swipe to delete'},
  'fi_s4': {
    'id': 'Geser tombol sampai ujung untuk konfirmasi hapus.',
    'en': 'Slide the button to the end to confirm delete.',
  },
  'fi_chat_ex': {
    'id': '"Catat makan siang 25 ribu" — langsung jadi draft.',
    'en': '"Log lunch 25 thousand" — instantly a draft.',
  },
  'fi_swipe_ex': {'id': 'Geser untuk menghapus', 'en': 'Slide to delete'},
  'fi_swipe_ok': {'id': 'Contoh saja — data aman.', 'en': 'Just an example — data is safe.'},
  // Gagal boot (init inti gagal — pengganti layar putih).
  'boot_fail_title': {
    'id': 'Gagal memulai aplikasi',
    'en': 'App failed to start',
  },
  'boot_fail_body': {
    'id':
        'Penyiapan awal tidak selesai. Coba tutup lalu buka ulang aplikasi. '
        'Bila tetap gagal, pasang ulang versi terbaru.',
    'en':
        'Startup did not finish. Close and reopen the app. '
        'If it keeps failing, reinstall the latest version.',
  },
  // Audit 2026-11-25 (P2-13/P3-3/P3-4): konfirmasi memori AI, dompet
  // fail-closed, saldo awal diketik, consent foto struk.
  'ai_need_wallet': {
    'id': 'Pilih dompet dulu sebelum menyimpan transaksi ini.',
    'en': 'Pick a wallet before saving this transaction.',
  },
  'ai_wallet_opening_note': {
    'id':
        'Saldo awal diketik manual dan dicatat sebagai transaksi Masuk.',
    'en':
        'Opening balance is typed manually and saved as an Income transaction.',
  },
  'ai_mem_confirm_t': {
    'id': 'Simpan ke memori AI?',
    'en': 'Save to AI memory?',
  },
  'ai_mem_save': {'id': 'Simpan', 'en': 'Save'},
  'ai_mem_discard': {'id': 'Jangan simpan', 'en': "Don't save"},
  'rcp_consent': {
    'id':
        'Foto struk dikirim ke layanan AI untuk dibaca. Sembunyikan atau '
        'potong data sensitif (nomor kartu, nama) bila perlu; foto dihapus '
        'setelah dibaca.',
    'en':
        'The receipt photo is sent to an AI service to be read. Hide or crop '
        'sensitive data (card number, name) if needed; the photo is deleted '
        'after reading.',
  },
  'rcp_ocr_only': {
    'id': 'Kirim teks saja (tanpa foto)',
    'en': 'Send text only (no photo)',
  },
  'fu_title': {'id': 'Perbarui SSR SPACE', 'en': 'Update SSR SPACE'},
  'fu_body': {
    'id': 'Versi ini sudah tidak didukung demi keamanan data Anda. '
        'Data Anda tetap aman di perangkat ini; unduh versi terbaru '
        'untuk melanjutkan.',
    'en': 'This version is no longer supported for your data safety. '
        'Your data stays safe on this device; download the latest '
        'version to continue.',
  },
  'fu_min': {'id': 'minimum', 'en': 'minimum'},
  'fu_button': {'id': 'Unduh versi terbaru', 'en': 'Download latest version'},
  'st_privacy': {'id': 'Kebijakan privasi', 'en': 'Privacy policy'},
  'st_privacy_sub': {
    'id': 'Data apa yang diproses dan hak Anda',
    'en': 'What data is processed and your rights',
  },
  'st_delete_account': {'id': 'Hapus akun', 'en': 'Delete account'},
  'st_delete_account_sub': {
    'id': 'Hapus akun dan data Anda permanen',
    'en': 'Permanently delete your account and data',
  },
  'da_title': {'id': 'Hapus akun permanen?', 'en': 'Delete account permanently?'},
  'da_body': {
    'id': 'Akun dan workspace milik Anda sendiri dihapus permanen dari '
        'server dan tidak bisa dipulihkan. Workspace bersama tetap ada '
        'untuk anggota lain. Ketik HAPUS untuk melanjutkan.',
    'en': 'Your account and your own workspaces will be permanently '
        'deleted from the server and cannot be restored. Shared '
        'workspaces remain for other members. Type HAPUS to continue.',
  },
  'da_pin': {'id': 'PIN aplikasi Anda', 'en': 'Your app PIN'},
  'da_confirm': {'id': 'Hapus permanen', 'en': 'Delete permanently'},
  'da_cancel': {'id': 'Batal', 'en': 'Cancel'},
  'da_wrong_pin': {'id': 'PIN salah.', 'en': 'Wrong PIN.'},
  'da_failed': {
    'id': 'Gagal menghapus akun. Coba lagi saat online.',
    'en': 'Could not delete the account. Try again when online.',
  },
  'wl_privacy': {'id': 'Baca kebijakan privasi', 'en': 'Read the privacy policy'},
};

String tr(String key) => _t[key]?[localeCode.value] ?? _t[key]?['id'] ?? key;

// Tabel publik khusus test parity (bukan untuk UI).
Map<String, Map<String, String>> get stringTable => _t;
