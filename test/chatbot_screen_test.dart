import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:vibr/core/network/api_exception.dart';
import 'package:vibr/core/state/app_controller.dart';
import 'package:vibr/features/chatbot/chat_repository.dart';
import 'package:vibr/features/chatbot/chat_sidebar.dart';
import 'package:vibr/features/chatbot/chatbot_screen.dart';
import 'package:vibr/features/profile/profile_repository.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _FakeChatRepository extends ChatRepository {
  final sent = <(String, String?)>[];
  final images = <Uint8List?>[];
  Future<ChatReply> Function()? onSend;

  @override
  Future<ChatReply> send(
    String message, {
    String? conversationId,
    Uint8List? image,
  }) {
    images.add(image);
    sent.add((message, conversationId));
    return onSend?.call() ??
        Future.value(
          const ChatReply(conversationId: 'c1', reply: 'Jawaban agent'),
        );
  }

  @override
  Future<List<ChatConversation>> conversations() async => [
    ChatConversation(
      id: 'c9',
      title: 'Obrolan lama',
      updatedAt: DateTime(2026),
    ),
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

  Future<void> open(WidgetTester tester, {double width = 400}) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repository = _FakeChatRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: ChatbotScreen(
          repository: repository,
          pickImage: () async => XFile.fromData(_png),
        ),
      ),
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
    final disclaimer = find.textContaining('can make mistakes');
    expect(disclaimer, findsOneWidget);

    await send(tester, 'Lanjut');
    await tester.pumpAndSettle();
    // Hanya di bawah balasan terbaru.
    expect(disclaimer, findsOneWidget);
    expect(
      tester.getTopLeft(disclaimer).dy,
      greaterThan(tester.getBottomLeft(find.text('Jawaban agent').last).dy),
    );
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

  testWidgets('layar lebar selalu menampilkan panel riwayat', (tester) async {
    await open(tester, width: 1200);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chatbot-history')), findsNothing);
    await tester.tap(find.text('Obrolan lama'));
    await tester.pumpAndSettle();
    expect(find.text('Isi lama'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('chatbot-new')));
    await tester.pumpAndSettle();
    expect(find.text('Isi lama'), findsNothing);
  });

  testWidgets('gambar terkirim, dan kembali ke input saat gagal', (
    tester,
  ) async {
    await open(tester);
    final preview = find.byKey(const ValueKey('chatbot-image-preview'));
    await tester.tap(find.byKey(const ValueKey('chatbot-add-image')));
    await tester.pumpAndSettle();
    expect(preview, findsOneWidget);

    repository.onSend = () async => throw const ApiException(message: 'Gagal');
    await tester.tap(find.byKey(const ValueKey('chatbot-send')));
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(preview, findsOneWidget);

    repository.onSend = null;
    await tester.tap(find.byKey(const ValueKey('chatbot-send')));
    await tester.pumpAndSettle();
    expect(repository.images, [_png, _png]);
    expect(preview, findsNothing);
    expect(find.text('Jawaban agent'), findsOneWidget);
  });

  testWidgets('menyapa akun yang login di percakapan baru', (tester) async {
    final controller = AppController();
    await tester.pumpWidget(
      MaterialApp(
        home: ChatbotScreen(
          controller: controller,
          repository: _FakeChatRepository(),
        ),
      ),
    );
    expect(find.textContaining('Hi! 👋'), findsOneWidget);
    expect(find.textContaining('can make mistakes'), findsNothing);

    // Profil selesai dimuat setelah chat terbuka.
    controller.updateUser(
      const UserProfile(name: 'anjay keren', email: 'a@vibr.id'),
    );
    await tester.pump();
    expect(find.textContaining('Hi, anjay! 👋'), findsOneWidget);

    await send(tester, 'Halo');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chatbot-greeting')), findsNothing);
  });

  test('pengelompokan tanggal riwayat', () {
    final now = DateTime(2026, 12, 29, 1);
    expect(chatDateGroup(DateTime(2026, 12, 29), now), 'Hari ini');
    expect(chatDateGroup(DateTime(2026, 12, 28, 23), now), 'Kemarin');
    expect(chatDateGroup(DateTime(2026, 12, 22), now), '7 hari terakhir');
    expect(chatDateGroup(DateTime(2026, 12, 21), now), 'Lebih lama');
  });
}
