import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/notice.dart';
import '../services/notice_service.dart';
import '../services/database_helper.dart';

class NotificationsScreen extends StatefulWidget {
  final String uid;
  const NotificationsScreen({super.key, required this.uid});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with SingleTickerProviderStateMixin {
  final _noticeService = NoticeService();
  final _db = DatabaseHelper();
  late TabController _tabCtrl;
  late Future<_NotifData> _future;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  void _load() {
    setState(() {
      _future = _fetchData();
    });
  }

  Future<_NotifData> _fetchData() async {
    final all = await _noticeService.getNotices();
    final readStatuses = await Future.wait(
      all.map((n) => _db.isRead(widget.uid, n.id)),
    );
    final unread = <Notice>[];
    final read = <Notice>[];
    for (var i = 0; i < all.length; i++) {
      if (readStatuses[i]) {
        read.add(all[i]);
      } else {
        unread.add(all[i]);
      }
    }
    return _NotifData(unread: unread, read: read);
  }

  Future<void> _markAllRead() async {
    final data = await _future;
    for (final n in data.unread) {
      await _noticeService.markRead(widget.uid, n.id, true);
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(text: 'Unread'),
            Tab(text: 'Read'),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: _markAllRead,
            icon: const Icon(Icons.done_all, size: 18),
            label: const Text('Mark all read'),
            style: TextButton.styleFrom(
              foregroundColor: color.onPrimary,
            ),
          ),
        ],
      ),
      body: FutureBuilder<_NotifData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data ?? _NotifData(unread: [], read: []);

          return TabBarView(
            controller: _tabCtrl,
            children: [
              // ── Unread tab ──────────────────────────────────────────
              _NoticeList(
                notices: data.unread,
                uid: widget.uid,
                isRead: false,
                emptyIcon: Icons.notifications_none,
                emptyTitle: 'All caught up!',
                emptySubtitle: 'No unread notices.',
                onTap: (n) async {
                  await _noticeService.markRead(widget.uid, n.id, true);
                  _load();
                  if (!mounted) return;
                  _showDetail(context, n);
                },
              ),
              // ── Read tab ────────────────────────────────────────────
              _NoticeList(
                notices: data.read,
                uid: widget.uid,
                isRead: true,
                emptyIcon: Icons.mark_email_read_outlined,
                emptyTitle: 'Nothing read yet',
                emptySubtitle: 'Notices you\'ve opened will appear here.',
                onTap: (n) => _showDetail(context, n),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showDetail(BuildContext context, Notice n) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(n.title),
        content: SingleChildScrollView(child: Text(n.body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

// ── Data holder ───────────────────────────────────────────────────────────────
class _NotifData {
  final List<Notice> unread;
  final List<Notice> read;
  _NotifData({required this.unread, required this.read});
}

// ── Notice list ───────────────────────────────────────────────────────────────
class _NoticeList extends StatelessWidget {
  final List<Notice> notices;
  final String uid;
  final bool isRead;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptySubtitle;
  final void Function(Notice) onTap;

  const _NoticeList({
    required this.notices,
    required this.uid,
    required this.isRead,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptySubtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;

    if (notices.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(emptyIcon,
                  size: 72,
                  color: color.primary.withValues(alpha: 0.35)),
              const SizedBox(height: 16),
              Text(emptyTitle,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(emptySubtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: notices.length,
      separatorBuilder: (_, __) =>
          const Divider(height: 1, indent: 72),
      itemBuilder: (context, i) {
        final n = notices[i];
        final dt = DateTime.fromMillisecondsSinceEpoch(n.createdAt).toLocal();
        final timeStr = DateFormat('d MMM · h:mm a').format(dt);

        return ListTile(
          leading: CircleAvatar(
            backgroundColor: isRead
                ? Colors.grey.shade200
                : color.primary.withValues(alpha: 0.15),
            child: Icon(
              _categoryIcon(n.category),
              color: isRead ? Colors.grey : color.primary,
              size: 20,
            ),
          ),
          title: Text(
            n.title,
            style: TextStyle(
              fontWeight:
                  isRead ? FontWeight.normal : FontWeight.bold,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                n.body,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: Colors.grey.shade600, fontSize: 13),
              ),
              const SizedBox(height: 2),
              Text(timeStr,
                  style: TextStyle(
                      color: Colors.grey.shade400, fontSize: 11)),
            ],
          ),
          trailing: isRead
              ? null
              : Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color.primary,
                    shape: BoxShape.circle,
                  ),
                ),
          onTap: () => onTap(n),
        );
      },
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
        return Icons.campaign_outlined;
    }
  }
}
