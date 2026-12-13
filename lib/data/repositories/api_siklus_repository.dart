import 'package:agroplan/data/services/api_service.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:agroplan/domain/models/siklus_tanam.dart';
import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/data/repositories/siklus_repository.dart';

/// Implementasi SiklusRepository menggunakan REST API backend MySQL
/// dengan penanganan kegagalan melalui error kepada pengguna.
class ApiSiklusRepository implements SiklusRepository {
  ApiSiklusRepository({ApiService? service}) : _service = service ?? const ApiService();
  final ApiService _service;


  @override
  Future<List<SiklusTanam>> getDaftarSiklus() async {
    try {
      final response = await _service.get(Uri.parse(ApiConfig.siklus))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final jsonBody = json.decode(response.body);
        final List<dynamic> data = jsonBody['data'] ?? [];
        return data.map((item) => SiklusTanam.fromJson(item as Map<String, dynamic>)).toList();
      }
    } catch (e) {
      debugPrint('⚠️ ApiSiklusRepository.getDaftarSiklus gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<List<SiklusTanam>> getSiklusByLahan(int idLahan) async {
    try {
      final response = await _service.get(Uri.parse('${ApiConfig.siklus}?id_lahan=$idLahan'))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final jsonBody = json.decode(response.body);
        final List<dynamic> data = jsonBody['data'] ?? [];
        return data.map((item) => SiklusTanam.fromJson(item as Map<String, dynamic>)).toList();
      }
    } catch (e) {
      debugPrint('⚠️ ApiSiklusRepository.getSiklusByLahan gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<SiklusTanam?> getSiklusAktif(int idLahan) async {
    try {
      final list = await getSiklusAktifByLahan(idLahan);
      return list.isNotEmpty ? list.first : null;
    } catch (e) {
      throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
    }
  }

  @override
  Future<List<SiklusTanam>> getSiklusAktifByLahan(int idLahan) async {
    try {
      final response = await _service.get(Uri.parse('${ApiConfig.siklus}?id_lahan=$idLahan&status=Berjalan'))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final jsonBody = json.decode(response.body);
        final List<dynamic> data = jsonBody['data'] ?? [];
        return data.map((item) => SiklusTanam.fromJson(item as Map<String, dynamic>)).toList();
      }
    } catch (e) {
      debugPrint('⚠️ ApiSiklusRepository.getSiklusAktifByLahan gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<bool> tambahSiklus(SiklusTanam siklus) async {
    try {
      final response = await _service.post(
            Uri.parse(ApiConfig.siklus),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'id_lahan': siklus.idLahan,
              'komoditas': siklus.komoditas,
              'tanggal_rencana_tanam': siklus.tanggalRencanaTanam.toIso8601String().split('T')[0],
              'tanggal_tanam_aktual': siklus.tanggalTanamAktual?.toIso8601String().split('T')[0],
              'catatan': siklus.catatan ?? '',
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 201 || response.statusCode == 200) {
        return true;
      }
    } catch (e) {
      debugPrint('⚠️ ApiSiklusRepository.tambahSiklus gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<bool> updateStatusSiklus(int idSiklus, String status) async {
    try {
      final response = await _service.put(
            Uri.parse('${ApiConfig.siklus}/$idSiklus/selesai'),
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return true;
      }
    } catch (e) {
      debugPrint('⚠️ ApiSiklusRepository.updateStatusSiklus gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<bool> updateTanggalTanam(int idSiklus, DateTime tanggalBaru) async {
    try {
      final response = await _service.put(
            Uri.parse('${ApiConfig.siklus}/$idSiklus/tanggal-tanam'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'tanggal_tanam_baru': tanggalBaru.toIso8601String().split('T')[0],
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return true;
      }
    } catch (e) {
      debugPrint('⚠️ ApiSiklusRepository.updateTanggalTanam gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }
}
