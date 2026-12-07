import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../data/models.dart';
import '../logic/day_utils.dart';

/// Export/Backup als CSV und Wiederherstellung.
class CsvService {
  static const header =
      'id;zeitpunkt_iso;spritz_tag;nachgetragen;breitengrad;laengengrad;ort';

  static String encode(List<Drink> drinks) {
    final b = StringBuffer()..writeln(header);
    for (final d in drinks) {
      final place = (d.place ?? '').replaceAll(';', ',').replaceAll('\n', ' ');
      b.writeln([
        d.id,
        d.drunkAt.toIso8601String(),
        d.day.key,
        d.backfilled ? 1 : 0,
        d.lat?.toStringAsFixed(6) ?? '',
        d.lon?.toStringAsFixed(6) ?? '',
        place,
      ].join(';'));
    }
    return b.toString();
  }

  static List<Drink> decode(String csv, int boundaryHour) {
    final out = <Drink>[];
    final lines = csv.split(RegExp(r'\r?\n'));
    for (final line in lines.skip(1)) {
      if (line.trim().isEmpty) continue;
      final f = line.split(';');
      if (f.length < 2) continue;
      final at = DateTime.tryParse(f[1]);
      if (at == null) continue;
      final local = at.toLocal();
      out.add(Drink(
        id: f[0].trim().isEmpty ? const Uuid().v4() : f[0].trim(),
        drunkAt: local,
        day: f.length > 2 && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(f[2])
            ? Day.parse(f[2])
            : spritzDayOf(local, boundaryHour),
        createdAt: DateTime.now(),
        backfilled: f.length > 3 && f[3] == '1',
        lat: f.length > 4 ? double.tryParse(f[4]) : null,
        lon: f.length > 5 ? double.tryParse(f[5]) : null,
        place: f.length > 6 && f[6].trim().isNotEmpty ? f[6].trim() : null,
        syncState: SyncState.pending,
      ));
    }
    return out;
  }

  static Future<void> share(List<Drink> drinks) async {
    final dir = await getTemporaryDirectory();
    final now = DateTime.now();
    final file = File(
        '${dir.path}/spritzino-backup-${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.csv');
    await file.writeAsString(encode(drinks));
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'text/csv')],
      subject: 'Spritzino Backup',
    ));
  }

  static Future<String?> pick() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'txt'],
    );
    if (files.isEmpty) return null;
    return files.first.xFile.readAsString();
  }
}
