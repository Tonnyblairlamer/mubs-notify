import 'package:flutter/material.dart';
import '../models/notice.dart';
import '../services/engagement_service.dart';
import '../services/notice_service.dart';
import '../widgets/notice_card.dart';

class FavouritesScreen extends StatefulWidget {
  final String uid;
  const FavouritesScreen({super.key, required this.uid});

  @override
  State<FavouritesScreen> createState() => _FavouritesScreenState();
}

class _FavouritesScreenState extends State<FavouritesScreen> {
  final _eng = EngagementService();
  final _noticeService = NoticeService();
  late Future<List<Notice>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _fetchFavourites();
    });
  }

  Future<List<Notice>> _fetchFavourites() async {
    final ids = await _eng.getFavouriteIds(widget.uid);
    if (ids.isEmpty) return [];
    // Load all notices then filter to favourites
    final all = await _noticeService.getNotices();
    return all.where((n) => ids.contains(n.id)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Favourites'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: FutureBuilder<List<Notice>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bookmark_border,
                        size: 72,
                        color: Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.4)),
                    const SizedBox(height: 16),
                    Text('No favourites yet',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    const Text(
                      'Tap the bookmark icon on any notice to save it here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => _load(),
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final n = items[i];
                return NoticeCard(
                  notice: n,
                  read: true,
                  uid: widget.uid,
                  onTap: () => showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: Text(n.title),
                      content:
                          SingleChildScrollView(child: Text(n.body)),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
