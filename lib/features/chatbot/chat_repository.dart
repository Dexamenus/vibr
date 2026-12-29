import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../auth/auth_repository.dart';

class ChatReply {
  const ChatReply({required this.conversationId, required this.reply});

  final String conversationId;
  final String reply;
}

class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.title,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final DateTime updatedAt;
}

class ChatHistoryMessage {
  const ChatHistoryMessage({
    required this.id,
    required this.isUser,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final bool isUser;
  final String content;
  final DateTime createdAt;
}

class ChatRepository {
  ChatRepository({ApiClient? apiClient})
    : _apiClient =
          apiClient ?? ApiClient(tokenProvider: SecureAccessTokenStore().read);

  final ApiClient _apiClient;

  Future<ChatReply> send(String message, {String? conversationId}) async {
    final response = await _apiClient.post(
      'chat',
      body: {
        'message': message,
        if (conversationId != null) 'conversationId': conversationId,
      },
      // Batas di server 85 detik; beri sedikit kelonggaran.
      timeout: const Duration(seconds: 90),
    );
    if (response is! Map ||
        response['conversationId'] is! String ||
        response['reply'] is! String) {
      throw const ApiException(message: 'Respons asisten tidak valid.');
    }
    return ChatReply(
      conversationId: response['conversationId'] as String,
      reply: response['reply'] as String,
    );
  }

  Future<List<ChatConversation>> conversations() async {
    final response = await _apiClient.get('chat/conversations');
    if (response is! List) {
      throw const ApiException(message: 'Riwayat percakapan tidak valid.');
    }
    return [
      for (final item in response.whereType<Map>())
        ChatConversation(
          id: item['id'].toString(),
          title: item['title'].toString(),
          updatedAt: _date(item['updatedAt']),
        ),
    ];
  }

  Future<List<ChatHistoryMessage>> messages(String conversationId) async {
    final response = await _apiClient.get(
      'chat/conversations/$conversationId/messages',
    );
    if (response is! List) {
      throw const ApiException(message: 'Riwayat percakapan tidak valid.');
    }
    return [
      for (final item in response.whereType<Map>())
        ChatHistoryMessage(
          id: item['id'].toString(),
          isUser: item['role'] == 'user',
          content: item['content'].toString(),
          createdAt: _date(item['createdAt']),
        ),
    ];
  }

  static DateTime _date(Object? value) =>
      DateTime.tryParse(value?.toString() ?? '')?.toLocal() ?? DateTime.now();

  void close() => _apiClient.close();
}
