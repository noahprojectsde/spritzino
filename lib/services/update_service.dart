import 'dart:convert';
import 'dart:io';

import 'native_bridge.dart';

/// Eine auf GitHub veröffentlichte, neuere App-Version.
class AppUpdate {
  const AppUpdate(
      {required this.version,
      required this.current,
      required this.downloadUrl,
      required this.pageUrl,
      required this.notes});
  final String version;
  final String current;

  /// Direkter Link auf die APK (oder die Release-Seite, falls keine APK dranhängt)
  final String downloadUrl;
  final String pageUrl;
  final String notes;
}

/// Prüft über die GitHub-API, ob es ein neueres Release gibt.
/// Die App wird außerhalb eines Stores verteilt, deshalb gibt es keine
/// automatischen Updates – stattdessen bietet die App den Download an.
class UpdateService {
  static const repo = 'noahprojectsde/spritzino';
  static const releasesPage = 'https://github.com/$repo/releases/latest';

  /// Liefert das Update oder null (aktuell, offline oder Fehler).
  static Future<AppUpdate?> check() async {
    final current = await NativeBridge.appVersion();
    if (current == null) return null;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(
          Uri.parse('https://api.github.com/repos/$repo/releases/latest'));
      req.headers
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'Spritzino-App');
      final res = await req.close().timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;
      final latest = (json['tag_name'] as String? ?? '').replaceFirst('v', '');
      if (!isNewer(latest, current)) return null;
      final assets = (json['assets'] as List? ?? []).cast<Map<String, dynamic>>();
      final apk = assets
          .where((a) => (a['name'] as String? ?? '').endsWith('.apk'))
          .map((a) => a['browser_download_url'] as String?)
          .firstWhere((u) => u != null, orElse: () => null);
      final page = json['html_url'] as String? ?? releasesPage;
      return AppUpdate(
        version: latest,
        current: current,
        downloadUrl: apk ?? page,
        pageUrl: page,
        notes: json['body'] as String? ?? '',
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Vergleicht Versionen wie „1.2.10“ und „1.2.9“ zahlenweise.
  static bool isNewer(String latest, String current) {
    List<int> parts(String v) => v
        .split('+')
        .first
        .split('.')
        .map((p) => int.tryParse(p.trim()) ?? 0)
        .toList();
    final a = parts(latest), b = parts(current);
    if (latest.isEmpty) return false;
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }
}
