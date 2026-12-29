import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_companion_app/services/media_cache.dart';

void main() {
  test('按预算保留新封面，保护用户文件与近期导出', () async {
    final dir = await Directory.systemTemp.createTemp('life-cache-');
    addTearDown(() async { await dir.delete(recursive: true); });
    Future<File> write(String name, {bool old = false}) async {
      final file = await File('${dir.path}/$name').writeAsString('1234');
      if (old) await file.setLastModified(DateTime.now().subtract(const Duration(days: 2)));
      return file;
    }

    final photo = await write('photo.jpg', old: true);
    final db = await write('life_companion.db', old: true);
    final newest = await write('cover_new.img');
    final older = await write('cover_old.img', old: true);
    final share = await write('life_companion_1700000000000.png');
    final expired = await write('life_companion_1600000000000.png', old: true);
    expect(await MediaCache.trim(directory: dir, budget: 4), 8);
    expect(await older.exists(), isFalse);
    expect(await expired.exists(), isFalse);
    expect(await newest.exists(), isTrue);
    expect(await MediaCache.trim(directory: dir, clear: true), 4);
    for (final file in [photo, db, share]) {
      expect(await file.exists(), isTrue);
    }
  });
}
