import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/models/post.dart';
import '../data/chat_repository.dart';

/// Search only messages the user is still allowed to see.
List<Message> searchChatMessages(
  List<Message> loaded, {
  required String query,
  required String me,
  DateTime? clearedAt,
  DateTime? seenBefore,
  DateTime? now,
}) {
  final word = query.trim().toLowerCase();
  if (word.isEmpty) return const [];
  final visible = ChatRepository.visible(
    loaded.where((m) => !m.vanish).toList(),
    me: me, clearedAt: clearedAt, seenBefore: seenBefore, now: now,
  );
  return visible.where((m) =>
      !m.isSystem && m.text.toLowerCase().contains(word)).toList();
}

/// Searches messages locally, in pages. The search text is never sent to a
/// search provider; older pages are fetched from the user's own conversation.
class ChatSearchScreen extends StatefulWidget {
  const ChatSearchScreen({
    super.key,
    required this.chatId,
    required this.me,
    required this.clearedAt,
    required this.seenBefore,
  });

  final String chatId;
  final String me;
  final DateTime? clearedAt;
  final DateTime? seenBefore;

  @override
  State<ChatSearchScreen> createState() => _ChatSearchScreenState();
}

class _ChatSearchScreenState extends State<ChatSearchScreen> {
  static const _pageSize = 200;
  final _controller = TextEditingController();
  final _loaded = <Message>[];
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _loading = false;
  bool _hasMore = true;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _nextPage();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _nextPage() async {
    if (_loading || !_hasMore) return;
    setState(() { _loading = true; _error = null; });
    try {
      Query<Map<String, dynamic>> q = ChatRepository.instance
          .ref(widget.chatId)
          .collection('messages')
          .orderBy('createdAt', descending: true)
          .limit(_pageSize);
      final cursor = _cursor;
      if (cursor != null) q = q.startAfterDocument(cursor);
      final page = await q.get();
      if (!mounted) return;
      setState(() {
        _loaded.addAll(page.docs.map(Message.fromDoc));
        if (page.docs.isNotEmpty) _cursor = page.docs.last;
        _hasMore = page.docs.length == _pageSize;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load messages. Try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    // Once-seen messages are intentionally never resurfaced in search.
    final matches = searchChatMessages(
      _loaded, query: query, me: widget.me,
      clearedAt: widget.clearedAt, seenBefore: widget.seenBefore,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Search messages')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              key: const ValueKey('chat-search-input'),
              controller: _controller,
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search messages',
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          if (query.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                '${matches.length} found in ${_loaded.length} loaded messages',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ),
          Expanded(
            child: query.isEmpty
                ? const Center(child: Text('Type to search this chat'))
                : ListView.builder(
                    itemCount: matches.length + 1,
                    itemBuilder: (context, index) {
                      if (index == matches.length) {
                        if (_loading) return const Center(child: CircularProgressIndicator());
                        if (_error != null || _hasMore) {
                          return Center(
                            child: TextButton(
                              onPressed: _nextPage,
                              child: Text(_error ?? 'Search older messages'),
                            ),
                          );
                        }
                        if (matches.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(child: Text('No matching messages')),
                          );
                        }
                        return const SizedBox(height: 24);
                      }
                      final m = matches[index];
                      final date = m.createdAt.toLocal();
                      final minute = date.minute.toString().padLeft(2, '0');
                      return ListTile(
                        key: ValueKey('search-result-${m.id}'),
                        title: Text(m.text, maxLines: 3, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${m.senderId == widget.me ? 'You' : 'Other'} · '
                            '${date.day}/${date.month}/${date.year} ${date.hour}:$minute'),
                        // A result outside the currently loaded chat window is
                        // still readable here; do not offer a broken jump.
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
