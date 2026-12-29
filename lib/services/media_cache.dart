import 'dart:async';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

/// Only derived files created by this app. Never walk picker or user folders.
class MediaCache {
  static final _cover = RegExp(r'^cover_[0-9a-z]+\.img$');
  static final _export = RegExp(r'^life_companion_[0-9]{13}\.png$');
  static const limit = 24 * 1024 * 1024;

  static Future<int> trim({bool clear = false, Directory? directory,
      int budget = limit}) async {
    final dir = directory ?? await getTemporaryDirectory();
    final covers = <(File, FileStat)>[];
    final expiry = DateTime.now().subtract(const Duration(days: 1));
    int removed = 0;
    await for (final entry in dir.list(followLinks: false)) {
      if (entry is! File) continue;
      final name = path.basename(entry.path);
      if (!_cover.hasMatch(name) && !_export.hasMatch(name)) continue;
      final stat = await entry.stat();
      if (stat.type != FileSystemEntityType.file) continue;
      if (_cover.hasMatch(name)) {
        covers.add((entry, stat));
      } else if (stat.modified.isBefore(expiry)) {
        removed += await _remove(entry, stat);
      }
    }
    covers.sort((a, b) => b.$2.modified.compareTo(a.$2.modified));
    int kept = 0;
    for (final item in covers) {
      if (clear || kept + item.$2.size > budget) {
        removed += await _remove(item.$1, item.$2);
      } else {
        kept += item.$2.size;
      }
    }
    return removed;
  }

  static Future<int> _remove(File file, FileStat stat) async {
    try {
      await file.delete();
      return stat.size;
    } on FileSystemException {
      return 0;
    }
  }

  static Timer? _pending;

  static void maintain() {
    _pending?.cancel();
    _pending = Timer(const Duration(seconds: 2), _prune);
  }

  static Future<void> _prune() async {
    try {
      await trim();
    } on FileSystemException {
      // Android may reclaim temporary files during a scan.
    }
  }
}
