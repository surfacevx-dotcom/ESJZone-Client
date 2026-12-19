import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/novel.dart';
import '../services/app_settings.dart';
import '../services/esjzone_service.dart';
import '../services/ts_filter_service.dart';
import '../widgets/expressive_loading.dart';
import '../widgets/novel_cover.dart';
import 'chapter_screen.dart';
import 'login_screen.dart';
import 'novel_detail_screen.dart';
import 'settings_screen.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({
    super.key,
    this.initialProfile,
  });

  final UserProfile? initialProfile;

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  Future<UserProfile>? _futureProfile;
  bool _isLoggedIn = false;
  bool _isCheckingLogin = true;

  @override
  void initState() {
    super.initState();
    if (widget.initialProfile != null) {
      _isLoggedIn = true;
      _isCheckingLogin = false;
      _futureProfile = Future.value(widget.initialProfile);
    } else {
      _checkAndLoad();
    }
  }

  Future<void> _checkAndLoad() async {
    setState(() => _isCheckingLogin = true);
    final loggedIn = await EsjzoneService.isLoggedIn();
    if (!mounted) return;

    setState(() {
      _isLoggedIn = loggedIn;
      _isCheckingLogin = false;
      if (loggedIn) {
        _futureProfile = EsjzoneService.fetchUserProfile();
      }
    });
  }

  void _reload() {
    setState(() {
      _futureProfile = EsjzoneService.fetchUserProfile();
    });
  }

  Future<void> _refreshProfile() async {
    final future = EsjzoneService.fetchUserProfile();
    try {
      await future;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _futureProfile = future;
    });
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('確認登出'),
        content: const Text('您確定要登出當前帳號嗎？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('登出'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await EsjzoneService.logout();
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  Future<void> _openOriginalWebsite() async {
    final uri = Uri.parse('https://www.esjzone.cc');
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppSettings.tr('無法開啟瀏覽器前往原網頁'))),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppSettings.tr('無法開啟瀏覽器前往原網頁'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isCheckingLogin || !_isLoggedIn) {
      return Scaffold(
        appBar: AppBar(
          title: Text(AppSettings.tr('個人專區')),
          actions: [
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: AppSettings.tr('偏好設定'),
              onPressed: _openSettings,
            ),
          ],
        ),
        body: DelayedLoadingOverlay(
          isLoading: _isCheckingLogin,
          message: AppSettings.tr('正在檢查登入狀態...'),
          child: _isCheckingLogin
              ? const SizedBox.expand()
              : ExpressiveRefreshIndicator(
                  onRefresh: () async {
                    final loggedIn = await EsjzoneService.isLoggedIn();
                    if (!mounted) return;
                    if (loggedIn) {
                      setState(() {
                        _isLoggedIn = true;
                        _futureProfile = EsjzoneService.fetchUserProfile();
                      });
                    }
                  },
                  child: ExpressiveScrollablePlaceholder(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.account_circle_outlined,
                            size: 80,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            AppSettings.tr('尚未登入 ESJZone'),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppSettings.tr('登入後可管理個人資料、收藏、閱讀歷史、發布貼文等'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 24),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            alignment: WrapAlignment.center,
                            children: [
                              FilledButton.icon(
                                onPressed: () {
                                  Navigator.of(context)
                                      .push(
                                        MaterialPageRoute(
                                          builder: (_) => const LoginScreen(),
                                        ),
                                      )
                                      .then((_) => _checkAndLoad());
                                },
                                icon: const Icon(Icons.login),
                                label: Text(AppSettings.tr('前往登入')),
                              ),
                              OutlinedButton.icon(
                                onPressed: _openOriginalWebsite,
                                icon: const Icon(Icons.open_in_browser_rounded),
                                label: Text(AppSettings.tr('原網頁')),
                              ),
                              OutlinedButton.icon(
                                onPressed: _openSettings,
                                icon: const Icon(Icons.settings_outlined),
                                label: Text(AppSettings.tr('偏好設定')),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(AppSettings.tr('個人專區')),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: AppSettings.tr('偏好設定'),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: ExpressiveRefreshIndicator(
        onRefresh: _refreshProfile,
        child: FutureBuilder<UserProfile>(
          future: _futureProfile,
          builder: (context, snapshot) {
            final isLoading = snapshot.connectionState == ConnectionState.waiting;
            final hasError = !isLoading && snapshot.hasError;

            Widget content;
            if (isLoading) {
              content = const SizedBox.expand();
            } else if (hasError) {
              content = ExpressiveScrollablePlaceholder(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExpressiveErrorView(
                      error: snapshot.error,
                      onRetry: _reload,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      child: FilledButton.tonalIcon(
                        onPressed: _openSettings,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        icon: const Icon(Icons.settings_outlined),
                        label: Text(AppSettings.tr('開啟偏好設定（離線可用）')),
                      ),
                    ),
                  ],
                ),
              );
            } else {
              final user = snapshot.data ?? UserProfile.empty();
              content = ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  16 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  // 1. 會員卡片 (頭像、暱稱、等級、註冊日期、經驗值)
                  _buildMemberCard(context, user),

                  const SizedBox(height: 20),

                  // 2. 會員專區快捷導航 (包含網站左側欄所有功能)
                  _buildMemberSectionGrid(context, user),

                  const SizedBox(height: 24),

                  // 3. 個人資料表單 (對應 https://www.esjzone.cc/my/profile 的全部欄位與儲存)
                  _ProfileEditForm(
                    user: user,
                    onSaved: _reload,
                  ),

                  const SizedBox(height: 24),

                  // 4. 登出按鈕
                  OutlinedButton.icon(
                    onPressed: _logout,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.logout),
                    label: const Text('登出當前帳號'),
                  ),
                  const SizedBox(height: 32),
                ],
              );
            }

            return DelayedLoadingOverlay(
              isLoading: isLoading,
              hasError: hasError,
              message: AppSettings.tr('正在載入個人資訊...'),
              child: content,
            );
          },
        ),
      ),
    );
  }

  Widget _buildMemberCard(BuildContext context, UserProfile user) {
    final theme = Theme.of(context);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            CircleAvatar(
              radius: 36,
              backgroundImage: user.avatarUrl.isNotEmpty
                  ? NetworkImage(user.avatarUrl)
                  : null,
              child: user.avatarUrl.isEmpty
                  ? Text(
                      user.name.isNotEmpty ? user.name[0] : 'U',
                      style: const TextStyle(fontSize: 28),
                    )
                  : null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          user.name,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (user.level.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            user.level,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (user.exp.isNotEmpty)
                    Text(
                      user.exp,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                  if (user.regDate.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '註冊日期：${user.regDate}',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMemberSectionGrid(BuildContext context, UserProfile user) {
    final items = [
      _NavTile(
        title: AppSettings.tr('我的收藏'),
        icon: Icons.favorite_rounded,
        color: Colors.red[400]!,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const FavoritesScreen()),
        ),
      ),
      _NavTile(
        title: AppSettings.tr('觀看記錄'),
        icon: Icons.history_rounded,
        color: Colors.blue[400]!,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const HistoryScreen()),
        ),
      ),
      _NavTile(
        title: AppSettings.tr('管理的小說'),
        icon: Icons.menu_book_rounded,
        color: Colors.purple[400]!,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const MyBooksScreen()),
        ),
      ),
      _NavTile(
        title: AppSettings.tr('我的貼文'),
        icon: Icons.article_rounded,
        color: Colors.teal[400]!,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const UserListScreen(
              title: '我的貼文',
              path: '/my/post',
              emptyMessage: '尚無貼文記錄',
            ),
          ),
        ),
      ),
      _NavTile(
        title: AppSettings.tr('我的回覆'),
        icon: Icons.reply_rounded,
        color: Colors.orange[400]!,
        badgeCount: user.replyCount,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const UserListScreen(
              title: '我的回覆',
              path: '/my/reply',
              emptyMessage: '尚無回覆記錄',
            ),
          ),
        ),
      ),
      _NavTile(
        title: AppSettings.tr('我的訊息'),
        icon: Icons.mail_rounded,
        color: Colors.amber[700]!,
        badgeCount: user.messageCount,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const MyMessagesScreen(),
          ),
        ),
      ),
      _NavTile(
        title: AppSettings.tr('原網頁'),
        icon: Icons.open_in_browser_rounded,
        color: Colors.cyan[700]!,
        onTap: _openOriginalWebsite,
      ),
      _NavTile(
        title: AppSettings.tr('偏好設定'),
        icon: Icons.settings_rounded,
        color: Colors.deepPurple[400]!,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const SettingsScreen(),
          ),
        ),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '會員專區服務',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 2.3,
          ),
          itemCount: items.length,
          itemBuilder: (_, index) => items[index],
        ),
      ],
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
    this.badgeCount = 0,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (badgeCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 個人資料修改表單 (實現 https://www.esjzone.cc/my/profile 的完整表單功能)
class _ProfileEditForm extends StatefulWidget {
  const _ProfileEditForm({
    required this.user,
    required this.onSaved,
  });

  final UserProfile user;
  final VoidCallback onSaved;

  @override
  State<_ProfileEditForm> createState() => _ProfileEditFormState();
}

class _ProfileEditFormState extends State<_ProfileEditForm> {
  late TextEditingController _nicknameController;
  late TextEditingController _emailController;
  late TextEditingController _passwordController;
  late TextEditingController _confirmPasswordController;
  late TextEditingController _blacklistController;
  late TextEditingController _bioController;

  late String _age;
  late String _openMsg;
  late String _displayPost;

  bool _isSaving = false;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _nicknameController = TextEditingController(text: widget.user.name);
    _emailController = TextEditingController(text: widget.user.email);
    _passwordController = TextEditingController();
    _confirmPasswordController = TextEditingController();
    _blacklistController = TextEditingController(text: widget.user.blacklist);
    _bioController = TextEditingController(text: widget.user.bio);

    _age = widget.user.age.isNotEmpty ? widget.user.age : '0';
    _openMsg = widget.user.openMsg.isNotEmpty ? widget.user.openMsg : '1';
    _displayPost = widget.user.displayPost.isNotEmpty ? widget.user.displayPost : '1';
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _blacklistController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _copyProfileUrl() {
    final url = widget.user.profileUrl;
    if (url.isNotEmpty) {
      Clipboard.setData(ClipboardData(text: url));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$url\n已複製網址到剪貼簿')),
      );
    }
  }

  Future<void> _saveProfile() async {
    final nickname = _nicknameController.text.trim();
    if (nickname.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('暱稱不能為空')),
      );
      return;
    }

    final pwd = _passwordController.text;
    final pwd2 = _confirmPasswordController.text;
    if (pwd.isNotEmpty && pwd != pwd2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('兩次輸入的密碼不一致')),
      );
      return;
    }

    setState(() => _isSaving = true);

    final res = await EsjzoneService.updateUserProfile(
      nickname: nickname,
      oldNick: widget.user.oldNick.isNotEmpty ? widget.user.oldNick : widget.user.name,
      password: pwd.isNotEmpty ? pwd : null,
      confirmPassword: pwd2.isNotEmpty ? pwd2 : null,
      age: _age,
      openMsg: _openMsg,
      displayPost: _displayPost,
      blacklist: _blacklistController.text.trim(),
      bio: _bioController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message'] as String? ?? '更新成功'),
        backgroundColor: res['success'] == true ? Colors.green : Colors.red,
      ),
    );

    if (res['success'] == true) {
      widget.onSaved();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(18.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.edit_note_rounded, size: 24),
                const SizedBox(width: 8),
                Text(
                  '個人資料設定',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            const Divider(height: 24),

            // 個人 Url 顯示與複製
            if (widget.user.profileUrl.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(100),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.link, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '個人 Url: ${widget.user.profileUrl}',
                        style: const TextStyle(fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 18),
                      tooltip: '複製網址',
                      onPressed: _copyProfileUrl,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // 暱稱
            TextField(
              controller: _nicknameController,
              decoration: const InputDecoration(
                labelText: '暱稱',
                prefixIcon: Icon(Icons.person_outline),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),

            // E-mail (唯讀)
            TextField(
              controller: _emailController,
              enabled: false,
              decoration: const InputDecoration(
                labelText: 'E-mail (不可修改)',
                prefixIcon: Icon(Icons.email_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),

            // 新密碼
            TextField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: '密碼 (不修改請留空)',
                prefixIcon: const Icon(Icons.lock_outline),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // 確認密碼
            TextField(
              controller: _confirmPasswordController,
              obscureText: _obscurePassword,
              decoration: const InputDecoration(
                labelText: '確認密碼',
                prefixIcon: Icon(Icons.lock_reset),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),

            // 年齡下拉選單
            DropdownButtonFormField<String>(
              initialValue: _age,
              decoration: const InputDecoration(
                labelText: '年齡',
                prefixIcon: Icon(Icons.cake_outlined),
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: '0', child: Text('預設')),
                DropdownMenuItem(value: '1', child: Text('已滿 18')),
                DropdownMenuItem(value: '2', child: Text('未滿 18')),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _age = val);
              },
            ),
            const SizedBox(height: 14),

            // 私訊開關
            DropdownButtonFormField<String>(
              initialValue: _openMsg,
              decoration: const InputDecoration(
                labelText: '私訊功能',
                prefixIcon: Icon(Icons.message_outlined),
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: '1', child: Text('開啟')),
                DropdownMenuItem(value: '0', child: Text('關閉')),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _openMsg = val);
              },
            ),
            const SizedBox(height: 14),

            // 顯示小說資訊
            DropdownButtonFormField<String>(
              initialValue: _displayPost,
              decoration: const InputDecoration(
                labelText: '顯示小說資訊',
                prefixIcon: Icon(Icons.visibility_outlined),
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: '1', child: Text('是')),
                DropdownMenuItem(value: '0', child: Text('否')),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _displayPost = val);
              },
            ),
            const SizedBox(height: 14),

            // 黑名單
            TextField(
              controller: _blacklistController,
              decoration: const InputDecoration(
                labelText: '黑名單 (輸入對象 uid，以逗號分隔)',
                prefixIcon: Icon(Icons.block_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),

            // 個人簡介
            TextField(
              controller: _bioController,
              maxLines: 4,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: '個人簡介 (最多200字)',
                prefixIcon: Icon(Icons.description_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            // 儲存按鈕
            FilledButton.icon(
              onPressed: _isSaving ? null : _saveProfile,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(_isSaving ? '正在儲存更新...' : '儲存更新'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 我的收藏頁面
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({
    super.key,
    this.initialNovels,
  });

  final List<Novel>? initialNovels;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  List<Novel> _allNovels = [];
  bool _isLoading = true;
  bool _isLoadingMorePages = false;
  int _loadedPages = 0;
  int _totalPages = 1;
  String _sort = 'new';
  Object? _error;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialNovels != null) {
      _allNovels = List.of(widget.initialNovels!);
      _isLoading = false;
      _loadedPages = 1;
      _totalPages = 1;
    } else {
      _loadFavorites();
    }
  }

  Future<void> _loadFavorites({bool isRefresh = false}) async {
    final reqId = ++_requestId;
    if (mounted) {
      setState(() {
        if (!isRefresh || _allNovels.isEmpty) {
          _isLoading = true;
        }
        _isLoadingMorePages = false;
        _error = null;
      });
    }

    try {
      final result = await EsjzoneService.fetchFavorites(
        sort: _sort,
        onProgress: (items, loadedPages, totalPages) {
          if (!mounted || reqId != _requestId) return;
          setState(() {
            _allNovels = items;
            _loadedPages = loadedPages;
            _totalPages = totalPages;
            _isLoading = false;
            _isLoadingMorePages = loadedPages < totalPages;
          });
        },
      );
      if (!mounted || reqId != _requestId) return;
      setState(() {
        _allNovels = result;
        _isLoading = false;
        _isLoadingMorePages = false;
      });
    } catch (e) {
      if (!mounted || reqId != _requestId) return;
      setState(() {
        _isLoading = false;
        _isLoadingMorePages = false;
        if (_allNovels.isEmpty) {
          _error = e;
        }
      });
      if (_allNovels.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppSettings.tr('重新整理失敗：$e'))),
        );
      }
    }
  }

  void _changeSort(String nextSort) {
    if (_sort == nextSort) return;
    setState(() {
      _sort = nextSort;
    });
    _loadFavorites();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppSettings.tr('我的收藏')),
      ),
      body: Column(
        children: [
          // 排序與數量工具列（對應原站 #fav_sorting）
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLowest,
              border: Border(
                bottom: BorderSide(
                  color: theme.colorScheme.outlineVariant.withAlpha(80),
                ),
              ),
            ),
            child: Row(
              children: [
                Text(
                  '${AppSettings.tr('排序')}:',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _sort,
                    isDense: true,
                    items: EsjzoneService.favoriteSortOptions
                        .map(
                          (opt) => DropdownMenuItem<String>(
                            value: opt.key,
                            child: Text(AppSettings.tr(opt.value)),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) _changeSort(val);
                    },
                  ),
                ),
                const Spacer(),
                if (_isLoadingMorePages)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        AppSettings.tr('載入中 $_loadedPages/$_totalPages 頁...'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  )
                else if (!_isLoading && _allNovels.isNotEmpty)
                  ListenableBuilder(
                    listenable: Listenable.merge([
                      AppSettings.showAdultNotifier,
                      AppSettings.hideTsNotifier,
                      TsFilterService.versionNotifier,
                    ]),
                    builder: (context, _) {
                      final visibleCount = TsFilterService.filterVisibleNovels(
                        _allNovels,
                        showAdult: AppSettings.showAdultNotifier.value,
                        hideTs: AppSettings.hideTsNotifier.value,
                      ).length;
                      return Text(
                        AppSettings.tr('共 $visibleCount 本'),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
          Expanded(
            child: ExpressiveRefreshIndicator(
              onRefresh: () => _loadFavorites(isRefresh: true),
              child: DelayedLoadingOverlay(
                isLoading: _isLoading && _allNovels.isEmpty,
                hasError: _error != null && _allNovels.isEmpty,
                message: AppSettings.tr('正在載入收藏清單...'),
                child: _isLoading && _allNovels.isEmpty
                    ? const SizedBox.expand()
                    : _error != null && _allNovels.isEmpty
                        ? ExpressiveScrollablePlaceholder(
                            child: ExpressiveErrorView(
                              error: _error,
                              onRetry: _loadFavorites,
                            ),
                          )
                        : ListenableBuilder(
                            listenable: Listenable.merge([
                              AppSettings.showAdultNotifier,
                              AppSettings.hideTsNotifier,
                              TsFilterService.versionNotifier,
                            ]),
                            builder: (context, _) {
                              final items = TsFilterService.filterVisibleNovels(
                                _allNovels,
                                showAdult: AppSettings.showAdultNotifier.value,
                                hideTs: AppSettings.hideTsNotifier.value,
                              );
                              if (items.isEmpty) {
                                return ExpressiveScrollablePlaceholder(
                                  child: Text(
                                    _allNovels.isNotEmpty
                                        ? AppSettings.tr('目前收藏皆被篩選規則隱藏')
                                        : AppSettings.tr('目前尚無收藏作品'),
                                  ),
                                );
                              }

                              return ListView.separated(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: EdgeInsets.only(
                                  top: 8,
                                  bottom: 8 + MediaQuery.paddingOf(context).bottom,
                                ),
                                itemCount: items.length,
                                separatorBuilder: (context, index) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, index) {
                                  final novel = items[index];
                                  final lastViewed = novel.description.isNotEmpty &&
                                          novel.description != novel.updateDate
                                      ? novel.description
                                      : '';
                                  return ListTile(
                                    leading: NovelCover(
                                      coverUrl: novel.coverUrl,
                                      title: novel.title,
                                      width: 50,
                                      height: 70,
                                    ),
                                    title: Text(
                                      novel.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (novel.lastChapter.isNotEmpty)
                                          Text(
                                            '${AppSettings.tr('最新')}: ${novel.lastChapter}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: theme.colorScheme.primary,
                                            ),
                                          ),
                                        if (lastViewed.isNotEmpty)
                                          Text(
                                            '${AppSettings.tr('最後觀看')}: $lastViewed',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: theme
                                                  .colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                        if (novel.updateDate.isNotEmpty)
                                          Text(
                                            '${AppSettings.tr('更新日期')}: ${novel.updateDate}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: theme
                                                  .colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                      ],
                                    ),
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              NovelDetailScreen(novel: novel),
                                        ),
                                      );
                                    },
                                  );
                                },
                              );
                            },
                          ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 觀看記錄頁面
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<Novel>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = EsjzoneService.fetchHistory();
    });
  }

  Future<void> _refresh() async {
    final future = EsjzoneService.fetchHistory();
    try {
      await future;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _future = future;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppSettings.tr('觀看記錄')),
      ),
      body: ExpressiveRefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<Novel>>(
        future: _future,
        builder: (context, snapshot) {
          final isLoading = snapshot.connectionState == ConnectionState.waiting;
          final hasError = !isLoading && snapshot.hasError;

          Widget content;
          if (isLoading) {
            content = const SizedBox.expand();
          } else if (hasError) {
            content = ExpressiveScrollablePlaceholder(
              child: ExpressiveErrorView(
                error: snapshot.error,
                onRetry: _load,
              ),
            );
          } else {
            final allItems = snapshot.data ?? [];
            content = ListenableBuilder(
              listenable: Listenable.merge([
                AppSettings.showAdultNotifier,
                AppSettings.hideTsNotifier,
                TsFilterService.versionNotifier,
              ]),
              builder: (context, _) {
                final items = TsFilterService.filterVisibleNovels(
                  allItems,
                  showAdult: AppSettings.showAdultNotifier.value,
                  hideTs: AppSettings.hideTsNotifier.value,
                );
                if (items.isEmpty) {
                  return ExpressiveScrollablePlaceholder(
                    child: Text(AppSettings.tr('目前尚無觀看記錄')),
                  );
                }

                return ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: items.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final novel = items[index];
                    return ListTile(
                      leading: NovelCover(
                        coverUrl: novel.coverUrl,
                        title: novel.title,
                        width: 50,
                        height: 70,
                      ),
                      title: Text(
                        novel.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        novel.lastChapter.isNotEmpty
                            ? '最後觀看: ${novel.lastChapter}'
                            : novel.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => NovelDetailScreen(novel: novel),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            );
          }

          return DelayedLoadingOverlay(
            isLoading: isLoading,
            hasError: hasError,
            message: AppSettings.tr('正在載入觀看記錄...'),
            child: content,
          );
        },
        ),
      ),
    );
  }
}

/// 管理的小說頁面
class MyBooksScreen extends StatefulWidget {
  const MyBooksScreen({super.key});

  @override
  State<MyBooksScreen> createState() => _MyBooksScreenState();
}

class _MyBooksScreenState extends State<MyBooksScreen> {
  late Future<List<UserListItem>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = EsjzoneService.fetchMyBooks();
    });
  }

  Future<void> _refresh() async {
    final future = EsjzoneService.fetchMyBooks();
    try {
      await future;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _future = future;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppSettings.tr('管理的小說')),
      ),
      body: ExpressiveRefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<UserListItem>>(
        future: _future,
        builder: (context, snapshot) {
          final isLoading = snapshot.connectionState == ConnectionState.waiting;
          final hasError = !isLoading && snapshot.hasError;

          Widget content;
          if (isLoading) {
            content = const SizedBox.expand();
          } else if (hasError) {
            content = ExpressiveScrollablePlaceholder(
              child: ExpressiveErrorView(
                error: snapshot.error,
                onRetry: _load,
              ),
            );
          } else {
            final items = snapshot.data ?? [];
            if (items.isEmpty) {
              content = ExpressiveScrollablePlaceholder(
                child: Text(AppSettings.tr('尚無管理的小說')),
              );
            } else {
              content = ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(8),
                itemCount: items.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final item = items[index];
                  return ListTile(
                    leading: const Icon(
                      Icons.book,
                      size: 36,
                      color: Colors.purple,
                    ),
                    title: Text(
                      item.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: item.extraInfo.isNotEmpty
                        ? Text(item.extraInfo)
                        : null,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      if (item.url.contains('/detail/')) {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => NovelDetailScreen(
                              novel: Novel(
                                title: item.title,
                                coverUrl: '',
                                url: item.url,
                                views: 0,
                                likes: 0,
                                isAdult: false,
                              ),
                            ),
                          ),
                        );
                      } else {
                        launchUrl(
                          Uri.parse(item.url),
                          mode: LaunchMode.externalApplication,
                        );
                      }
                    },
                  );
                },
              );
            }
          }

          return DelayedLoadingOverlay(
            isLoading: isLoading,
            hasError: hasError,
            message: AppSettings.tr('正在載入管理的小說...'),
            child: content,
          );
        },
        ),
      ),
    );
  }
}

/// 通用會員項目清單列表（我的貼文、我的回覆、我的訊息、經驗值記錄等）
class UserListScreen extends StatefulWidget {
  const UserListScreen({
    super.key,
    required this.title,
    required this.path,
    required this.emptyMessage,
    this.initialItems,
  });

  final String title;
  final String path;
  final String emptyMessage;
  final List<UserListItem>? initialItems;

  @override
  State<UserListScreen> createState() => _UserListScreenState();
}

class _UserListScreenState extends State<UserListScreen> {
  late Future<List<UserListItem>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      if (widget.initialItems != null) {
        _future = Future.value(widget.initialItems!);
      } else if (widget.path == '/my/post') {
        _future = EsjzoneService.fetchMyPosts();
      } else if (widget.path == '/my/reply') {
        _future = EsjzoneService.fetchMyReplies();
      } else if (widget.path == '/my/message') {
        _future = EsjzoneService.fetchMyMessages();
      } else {
        _future = Future.value(const <UserListItem>[]);
      }
    });
  }

  Future<void> _refresh() async {
    if (widget.initialItems != null) {
      setState(() {
        _future = Future.value(widget.initialItems!);
      });
      return;
    }
    final Future<List<UserListItem>> future;
    if (widget.path == '/my/post') {
      future = EsjzoneService.fetchMyPosts();
    } else if (widget.path == '/my/reply') {
      future = EsjzoneService.fetchMyReplies();
    } else if (widget.path == '/my/message') {
      future = EsjzoneService.fetchMyMessages();
    } else {
      future = Future.value(const <UserListItem>[]);
    }
    try {
      await future;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _future = future;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppSettings.tr(widget.title)),
      ),
      body: ExpressiveRefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<UserListItem>>(
        future: _future,
        builder: (context, snapshot) {
          final isLoading = snapshot.connectionState == ConnectionState.waiting;
          final hasError = !isLoading && snapshot.hasError;

          Widget content;
          if (isLoading) {
            content = const SizedBox.expand();
          } else if (hasError) {
            content = ExpressiveScrollablePlaceholder(
              child: ExpressiveErrorView(
                error: snapshot.error,
                onRetry: _load,
              ),
            );
          } else {
            final items = snapshot.data ?? [];
            if (items.isEmpty) {
              content = ExpressiveScrollablePlaceholder(
                child: Text(AppSettings.tr(widget.emptyMessage)),
              );
            } else {
              content = ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(8),
                itemCount: items.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final isMessageList =
                      widget.path == '/my/message' || item.hasModalData;
                  final isReplyList = widget.path == '/my/reply';
                  final displaySubject = isReplyList
                      ? EsjzoneService.extractMyReplySubject(
                          item.subtitle,
                          title: item.title,
                        )
                      : item.subtitle;
                  return ListTile(
                leading: isMessageList
                    ? Stack(
                        clipBehavior: Clip.none,
                        children: [
                          CircleAvatar(
                            backgroundImage: item.coverUrl.isNotEmpty
                                ? NetworkImage(item.coverUrl)
                                : null,
                            child: item.coverUrl.isEmpty
                                ? Icon(
                                    item.isUnread
                                        ? Icons.mark_email_unread_rounded
                                        : Icons.mail_outline_rounded,
                                    size: 20,
                                  )
                                : null,
                          ),
                          if (item.isUnread)
                            Positioned(
                              right: -2,
                              top: -2,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  color: Colors.redAccent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      )
                    : null,
                title: Text(
                  item.title,
                  style: TextStyle(
                    fontWeight: item.isUnread ? FontWeight.bold : FontWeight.w600,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (displaySubject.isNotEmpty)
                      Text(
                        isReplyList
                            ? '${AppSettings.tr('主旨')}: $displaySubject'
                            : displaySubject,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (item.date.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          isReplyList
                              ? '${AppSettings.tr('回覆日期')}: ${item.date}'
                              : item.date,
                          style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
                trailing: item.extraInfo.isNotEmpty
                    ? Chip(
                        label: Text(
                          item.extraInfo,
                          style: const TextStyle(fontSize: 11),
                        ),
                      )
                    : const Icon(Icons.chevron_right),
                onTap: () {
                  // 若為「我的訊息」或帶有 .btn-load-modal-data 的對話項目，開啟內建訊息對話視窗
                  if (item.hasModalData || widget.path == '/my/message') {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (_) => MessageDetailScreen(
                              item: item,
                              pagePath: widget.path,
                            ),
                          ),
                        )
                        .then((_) => _load());
                    return;
                  }

                  final cleanUrl = item.url.split('#').first.split('?').first;
                  // 若為章節鏈接（如 /forum/{novel_id}/{chapter_id}.html），直接跳轉到對應小說章節閱讀
                  if (item.url.contains('/forum/') && RegExp(r'/forum/\d+/\d+').hasMatch(item.url)) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ChapterScreen(
                          chapter: NovelChapter(
                            title: item.title,
                            url: cleanUrl,
                          ),
                          novelTitle: item.subtitle.isNotEmpty ? item.subtitle : item.title,
                        ),
                      ),
                    );
                  } else if (item.url.contains('/detail/')) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => NovelDetailScreen(
                          novel: Novel(
                            title: item.title,
                            coverUrl: '',
                            url: cleanUrl,
                            views: 0,
                            likes: 0,
                            isAdult: false,
                          ),
                        ),
                      ),
                    );
                  } else if (item.url.isNotEmpty &&
                      item.url.startsWith('http') &&
                      !item.url.endsWith(widget.path)) {
                    launchUrl(Uri.parse(item.url), mode: LaunchMode.externalApplication);
                  } else {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => MessageDetailScreen(
                          item: item,
                          pagePath: widget.path,
                        ),
                      ),
                    );
                  }
                },
              );
            },
          );
            }
          }

          return DelayedLoadingOverlay(
            isLoading: isLoading,
            hasError: hasError,
            message: AppSettings.tr('正在載入列表...'),
            child: content,
          );
        },
        ),
      ),
    );
  }
}

/// 個人 - 我的訊息（對應原站 https://www.esjzone.cc/my/message 對話列表）
class MyMessagesScreen extends StatefulWidget {
  const MyMessagesScreen({super.key});

  @override
  State<MyMessagesScreen> createState() => _MyMessagesScreenState();
}

class _MyMessagesScreenState extends State<MyMessagesScreen> {
  late Future<List<UserListItem>> _futureMessages;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _futureMessages = EsjzoneService.fetchMyMessages();
    });
  }

  Future<void> _refresh() async {
    final future = EsjzoneService.fetchMyMessages();
    try {
      await future;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _futureMessages = future;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppSettings.tr('我的訊息')),
      ),
      body: ExpressiveRefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<UserListItem>>(
        future: _futureMessages,
        builder: (context, snapshot) {
          final isLoading = snapshot.connectionState == ConnectionState.waiting;
          final hasError = !isLoading && snapshot.hasError;

          Widget content;
          if (isLoading) {
            content = const SizedBox.expand();
          } else if (hasError) {
            content = ExpressiveScrollablePlaceholder(
              child: ExpressiveErrorView(
                error: snapshot.error,
                onRetry: _load,
              ),
            );
          } else {
            final items = snapshot.data ?? [];
            if (items.isEmpty) {
              content = ExpressiveScrollablePlaceholder(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.mark_email_unread_outlined,
                      size: 64,
                      color: theme.colorScheme.outline,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppSettings.tr('目前尚無私訊或訊息對話'),
                      style: TextStyle(
                        fontSize: 16,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              );
            } else {
              content = ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  14,
                  14,
                  14,
                  14 + MediaQuery.paddingOf(context).bottom,
                ),
                itemCount: items.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 14),
                itemBuilder: (context, index) =>
                    _buildConversationCard(theme, items[index]),
              );
            }
          }

          return DelayedLoadingOverlay(
            isLoading: isLoading,
            hasError: hasError,
            message: AppSettings.tr('正在載入我的訊息...'),
            child: content,
          );
        },
        ),
      ),
    );
  }

  Widget _buildConversationCard(ThemeData theme, UserListItem item) {
    final targetName = item.targetName;
    final avatarLabel = targetName.isNotEmpty
        ? targetName[0]
        : (item.title.isNotEmpty ? item.title[0] : 'M');

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        Navigator.of(context)
            .push(
              MaterialPageRoute(
                builder: (_) => MessageDetailScreen(
                  item: item,
                  pagePath: '/my/message',
                ),
              ),
            )
            .then((_) => _load());
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundImage:
                    item.coverUrl.isNotEmpty ? NetworkImage(item.coverUrl) : null,
                child: item.coverUrl.isEmpty
                    ? Text(
                        avatarLabel,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      )
                    : null,
              ),
              if (item.isUnread)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: theme.colorScheme.surface,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: item.isUnread
                      ? theme.colorScheme.primary.withAlpha(120)
                      : theme.colorScheme.outlineVariant.withAlpha(110),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _buildTitleSpan(theme, item),
                      ),
                      if (item.date.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          item.date,
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (item.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      item.subtitle,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTitleSpan(ThemeData theme, UserListItem item) {
    final targetName = item.targetName;
    if (targetName.isEmpty) {
      return Text(
        AppSettings.tr(item.title),
        style: TextStyle(
          fontSize: 13,
          fontWeight: item.isUnread ? FontWeight.bold : FontWeight.w600,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }

    final nameStyle = TextStyle(
      fontWeight: FontWeight.bold,
      color: theme.colorScheme.primary,
    );
    final normalStyle = TextStyle(
      fontSize: 13,
      fontWeight: item.isUnread ? FontWeight.w600 : FontWeight.normal,
      color: theme.colorScheme.onSurfaceVariant,
    );

    if (item.isSentBySelf) {
      return Text.rich(
        TextSpan(
          style: normalStyle,
          children: [
            TextSpan(text: AppSettings.tr('你對 ')),
            TextSpan(text: targetName, style: nameStyle),
            TextSpan(text: AppSettings.tr(' 說')),
          ],
        ),
      );
    }

    return Text.rich(
      TextSpan(
        style: normalStyle,
        children: [
          TextSpan(text: targetName, style: nameStyle),
          TextSpan(text: AppSettings.tr(' 對你說')),
        ],
      ),
    );
  }
}

/// 個人 - 我的訊息對話詳情與回覆頁面
/// 對應原站 https://www.esjzone.cc/my/message 點擊 .chat-list-box 後彈出的 `#newMessage` Modal
class MessageDetailScreen extends StatefulWidget {
  const MessageDetailScreen({
    super.key,
    required this.item,
    this.pagePath = '/my/message',
  });

  final UserListItem item;
  final String pagePath;

  @override
  State<MessageDetailScreen> createState() => _MessageDetailScreenState();
}

class _MessageDetailScreenState extends State<MessageDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final displayName = widget.item.targetName.isNotEmpty
        ? widget.item.targetName
        : widget.item.title;

    return Scaffold(
      appBar: AppBar(
        title: displayName.isNotEmpty
            ? Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: AppSettings.tr('正在與 ')),
                    TextSpan(
                      text: displayName,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    TextSpan(text: AppSettings.tr(' 聊天中')),
                  ],
                ),
                overflow: TextOverflow.ellipsis,
              )
            : Text(AppSettings.tr('訊息對話')),
      ),
      body: MessageChatView(
        item: widget.item,
        pagePath: widget.pagePath,
      ),
    );
  }
}

/// 聊天框組件（對應原站 #newMessage .chat-container + ul.chat-box + #msgEditor）
class MessageChatView extends StatefulWidget {
  final UserListItem item;
  final String pagePath;
  final VoidCallback? onMessageSent;
  final MessageThreadDetail? initialThread;

  const MessageChatView({
    super.key,
    required this.item,
    this.pagePath = '/my/message',
    this.onMessageSent,
    this.initialThread,
  });

  @override
  State<MessageChatView> createState() => _MessageChatViewState();
}

class _MessageChatViewState extends State<MessageChatView> {
  static const int _maxMessageLength = 500;

  Future<MessageThreadDetail>? _futureThread;
  MessageThreadDetail? _loadedThread;
  final TextEditingController _replyController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<String> _pendingImages = [];
  bool _isSending = false;

  bool get _isPrivateMessageFlow =>
      widget.item.isPrivateChat ||
      widget.item.modalPath == 'load_msg' ||
      (_loadedThread?.room.isNotEmpty ?? false) ||
      (_loadedThread?.uid.isNotEmpty ?? false);

  @override
  void initState() {
    super.initState();
    _replyController.addListener(_onComposerChanged);
    _loadThread();
  }

  void _onComposerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant MessageChatView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.modalId != widget.item.modalId ||
        oldWidget.item.modalPath != widget.item.modalPath ||
        oldWidget.item.chatDataId != widget.item.chatDataId) {
      _loadThread();
    }
  }

  @override
  void dispose() {
    _replyController.removeListener(_onComposerChanged);
    _replyController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _loadThread() {
    if (widget.initialThread != null) {
      _loadedThread = widget.initialThread;
      _futureThread = Future.value(widget.initialThread!);
      _scrollToBottom();
      return;
    }

    if (widget.item.isPrivateChat || widget.item.modalPath == 'load_msg') {
      final dataId = widget.item.chatDataId.isNotEmpty
          ? widget.item.chatDataId
          : widget.item.modalId;
      final targetName = widget.item.targetName.isNotEmpty
          ? widget.item.targetName
          : widget.item.title;
      _loadedThread = null;
      _futureThread = EsjzoneService.fetchPrivateMessageThread(
        chatDataId: dataId,
        targetName: targetName,
        pageUrl: '${EsjzoneService.baseUrl}${widget.pagePath}',
      ).then((thread) {
        if (mounted) {
          setState(() {
            _loadedThread = thread;
          });
          _scrollToBottom();
        }
        return thread;
      });
      return;
    }

    if (!widget.item.hasModalData) {
      final fallback = MessageThreadDetail(
        title: widget.item.title,
        id: widget.item.modalId,
        canReply: false,
        messages: [
          ChatMessageItem(
            authorName: widget.item.title,
            avatarUrl: widget.item.coverUrl,
            date: widget.item.date,
            text: widget.item.subtitle.isNotEmpty
                ? widget.item.subtitle
                : widget.item.title,
          ),
        ],
      );
      _loadedThread = fallback;
      _futureThread = Future.value(fallback);
      _scrollToBottom();
      return;
    }

    _loadedThread = null;
    _futureThread = EsjzoneService.fetchMessageDetail(
      modalPath: widget.item.modalPath,
      modalId: widget.item.modalId,
      pageUrl: '${EsjzoneService.baseUrl}${widget.pagePath}',
      sendEndpoint: widget.item.sendEndpoint,
    ).then((thread) {
      if (mounted) {
        setState(() {
          _loadedThread = thread;
        });
        _scrollToBottom();
      }
      return thread;
    });
  }

  Future<void> _refreshThread() async {
    if (widget.initialThread != null) {
      return;
    }

    if (widget.item.isPrivateChat || widget.item.modalPath == 'load_msg') {
      final dataId = widget.item.chatDataId.isNotEmpty
          ? widget.item.chatDataId
          : widget.item.modalId;
      final targetName = widget.item.targetName.isNotEmpty
          ? widget.item.targetName
          : widget.item.title;
      try {
        final thread = await EsjzoneService.fetchPrivateMessageThread(
          chatDataId: dataId,
          targetName: targetName,
          pageUrl: '${EsjzoneService.baseUrl}${widget.pagePath}',
        );
        if (!mounted) return;
        setState(() {
          _loadedThread = thread;
          _futureThread = Future.value(thread);
        });
      } catch (_) {}
      return;
    }

    if (!widget.item.hasModalData) return;

    try {
      final thread = await EsjzoneService.fetchMessageDetail(
        modalPath: widget.item.modalPath,
        modalId: widget.item.modalId,
        pageUrl: '${EsjzoneService.baseUrl}${widget.pagePath}',
        sendEndpoint: widget.item.sendEndpoint,
      );
      if (!mounted) return;
      setState(() {
        _loadedThread = thread;
        _futureThread = Future.value(thread);
      });
    } catch (_) {}
  }

  Future<void> _promptInsertImage() async {
    final urlController = TextEditingController();
    final insertedUrl = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('插入圖片（圖床鏈接）'),
        content: TextField(
          controller: urlController,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: '請輸入圖片網址 (http:// 或 https://)',
            hintText: 'https://i.imgur.com/example.jpg',
            border: OutlineInputBorder(),
          ),
          keyboardType: TextInputType.url,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(urlController.text.trim()),
            child: const Text('插入'),
          ),
        ],
      ),
    );

    if (insertedUrl != null && insertedUrl.isNotEmpty && mounted) {
      setState(() {
        _pendingImages.add(insertedUrl);
      });
    }
  }

  Future<void> _sendReply() async {
    final thread = _loadedThread;
    if (thread == null || _isSending) return;

    final text = _replyController.text.trim();
    if (text.isEmpty && (_isPrivateMessageFlow || _pendingImages.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppSettings.tr('請輸入回覆內容'))),
      );
      return;
    }

    setState(() {
      _isSending = true;
    });

    final bool usePrivateApi = thread.room.isNotEmpty || thread.uid.isNotEmpty;
    final Map<String, dynamic> res;

    if (usePrivateApi) {
      res = await EsjzoneService.sendPrivateMessage(
        room: thread.room,
        uid: thread.uid,
        content: text,
        sendEndpoint: thread.sendEndpoint.isNotEmpty
            ? thread.sendEndpoint
            : (widget.item.sendEndpoint.isNotEmpty
                ? widget.item.sendEndpoint
                : 'mem_msg'),
        pageUrl: '${EsjzoneService.baseUrl}${widget.pagePath}',
      );
    } else {
      final buffer = StringBuffer();
      if (text.isNotEmpty) {
        for (final line in text.split('\n')) {
          final escaped = line
              .replaceAll('&', '&amp;')
              .replaceAll('<', '&lt;')
              .replaceAll('>', '&gt;');
          buffer.write('<p>${escaped.isEmpty ? '<br>' : escaped}</p>');
        }
      }
      for (final imgUrl in _pendingImages) {
        final safeUrl = imgUrl.replaceAll('"', '&quot;');
        buffer.write('<p><img src="$safeUrl" style="width: 300px;"></p>');
      }

      res = await EsjzoneService.sendMessageReply(
        sendEndpoint: thread.sendEndpoint.isNotEmpty
            ? thread.sendEndpoint
            : widget.item.sendEndpoint,
        code: thread.code,
        id: thread.id.isNotEmpty ? thread.id : widget.item.modalId,
        contentHtml: buffer.toString(),
        pageUrl: '${EsjzoneService.baseUrl}${widget.pagePath}',
      );
    }

    if (!mounted) return;

    if (res['success'] == true) {
      final appended = res['appendedMessages'];
      final newMessages = <ChatMessageItem>[
        ...thread.messages,
        if (appended is List<ChatMessageItem> && appended.isNotEmpty)
          ...appended
        else
          ChatMessageItem(
            authorName: AppSettings.tr('我'),
            date: AppSettings.tr('剛剛'),
            text: text,
            imageUrls: List<String>.from(_pendingImages),
            isSelf: true,
          ),
      ];

      setState(() {
        _isSending = false;
        _replyController.clear();
        _pendingImages.clear();
        _loadedThread = MessageThreadDetail(
          title: thread.title,
          code: thread.code,
          id: thread.id,
          room: thread.room,
          uid: thread.uid,
          targetName: thread.targetName,
          canReply: thread.canReply,
          sendEndpoint: thread.sendEndpoint,
          messages: newMessages,
          rawHtml: thread.rawHtml,
        );
      });
      _scrollToBottom();
      widget.onMessageSent?.call();
    } else {
      setState(() {
        _isSending = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppSettings.tr((res['message'] ?? '發送失敗').toString())),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return FutureBuilder<MessageThreadDetail>(
      future: _futureThread,
      builder: (context, snapshot) {
        final thread = _loadedThread ?? snapshot.data;
        final isLoading =
            snapshot.connectionState == ConnectionState.waiting &&
                thread == null;
        final hasError = !isLoading && snapshot.hasError && thread == null;

        Widget content;
        if (isLoading) {
          content = const SizedBox.expand();
        } else if (hasError) {
          content = ExpressiveRefreshIndicator(
            onRefresh: _refreshThread,
            child: ExpressiveScrollablePlaceholder(
              child: ExpressiveErrorView(
                error: snapshot.error,
                onRetry: () => setState(_loadThread),
              ),
            ),
          );
        } else {
          final activeThread = thread ??
              MessageThreadDetail(
                title: widget.item.title,
                canReply: false,
              );

          final canShowComposer = activeThread.canReply &&
              (activeThread.room.isNotEmpty ||
                  activeThread.uid.isNotEmpty ||
                  activeThread.id.isNotEmpty ||
                  widget.item.modalId.isNotEmpty);

          content = Column(
            children: [
              Expanded(
                child: ExpressiveRefreshIndicator(
                  onRefresh: _refreshThread,
                  child: activeThread.messages.isEmpty
                      ? ExpressiveScrollablePlaceholder(
                          child: Text(AppSettings.tr('暫無訊息內容')),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final maxBubbleWidth =
                                (constraints.maxWidth * 0.66).clamp(160.0, 400.0);
                            return ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              controller: _scrollController,
                              padding: const EdgeInsets.all(16),
                              itemCount: activeThread.messages.length,
                              separatorBuilder: (context, index) =>
                                  const SizedBox(height: 20),
                              itemBuilder: (context, index) {
                                final msg = activeThread.messages[index];
                                return _buildChatBubble(
                                  theme,
                                  msg,
                                  maxBubbleWidth: maxBubbleWidth,
                                );
                              },
                            );
                          },
                        ),
                ),
              ),
              if (canShowComposer) _buildComposer(theme),
            ],
          );
        }

        return DelayedLoadingOverlay(
          isLoading: isLoading,
          hasError: hasError,
          message: AppSettings.tr('正在載入訊息對話...'),
          child: content,
        );
      },
    );
  }

  Widget _buildComposer(ThemeData theme) {
    final isPrivate = _isPrivateMessageFlow;
    final currentLen = _replyController.text.length;
    final canSubmit = !_isSending &&
        (_replyController.text.trim().isNotEmpty ||
            (!isPrivate && _pendingImages.isNotEmpty));

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isPrivate && _pendingImages.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (int i = 0; i < _pendingImages.length; i++)
                      InputChip(
                        avatar: const Icon(Icons.image_outlined, size: 16),
                        label: Text(
                          _pendingImages[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                        onDeleted: () {
                          setState(() {
                            _pendingImages.removeAt(i);
                          });
                        },
                      ),
                  ],
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (!isPrivate)
                  IconButton(
                    tooltip: AppSettings.tr('插入圖片（圖床鏈接）'),
                    onPressed: _isSending ? null : _promptInsertImage,
                    icon: const Icon(Icons.image_outlined),
                  ),
                Expanded(
                  child: TextField(
                    controller: _replyController,
                    minLines: isPrivate ? 2 : 1,
                    maxLines: 5,
                    maxLength: isPrivate ? _maxMessageLength : null,
                    maxLengthEnforcement: MaxLengthEnforcement.enforced,
                    buildCounter: isPrivate
                        ? (_, {required currentLength, required isFocused, required maxLength}) =>
                            const SizedBox.shrink()
                        : null,
                    decoration: InputDecoration(
                      hintText: AppSettings.tr(
                        isPrivate ? '輸入私訊內容...' : '輸入回覆訊息...',
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: theme.colorScheme.surface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                if (!isPrivate) ...[
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: canSubmit ? _sendReply : null,
                    icon: _isSending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: ExpressiveLoadingIndicator(
                              size: 16,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 16),
                    label: Text(AppSettings.tr('送出')),
                  ),
                ],
              ],
            ),
            if (isPrivate) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    '${AppSettings.tr('字數')} : $currentLen/$_maxMessageLength',
                    style: TextStyle(
                      fontSize: 12,
                      color: currentLen >= _maxMessageLength
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: canSubmit ? _sendReply : null,
                    icon: _isSending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: ExpressiveLoadingIndicator(
                              size: 16,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 16),
                    label: Text(AppSettings.tr('送出')),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildChatBubble(
    ThemeData theme,
    ChatMessageItem msg, {
    required double maxBubbleWidth,
  }) {
    final isSelf = msg.isSelf;
    final isDark = theme.brightness == Brightness.dark;

    // 還原原站 chat.css?v=105：左訊 #eee / 右訊 #B3D9D9（深色模式對應柔和適配）
    final bubbleColor = isSelf
        ? (isDark ? const Color(0xFF2D5555) : const Color(0xFFB3D9D9))
        : (isDark
            ? theme.colorScheme.surfaceContainerHighest
            : const Color(0xFFEEEEEE));
    final borderColor = isSelf
        ? (isDark ? const Color(0xFF3E7070) : const Color(0xFFB3D9D9))
        : (isDark
            ? theme.colorScheme.outlineVariant
            : const Color(0xFFE0E0E0));
    final textColor = isSelf
        ? (isDark ? Colors.white : Colors.black87)
        : (isDark ? theme.colorScheme.onSurface : Colors.black87);

    final avatarColumn = SizedBox(
      width: 48,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: isSelf
                ? theme.colorScheme.primary
                : theme.colorScheme.secondaryContainer,
            foregroundColor: isSelf
                ? theme.colorScheme.onPrimary
                : theme.colorScheme.onSecondaryContainer,
            backgroundImage:
                msg.avatarUrl.isNotEmpty ? NetworkImage(msg.avatarUrl) : null,
            child: msg.avatarUrl.isEmpty
                ? (msg.authorName.isNotEmpty
                    ? Text(
                        msg.authorName[0],
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : const Icon(Icons.person, size: 18))
                : null,
          ),
          if (msg.authorName.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              msg.authorName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF999999),
              ),
            ),
          ],
        ],
      ),
    );

    final bubbleBody = Column(
      crossAxisAlignment:
          isSelf ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxBubbleWidth),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: bubbleColor,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (msg.text.isNotEmpty)
                      SelectableText(
                        msg.text,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: textColor,
                        ),
                      ),
                    if (msg.imageUrls.isNotEmpty) ...[
                      if (msg.text.isNotEmpty) const SizedBox(height: 8),
                      for (final imgUrl in msg.imageUrls)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Image.network(
                              imgUrl,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: isSelf ? null : -8,
              right: isSelf ? -8 : null,
              child: CustomPaint(
                size: const Size(8, 12),
                painter: _BubbleTailPainter(
                  color: bubbleColor,
                  borderColor: borderColor,
                  isRight: isSelf,
                ),
              ),
            ),
          ],
        ),
        if (msg.date.isNotEmpty || msg.isRead) ...[
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (msg.date.isNotEmpty)
                Text(
                  msg.date,
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              if (msg.isRead) ...[
                if (msg.date.isNotEmpty) const SizedBox(width: 4),
                const Icon(
                  Icons.check_circle,
                  size: 13,
                  color: Color(0xFF9EC94A),
                ),
              ],
            ],
          ),
        ],
      ],
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment:
          isSelf ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: [
        if (!isSelf) ...[
          avatarColumn,
          const SizedBox(width: 14),
        ],
        Flexible(child: bubbleBody),
        if (isSelf) ...[
          const SizedBox(width: 14),
          avatarColumn,
        ],
      ],
    );
  }
}

class _BubbleTailPainter extends CustomPainter {
  const _BubbleTailPainter({
    required this.color,
    required this.borderColor,
    required this.isRight,
  });

  final Color color;
  final Color borderColor;
  final bool isRight;

  @override
  void paint(Canvas canvas, Size size) {
    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path();
    if (isRight) {
      path.moveTo(0, 0);
      path.lineTo(size.width, size.height / 2);
      path.lineTo(0, size.height);
    } else {
      path.moveTo(size.width, 0);
      path.lineTo(0, size.height / 2);
      path.lineTo(size.width, size.height);
    }
    path.close();
    canvas.drawPath(path, fillPaint);

    final strokePaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final edgePath = Path();
    if (isRight) {
      edgePath.moveTo(0, 0);
      edgePath.lineTo(size.width, size.height / 2);
      edgePath.lineTo(0, size.height);
    } else {
      edgePath.moveTo(size.width, 0);
      edgePath.lineTo(0, size.height / 2);
      edgePath.lineTo(size.width, size.height);
    }
    canvas.drawPath(edgePath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _BubbleTailPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.isRight != isRight;
  }
}
