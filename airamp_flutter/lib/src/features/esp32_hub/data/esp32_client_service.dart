import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../domain/esp32_hub_models.dart';

/// Service responsible for real network communication with the physical ESP32 Classroom Hub.
class Esp32ClientService {
  static final Esp32ClientService instance = Esp32ClientService._internal();
  Esp32ClientService._internal();

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 5),
      headers: {
        'Accept': 'application/json, text/plain, */*',
      },
    ),
  );

  /// Pings the ESP32 hub to verify active Wi-Fi connection and trigger the ESP32 buzzer chime.
  Future<Map<String, dynamic>?> ping(String ipAddress) async {
    final cleanIp = ipAddress.trim().replaceAll(RegExp(r'^https?:\/\/'), '');
    final url = 'http://$cleanIp/api/ping';
    try {
      final response = await _dio.get(
        url,
        options: Options(
          sendTimeout: const Duration(milliseconds: 2500),
          receiveTimeout: const Duration(milliseconds: 2500),
        ),
      );
      if (response.statusCode == 200) {
        if (response.data is Map<String, dynamic>) {
          return response.data as Map<String, dynamic>;
        } else if (response.data is String) {
          return jsonDecode(response.data as String) as Map<String, dynamic>;
        }
        return {'status': 'online', 'hub': 'AIRAMP-HUB-01'};
      }
    } catch (_) {
      // Quiet when offline
    }
    return null;
  }

  /// Fetches the real classroom curriculum manifest from the ESP32 hub (/api/manifest).
  Future<HubSyncManifest?> fetchManifest(String ipAddress, {String? qrPayload}) async {
    final cleanIp = ipAddress.trim().replaceAll(RegExp(r'^https?:\/\/'), '');
    final url = 'http://$cleanIp/api/manifest';
    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        Map<String, dynamic> data;
        if (response.data is Map<String, dynamic>) {
          data = response.data as Map<String, dynamic>;
        } else if (response.data is String) {
          data = jsonDecode(response.data as String) as Map<String, dynamic>;
        } else {
          return null;
        }

        return HubSyncManifest.fromJson(data, qrPayload: qrPayload);
      }
    } catch (e) {
      debugPrint('[Esp32ClientService] Fetch manifest from $url failed: $e');
    }
    return null;
  }

  /// Downloads a single educational file from the ESP32 hub SD card (/download?file=...)
  /// and persists it to local device storage.
  Future<HubMaterialItem> downloadFile({
    required String ipAddress,
    required HubMaterialItem item,
    void Function(double progress)? onProgress,
  }) async {
    if (kIsWeb) {
      return item.copyWith(
        downloadStatus: HubDownloadStatus.notDownloaded,
        downloadProgress: 0.0,
      );
    }
    final cleanIp = ipAddress.trim().replaceAll(RegExp(r'^https?:\/\/'), '');
    final fileName = item.fileName ??
        (item.fileType == HubFileType.quiz
            ? '${item.id}.json'
            : item.fileType == HubFileType.pdf
                ? '${item.id}.pdf'
                : '${item.id}.txt');

    final downloadUrl = 'http://$cleanIp/download?file=$fileName';

    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final modulesDir = Directory('${docsDir.path}/modules');
      if (!await modulesDir.exists()) {
        await modulesDir.create(recursive: true);
      }

      final savePath = '${modulesDir.path}/$fileName';

      String effectiveSavePath = savePath;

      final response = await _dio.download(
        downloadUrl,
        savePath,
        onReceiveProgress: (received, total) {
          if (total > 0 && onProgress != null) {
            onProgress(received / total);
          }
        },
      );

      if (response.statusCode == 200) {
        // If downloaded file was stored as .gz, automatically decompress it for offline reading/viewing
        if (fileName.endsWith('.gz')) {
          try {
            final gzFile = File(savePath);
            if (await gzFile.exists()) {
              final gzBytes = await gzFile.readAsBytes();
              if (gzBytes.length > 2 && gzBytes[0] == 0x1F && gzBytes[1] == 0x8B) {
                final decompressedBytes = gzip.decode(gzBytes);
                final uncompressedPath = savePath.substring(0, savePath.length - 3);
                await File(uncompressedPath).writeAsBytes(decompressedBytes);
                try {
                  await gzFile.delete();
                } catch (_) {}
                effectiveSavePath = uncompressedPath;
              }
            }
          } catch (e) {
            debugPrint('[Esp32ClientService] Error decompressing downloaded .gz file: $e');
          }
        }

        String? content;
        if (effectiveSavePath.endsWith('.json') || effectiveSavePath.endsWith('.txt') || effectiveSavePath.endsWith('.html') || effectiveSavePath.endsWith('.htm')) {
          final file = File(effectiveSavePath);
          if (await file.exists()) {
            content = await file.readAsString();
          }
        }

        return item.copyWith(
          localPath: effectiveSavePath,
          downloadStatus: HubDownloadStatus.downloaded,
          downloadProgress: 1.0,
          savedAt: 'Synced ${DateTime.now().month}/${DateTime.now().day}/${DateTime.now().year}',
          content: content ?? item.content,
        );
      }
    } catch (e) {
      debugPrint('[Esp32ClientService] File download error ($fileName): $e');
    }

    // Graceful fallback if file is not on SD card but item has content from the hub manifest
    try {
      if (item.content != null && item.content!.isNotEmpty) {
        final docsDir = await getApplicationDocumentsDirectory();
        final modulesDir = Directory('${docsDir.path}/modules');
        if (!await modulesDir.exists()) {
          await modulesDir.create(recursive: true);
        }
        final fallbackPath = '${modulesDir.path}/$fileName';
        final file = File(fallbackPath);
        await file.writeAsString(item.content!);
        return item.copyWith(
          localPath: fallbackPath,
          downloadStatus: HubDownloadStatus.downloaded,
          downloadProgress: 1.0,
          savedAt: 'Synced ${DateTime.now().month}/${DateTime.now().day}/${DateTime.now().year}',
        );
      }
    } catch (fallbackError) {
      debugPrint('[Esp32ClientService] Fallback write error: $fallbackError');
    }

    // If download failed and there is no offline content, mark as not downloaded
    return item.copyWith(
      downloadStatus: HubDownloadStatus.notDownloaded,
      downloadProgress: 0.0,
    );
  }

  /// Compresses a file into GZIP format to optimize wireless transfer to ESP32
  Future<File?> compressFileForUpload(File sourceFile) async {
    if (kIsWeb) return null;
    try {
      final rawBytes = await sourceFile.readAsBytes();
      if (rawBytes.isEmpty) return null;

      final pathLower = sourceFile.path.toLowerCase();
      if (pathLower.endsWith('.gz') || pathLower.endsWith('.zip')) {
        return sourceFile;
      }

      final compressedBytes = gzip.encode(rawBytes);
      if (compressedBytes.length >= rawBytes.length) {
        return sourceFile;
      }

      final tempDir = await getTemporaryDirectory();
      final baseName = sourceFile.uri.pathSegments.last;
      final gzPath = '${tempDir.path}/$baseName.gz';
      final gzFile = File(gzPath);
      await gzFile.writeAsBytes(compressedBytes);
      return gzFile;
    } catch (e) {
      debugPrint('[Esp32ClientService] Error compressing file for upload: $e');
      return null;
    }
  }

  /// Checks status of physical ESP32 and MicroSD module via /api/ping
  Future<Esp32HubStatus> checkHubStatus(String ipAddress) async {
    final pingData = await ping(ipAddress);
    if (pingData != null) {
      final isSd = pingData['sd_ready'] == true;
      final cardMb = (pingData['card_size_mb'] as num?)?.toInt() ?? 0;
      final usedBytes = (pingData['used_bytes'] as num?)?.toInt() ?? 0;
      final clients = (pingData['clients'] as num?)?.toInt() ?? 0;
      final ssid = pingData['ssid'] as String? ?? 'AIRAMP-HUB-01';
      final pass = pingData['password'] as String? ?? 'aira1234';
      final cleanIp = ipAddress.trim().replaceAll(RegExp(r'^https?:\/\/'), '');

      return Esp32HubStatus(
        isDevKitConnected: true,
        isSdCardDetected: isSd,
        sdCardStatusText: isSd
            ? (cardMb > 0 ? '$cardMb MB Ready' : 'Mounted & Ready')
            : 'No SD Card Mounted',
        ipAddress: cleanIp,
        ssid: ssid,
        password: pass,
        totalStorageBytes: cardMb * 1024 * 1024,
        usedStorageBytes: usedBytes,
        connectedClients: clients,
      );
    }
    return Esp32HubStatus(
      isDevKitConnected: false,
      isSdCardDetected: false,
      sdCardStatusText: 'Offline / Not Connected',
      ipAddress: ipAddress,
    );
  }

  /// Uploads a file (PDF, quiz, document) to the ESP32 Hub MicroSD card (/upload)
  Future<bool> uploadFileToHub({
    required String ipAddress,
    required String filePath,
    required String fileName,
    void Function(double progress)? onProgress,
  }) async {
    if (kIsWeb) return false;
    final cleanIp = ipAddress.trim().replaceAll(RegExp(r'^https?:\/\/'), '');
    final url = 'http://$cleanIp/upload';

    try {
      final formData = FormData.fromMap({
        'data': await MultipartFile.fromFile(
          filePath,
          filename: fileName,
        ),
      });

      final response = await _dio.post(
        url,
        data: formData,
        options: Options(
          headers: {
            'Accept': 'application/json',
          },
          sendTimeout: const Duration(seconds: 45),
        ),
        onSendProgress: (sent, total) {
          if (total > 0 && onProgress != null) {
            onProgress(sent / total);
          }
        },
      );

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[Esp32ClientService] Upload to $url failed: $e');
      return false;
    }
  }

  /// Uploads or updates the manifest.json on the ESP32 MicroSD card (/api/manifest)
  Future<bool> uploadManifest({
    required String ipAddress,
    required HubSyncManifest manifest,
  }) async {
    final cleanIp = ipAddress.trim().replaceAll(RegExp(r'^https?:\/\/'), '');
    final url = 'http://$cleanIp/api/manifest';

    try {
      final jsonPayload = jsonEncode(manifest.toJson());
      final response = await _dio.post(
        url,
        data: jsonPayload,
        options: Options(
          headers: {
            'Content-Type': 'application/json',
          },
        ),
      );

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[Esp32ClientService] Upload manifest to $url failed: $e');
      return false;
    }
  }

  /// Deletes a file from the ESP32 MicroSD card (/api/delete?file=...)
  Future<bool> deleteFileFromHub({
    required String ipAddress,
    required String fileName,
  }) async {
    final cleanIp = ipAddress.trim().replaceAll(RegExp(r'^https?:\/\/'), '');
    final url = 'http://$cleanIp/api/delete?file=$fileName';

    try {
      final response = await _dio.post(
        url,
        options: Options(
          headers: {'Accept': 'application/json'},
          sendTimeout: const Duration(seconds: 10),
        ),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[Esp32ClientService] Delete $fileName from $url failed: $e');
      return false;
    }
  }
}
