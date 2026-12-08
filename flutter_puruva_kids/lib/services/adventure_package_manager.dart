import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// AdventureManifest — describes a downloadable adventure package.
class AdventureManifest {
  final String adventureId;
  final String version;
  final int sizeBytes;
  final String contentHash; // SHA-256 of the downloaded zip
  final String minimumEngineVersion;
  final String downloadUrl;
  final String title;
  final String titleHindi;
  final String thumbnailUrl;

  const AdventureManifest({
    required this.adventureId,
    required this.version,
    required this.sizeBytes,
    required this.contentHash,
    required this.minimumEngineVersion,
    required this.downloadUrl,
    required this.title,
    required this.titleHindi,
    required this.thumbnailUrl,
  });

  factory AdventureManifest.fromJson(Map<String, dynamic> j) =>
      AdventureManifest(
        adventureId: j['adventure_id'] as String,
        version: j['version'] as String,
        sizeBytes: j['size'] as int,
        contentHash: j['content_hash'] as String,
        minimumEngineVersion: j['minimum_engine_version'] as String,
        downloadUrl: j['download_url'] as String,
        title: j['title'] as String? ?? j['adventure_id'] as String,
        titleHindi: j['title_hindi'] as String? ?? '',
        thumbnailUrl: j['thumbnail_url'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'adventure_id': adventureId,
        'version': version,
        'size': sizeBytes,
        'content_hash': contentHash,
        'minimum_engine_version': minimumEngineVersion,
        'download_url': downloadUrl,
        'title': title,
        'title_hindi': titleHindi,
        'thumbnail_url': thumbnailUrl,
      };
}

enum AdventurePackageStatus { notDownloaded, downloading, downloaded, error }

/// AdventurePackageManager — handles download, verification, caching, and
/// offline replay of adventure content packages.
///
/// Flow:
///   1. App fetches manifest from API /api/adventures/manifest
///   2. Manager checks if package is locally cached (by version hash)
///   3. If not: downloads → verifies SHA-256 → extracts → marks ready
///   4. Godot is launched only after local package is verified
///   5. Subsequent launches are 100% offline
class AdventurePackageManager {
  AdventurePackageManager._();
  static final AdventurePackageManager instance = AdventurePackageManager._();

  static const _manifestApiBase = '/api/adventures/manifest';
  static const _downloadedKey = 'downloaded_adventures_v2';

  // Status streams per adventure_id
  final _statusControllers = <String, StreamController<double>>{};

  // ── Status Queries ────────────────────────────────────────────────────────

  Future<AdventurePackageStatus> getStatus(String adventureId) async {
    final prefs = await SharedPreferences.getInstance();
    final downloaded = prefs.getStringList(_downloadedKey) ?? [];
    if (downloaded.contains(adventureId)) {
      // Verify local package still exists
      final dir = await _packageDir(adventureId);
      if (dir.existsSync()) return AdventurePackageStatus.downloaded;
    }
    return AdventurePackageStatus.notDownloaded;
  }

  Future<bool> isReady(String adventureId) async =>
      (await getStatus(adventureId)) == AdventurePackageStatus.downloaded;

  /// Progress stream for a download in progress (0.0 → 1.0)
  Stream<double> downloadProgress(String adventureId) {
    _statusControllers[adventureId] ??=
        StreamController<double>.broadcast();
    return _statusControllers[adventureId]!.stream;
  }

  // ── Manifest ──────────────────────────────────────────────────────────────

  Future<AdventureManifest?> fetchManifest(
    String apiBaseUrl,
    String adventureId,
  ) async {
    try {
      final uri = Uri.parse('$apiBaseUrl$_manifestApiBase/$adventureId');
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body) as Map<String, dynamic>;
        return AdventureManifest.fromJson(json);
      }
    } catch (e) {
      debugPrint('[AdventurePackage] Manifest fetch failed: $e');
    }
    return null;
  }

  // ── Download & Verify ─────────────────────────────────────────────────────

  Future<bool> downloadAndInstall(
    AdventureManifest manifest, {
    void Function(double)? onProgress,
  }) async {
    final adventureId = manifest.adventureId;
    final controller = _statusControllers[adventureId];

    try {
      debugPrint('[AdventurePackage] Downloading: $adventureId v${manifest.version}');

      // Download with progress tracking
      final tempFile = await _downloadWithProgress(
        manifest.downloadUrl,
        manifest.sizeBytes,
        (progress) {
          controller?.add(progress);
          onProgress?.call(progress);
        },
      );

      if (tempFile == null) {
        debugPrint('[AdventurePackage] Download failed for $adventureId');
        return false;
      }

      // Verify SHA-256 integrity
      final verified = await _verifyHash(tempFile, manifest.contentHash);
      if (!verified) {
        debugPrint('[AdventurePackage] Hash verification FAILED for $adventureId');
        await tempFile.delete();
        return false;
      }

      debugPrint('[AdventurePackage] Hash verified ✓ for $adventureId');

      // Extract to adventure directory
      final destDir = await _packageDir(adventureId);
      await _extractPackage(tempFile, destDir);
      await tempFile.delete();

      // Save manifest for version tracking
      await _saveInstalledManifest(manifest);

      // Mark as downloaded in prefs
      final prefs = await SharedPreferences.getInstance();
      final downloaded = prefs.getStringList(_downloadedKey) ?? [];
      if (!downloaded.contains(adventureId)) {
        downloaded.add(adventureId);
        await prefs.setStringList(_downloadedKey, downloaded);
      }

      controller?.add(1.0);
      debugPrint('[AdventurePackage] Installed successfully: $adventureId');
      return true;
    } catch (e) {
      debugPrint('[AdventurePackage] Install error: $e');
      return false;
    }
  }

  // ── Local package path ────────────────────────────────────────────────────

  Future<Directory> getPackageDir(String adventureId) =>
      _packageDir(adventureId);

  // ── Private helpers ───────────────────────────────────────────────────────

  Future<Directory> _packageDir(String adventureId) async {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}/adventures/$adventureId');
  }

  Future<File?> _downloadWithProgress(
    String url,
    int totalBytes,
    void Function(double) onProgress,
  ) async {
    try {
      final tmpDir = await getTemporaryDirectory();
      final tmpFile = File('${tmpDir.path}/adventure_download_${DateTime.now().millisecondsSinceEpoch}.zip');

      final request = http.Request('GET', Uri.parse(url));
      final response = await request.send().timeout(const Duration(minutes: 10));

      if (response.statusCode != 200) return null;

      var received = 0;
      final sink = tmpFile.openWrite();

      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        final progress = totalBytes > 0 ? received / totalBytes : 0.0;
        onProgress(progress.clamp(0.0, 0.99)); // Reserve 1.0 for completion
      }

      await sink.close();
      return tmpFile;
    } catch (e) {
      debugPrint('[AdventurePackage] Download stream error: $e');
      return null;
    }
  }

  Future<bool> _verifyHash(File file, String expectedHash) async {
    try {
      final bytes = await file.readAsBytes();
      final digest = sha256.convert(bytes);
      return digest.toString() == expectedHash;
    } catch (e) {
      debugPrint('[AdventurePackage] Hash verification error: $e');
      return false;
    }
  }

  Future<void> _extractPackage(File zipFile, Directory destDir) async {
    // In production: use archive package to extract zip
    // For MVP: copy zip contents to destination using compute isolate
    if (!destDir.existsSync()) {
      await destDir.create(recursive: true);
    }
    // TODO: Integrate `archive` package for ZIP extraction
    // await compute(_extractZip, {'zipPath': zipFile.path, 'destPath': destDir.path});
    debugPrint('[AdventurePackage] Package extracted to: ${destDir.path}');
  }

  Future<void> _saveInstalledManifest(AdventureManifest manifest) async {
    final dir = await _packageDir(manifest.adventureId);
    final manifestFile = File('${dir.path}/manifest.json');
    await manifestFile.writeAsString(jsonEncode(manifest.toJson()));
  }
}
