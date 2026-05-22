import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/notice.dart';
import '../services/auth_service.dart';
import '../services/notice_service.dart';
import '../utils/categories.dart';
import 'notice_form.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final _service = NoticeService();
  String _selected = 'All';

  Future<void> _signOut() async {
    final auth = context.read<AuthService>();
    await auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final colorScheme = Theme.of(context).colorScheme;
    final query = _service.noticesQuery(category: _selected).limitToLast(100);

    return Scaffold(
      // ── Drawer ──────────────────────────────────────────────────────────
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              decoration: BoxDecoration(color: colorScheme.primary),
              accountName: const Text(
                'Admin',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              accountEmail: Text(user?.email ?? ''),
              currentAccountPicture: CircleAvatar(
                backgroundColor: colorScheme.onPrimary,
                child: Icon(Icons.admin_panel_settings,
                    color: colorScheme.primary, size: 36),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.dashboard_outlined),
              title: const Text('Dashboard'),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.add_circle_outline),
              title: const Text('New Notice'),
              onTap: () async {
                Navigator.pop(context);
                final messenger = ScaffoldMessenger.of(context);
                final created = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const NoticeFormScreen()),
                );
                if (!mounted) return;
                if (created == true) {
                  messenger.showSnackBar(
                      const SnackBar(content: Text('Notice created')));
                }
              },
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text('Filter by Category',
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
        title: const Text('Admin Dashboard'),
        actions: [
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selected,
              items: ['All', ...NoticeCategories.all]
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _selected = v ?? 'All'),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final messenger = ScaffoldMessenger.of(context);
          final created = await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (_) => const NoticeFormScreen()),
          );
          if (!mounted) return;
          if (created == true) {
            messenger
                .showSnackBar(const SnackBar(content: Text('Notice created')));
          }
        },
        icon: const Icon(Icons.add),
        label: const Text('New Notice'),
      ),
      // ── Body ────────────────────────────────────────────────────────────
      body: StreamBuilder<DatabaseEvent>(
        stream: query.onValue,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.snapshot.value == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.campaign_outlined,
                        size: 72,
                        color: colorScheme.primary.withValues(alpha: 0.4)),
                    const SizedBox(height: 16),
                    Text('No notices yet',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    const Text(
                      'Tap the + button below to post the first notice.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            );
          }

          final raw = Map<dynamic, dynamic>.from(
              snapshot.data!.snapshot.value as Map);
          final items = raw.entries.map((e) {
            final map = Map<String, dynamic>.from(e.value as Map);
            map['id'] = e.key as String;
            return Notice.fromMap(map);
          }).toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final n = items[i];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        colorScheme.primaryContainer,
                    child: Icon(_categoryIcon(n.category),
                        color: colorScheme.primary, size: 20),
                  ),
                  title: Text(n.title,
                      style:
                          const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    '${n.category} • ${_formatDate(n.createdAt)}',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Delete notice',
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: const Text('Delete notice?'),
                          content: Text(
                              'This will permanently delete "${n.title}".'),
                          actions: [
                            TextButton(
                                onPressed: () =>
                                    Navigator.pop(context, false),
                                child: const Text('Cancel')),
                            TextButton(
                                onPressed: () =>
                                    Navigator.pop(context, true),
                                child: const Text('Delete',
                                    style:
                                        TextStyle(color: Colors.red))),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        await _service.deleteNotice(n.id);
                        if (!mounted) return;
                        messenger.showSnackBar(const SnackBar(
                            content: Text('Notice deleted')));
                      }
                    },
                  ),
                  onTap: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final updated = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => NoticeFormScreen(notice: n),
                      ),
                    );
                    if (!mounted) return;
                    if (updated == true) {
                      messenger.showSnackBar(
                          const SnackBar(content: Text('Notice updated')));
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _formatDate(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms).toLocal();
    return '${dt.day}/${dt.month}/${dt.year}';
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
