import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vibr/core/network/api_client.dart';
import 'package:vibr/core/network/api_exception.dart';
import 'package:vibr/features/auth/auth_repository.dart';

void main() {
  late HttpServer server;
  late AuthRepository repository;
  late _MemoryAccessTokenStore tokenStore;
  late String responseBody;
  late String requestPath;
  late String requestBody;
  late String? authorizationHeader;
  late bool tokenProviderCalled;

  setUp(() async {
    responseBody = jsonEncode({
      'success': true,
      'statusCode': 200,
      'message': 'Success',
      'data': {
        'accessToken': 'vibr-jwt-token',
        'user': {
          'id': 'user-id',
          'name': 'Test User',
          'email': 'test@example.com',
          'avatarUrl': null,
          'status': 'active',
          'role': 'user',
        },
        'isNewUser': true,
      },
    });
    requestPath = '';
    requestBody = '';
    authorizationHeader = null;
    tokenProviderCalled = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      requestPath = request.uri.path;
      requestBody = await utf8.decoder.bind(request).join();
      authorizationHeader = request.headers.value(
        HttpHeaders.authorizationHeader,
      );
      request.response.headers.contentType = ContentType.json;
      request.response.write(responseBody);
      await request.response.close();
    });

    tokenStore = _MemoryAccessTokenStore();
    final apiClient = ApiClient(
      baseUrl: 'http://${server.address.address}:${server.port}/api',
      tokenProvider: () {
        tokenProviderCalled = true;
        return 'existing-token';
      },
    );
    repository = AuthRepository(apiClient: apiClient, tokenStore: tokenStore);
  });

  tearDown(() async {
    repository.close();
    await server.close(force: true);
  });

  test('exchanges Google ID token with backend and stores its JWT', () async {
    final result = await repository.signInWithGoogle('google-id-token');

    expect(requestPath, '/api/auth/google');
    expect(jsonDecode(requestBody), {'idToken': 'google-id-token'});
    expect(authorizationHeader, isNull);
    expect(tokenProviderCalled, isFalse);
    expect(result.accessToken, 'vibr-jwt-token');
    expect(result.user['email'], 'test@example.com');
    expect(result.isNewUser, isTrue);
    expect(tokenStore.value, 'vibr-jwt-token');
  });

  test(
    'does not save a token when the backend response is incomplete',
    () async {
      responseBody = jsonEncode({
        'success': true,
        'statusCode': 200,
        'message': 'Success',
        'data': {'accessToken': 'jwt-without-user'},
      });

      await expectLater(
        repository.signInWithGoogle('google-id-token'),
        throwsA(isA<ApiException>()),
      );
      expect(tokenStore.value, isNull);
    },
  );

  test(
    'rejects an empty Google ID token before contacting the backend',
    () async {
      await expectLater(
        repository.signInWithGoogle(' '),
        throwsA(isA<ApiException>()),
      );
      expect(requestPath, isEmpty);
      expect(tokenStore.value, isNull);
    },
  );
}

class _MemoryAccessTokenStore implements AccessTokenStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String token) async {
    value = token;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}
