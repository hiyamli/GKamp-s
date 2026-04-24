import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

import '../models/mock_models.dart';
import '../supabase/supabase_service.dart';
import 'media_settings_service.dart';

enum MediaAttachmentType { image, video, audio, document, other }

enum GalleryExportResult {
  saved,
  alreadySaved,
  permissionDenied,
  unsupported,
  failed,
}

class MediaCacheService {
  static final Map<String, Future<File>> _inflight = <String, Future<File>>{};
  static final Map<String, Future<GalleryExportResult>> _exportInflight =
      <String, Future<GalleryExportResult>>{};

  static Future<Directory> _cacheRoot() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/chat_media_cache');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<File?> localFileIfExists(String attachmentRef) async {
    final ext = _fileExtension(attachmentRef);
    final file = await _fileFor(attachmentRef, ext);
    if (await file.exists()) return file;
    return null;
  }

  static Future<File> ensureLocal(
    String attachmentRef, {
    bool exportIfNeeded = true,
  }) async {
    final ext = _fileExtension(attachmentRef);
    final target = await _fileFor(attachmentRef, ext);
    if (await target.exists()) {
      if (exportIfNeeded) {
        await _maybeExportToGallery(attachmentRef, target);
      }
      return target;
    }

    final inFlight = _inflight[attachmentRef];
    if (inFlight != null) return inFlight;

    final future = _downloadAndStore(
      attachmentRef: attachmentRef,
      target: target,
      exportIfNeeded: exportIfNeeded,
    );
    _inflight[attachmentRef] = future;
    try {
      return await future;
    } finally {
      _inflight.remove(attachmentRef);
    }
  }

  static Future<GalleryExportResult> exportToGallery(
    String attachmentRef, {
    MediaAttachmentType? preferredType,
    bool allowDuplicates = true,
  }) async {
    final type = _resolveExportType(
      attachmentRef,
      preferredType: preferredType,
    );
    if (type != MediaAttachmentType.image &&
        type != MediaAttachmentType.video) {
      return GalleryExportResult.unsupported;
    }
    final file = await ensureLocal(attachmentRef, exportIfNeeded: false);
    return _exportLocalToGallery(
      attachmentRef,
      file,
      fallbackType: preferredType,
      allowDuplicates: allowDuplicates,
    );
  }

  static Future<void> prefetchAttachments(
    List<ChatMessage> messages, {
    int maxCount = 10,
  }) async {
    final shouldDownload = await MediaSettingsService.shouldAutoDownloadNow();
    if (!shouldDownload) return;

    final refs = <String>[];
    final seen = <String>{};
    for (final message in messages.reversed) {
      final ref = message.attachment;
      if (ref == null || ref.trim().isEmpty) continue;
      if (!seen.add(ref)) continue;
      refs.add(ref);
      if (refs.length >= maxCount) break;
    }

    for (final ref in refs) {
      unawaited(ensureLocal(ref));
    }
  }

  static MediaAttachmentType typeOf(String attachmentRef) {
    final ext = _fileExtension(attachmentRef);
    if (_imageExts.contains(ext)) return MediaAttachmentType.image;
    if (_videoExts.contains(ext)) return MediaAttachmentType.video;
    if (_audioExts.contains(ext)) return MediaAttachmentType.audio;
    if (_docExts.contains(ext)) return MediaAttachmentType.document;
    return MediaAttachmentType.other;
  }

  static Future<File> _downloadAndStore({
    required String attachmentRef,
    required File target,
    required bool exportIfNeeded,
  }) async {
    final bytes = await _downloadBytes(attachmentRef);
    await target.parent.create(recursive: true);
    await target.writeAsBytes(bytes, flush: true);
    if (exportIfNeeded) {
      await _maybeExportToGallery(attachmentRef, target);
    }
    return target;
  }

  static Future<Uint8List> _downloadBytes(String attachmentRef) async {
    final bucketPath = _parseBucketPath(attachmentRef);
    if (bucketPath != null) {
      return SupabaseService.client.storage
          .from(bucketPath.bucket)
          .download(bucketPath.path);
    }

    final uri = Uri.parse(attachmentRef);
    final http = HttpClient();
    try {
      final request = await http.getUrl(uri);
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Medya indirilemedi (${response.statusCode}).');
      }
      final bytesBuilder = BytesBuilder(copy: false);
      await for (final chunk in response) {
        bytesBuilder.add(chunk);
      }
      return bytesBuilder.takeBytes();
    } finally {
      http.close(force: true);
    }
  }

  static Future<File> _fileFor(String attachmentRef, String ext) async {
    final root = await _cacheRoot();
    final digest = sha1.convert(utf8.encode(attachmentRef)).toString();
    return File('${root.path}/$digest$ext');
  }

  static String _fileExtension(String attachmentRef) {
    final bucketPath = _parseBucketPath(attachmentRef);
    final source = bucketPath?.path ?? attachmentRef;
    final clean = source.split('?').first;
    final dotIndex = clean.lastIndexOf('.');
    if (dotIndex <= 0 || dotIndex == clean.length - 1) return '.bin';
    final ext = clean.substring(dotIndex).toLowerCase();
    if (ext.length > 8) return '.bin';
    return ext;
  }

  static _BucketPath? _parseBucketPath(String raw) {
    final index = raw.indexOf(':');
    if (index <= 0) return null;
    final bucket = raw.substring(0, index);
    final path = raw.substring(index + 1);
    if (bucket.contains('/') || bucket.contains('.')) return null;
    if (path.isEmpty) return null;
    return _BucketPath(bucket: bucket, path: path);
  }

  static Future<void> _maybeExportToGallery(
    String attachmentRef,
    File localFile,
  ) async {
    final settings = await MediaSettingsService.load();
    if (!settings.savePhotosVideosToGallery) return;
    if (await MediaSettingsService.isExported(attachmentRef)) return;

    final type = typeOf(attachmentRef);
    if (type != MediaAttachmentType.image &&
        type != MediaAttachmentType.video) {
      return;
    }

    await _exportLocalToGallery(attachmentRef, localFile);
  }

  static Future<GalleryExportResult> _exportLocalToGallery(
    String attachmentRef,
    File localFile, {
    MediaAttachmentType? fallbackType,
    bool allowDuplicates = false,
  }
  ) async {
    final type = _resolveExportType(attachmentRef, preferredType: fallbackType);
    if (type != MediaAttachmentType.image &&
        type != MediaAttachmentType.video) {
      return GalleryExportResult.unsupported;
    }
    if (!allowDuplicates && await MediaSettingsService.isExported(attachmentRef)) {
      return GalleryExportResult.alreadySaved;
    }

    final running = _exportInflight[attachmentRef];
    if (running != null) return running;

    final future = _performGalleryExport(
      attachmentRef,
      localFile,
      type,
      allowDuplicates: allowDuplicates,
    );
    _exportInflight[attachmentRef] = future;
    try {
      return await future;
    } finally {
      _exportInflight.remove(attachmentRef);
    }
  }

  static Future<GalleryExportResult> _performGalleryExport(
    String attachmentRef,
    File localFile,
    MediaAttachmentType type,
    {
    bool allowDuplicates = false,
  }
  ) async {
    if (!allowDuplicates && await MediaSettingsService.isExported(attachmentRef)) {
      return GalleryExportResult.alreadySaved;
    }

    try {
      final hasAccess = await Gal.hasAccess();
      if (!hasAccess) {
        final granted = await Gal.requestAccess();
        if (!granted) return GalleryExportResult.permissionDenied;
      }
      if (type == MediaAttachmentType.image) {
        await Gal.putImage(localFile.path);
      } else {
        await Gal.putVideo(localFile.path);
      }
      await MediaSettingsService.markExported(attachmentRef);
      return GalleryExportResult.saved;
    } catch (_) {
      return GalleryExportResult.failed;
    }
  }

  static MediaAttachmentType _resolveExportType(
    String attachmentRef, {
    MediaAttachmentType? preferredType,
  }) {
    final detected = typeOf(attachmentRef);
    if (detected == MediaAttachmentType.image ||
        detected == MediaAttachmentType.video) {
      return detected;
    }
    if (preferredType == MediaAttachmentType.image ||
        preferredType == MediaAttachmentType.video) {
      return preferredType!;
    }
    return detected;
  }

  static const Set<String> _imageExts = <String>{
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.heic',
    '.heif',
    '.gif',
  };
  static const Set<String> _videoExts = <String>{
    '.mp4',
    '.mov',
    '.mkv',
    '.webm',
    '.avi',
    '.m4v',
  };
  static const Set<String> _audioExts = <String>{
    '.mp3',
    '.m4a',
    '.aac',
    '.wav',
    '.ogg',
    '.flac',
  };
  static const Set<String> _docExts = <String>{
    '.pdf',
    '.doc',
    '.docx',
    '.ppt',
    '.pptx',
    '.xls',
    '.xlsx',
    '.txt',
    '.zip',
    '.rar',
  };
}

class _BucketPath {
  const _BucketPath({required this.bucket, required this.path});

  final String bucket;
  final String path;
}
