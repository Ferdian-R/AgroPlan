import 'package:agroplan/data/services/api_service.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:agroplan/domain/models/laporan_kondisi.dart';
import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/data/repositories/laporan_repository.dart';

/// Implementasi LaporanRepository menggunakan REST API backend MySQL
/// dengan penanganan kegagalan melalui error kepada pengguna.
class ApiLaporanRepository implements LaporanRepository {
  ApiLaporanRepository({ApiService? service}) : _service = service ?? const ApiService();
  final ApiService _service;


  @override
  Future<List<LaporanKondisi>> getDaftarLaporan() async {
    try {
      final response = await _service.get(Uri.parse(ApiConfig.laporan))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final jsonBody = json.decode(response.body);
        final List<dynamic> data = jsonBody['data'] ?? [];
        return data.map((item) {
          final json = Map<String, dynamic>.from(item as Map);
          if (json['foto_url'] != null && json['foto_url'].toString().isNotEmpty) {
            json['foto_url'] = '${ApiConfig.laporan}/${json['id_laporan']}/foto?v=${Uri.encodeComponent(json['foto_url'].toString())}';
          }
          return LaporanKondisi.fromJson(json);
        }).toList();
      }
    } catch (e) {
      debugPrint('⚠️ ApiLaporanRepository.getDaftarLaporan gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<bool> tambahLaporan(LaporanKondisi laporan) async {
    if (laporan.idSiklus == null) throw Exception('Pilih siklus tanam yang aktif.');
    try {
      if (laporan.fotoUrl != null && laporan.fotoUrl!.isNotEmpty && !File(laporan.fotoUrl!).existsSync()) {
        throw const FormatException('Foto tidak ditemukan. Pilih kembali foto Anda.');
      }
      // Jika ada file foto lokal, kirim via multipart
      if (laporan.fotoUrl != null &&
          laporan.fotoUrl!.isNotEmpty &&
          File(laporan.fotoUrl!).existsSync()) {
        final request = _service.multipart('POST', Uri.parse(ApiConfig.laporan));
        request.fields['id_lahan'] = laporan.idLahan.toString();
        request.fields['id_siklus'] = laporan.idSiklus.toString();
        request.fields['tanggal_lapor'] = laporan.tanggalLapor.toIso8601String().split('T')[0];
        request.fields['jenis_kondisi'] = laporan.jenisKondisi;
        request.fields['tingkat_keparahan'] = laporan.tingkatKeparahan;
        request.fields['catatan'] = laporan.catatan;

        request.files.add(await _service.fileFromPath('foto', laporan.fotoUrl!));
        final streamedResponse = await request.send().timeout(const Duration(seconds: 25));
        ApiService.checkUnauthorized(streamedResponse.statusCode, Uri.parse(ApiConfig.laporan), ApiService.currentToken);
        if (streamedResponse.statusCode == 201 || streamedResponse.statusCode == 200) {
          await _service.invalidateReadCache();
          return true;
        }
      } else {
        // Kirim via JSON biasa
        final response = await _service.post(
              Uri.parse(ApiConfig.laporan),
              headers: {'Content-Type': 'application/json'},
              body: json.encode({
                'id_lahan': laporan.idLahan,
                'id_siklus': laporan.idSiklus,
                'tanggal_lapor': laporan.tanggalLapor.toIso8601String().split('T')[0],
                'jenis_kondisi': laporan.jenisKondisi,
                'tingkat_keparahan': laporan.tingkatKeparahan,
                'catatan': laporan.catatan,
                'foto_url': laporan.fotoUrl,
              }),
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode == 201 || response.statusCode == 200) {
          await _service.invalidateReadCache();
          return true;
        }
      }
    } on FormatException {
      rethrow;
    } catch (e) {
      debugPrint('⚠️ ApiLaporanRepository.tambahLaporan gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<bool> updateLaporan(LaporanKondisi laporan) async {
    try {
      if (laporan.fotoUrl != null && File(laporan.fotoUrl!).existsSync()) {
        final request = _service.multipart('PUT', Uri.parse('${ApiConfig.laporan}/${laporan.id}'));
        request.fields.addAll({
          'jenis_kondisi': laporan.jenisKondisi,
          'tingkat_keparahan': laporan.tingkatKeparahan,
          'catatan': laporan.catatan,
          'tanggal_lapor': laporan.tanggalLapor.toIso8601String().split('T')[0],
        });
        request.files.add(await _service.fileFromPath('foto', laporan.fotoUrl!));
        final response = await request.send().timeout(const Duration(seconds: 25));
        ApiService.checkUnauthorized(response.statusCode, Uri.parse('${ApiConfig.laporan}/${laporan.id}'), ApiService.currentToken);
        if (response.statusCode == 200) {
          await _service.invalidateReadCache();
          return true;
        }
        throw Exception('Gagal memperbarui laporan.');
      }
      final response = await _service.put(
            Uri.parse('${ApiConfig.laporan}/${laporan.id}'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'jenis_kondisi': laporan.jenisKondisi,
              'tingkat_keparahan': laporan.tingkatKeparahan,
              'catatan': laporan.catatan,
              'tanggal_lapor': laporan.tanggalLapor.toIso8601String().split('T')[0],
              if (laporan.fotoUrl == null) 'hapus_foto': true,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        await _service.invalidateReadCache();
        return true;
      }
    } catch (e) {
      debugPrint('⚠️ ApiLaporanRepository.updateLaporan gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<bool> hapusLaporan(int id) async {
    try {
      final response = await _service.delete(Uri.parse('${ApiConfig.laporan}/$id'))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200 || response.statusCode == 404) {
        await _service.invalidateReadCache();
        return true;
      }
    } catch (e) {
      debugPrint('⚠️ ApiLaporanRepository.hapusLaporan gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }
}
