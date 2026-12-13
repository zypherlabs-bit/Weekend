import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/models/models.dart';
import 'package:weekend/repositories/message_repository.dart';

ChatMessage _msg(String id, int ts, [String text = '']) => ChatMessage(
  id: id,
  senderId: 'user_1',
  text: text.isEmpty ? id : text,
  timestamp: ts,
);

void main() {
  group('compareChatMessages', () {
    test('orders by timestamp, then id as tie-breaker', () {
      expect(compareChatMessages(_msg('b', 100), _msg('a', 200)), lessThan(0));
      expect(compareChatMessages(_msg('a', 100), _msg('b', 100)), lessThan(0));
      expect(compareChatMessages(_msg('a', 100), _msg('a', 100)), 0);
    });
  });

  group('mergeChatMessages', () {
    test('dedupes by id with incoming winning (realtime update)', () {
      final base = [_msg('1', 100, 'old'), _msg('2', 200)];
      final incoming = [_msg('1', 100, 'edited'), _msg('3', 300)];
      final merged = mergeChatMessages(base, incoming);
      expect(merged.map((m) => m.id), ['1', '2', '3']);
      expect(merged.first.text, 'edited');
    });

    test('prepends an older page without duplicates at the seam', () {
      final window = [_msg('3', 300), _msg('4', 400)];
      final olderPage = [_msg('1', 100), _msg('2', 200), _msg('3', 300)];
      final merged = mergeChatMessages(olderPage, window);
      expect(merged.map((m) => m.id), ['1', '2', '3', '4']);
    });

    test('handles messages arriving during pagination (newer insert)', () {
      final olderLoaded = [_msg('1', 100), _msg('2', 200), _msg('3', 300)];
      final merged = mergeChatMessages(olderLoaded, [_msg('4', 400)]);
      expect(merged.map((m) => m.id), ['1', '2', '3', '4']);
    });

    test('empty inputs stay empty', () {
      expect(mergeChatMessages(const [], const []), isEmpty);
    });
  });

  group('oldestChatMessage', () {
    test('returns the chronological minimum regardless of list order', () {
      final oldest = oldestChatMessage([
        _msg('2', 200),
        _msg('1', 100),
        _msg('3', 300),
      ]);
      expect(oldest?.id, '1');
    });

    test('null for empty list', () {
      expect(oldestChatMessage(const []), isNull);
    });
  });

  group('chatMessageFromRow', () {
    test('maps a full messages row', () {
      final m = chatMessageFromRow({
        'id': 'm1',
        'sender_id': 'u9',
        'text': 'hello',
        'created_at': '2026-12-13T10:00:00.000Z',
        'translated_text': 'hola',
        'is_translated': true,
        'is_read': true,
        'risk_flags': ['url_present', 42, 'money_request'],
      });
      expect(m.id, 'm1');
      expect(m.senderId, 'u9');
      expect(m.text, 'hello');
      expect(m.translatedText, 'hola');
      expect(m.isTranslated, isTrue);
      expect(m.isRead, isTrue);
      expect(m.riskFlags, ['url_present', 'money_request']);
      expect(
        m.timestamp,
        DateTime.parse('2026-12-13T10:00:00.000Z').millisecondsSinceEpoch,
      );
    });

    test('tolerates missing optional columns', () {
      final m = chatMessageFromRow({'id': 'm2', 'sender_id': 'u1'});
      expect(m.text, '');
      expect(m.timestamp, 0);
      expect(m.isTranslated, isFalse);
      expect(m.riskFlags, isEmpty);
    });
  });

  test('page size is bounded', () {
    expect(MessageRepository.messagePageSize, 50);
  });
}
