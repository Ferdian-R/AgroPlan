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

  Future<bool> _kirimLaporan(LaporanKondisi laporan, {required bool edit}) async {
    final uri = Uri.parse(edit ? '${ApiConfig.laporan}/${laporan.id}' : ApiConfig.laporan);
    final tanggal = laporan.tanggalLapor.toIso8601String().split('T')[0];
    final photoPath = laporan.fotoUrl;
    final hasPhotoFile =
        photoPath != null && photoPath.isNotEmpty && File(photoPath).existsSync();

    if (!edit && photoPath != null && photoPath.isNotEmpty && !hasPhotoFile) {
      throw const FormatException('Foto tidak ditemukan. Pilih kembali foto Anda.');
    }

    try {
      final int statusCode;
      if (hasPhotoFile) {
        final request = _service.multipart(edit ? 'PUT' : 'POST', uri);
        request.fields.addAll({
          if (!edit) 'id_lahan': laporan.idLahan.toString(),
          if (!edit) 'id_siklus': laporan.idSiklus.toString(),
          'tanggal_lapor': tanggal,
          'jenis_kondisi': laporan.jenisKondisi,
          'tingkat_keparahan': laporan.tingkatKeparahan,
          'catatan': laporan.catatan,
        });
        request.files.add(await _service.fileFromPath('foto', photoPath));
        final streamedResponse = await request.send().timeout(const Duration(seconds: 25));
        statusCode = streamedResponse.statusCode;
        ApiService.checkUnauthorized(statusCode, uri, ApiService.currentToken);
      } else {
        final payload = {
          if (!edit) 'id_lahan': laporan.idLahan,
          if (!edit) 'id_siklus': laporan.idSiklus,
          'tanggal_lapor': tanggal,
          'jenis_kondisi': laporan.jenisKondisi,
          'tingkat_keparahan': laporan.tingkatKeparahan,
          'catatan': laporan.catatan,
          if (!edit) 'foto_url': laporan.fotoUrl,
          if (edit && laporan.fotoUrl == null) 'hapus_foto': true,
        };
        const headers = {'Content-Type': 'application/json'};
        final body = json.encode(payload);
        final response = await (edit
                ? _service.put(uri, headers: headers, body: body)
                : _service.post(uri, headers: headers, body: body))
            .timeout(const Duration(seconds: 15));
        statusCode = response.statusCode;
      }

      if (statusCode == 200 || (!edit && statusCode == 201)) {
        await _service.invalidateReadCache();
        return true;
      }
    } on FormatException {
      rethrow;
    } catch (e) {
      debugPrint('⚠️ ApiLaporanRepository.${edit ? 'updateLaporan' : 'tambahLaporan'} gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<bool> tambahLaporan(LaporanKondisi laporan) async {
    if (laporan.idSiklus == null) throw Exception('Pilih siklus tanam yang aktif.');
    return _kirimLaporan(laporan, edit: false);
  }

  @override
  Future<bool> updateLaporan(LaporanKondisi laporan) => _kirimLaporan(laporan, edit: true);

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
