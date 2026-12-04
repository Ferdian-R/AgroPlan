import 'package:agroplan/data/services/api_service.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:agroplan/domain/models/riwayat_panen.dart';
import 'package:agroplan/config/api_config.dart';
import 'package:agroplan/data/repositories/panen_repository.dart';

/// Implementasi PanenRepository menggunakan REST API backend MySQL
/// dengan fallback ke Mock data jika koneksi backend tidak tersedia.
class ApiPanenRepository implements PanenRepository {
  ApiPanenRepository({ApiService? service}) : _service = service ?? const ApiService();
  final ApiService _service;

  final MockPanenRepository _fallbackMock = MockPanenRepository();

  @override
  Future<List<RiwayatPanen>> getRiwayatPanen() async {
    try {
      final response = await _service.get(Uri.parse(ApiConfig.panen))
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final jsonBody = json.decode(response.body);
        final List<dynamic> data = jsonBody['data'] ?? [];
        return data.map((item) => RiwayatPanen.fromJson(item as Map<String, dynamic>)).toList();
      }
    } catch (e) {
      debugPrint('⚠️ ApiPanenRepository.getRiwayatPanen fallback ke mock: $e');
    }
    return _fallbackMock.getRiwayatPanen();
  }

  @override
  Future<bool> tambahCatatanPanen(RiwayatPanen panen) async {
    try {
      final response = await _service.post(
            Uri.parse(ApiConfig.panen),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(panen.toJson()),
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 201 || response.statusCode == 200) {
        return true;
      }
    } catch (e) {
      debugPrint('⚠️ ApiPanenRepository.tambahCatatanPanen fallback ke mock: $e');
    }
    return _fallbackMock.tambahCatatanPanen(panen);
  }
}
