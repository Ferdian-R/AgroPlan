import 'package:agroplan/data/services/api_service.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:flutter/foundation.dart';
import 'package:agroplan/domain/models/lahan.dart';
import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/data/repositories/lahan_repository.dart';

class LahanSessionException implements Exception {
  const LahanSessionException();
  @override
  String toString() => 'Sesi login berakhir. Silakan masuk kembali.';
}

/// Implementasi LahanRepository menggunakan REST API backend MySQL
/// dengan penanganan kegagalan melalui error kepada pengguna.
class ApiLahanRepository implements LahanRepository {
  ApiLahanRepository({ApiService? service}) : _service = service ?? const ApiService();
  final ApiService _service;

  Lahan _parseLahan(Map<String, dynamic> json) {
    final row = Map<String, dynamic>.from(json);
    if (row['foto_lahan'] != null && row['foto_lahan'].toString().isNotEmpty) {
      row['foto_url'] = '${ApiConfig.lahan}/${row['id_lahan']}/foto?v=${Uri.encodeComponent(row['foto_lahan'].toString())}';
    }
    return Lahan.fromJson(row);
  }

  Future<bool> _simpan(Lahan lahan, {required bool edit}) async {
    final uri = Uri.parse(edit ? '${ApiConfig.lahan}/${lahan.idLahan}' : ApiConfig.lahan);
    final request = _service.multipart(edit ? 'PUT' : 'POST', uri);
    request.fields.addAll({
      'nama_lahan': lahan.namaLahan,
      'lokasi': lahan.lokasi ?? 'Lokasi',
      'luas_lahan': lahan.luasLahan.toString(),
      'komoditas_utama': lahan.komoditasUtama,
      if (!edit) 'jenis_tanah': 'Aluvial',
    });
    final photo = lahan.fotoUrl;
    if (photo == null || photo.isEmpty) {
      if (edit) request.fields['hapus_foto'] = 'true';
    } else if (photo.startsWith('assets/')) {
      final data = await rootBundle.load(photo);
      final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      request.files.add(http.MultipartFile.fromBytes('foto', bytes,
          filename: 'lahan.webp', contentType: MediaType('image', 'webp')));
    } else if (!photo.startsWith('http://') && !photo.startsWith('https://')) {
      final bytes = await File(photo).readAsBytes();
      final type = bytes.length >= 12 && ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF'
          ? 'webp' : bytes.length >= 8 && bytes[0] == 137 && bytes[1] == 80 ? 'png' : 'jpeg';
      request.files.add(http.MultipartFile.fromBytes('foto', bytes,
          filename: 'lahan.$type', contentType: MediaType('image', type)));
    }
    final http.StreamedResponse response;
    try {
      response = await request.send().timeout(const Duration(seconds: 15));
    } on SocketException {
      throw Exception('Tambah atau ubah lahan memerlukan koneksi ke server. Hubungkan kembali dan coba lagi.');
    } on http.ClientException {
      throw Exception('Tambah atau ubah lahan memerlukan koneksi ke server. Hubungkan kembali dan coba lagi.');
    } on TimeoutException {
      throw Exception('Server tidak merespons. Periksa koneksi dan coba lagi.');
    }
    if (response.statusCode == 200 || response.statusCode == 201) {
      await _service.invalidateReadCache();
      return true;
    }
    if (response.statusCode == 401) {
      ApiService.checkUnauthorized(401, uri, ApiService.currentToken);
      throw Exception('Sesi login tidak valid atau sudah berakhir. Silakan keluar dan masuk kembali.');
    }
    throw Exception('Gagal menyimpan lahan (HTTP ${response.statusCode}).');
  }


  @override
  Future<List<Lahan>> getDaftarLahan() async {
    try {
      final response = await _service.get(Uri.parse(ApiConfig.lahan))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final jsonBody = json.decode(response.body);
        final List<dynamic> data = jsonBody['data'] ?? [];
        return data.map((item) => _parseLahan(item as Map<String, dynamic>)).toList();
      }
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const LahanSessionException();
      }
    } on LahanSessionException {
      rethrow;
    } catch (e) {
      debugPrint('âš ï¸ ApiLahanRepository.getDaftarLahan gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<Lahan> getDetailLahan(int idLahan) async {
    try {
      final response = await _service.get(Uri.parse('${ApiConfig.lahan}/$idLahan'))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final jsonBody = json.decode(response.body);
        return _parseLahan(jsonBody['data'] as Map<String, dynamic>);
      }
    } catch (e) {
      debugPrint('âš ï¸ ApiLahanRepository.getDetailLahan gagal: $e');
    }
    throw Exception('Gagal mengakses server. Periksa koneksi atau sesi Anda.');
  }

  @override
  Future<bool> tambahLahan(Lahan lahan) async {
    return _simpan(lahan, edit: false);
  }

  @override
  Future<bool> updateLahan(Lahan lahan) async {
    return _simpan(lahan, edit: true);
  }

  @override
  Future<bool> hapusLahan(int idLahan) async {
    int? status;
    try {
      final response = await _service.delete(Uri.parse('${ApiConfig.lahan}/$idLahan'))
          .timeout(const Duration(seconds: 15));
      status = response.statusCode;

      if (response.statusCode == 200 || response.statusCode == 404) {
        return true;
      }
    } catch (e) {
      debugPrint('âš ï¸ ApiLahanRepository.hapusLahan gagal: $e');
    }
    if (status == 401 || status == 403) throw Exception('Sesi tidak berlaku. Masuk kembali lalu coba lagi.');
    if (status != null) throw Exception('Server belum dapat menghapus lahan (HTTP $status). Coba lagi.');
    throw Exception('Tidak dapat menghubungi server. Periksa koneksi lalu coba lagi.');
  }
}
