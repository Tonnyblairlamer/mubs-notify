import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/notice.dart';
import '../services/auth_service.dart';
import '../services/messaging_service.dart';
import '../services/notice_service.dart';
import '../services/database_helper.dart';
import '../widgets/notice_card.dart';
import '../utils/categories.dart';
import 'favourites_screen.dart';
import 'notifications_screen.dart';

class StudentHome extends StatefulWidget {
  const StudentHome({super.key});

  @override
  State<StudentHome> createState() => _StudentHomeState();
}

class _StudentHomeState extends State<StudentHome> {
  final _service = NoticeService();
  final _dbHelper = DatabaseHelper();
  final _connectivity = Connectivity();
  final _firebaseRef = FirebaseDatabase.instanceFor(
    app: FirebaseDatabase.instance.app,
    databaseURL: 'https://mubs-noticeboard-default-rtdb.firebaseio.com',
  ).ref('notices');

  String _selected = 'All';
  String _query = '';
  bool _isOnline = true;
  int _unreadCount = 0;
  late Future<List<Notice>> _noticesFuture;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  StreamSubscription<DatabaseEvent>? _newNoticeSub;
  String? _lastKnownNewestId;

  @override
  void initState() {
    super.initState();
    _loadNotices();

    _connectivitySub = _connectivity.onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online != _isOnline) {
        setState(() => _isOnline = online);
        if (online) _loadNotices();
      }
    });

    _newNoticeSub = _firebaseRef
        .orderByChild('createdAt')
        .limitToLast(1)
        .onChildAdded
        .listen((event) {
      final snap = event.snapshot;
      if (snap.key == null || snap.key == _lastKnownNewestId) return;
      if (_lastKnownNewestId == null) {
        _lastKnownNewestId = snap.key;
        return;
      }
      _lastKnownNewestId = snap.key;
      final map = Map<String, dynamic>.from(snap.value as Map);
      map['id'] = snap.key!;
      final notice = Notice.fromMap(map);
      if (!mounted) return;
      final messaging = Provider.of<MessagingService>(context, listen: false);
      messaging.showLocalNotification(
        title: 'New Notice: ${notice.title}',
        body: notice.body.length > 100
            ? '${notice.body.substring(0, 100)}…'
            : notice.body,
        noticeId: notice.id,
      );
      _loadNotices();
    });
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    _newNoticeSub?.cancel();
    super.dispose();
  }

  void _loadNotices() {
    setState(() {
      _noticesFuture = _service.getNotices(category: _selected);
    });
    // Refresh unread count
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      _dbHelper.getUnreadCount(uid).then((count) {
        if (mounted) setState(() => _unreadCount = count);
      });
    }
  }

  Future<void> _signOut() async {
    final auth = context.read<AuthService>();
    await auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      // ── Drawer ──────────────────────────────────────────────────────────
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              decoration: BoxDecoration(color: colorScheme.primary),
              accountName: const Text(
                'Student',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              accountEmail: Text(user?.email ?? ''),
              currentAccountPicture: CircleAvatar(
                backgroundColor: colorScheme.onPrimary,
                child: Icon(Icons.person, color: colorScheme.primary, size: 36),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.home_outlined),
              title: const Text('Home'),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.bookmark_outlined),
              title: const Text('Favourites'),
              onTap: () {
                Navigator.pop(context);
                if (user != null) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FavouritesScreen(uid: user.uid),
                    ),
                  );
                }
              },
            ),
            ListTile(
              leading: Badge(
                isLabelVisible: _unreadCount > 0,
                label: Text('$_unreadCount'),
                child: const Icon(Icons.notifications_outlined),
              ),
              title: const Text('Notifications'),
              trailing: _unreadCount > 0
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$_unreadCount unread',
                        style: TextStyle(
                            color: colorScheme.onPrimary, fontSize: 11),
                      ),
                    )
                  : null,
              onTap: () {
                Navigator.pop(context);
                if (user != null) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          NotificationsScreen(uid: user.uid),
                    ),
                  ).then((_) => _loadNotices());
                }
              },
            ),
            const Divider(),
            // Category shortcuts
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text('Categories',
                  style: TextStyle(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12)),
            ),
            ...['All', ...NoticeCategories.all].map((cat) => ListTile(
                  leading: Icon(_categoryIcon(cat)),
                  title: Text(cat),
                  selected: _selected == cat,
                  selectedColor: colorScheme.primary,
                  onTap: () {
                    setState(() => _selected = cat);
                    _loadNotices();
                    Navigator.pop(context);
                  },
                )),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title:
                  const Text('Log out', style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(context);
                await _signOut();
              },
            ),
          ],
        ),
      ),
      // ── AppBar ──────────────────────────────────────────────────────────
      appBar: AppBar(
        title: const Text('MUBS Noticeboard'),
        actions: [
          // Bell icon with unread badge
          if (user != null)
            IconButton(
              tooltip: 'Notifications',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        NotificationsScreen(uid: user.uid),
                  ),
                ).then((_) => _loadNotices());
              },
              icon: Badge(
                isLabelVisible: _unreadCount > 0,
                label: Text(
                  _unreadCount > 99 ? '99+' : '$_unreadCount',
                  style: const TextStyle(fontSize: 10),
                ),
                child: const Icon(Icons.notifications_outlined),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _loadNotices,
          ),
        ],
      ),
      // ── Body ────────────────────────────────────────────────────────────
      body: Column(
        children: [
          // Offline banner
          if (!_isOnline)
            Container(
              width: double.infinity,
              color: Colors.orange.shade700,
              padding:
                  const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
              child: const Row(
                children: [
                  Icon(Icons.wifi_off, color: Colors.white, size: 16),
                  SizedBox(width: 8),
                  Text(
                    'You are offline — showing cached notices',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ],
              ),
            ),
          // Active category chip
          if (_selected != 'All')
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  Chip(
                    label: Text(_selected),
                    avatar: Icon(_categoryIcon(_selected), size: 16),
                    deleteIcon: const Icon(Icons.close, size: 16),
                    onDeleted: () {
                      setState(() => _selected = 'All');
                      _loadNotices();
                    },
                  ),
                ],
              ),
            ),
          // Search bar
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search notices...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v.toLowerCase()),
            ),
          ),
          // Notice list
          Expanded(
            child: FutureBuilder<List<Notice>>(
              future: _noticesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  // Show a subtle shimmer instead of blocking the whole screen
                  return ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: 4,
                    itemBuilder: (_, __) => const _ShimmerCard(),
                  );
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                final all = snapshot.data ?? [];
                final items = all
                    .where((n) =>
                        n.title.toLowerCase().contains(_query) ||
                        n.body.toLowerCase().contains(_query))
                    .toList();

                if (all.isEmpty) {
                  return _EmptyState(
                    icon: Icons.campaign_outlined,
                    title: 'No notices yet',
                    subtitle: _isOnline
                        ? 'Check back later for new announcements.'
                        : 'You\'re offline and there\'s no cached data.',
                  );
                }

                if (items.isEmpty) {
                  return _EmptyState(
                    icon: Icons.search_off,
                    title: 'No results',
                    subtitle: 'Try a different search term or category.',
                  );
                }

                final uid = user?.uid;

                return RefreshIndicator(
                  onRefresh: () async => _loadNotices(),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final n = items[i];
                      return FutureBuilder<bool>(
                        future: uid == null
                            ? Future.value(true)
                            : _service.isRead(uid, n.id),
                        builder: (context, snap) {
                          final read = snap.data ?? false;
                          return NoticeCard(
                            notice: n,
                            read: read,
                            uid: uid,
                            onTap: () async {
                              final nav = Navigator.of(context);
                              if (uid != null && !read) {
                                await _service.markRead(uid, n.id, true);
                                if (!mounted) return;
                                setState(() {});
                              }
                              if (!mounted) return;
                              showDialog(
                                context: nav.context,
                                builder: (_) => AlertDialog(
                                  title: Text(n.title),
                                  content: SingleChildScrollView(
                                      child: Text(n.body)),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(nav.context),
                                      child: const Text('Close'),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'Academics':
        return Icons.school_outlined;
      case 'Exams':
        return Icons.edit_note_outlined;
      case 'Events':
        return Icons.event_outlined;
      case 'Admin':
        return Icons.admin_panel_settings_outlined;
      default:
        return Icons.list_outlined;
    }
  }
}

// ── Empty state widget ───────────────────────────────────────────────────────
class _EmptyState extends StatelessWidget {  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 72,
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.4)),
            const SizedBox(height: 16),
            Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}

// ── Shimmer placeholder card ─────────────────────────────────────────────────
class _ShimmerCard extends StatefulWidget {
  const _ShimmerCard();

  @override
  State<_ShimmerCard> createState() => _ShimmerCardState();
}

class _ShimmerCardState extends State<_ShimmerCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.3, end: 0.7).animate(_ctrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _bar(0.3, 14, _anim.value),
              const SizedBox(height: 12),
              _bar(0.7, 16, _anim.value),
              const SizedBox(height: 8),
              _bar(1.0, 12, _anim.value),
              const SizedBox(height: 4),
              _bar(0.85, 12, _anim.value),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bar(double widthFactor, double height, double opacity) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: opacity),
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );
  }
}
