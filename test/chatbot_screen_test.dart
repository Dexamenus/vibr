import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibr/core/network/api_exception.dart';
import 'package:vibr/features/chatbot/chat_repository.dart';
import 'package:vibr/features/chatbot/chatbot_screen.dart';

class _FakeChatRepository extends ChatRepository {
  final sent = <(String, String?)>[];
  Future<ChatReply> Function()? onSend;

  @override
  Future<ChatReply> send(String message, {String? conversationId}) {
    sent.add((message, conversationId));
    return onSend?.call() ??
        Future.value(
          const ChatReply(conversationId: 'c1', reply: 'Jawaban agent'),
        );
  }

  @override
  Future<List<ChatConversation>> conversations() async => [
    ChatConversation(id: 'c9', title: 'Obrolan lama', updatedAt: DateTime(2026)),
  ];

  @override
  Future<List<ChatHistoryMessage>> messages(String conversationId) async => [
    ChatHistoryMessage(
      id: 'm1',
      isUser: false,
      content: 'Isi lama',
      createdAt: DateTime(2026),
    ),
  ];
}

void main() {
  late _FakeChatRepository repository;

  Future<void> open(WidgetTester tester) async {
    repository = _FakeChatRepository();
    await tester.pumpWidget(
      MaterialApp(home: ChatbotScreen(repository: repository)),
    );
  }

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(const ValueKey('chatbot-input')), text);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('chatbot-send')));
    await tester.pump();
  }

  testWidgets('menampilkan balasan dan melanjutkan percakapan', (tester) async {
    await open(tester);
    await send(tester, 'Halo');
    await tester.pumpAndSettle();
    expect(find.text('Jawaban agent'), findsOneWidget);

    await send(tester, 'Lanjut');
    await tester.pumpAndSettle();
    expect(repository.sent, [('Halo', null), ('Lanjut', 'c1')]);
  });

  testWidgets('pesan kembali ke input saat gagal', (tester) async {
    await open(tester);
    repository.onSend = () async =>
        throw const ApiException(message: 'Pesan error server');
    await send(tester, 'Halo');
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Pesan error server'), findsOneWidget);
    final input = tester.widget<TextField>(
      find.byKey(const ValueKey('chatbot-input')),
    );
    expect(input.controller!.text, 'Halo');
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });

  testWidgets('balasan terlambat diabaikan setelah percakapan baru', (
    tester,
  ) async {
    await open(tester);
    final pending = Completer<ChatReply>();
    repository.onSend = () => pending.future;
    await send(tester, 'Halo');
    await tester.tap(find.byKey(const ValueKey('chatbot-clear')));
    pending.complete(const ChatReply(conversationId: 'c1', reply: 'Terlambat'));
    await tester.pumpAndSettle();
    expect(find.text('Terlambat'), findsNothing);
  });

  testWidgets('membuka riwayat melanjutkan percakapan itu', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('chatbot-history')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Obrolan lama'));
    await tester.pumpAndSettle();
    expect(find.text('Isi lama'), findsOneWidget);

    await send(tester, 'Halo');
    await tester.pumpAndSettle();
    expect(repository.sent.single, ('Halo', 'c9'));
  });
}
