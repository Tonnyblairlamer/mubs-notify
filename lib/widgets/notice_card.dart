import 'package:flutter/material.dart';
import '../models/notice.dart';
import '../services/engagement_service.dart';

class NoticeCard extends StatefulWidget {
  final Notice notice;
  final bool read;
  final String? uid; // null = not logged in
  final VoidCallback? onTap;

  const NoticeCard({
    super.key,
    required this.notice,
    this.read = false,
    this.uid,
    this.onTap,
  });

  @override
  State<NoticeCard> createState() => _NoticeCardState();
}

class _NoticeCardState extends State<NoticeCard> {
  final _eng = EngagementService();

  bool _liked = false;
  int _likeCount = 0;
  bool _fav = false;
  String? _myReaction;
  Map<String, int> _reactionCounts = {};
  bool _loadingLike = false;
  bool _loadingFav = false;

  @override
  void initState() {
    super.initState();
    _loadEngagement();
  }

  Future<void> _loadEngagement() async {
    final uid = widget.uid;
    if (uid == null) return;
    final id = widget.notice.id;
    final results = await Future.wait([
      _eng.isLiked(uid, id),
      _eng.getLikeCount(id),
      _eng.isFavourite(uid, id),
      _eng.getUserReaction(uid, id),
      _eng.getReactionCounts(id),
    ]);
    if (!mounted) return;
    setState(() {
      _liked = results[0] as bool;
      _likeCount = results[1] as int;
      _fav = results[2] as bool;
      _myReaction = results[3] as String?;
      _reactionCounts = results[4] as Map<String, int>;
    });
  }

  Future<void> _toggleLike() async {
    final uid = widget.uid;
    if (uid == null || _loadingLike) return;
    setState(() => _loadingLike = true);
    final newLiked = await _eng.toggleLike(uid, widget.notice.id);
    if (!mounted) return;
    setState(() {
      _liked = newLiked;
      _likeCount += newLiked ? 1 : -1;
      _loadingLike = false;
    });
  }

  Future<void> _toggleFav() async {
    final uid = widget.uid;
    if (uid == null || _loadingFav) return;
    setState(() => _loadingFav = true);
    final newFav = await _eng.toggleFavourite(uid, widget.notice.id);
    if (!mounted) return;
    setState(() {
      _fav = newFav;
      _loadingFav = false;
    });
  }

  Future<void> _pickReaction(BuildContext context) async {
    final uid = widget.uid;
    if (uid == null) return;

    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _ReactionPicker(current: _myReaction),
    );
    if (picked == null) return;

    final newReaction = await _eng.setReaction(uid, widget.notice.id, picked);
    if (!mounted) return;

    // Update reaction counts locally
    final updated = Map<String, int>.from(_reactionCounts);
    if (_myReaction != null) {
      updated[_myReaction!] = (updated[_myReaction!] ?? 1) - 1;
      if (updated[_myReaction!]! <= 0) updated.remove(_myReaction!);
    }
    if (newReaction != null) {
      updated[newReaction] = (updated[newReaction] ?? 0) + 1;
    }
    setState(() {
      _myReaction = newReaction;
      _reactionCounts = updated;
    });
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header row ──────────────────────────────────────────
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: color.primary.withValues(alpha: 0.1),
                    ),
                    child: Text(
                      widget.notice.category,
                      style: TextStyle(
                          color: color.primary,
                          fontWeight: FontWeight.w600,
                          fontSize: 12),
                    ),
                  ),
                  const Spacer(),
                  if (!widget.read)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: color.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('NEW',
                          style: TextStyle(
                              color: color.onPrimary,
                              fontSize: 10,
                              fontWeight: FontWeight.bold)),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // ── Title & body ─────────────────────────────────────────
              Text(
                widget.notice.title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                widget.notice.body,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.grey.shade700, height: 1.4),
              ),

              // ── Reaction summary ─────────────────────────────────────
              if (_reactionCounts.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: _reactionCounts.entries
                      .where((e) => e.value > 0)
                      .map((e) => _ReactionBadge(
                          emoji: e.key, count: e.value))
                      .toList(),
                ),
              ],

              const Divider(height: 20),

              // ── Action buttons ───────────────────────────────────────
              Row(
                children: [
                  // Like
                  _ActionButton(
                    icon: _liked
                        ? Icons.thumb_up
                        : Icons.thumb_up_outlined,
                    label: _likeCount > 0 ? '$_likeCount' : 'Like',
                    active: _liked,
                    color: color.primary,
                    onTap: _toggleLike,
                  ),
                  const SizedBox(width: 4),

                  // React
                  _ActionButton(
                    icon: Icons.emoji_emotions_outlined,
                    label: _myReaction ?? 'React',
                    active: _myReaction != null,
                    color: Colors.orange,
                    onTap: () => _pickReaction(context),
                  ),
                  const Spacer(),

                  // Favourite
                  IconButton(
                    icon: Icon(
                      _fav ? Icons.bookmark : Icons.bookmark_border,
                      color: _fav ? Colors.amber.shade700 : Colors.grey,
                    ),
                    tooltip: _fav ? 'Remove from favourites' : 'Save',
                    onPressed: _toggleFav,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Small action button ───────────────────────────────────────────────────────
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: active ? color : Colors.grey),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: active ? color : Colors.grey,
                fontWeight:
                    active ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Reaction badge (shows emoji + count) ─────────────────────────────────────
class _ReactionBadge extends StatelessWidget {
  final String emoji;
  final int count;
  const _ReactionBadge({required this.emoji, required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Text('$emoji $count', style: const TextStyle(fontSize: 12)),
    );
  }
}

// ── Reaction picker bottom sheet ──────────────────────────────────────────────
class _ReactionPicker extends StatelessWidget {
  final String? current;
  const _ReactionPicker({this.current});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('React to this notice',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: EngagementService.reactions.map((emoji) {
              final selected = current == emoji;
              return GestureDetector(
                onTap: () => Navigator.pop(context, emoji),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: selected
                        ? Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.15)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(emoji,
                      style: TextStyle(
                          fontSize: selected ? 36 : 30)),
                ),
              );
            }).toList(),
          ),
          if (current != null) ...[
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.pop(context, current),
              child: const Text('Remove reaction',
                  style: TextStyle(color: Colors.red)),
            ),
          ],
        ],
      ),
    );
  }
}
