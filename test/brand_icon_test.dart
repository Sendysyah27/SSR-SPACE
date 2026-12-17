import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/brand_icon.dart';

void main() {
  group('detectBrandIcon positif', () {
    test('merchant di catatan transaksi', () {
      expect(detectBrandIcon(['Belanja di Indomaret']), 'indomaret');
      expect(detectBrandIcon(['ALFAMART cabang Subang']), 'alfamart');
      expect(detectBrandIcon(['makan mekdi sama anak']), 'mcdonalds');
      expect(detectBrandIcon(['KFC bucket 9 potong']), 'kfc');
      expect(detectBrandIcon(['ngopi di Starbucks']), 'starbucks');
      expect(detectBrandIcon(['checkout Tokopedia']), 'tokopedia');
    });

    test('bank/e-wallet di nama dompet', () {
      expect(detectBrandIcon(['BCA Utama']), 'bca');
      expect(detectBrandIcon(['Livin Mandiri']), 'mandiri');
      expect(detectBrandIcon(['DANA']), 'dana');
      expect(detectBrandIcon(['GoPay']), 'gopay');
      expect(detectBrandIcon(['SeaBank']), 'seabank');
    });

    test('kata kunci terpanjang menang', () {
      expect(detectBrandIcon(['top up ShopeePay']), 'shopeepay');
      expect(detectBrandIcon(['beli di Shopee']), 'shopee');
      expect(detectBrandIcon(['Kopi Kenangan Mantan']), 'kopi-kenangan');
      expect(detectBrandIcon(['kopi sore']), 'kopi');
    });

    test('prioritas urutan teks: catatan sebelum kategori', () {
      expect(detectBrandIcon(['Indomaret', 'Makanan']), 'indomaret');
      expect(detectBrandIcon([null, 'Transportasi']), isNull);
    });

    test('alias dan tanda baca', () {
      expect(detectBrandIcon(['A&W root beer']), 'aw');
      expect(detectBrandIcon(['Apotek K-24']), 'apotek-k24');
      expect(detectBrandIcon(['token listrik 50rb']), 'pln');
      expect(detectBrandIcon(['bayar BPJS Kesehatan']), 'bpjs');
    });
  });

  group('detectBrandIcon negatif (kata utuh)', () {
    test('substring kata lain tidak nyangkut', () {
      expect(detectBrandIcon(['brilian sekali']), isNull);
      expect(detectBrandIcon(['jagoan neon']), isNull);
      expect(detectBrandIcon(['danau toba']), isNull);
      expect(detectBrandIcon(['kas tunai']), isNull);
    });

    test('nama brand kata umum butuh kualifikasi', () {
      expect(detectBrandIcon(['hari raya idul fitri']), isNull);
      expect(detectBrandIcon(['transfer Bank Raya']), 'raya');
      expect(detectBrandIcon(['super hero']), isNull);
      expect(detectBrandIcon(['Hero Supermarket']), 'hero');
    });

    test('kosong dan null', () {
      expect(detectBrandIcon([]), isNull);
      expect(detectBrandIcon([null, '', '   ']), isNull);
    });
  });

  test('semua id kata kunci punya path aset', () {
    final ids = brandIconKeywords.values.toSet();
    expect(ids.length, 132);
    for (final id in ids) {
      expect(brandIconAsset(id), 'assets/icons/brand/$id.png');
    }
  });
}
