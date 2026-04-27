import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MediaSettings {
  const MediaSettings({
    required this.autoDownloadMedia,
    required this.wifiOnlyDownloads,
    required this.savePhotosVideosToGallery,
  });

  final bool autoDownloadMedia;
  final bool wifiOnlyDownloads;
  final bool savePhotosVideosToGallery;
}

class MediaSettingsService {
  static const String _kAutoDownloadMedia = 'media.auto_download';
  static const String _kWifiOnlyDownloads = 'media.wifi_only';
  static const String _kSaveToGallery = 'media.save_to_gallery';
  static const String _kExportedIds = 'media.exported_ids';

  static Future<MediaSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return MediaSettings(
      autoDownloadMedia: prefs.getBool(_kAutoDownloadMedia) ?? true,
      wifiOnlyDownloads: prefs.getBool(_kWifiOnlyDownloads) ?? true,
      savePhotosVideosToGallery: prefs.getBool(_kSaveToGallery) ?? false,
    );
  }

  static Future<void> setAutoDownloadMedia(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAutoDownloadMedia, value);
  }

  static Future<void> setWifiOnlyDownloads(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kWifiOnlyDownloads, value);
  }

  static Future<void> setSavePhotosVideosToGallery(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSaveToGallery, value);
  }

  static Future<bool> shouldAutoDownloadNow() async {
    final settings = await load();
    if (!settings.autoDownloadMedia) return false;
    if (!settings.wifiOnlyDownloads) return true;

    final result = await Connectivity().checkConnectivity();
    return result.contains(ConnectivityResult.wifi) ||
        result.contains(ConnectivityResult.ethernet);
  }

  static Future<bool> isExported(String attachmentRef) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_kExportedIds) ?? const <String>[];
    return list.contains(attachmentRef);
  }

  static Future<void> markExported(String attachmentRef) async {
    final prefs = await SharedPreferences.getInstance();
    final list = Set<String>.from(
      prefs.getStringList(_kExportedIds) ?? const <String>[],
    );
    list.add(attachmentRef);
    if (list.length > 4000) {
      final trimmed = list.toList(growable: false).sublist(list.length - 3000);
      await prefs.setStringList(_kExportedIds, trimmed);
      return;
    }
    await prefs.setStringList(_kExportedIds, list.toList(growable: false));
  }
}
