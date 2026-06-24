import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

/// 表单草稿持久化服务
/// 使用同步文件写入，确保即使 App 被系统强杀也能保留数据
class DraftService {
  DraftService._();

  static String? _dirPath;

  /// 在 main() 中调用，提前初始化路径（避免首次保存时的延迟）
  static Future<void> init() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      _dirPath = dir.path;
    } catch (_) {}
  }

  static Future<String> _ensureDir() async {
    if (_dirPath != null) return _dirPath!;
    final dir = await getApplicationDocumentsDirectory();
    _dirPath = dir.path;
    return _dirPath!;
  }

  /// 同步保存草稿到文件（写完立即 flush，进程被杀也不丢失）
  static void save(String key, Map<String, String> data) {
    if (_dirPath == null) {
      // 路径尚未初始化，异步初始化后再同步写
      _ensureDir().then((dir) {
        _writeSync('$dir/draft_$key.json', data);
      });
      return;
    }
    _writeSync('$_dirPath/draft_$key.json', data);
  }

  static void _writeSync(String path, Map<String, String> data) {
    try {
      final file = File(path);
      // 确保目录存在（首次运行时 app_flutter 目录可能不存在）
      file.parent.createSync(recursive: true);
      // writeAsStringSync + flush: true 确保内核把数据写入文件系统
      file.writeAsStringSync(jsonEncode(data), flush: true);
    } catch (e) {
      debugPrint('DraftService.save error: $e');
    }
  }

  /// 加载草稿，若无草稿或全部为空则返回 null
  /// [requiredKeys]：若提供，则至少其中一个 key 的值非空才返回草稿（避免只有默认值时显示恢复提示）
  static Future<Map<String, String>?> load(String key, {List<String>? requiredKeys}) async {
    try {
      final dir = await _ensureDir();
      final file = File('$dir/draft_$key.json');
      if (!file.existsSync()) return null;
      final raw = file.readAsStringSync();
      if (raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final result = map.map((k, v) => MapEntry(k, v.toString()));
      if (result.values.every((v) => v.isEmpty)) return null;
      // 若指定了必须有内容的 key，则检查至少一个非空
      if (requiredKeys != null && requiredKeys.isNotEmpty) {
        final hasContent = requiredKeys.any((k) => (result[k] ?? '').trim().isNotEmpty);
        if (!hasContent) return null;
      }
      return result;
    } catch (_) {
      return null;
    }
  }

  /// 清除草稿（保存成功后调用）
  static Future<void> clear(String key) async {
    try {
      final dir = await _ensureDir();
      final file = File('$dir/draft_$key.json');
      if (file.existsSync()) file.deleteSync();
    } catch (e) {
      debugPrint('DraftService.clear error: $e');
    }
  }

  /// 草稿恢复提示条
  static Widget banner(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? Colors.blue.shade900.withOpacity(0.5) : Colors.blue.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.blue.shade300),
      ),
      child: Row(children: [
        Icon(Icons.restore, size: 14, color: Colors.blue.shade600),
        const SizedBox(width: 6),
        Text('已恢复上次未完成的内容',
            style: TextStyle(fontSize: 12, color: Colors.blue.shade700)),
      ]),
    );
  }
}
