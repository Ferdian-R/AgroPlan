import 'package:agroplan/data/services/api_service.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/data/repositories/lahan_repository.dart';

/// Implementasi LahanRepository menggunakan REST API backend MySQL
/// dengan penanganan kegagalan melalui error kepada pengguna.
class ApiLahanRepository implements LahanRepository {
  ApiLahanRepository({ApiService? service}) : _service = service ?? const ApiService();
  final ApiService _service;


  @override
  Future<List<Lahan>> getDaftarLahan() async {
    try {
      final response = await _service.get(Uri.parse(ApiConfig.lahan))
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final jsonBody = json.decode(response.body);
        final List<dynamic> data = jsonBody['data'] ?? [];
        return data.map((item) => Lahan.fromJson(item as Map<String, dynamic>)).toList();
      }
    } catch (e) {
      debugPrint('⚠️ ApiLahanRepository.getDaftarLahan gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<Lahan> getDetailLahan(int idLahan) async {
    try {
      final response = await _service.get(Uri.parse('${ApiConfig.lahan}/$idLahan'))
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final jsonBody = json.decode(response.body);
        return Lahan.fromJson(jsonBody['data'] as Map<String, dynamic>);
      }
    } catch (e) {
      debugPrint('⚠️ ApiLahanRepository.getDetailLahan gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<bool> tambahLahan(Lahan lahan) async {
    try {
      final response = await _service.post(
            Uri.parse(ApiConfig.lahan),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'nama_lahan': lahan.namaLahan,
              'lokasi': lahan.lokasi ?? 'Lokasi',
              'luas_lahan': lahan.luasLahan,
              'jenis_tanah': 'Aluvial',
              'komoditas_utama': lahan.komoditasUtama,
                          }),
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 201 || response.statusCode == 200) {
        return true;
      }
    } catch (e) {
      debugPrint('⚠️ ApiLahanRepository.tambahLahan gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<bool> updateLahan(Lahan lahan) async {
    try {
      final response = await _service.put(
            Uri.parse('${ApiConfig.lahan}/${lahan.idLahan}'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'nama_lahan': lahan.namaLahan,
              'lokasi': lahan.lokasi,
              'luas_lahan': lahan.luasLahan,
              'komoditas_utama': lahan.komoditasUtama,
            }),
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        return true;
      }
    } catch (e) {
      debugPrint('⚠️ ApiLahanRepository.updateLahan gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<bool> hapusLahan(int idLahan) async {
    try {
      final response = await _service.delete(Uri.parse('${ApiConfig.lahan}/$idLahan'))
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        return true;
      }
    } catch (e) {
      debugPrint('⚠️ ApiLahanRepository.hapusLahan gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }
}
