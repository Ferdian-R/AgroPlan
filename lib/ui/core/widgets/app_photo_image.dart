import 'dart:io';

import 'package:agroplan/data/services/api_service.dart';
import 'package:agroplan/data/services/photo_cache_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Widget penampil gambar terpadu (asset, file lokal, URL jaringan dengan cache offline).
/// Saat offline, foto jaringan tetap tampil jika sebelumnya sudah tersimpan di cache lokal.
class AppPhotoImage extends StatefulWidget {
  const AppPhotoImage({
    super.key,
    required this.path,
    required this.fallback,
    this.fit = BoxFit.cover,
    this.cacheService,
  });

  final String? path;
  final Widget fallback;
  final BoxFit fit;
  final PhotoCacheService? cacheService;

  @override
  State<AppPhotoImage> createState() => _AppPhotoImageState();
}

class _AppPhotoImageState extends State<AppPhotoImage> {
  File? _cachedFile;
  bool _resolved = false;
  bool _useDirectNetwork = false;
  int _resolveToken = 0;

  PhotoCacheService get _cache => widget.cacheService ?? PhotoCacheService.instance;

  @override
  void initState() {
    super.initState();
    _resolveSource();
  }

  @override
  void didUpdateWidget(covariant AppPhotoImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path || oldWidget.cacheService != widget.cacheService) {
      _resolveSource();
    }
  }

  void _resolveSource() {
    final token = ++_resolveToken;
    final path = widget.path;
    _cachedFile = null;
    _resolved = false;
    _useDirectNetwork = false;

    if (path == null || path.isEmpty || kIsWeb || !_isHttpUrl(path)) {
      _resolved = true;
      return;
    }

    final syncFile = _cache.getCachedFileSync(path);
    if (syncFile != null) {
      _cachedFile = syncFile;
      _resolved = true;
      return;
    }

    _cache.getOrFetch(path).then((file) {
      if (!mounted || token != _resolveToken) return;
      setState(() {
        _cachedFile = file;
        _useDirectNetwork = file == null && _cache.isStorageUnavailable;
        _resolved = true;
      });
    });
  }

  static bool _isHttpUrl(String path) =>
      path.startsWith('http://') || path.startsWith('https://');

  @override
  Widget build(BuildContext context) {
    final path = widget.path;
    if (path == null || path.isEmpty) {
      return widget.fallback;
    }

    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: widget.fit,
        errorBuilder: (_, _, _) => widget.fallback,
      );
    }

    if (kIsWeb || path.startsWith('blob:')) {
      return Image.network(
        path,
        headers: ApiService.headersForUrl(path),
        fit: widget.fit,
        errorBuilder: (_, _, _) => widget.fallback,
      );
    }

    if (_isHttpUrl(path)) {
      if (_cachedFile != null) {
        return Image.file(
          _cachedFile!,
          fit: widget.fit,
          errorBuilder: (_, _, _) => widget.fallback,
        );
      }
      if (_useDirectNetwork) {
        return Image.network(
          path,
          headers: ApiService.headersForUrl(path),
          fit: widget.fit,
          errorBuilder: (_, _, _) => widget.fallback,
        );
      }
      if (!_resolved) {
        return widget.fallback;
      }
      return widget.fallback;
    }

    return Image.file(
      File(path),
      fit: widget.fit,
      errorBuilder: (_, _, _) => widget.fallback,
    );
  }
}
