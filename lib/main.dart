import 'services/media_cache.dart';
import 'widgets/companion_theme.dart';
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/db_provider.dart';
import 'pages/goals_page.dart';
import 'pages/today_page.dart';
import 'pages/hobby_page.dart';
import 'pages/mood_page.dart';
import 'pages/schedule_page.dart';
import 'pages/workout_page.dart';
import 'pages/entertainment_page.dart';
import 'pages/finance_page.dart';
import 'pages/stats_page.dart';
import 'pages/profile_page.dart';
import 'pages/body_page.dart';
import 'pages/relationship_page.dart';
import 'pages/inspiration_page.dart';
import 'pages/gratitude_page.dart';
import 'pages/milestone_page.dart';
import 'services/notification_service.dart';

import 'services/user_profile_service.dart';
import 'services/privacy_service.dart';
import 'services/app_settings_service.dart';
import 'widgets/app_lock_guard.dart';
import 'widgets/privacy_consent_dialog.dart';

/// 全局多选取消回调，子页面进入多选时注册，退出时置 null
VoidCallback? globalCancelMultiSelect;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 限制内存图片缓存：最多50张 / 50MB
  PaintingBinding.instance.imageCache.maximumSize = 50;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 50 << 20;
  await initNotificationPlugin();
  runApp(const AppLockGuard(child: MyApp()));
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  String _theme = 'system';
  double _fontScale = 1.0;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final theme = await UserProfileService.getTheme();
    final scale = await AppSettingsService.getFontScale();
    if (mounted) setState(() { _theme = theme; _fontScale = scale; });
  }

  ThemeMode get _themeMode {
    switch (_theme) {
      case 'light': return ThemeMode.light;
      case 'dark': return ThemeMode.dark;
      default: return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Life Companion',
      theme: companionTheme(Brightness.light),
      darkTheme: companionTheme(Brightness.dark),
      themeMode: _themeMode,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(_fontScale),
          ),
          child: child!,
        );
      },
      home: HomeScreen(onSettingsChanged: _loadSettings),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('zh', 'CN'),
        Locale('en', 'US'),
      ],
    );
  }
}

class HomeScreen extends StatefulWidget {
  final VoidCallback? onSettingsChanged;
  const HomeScreen({super.key, this.onSettingsChanged});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int _selectedIndex;
  String _userName = '用户';
  String? _avatarPath;
  List<int> _bottomNavModules = [_today, 3, 2, 5, 0]; // 默认底部导航模块
  bool _vacationMode = false;
  int _settingsRevision = 0;

  static const _navPrefsKey = 'bottom_nav_modules';

  static const _today = 13;
  static const _modules = <_ModuleInfo>[
    _ModuleInfo('目标', Icons.flag, GoalsPage()),
    _ModuleInfo('爱好', Icons.palette, HobbyPage()),
    _ModuleInfo('心情', Icons.mood, MoodPage()),
    _ModuleInfo('日程', Icons.calendar_today, SchedulePage()),
    _ModuleInfo('记账', Icons.account_balance_wallet, FinancePage()),
    _ModuleInfo('运动', Icons.self_improvement, WorkoutPage()),
    _ModuleInfo('娱乐', Icons.movie_filter, EntertainmentPage()),
    _ModuleInfo('身体', Icons.nightlight_round, BodyPage()),
    _ModuleInfo('人际', Icons.people_outline, RelationshipPage()),
    _ModuleInfo('灵感', Icons.lightbulb_outline, InspirationPage()),
    _ModuleInfo('感恩', Icons.wb_sunny_outlined, GratitudePage()),
    _ModuleInfo('里程碑', Icons.timeline, MilestonePage()),
    _ModuleInfo('统计', Icons.bar_chart, StatsPage()),
    _ModuleInfo('今天', Icons.wb_sunny_outlined, TodayPage()),
  ];

  @override
  void initState() {
    super.initState();
    _selectedIndex = _bottomNavModules.first;
    _loadProfile();
    _loadNavConfig();
    MediaCache.maintain();
    _loadVacation();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final first = await PrivacyService.isFirstLaunch();
      if (first && mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => PrivacyConsentDialog(onAccepted: () {}),
        );
      }
    });
  }

  Future<void> _loadNavConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_navPrefsKey);
    if (json != null) {
      try {
        final list = (jsonDecode(json) as List).cast<int>();
        if (list.length >= 3 && list.length <= 5 &&
            list.every((i) => i >= 0 && i < _modules.length)) {
          if (mounted) setState(() {
            _bottomNavModules = list;
          });
        }
      } catch (_) {}
    }
  }

  Future<void> _saveNavConfig() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_navPrefsKey, jsonEncode(_bottomNavModules));
  }

  Future<void> _loadProfile() async {
    final name = await UserProfileService.getName();
    final avatar = await UserProfileService.getAvatarPath();
    if (mounted) setState(() { _userName = name; _avatarPath = avatar; });
  }

  Future<void> _loadVacation() async {
    final v = await AppSettingsService.isVacationMode();
    if (mounted) setState(() => _vacationMode = v);
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _showNavSettingsDialog() {
    final selected = List<int>.from(_bottomNavModules);
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          return AlertDialog(
            title: const Text('自定义导航栏'),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('选择 3~5 个模块显示在底部导航栏',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                  const SizedBox(height: 8),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _modules.length,
                      itemBuilder: (_, i) {
                        final m = _modules[i];
                        final checked = selected.contains(i);
                        return CheckboxListTile(
                          value: checked,
                          title: Row(children: [
                            Icon(m.icon, size: 20, color: checked ? Theme.of(context).colorScheme.primary : Colors.grey),
                            const SizedBox(width: 8),
                            Text(m.label),
                          ]),
                          dense: true,
                          onChanged: (v) {
                            setDlgState(() {
                              if (v == true && !checked && selected.length < 5) {
                                selected.add(i);
                              } else if (v == false && checked && selected.length > 3) {
                                selected.remove(i);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('已选 ${selected.length}/5',
                        style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () {
                  selected.sort();
                  setState(() => _bottomNavModules = selected);
                  _saveNavConfig();
                  Navigator.pop(ctx);
                },
                child: const Text('确定'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 临时显示未固定的页面，保留用户保存的导航顺序。
    final visible = [..._bottomNavModules];
    if (!visible.contains(_selectedIndex)) {
      if (visible.length == 5) visible.removeLast();
      visible.add(_selectedIndex);
    }
    final size = MediaQuery.of(context).size;
    // 宽度 ≥ 600 视为平板；横屏时启用侧边导航
    final isTablet = size.width >= 600;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final useNavRail = isTablet && isLandscape;
    // 宽度 ≥ 840 时展开导航轨道（显示文字）
    final railExtended = size.width >= 840;

    // ── 页面主体 ──
    final pageBody = _vacationMode
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.spa, size: 64, color: Colors.teal),
                  const SizedBox(height: 16),
                  const Text('好好休息',
                      style:
                          TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('我在这里等你回来 🌿',
                      style: TextStyle(
                          fontSize: 14, color: Colors.grey.shade500)),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.exit_to_app),
                    label: const Text('关闭休假模式'),
                    onPressed: () async {
                      await AppSettingsService.setVacationMode(false);
                      await AppSettingsService.resetZeroPressure();
                      _loadVacation();
                    },
                  ),
                ],
              ),
            ),
          )
        : _selectedIndex == _today
            ? TodayPage(onOpen: _onItemTapped, settingsRevision: _settingsRevision)
            : _modules[_selectedIndex].page;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && globalCancelMultiSelect != null) {
          globalCancelMultiSelect!();
        } else if (!didPop && _selectedIndex != _today) {
          _onItemTapped(_today);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_modules[_selectedIndex].label),
          actions: [
            if (_selectedIndex != _today)
              IconButton(
                tooltip: '回到今天',
                onPressed: () => _onItemTapped(_today),
                icon: const Icon(Icons.home_outlined),
              ),
            GestureDetector(
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfilePage()),
                );
                _loadProfile();
                _loadVacation();
                if (mounted) setState(() => _settingsRevision++);
                widget.onSettingsChanged?.call();
              },
              child: Padding(
                padding: const EdgeInsets.only(right: 14),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  backgroundImage: _avatarPath != null
                      ? FileImage(File(_avatarPath!))
                      : null,
                  child: _avatarPath == null
                      ? Text(
                          _userName.isNotEmpty
                              ? _userName.characters.first.toUpperCase()
                              : 'U',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13),
                        )
                      : null,
                ),
              ),
            ),
          ],
        ),
        drawer: Drawer(
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Row(children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      backgroundImage: _avatarPath != null
                          ? FileImage(File(_avatarPath!))
                          : null,
                      child: _avatarPath == null
                          ? Text(
                              _userName.isNotEmpty
                                  ? _userName.characters.first.toUpperCase()
                                  : 'U',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold))
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(_userName, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
                  ]),
                ),
                const Divider(),
                Expanded(
                  child: _ModuleDirectory(selected: _selectedIndex, onOpen: _onItemTapped),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.dashboard_customize_outlined,
                      color: Theme.of(context)
                          .textTheme
                          .bodyLarge
                          ?.color
                          ?.withOpacity(0.5)),
                  title: const Text('自定义导航栏'),
                  dense: true,
                  onTap: () {
                    Navigator.pop(context);
                    _showNavSettingsDialog();
                  },
                ),
                ListTile(
                  leading: Icon(Icons.cleaning_services_outlined,
                      color: Theme.of(context)
                          .textTheme
                          .bodyLarge
                          ?.color
                          ?.withOpacity(0.5)),
                  title: const Text('清理图片缓存'),
                  subtitle: const Text('保留原图、记录和最近一天的分享图'),
                  dense: true,
                  onTap: () async {
                    Navigator.pop(context);
                    PaintingBinding.instance.imageCache.clear();
                    PaintingBinding.instance.imageCache.clearLiveImages();
                    try {
                      final bytes = await MediaCache.trim(clear: true);
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('已清理图片缓存，释放 ${(bytes / 1048576).toStringAsFixed(2)} MB')),
                      );
                    } catch (_) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('已清理内存，磁盘缓存暂时无法读取')),
                      );
                    }
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
        // ── 平板横屏：侧边导航 + 内容区；手机 / 竖屏：正常内容 ──
        body: useNavRail
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: visible.indexOf(_selectedIndex),
                    onDestinationSelected: (i) =>
                        _onItemTapped(visible[i]),
                    extended: railExtended,
                    labelType: railExtended
                        ? NavigationRailLabelType.none
                        : NavigationRailLabelType.all,
                    leading: const SizedBox(height: 4),
                    destinations: visible.map((i) {
                      final m = _modules[i];
                      return NavigationRailDestination(
                        icon: Icon(m.icon),
                        label: Text(m.label),
                      );
                    }).toList(),
                  ),
                  const VerticalDivider(thickness: 1, width: 1),
                  Expanded(child: pageBody),
                ],
              )
            : pageBody,
        // ── 平板横屏不显示底部导航栏 ──
        bottomNavigationBar: useNavRail
            ? null
            : NavigationBar(
                destinations: [
                  for (final id in visible)
                    NavigationDestination(
                      icon: Icon(_modules[id].icon), label: _modules[id].label,
                    ),
                ],
                selectedIndex: visible.indexOf(_selectedIndex),
                onDestinationSelected: (i) => _onItemTapped(visible[i]),
              ),
      ),
    );
  }
}

class _ModuleInfo {
  final String label;
  final IconData icon;
  final Widget page;
  const _ModuleInfo(this.label, this.icon, this.page);
}


class _ModuleDirectory extends StatefulWidget {
  const _ModuleDirectory({required this.selected, required this.onOpen});
  final int selected;
  final ValueChanged<int> onOpen;

  @override
  State<_ModuleDirectory> createState() => _ModuleDirectoryState();
}

class _ModuleDirectoryState extends State<_ModuleDirectory> {
  String query = '';
  static const groups = {
    '日常安排': [13, 3, 0, 4],
    '身心照顾': [2, 5, 7, 10],
    '兴趣与关系': [1, 6, 8],
    '记录与回顾': [9, 11, 12],
  };
  static const keywords = [
    '专注 计划 任务', '作品 兴趣', '情绪 感受', '提醒 待办', '预算 收支 账单',
    '跑步 散步 健身', '电影 音乐 读书', '睡眠 饮食 健康', '联系人 朋友',
    '随想 笔记', '小确幸', '纪念日', '图表 数据', '首页 七天 回顾',
  ];

  @override
  Widget build(BuildContext context) {
    const modules = _HomeScreenState._modules;
    final matches = <int>{
      for (var i = 0; i < modules.length; i++)
        if ('${modules[i].label} ${keywords[i]}'.contains(query)) i,
    };
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        TextField(
          decoration: const InputDecoration(
            hintText: '找功能，如跑步、睡眠', prefixIcon: Icon(Icons.search),
          ),
          onChanged: (s) => setState(() => query = s.trim()),
        ),
        if (matches.isEmpty)
          const Padding(padding: EdgeInsets.all(18), child: Text('试试更短的关键词')),
        for (final group in groups.entries)
          if (group.value.any(matches.contains)) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 18, 12, 6),
              child: Text(group.key, style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              )),
            ),
            for (final id in group.value.where(matches.contains))
              ListTile(
                selected: widget.selected == id,
                leading: Icon(modules[id].icon),
                title: Text(modules[id].label),
                onTap: () {
                  Navigator.pop(context);
                  widget.onOpen(id);
                },
              ),
          ],
      ],
    );
  }
}
