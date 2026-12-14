import 'package:agroplan/domain/models/lahan.dart';

abstract class LahanRepository {
  Future<List<Lahan>> getDaftarLahan();
  Future<Lahan> getDetailLahan(int idLahan);
  Future<bool> tambahLahan(Lahan lahan);
  Future<bool> updateLahan(Lahan lahan);
  Future<bool> hapusLahan(int idLahan);
}

class MockLahanRepository implements LahanRepository {
  final List<Lahan> _mockLahan = [
    Lahan(
      idLahan: 1,
      namaLahan: 'Lahan Utama',
      luasLahan: 0.5,
      komoditasUtama: 'Padi',
      lokasi: 'Kab. Padang',
      fotoUrl: 'assets/images/lahan_padi.webp',
    ),
    Lahan(
      idLahan: 2,
      namaLahan: 'Lahan Belakang',
      luasLahan: 0.3,
      komoditasUtama: 'Jagung',
      lokasi: 'Kab. Padang',
      fotoUrl: 'assets/images/lahan_jagung.webp',
    ),
  ];

  @override
  Future<List<Lahan>> getDaftarLahan() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return List.unmodifiable(_mockLahan);
  }

  @override
  Future<Lahan> getDetailLahan(int idLahan) async {
    await Future.delayed(const Duration(milliseconds: 200));
    return _mockLahan.firstWhere(
      (lahan) => lahan.idLahan == idLahan,
      orElse: () => throw Exception('Lahan dengan ID $idLahan tidak ditemukan'),
    );
  }

  @override
  Future<bool> tambahLahan(Lahan lahan) async {
    await Future.delayed(const Duration(milliseconds: 300));
    _mockLahan.add(lahan);
    return true;
  }

  @override
  Future<bool> updateLahan(Lahan lahan) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final index = _mockLahan.indexWhere((item) => item.idLahan == lahan.idLahan);
    if (index != -1) {
      _mockLahan[index] = lahan;
      return true;
    }
    return false;
  }

  @override
  Future<bool> hapusLahan(int idLahan) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final countBefore = _mockLahan.length;
    _mockLahan.removeWhere((item) => item.idLahan == idLahan);
    return _mockLahan.length < countBefore;
  }
}
