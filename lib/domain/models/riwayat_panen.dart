class RiwayatPanen {
  final int idPanen;
  final int idSiklus;
  final int idLahan;
  final String namaLahan;
  final String komoditas;
  final double luasLahan;
  final DateTime tanggalPanen;
  final double jumlahHasilTon;
  final double estimasiHasilTon;
  final String? catatan;
  final DateTime tanggalDibuat;

  const RiwayatPanen({
    required this.idPanen,
    required this.idSiklus,
    required this.idLahan,
    required this.namaLahan,
    required this.komoditas,
    required this.luasLahan,
    required this.tanggalPanen,
    required this.jumlahHasilTon,
    required this.estimasiHasilTon,
    this.catatan,
    required this.tanggalDibuat,
  });

  String get formattedTanggalPanen {
    const bulan = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    return '${tanggalPanen.day} ${bulan[tanggalPanen.month]} ${tanggalPanen.year}';
  }

  double get selisihTon => jumlahHasilTon - estimasiHasilTon;

  double get persentasePencapaian {
    if (estimasiHasilTon <= 0) return 100.0;
    return (jumlahHasilTon / estimasiHasilTon) * 100.0;
  }

  String get statusEvaluasi {
    final selisih = selisihTon;
    if (selisih > 0.05) {
      return 'Melampaui Target';
    } else if (selisih < -0.05) {
      return 'Di Bawah Target';
    } else {
      return 'Sesuai Target';
    }
  }

  String get hasilFormatted => '${jumlahHasilTon.toStringAsFixed(2)} ton';

  String get estimasiFormatted => '${estimasiHasilTon.toStringAsFixed(2)} ton';

  RiwayatPanen copyWith({
    int? idPanen,
    int? idSiklus,
    int? idLahan,
    String? namaLahan,
    String? komoditas,
    double? luasLahan,
    DateTime? tanggalPanen,
    double? jumlahHasilTon,
    double? estimasiHasilTon,
    String? catatan,
    DateTime? tanggalDibuat,
  }) {
    return RiwayatPanen(
      idPanen: idPanen ?? this.idPanen,
      idSiklus: idSiklus ?? this.idSiklus,
      idLahan: idLahan ?? this.idLahan,
      namaLahan: namaLahan ?? this.namaLahan,
      komoditas: komoditas ?? this.komoditas,
      luasLahan: luasLahan ?? this.luasLahan,
      tanggalPanen: tanggalPanen ?? this.tanggalPanen,
      jumlahHasilTon: jumlahHasilTon ?? this.jumlahHasilTon,
      estimasiHasilTon: estimasiHasilTon ?? this.estimasiHasilTon,
      catatan: catatan ?? this.catatan,
      tanggalDibuat: tanggalDibuat ?? this.tanggalDibuat,
    );
  }

  factory RiwayatPanen.fromJson(Map<String, dynamic> json) {
    final rawId = json['id_panen'] ?? json['id'];
    return RiwayatPanen(
      idPanen: rawId is int ? rawId : int.parse(rawId.toString()),
      idSiklus: json['id_siklus'] is int
          ? json['id_siklus'] as int
          : int.parse(json['id_siklus'].toString()),
      idLahan: json['id_lahan'] is int
          ? json['id_lahan'] as int
          : int.parse(json['id_lahan'].toString()),
      namaLahan: json['nama_lahan'] as String? ?? 'Lahan',
      komoditas: json['komoditas'] as String? ?? 'Padi',
      luasLahan: json['luas_lahan'] is num
          ? (json['luas_lahan'] as num).toDouble()
          : double.parse(json['luas_lahan'].toString()),
      tanggalPanen: DateTime.parse(json['tanggal_panen'].toString()),
      jumlahHasilTon: json['jumlah_hasil_ton'] is num
          ? (json['jumlah_hasil_ton'] as num).toDouble()
          : double.parse(json['jumlah_hasil_ton'].toString()),
      estimasiHasilTon: json['estimasi_hasil_ton'] is num
          ? (json['estimasi_hasil_ton'] as num).toDouble()
          : double.parse(json['estimasi_hasil_ton'].toString()),
      catatan: json['catatan'] as String?,
      tanggalDibuat: json['tanggal_dibuat'] != null
          ? DateTime.tryParse(json['tanggal_dibuat'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id_siklus': idSiklus,
        'id_lahan': idLahan,
        'nama_lahan': namaLahan,
        'komoditas': komoditas,
        'luas_lahan': luasLahan,
        'tanggal_panen': tanggalPanen.toIso8601String().split('T')[0],
        'jumlah_hasil_ton': jumlahHasilTon,
        'estimasi_hasil_ton': estimasiHasilTon,
        'catatan': catatan,
      };
}
