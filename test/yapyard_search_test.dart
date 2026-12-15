import 'package:flutter_test/flutter_test.dart';
import 'package:instantgram/features/chats/presentation/chat_search_screen.dart';
import 'package:instantgram/shared/models/post.dart';

void main() {
  test('search matches text ignoring case and hides private/expired messages', () {
    final now = DateTime(2026, 1, 10);
    Message message(String id, {String text = 'Hello world',
        List<String> hiddenFor = const [], bool vanish = false,
        DateTime? expireAt, DateTime? date}) => Message(
      id: id, senderId: 'other', text: text, createdAt: date ?? now,
      hiddenFor: hiddenFor, vanish: vanish, expireAt: expireAt,
    );
    final messages = [message('ok'), message('hidden', hiddenFor: ['me']),
      message('gone', vanish: true), message('expired', expireAt: now),
      message('cleared', date: DateTime(2026, 1, 1)),
      message('other', text: 'not a match')];
    final found = searchChatMessages(messages, query: ' HELLO ', me: 'me',
      clearedAt: DateTime(2026, 1, 2), now: now);
    expect(found.map((m) => m.id), ['ok']);
    expect(searchChatMessages(messages, query: ' ', me: 'me', now: now), isEmpty);
  });
}
