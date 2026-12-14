class Lahan {
  final int idLahan;
  final String namaLahan;
  final double luasLahan;
  final String komoditasUtama;
  final String? lokasi;
  final String? fotoUrl;
  final DateTime? tanggalDibuat;
  final DateTime? tanggalDiubah;

  const Lahan({
    required this.idLahan,
    required this.namaLahan,
    required this.luasLahan,
    this.komoditasUtama = 'Belum Ditanami',
    this.lokasi,
    this.fotoUrl,
    this.tanggalDibuat,
    this.tanggalDiubah,
  });

  String get luasFormatted {
    final str = luasLahan.toString().replaceAll('.', ',');
    final cleanStr = str.endsWith(',0') ? str.substring(0, str.length - 2) : str;
    return '$cleanStr ha';
  }

  String get chipText {
    if (komoditasUtama.isEmpty || komoditasUtama == 'Belum Ditanami') {
      return luasFormatted;
    }
    return '$luasFormatted • $komoditasUtama';
  }

  factory Lahan.fromJson(Map<String, dynamic> json) {
    return Lahan(
      idLahan: json['id_lahan'] is int
          ? json['id_lahan'] as int
          : int.parse(json['id_lahan'].toString()),
      namaLahan: json['nama_lahan'] as String,
      luasLahan: json['luas_lahan'] is num
          ? (json['luas_lahan'] as num).toDouble()
          : double.parse(json['luas_lahan'].toString()),
      komoditasUtama: json['komoditas_utama'] as String,
      lokasi: json['lokasi'] as String?,
      fotoUrl: json['foto_url'] as String?,
      tanggalDibuat: json['tanggal_dibuat'] != null
          ? DateTime.tryParse(json['tanggal_dibuat'].toString())
          : null,
      tanggalDiubah: json['tanggal_diubah'] != null
          ? DateTime.tryParse(json['tanggal_diubah'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id_lahan': idLahan,
      'nama_lahan': namaLahan,
      'luas_lahan': luasLahan,
      'komoditas_utama': komoditasUtama,
      'lokasi': lokasi,
      'foto_url': fotoUrl,
      'tanggal_dibuat': tanggalDibuat?.toIso8601String(),
      'tanggal_diubah': tanggalDiubah?.toIso8601String(),
    };
  }

  static const _unchanged = Object();
  Lahan copyWith({
    int? idLahan,
    String? namaLahan,
    double? luasLahan,
    String? komoditasUtama,
    String? lokasi,
    Object? fotoUrl = _unchanged,
    DateTime? tanggalDibuat,
    DateTime? tanggalDiubah,
  }) {
    return Lahan(
      idLahan: idLahan ?? this.idLahan,
      namaLahan: namaLahan ?? this.namaLahan,
      luasLahan: luasLahan ?? this.luasLahan,
      komoditasUtama: komoditasUtama ?? this.komoditasUtama,
      lokasi: lokasi ?? this.lokasi,
      fotoUrl: identical(fotoUrl, _unchanged) ? this.fotoUrl : fotoUrl as String?,
      tanggalDibuat: tanggalDibuat ?? this.tanggalDibuat,
      tanggalDiubah: tanggalDiubah ?? this.tanggalDiubah,
    );
  }
}
