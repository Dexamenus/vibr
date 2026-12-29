import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibr/core/network/api_client.dart';
import 'package:vibr/core/network/api_exception.dart';
import 'package:vibr/features/ai_images/ai_image_repository.dart';
import 'package:vibr/features/auth/auth_flow.dart';
import 'package:vibr/features/media/media_repository.dart';

class _FakeMedia extends MediaRepository {
  final uploads = <String>[];

  @override
  Future<String> uploadImage({
    required String brandId,
    required Uint8List bytes,
    required String filename,
    String mimeType = 'image/jpeg',
  }) async {
    uploads.add('$brandId $filename $mimeType');
    return 'asset-1';
  }
}

void main() {
  group('AiImageRepository', () {
    late HttpServer server;
    late AiImageRepository repository;
    late _FakeMedia media;
    late List<Map<String, dynamic>> jobs;
    final requests = <String>[];
    final bodies = <Object?>[];

    setUp(() async {
      requests.clear();
      bodies.clear();
      SharedPreferences.setMockInitialValues({
        AuthFlow.currentBrandIdPreferenceKey: 'b1',
      });
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        final text = await utf8.decoder.bind(request).join();
        requests.add('${request.method} ${request.uri.path}');
        if (text.isNotEmpty) bodies.add(jsonDecode(text));
        final data = request.method == 'POST'
            ? {'id': 'j1', 'status': 'pending'}
            : jobs.length > 1
            ? jobs.removeAt(0)
            : jobs.first;
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          jsonEncode({'success': true, 'statusCode': 200, 'data': data}),
        );
        await request.response.close();
      });
      media = _FakeMedia();
      repository = AiImageRepository(
        apiClient: ApiClient(baseUrl: 'http://127.0.0.1:${server.port}/api'),
        media: media,
        pollInterval: const Duration(milliseconds: 5),
      );
    });

    tearDown(() async {
      repository.close();
      await server.close(force: true);
    });

    Future<AiImage> generate({Uint8List? reference}) => repository.generate(
      prompt: 'jerapah',
      style: 'realistic',
      tone: 'Casual',
      aspectRatio: '4:5',
      reference: reference,
    );

    test('membuat gambar tanpa menyentuh endpoint Canva', () async {
      jobs = [
        {'status': 'processing'},
        {
          'status': 'completed',
          'resultAsset': {'id': 'm1', 'url': 'https://x/1.png'},
        },
      ];
      final image = await generate(reference: Uint8List(3));
      expect(image.url, 'https://x/1.png');
      expect(requests.first, 'POST /api/brands/b1/ai-jobs/generate-image');
      expect(requests.where((path) => path.contains('generator')), isEmpty);
      expect(bodies.single, {
        'prompt': 'jerapah',
        'style': 'realistic',
        'tone': 'Casual',
        'aspectRatio': '4:5',
        'referenceAssetId': 'asset-1',
      });
    });

    test('hapus latar mengunggah foto lalu memproses aset itu', () async {
      jobs = [
        {
          'status': 'completed',
          'resultAsset': {'id': 'm2', 'url': 'https://x/2.png'},
        },
      ];
      await repository.removeBackground(
        bytes: Uint8List(3),
        filename: 'foto.png',
        mimeType: 'image/png',
      );
      expect(media.uploads, ['b1 foto.png image/png']);
      expect(requests.first, 'POST /api/brands/b1/ai-jobs/remove-background');
      expect(bodies.single, {'mediaAssetId': 'asset-1'});
    });

    test('alasan gagal dari server diteruskan', () async {
      jobs = [
        {
          'status': 'failed',
          'outputJson': {'error': 'Kuota habis'},
        },
      ];
      await expectLater(
        generate(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Kuota habis',
          ),
        ),
      );
    });

    test('tanpa brand langsung diberi tahu', () async {
      SharedPreferences.setMockInitialValues({});
      await expectLater(generate(), throwsA(isA<ApiException>()));
      expect(requests, isEmpty);
    });
  });
}
