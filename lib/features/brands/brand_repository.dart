import '../../core/models/brand.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';

class BrandRepository {
  BrandRepository({ApiClient? apiClient, Future<String?> Function()? tokenReader})
      : _apiClient = apiClient ?? ApiClient(tokenProvider: tokenReader);

  final ApiClient _apiClient;

  Future<List<Brand>> listBrands() async {
    final response = await _apiClient.get('brands');
    if (response is! List) {
      throw const ApiException(message: 'Daftar brand tidak valid.');
    }
    return response
        .whereType<Map<String, dynamic>>()
        .map(Brand.fromJson)
        .toList(growable: false);
  }

  Future<Brand> createBrand({
    required String name,
    String? description,
    String? industry,
    String? toneOfVoice,
    String? primaryColor,
    String? secondaryColor,
  }) async {
    final response = await _apiClient.post(
      'brands',
      body: {
        'name': name,
        if (description != null && description.isNotEmpty) 'description': description,
        if (industry != null && industry.isNotEmpty) 'industry': industry,
        if (toneOfVoice != null && toneOfVoice.isNotEmpty) 'toneOfVoice': toneOfVoice,
        if (primaryColor != null && primaryColor.isNotEmpty) 'primaryColor': primaryColor,
        if (secondaryColor != null && secondaryColor.isNotEmpty) 'secondaryColor': secondaryColor,
      },
    );
    if (response is! Map<String, dynamic>) {
      throw const ApiException(message: 'Server mengirim data brand yang tidak valid.');
    }
    return Brand.fromJson(response);
  }

  Future<Brand> getBrand(String id) async {
    final response = await _apiClient.get('brands/$id');
    if (response is! Map<String, dynamic>) {
      throw const ApiException(message: 'Data brand tidak valid.');
    }
    return Brand.fromJson(response);
  }

  Future<Brand> updateBrand(
    String id, {
    String? name,
    String? description,
    String? industry,
    String? toneOfVoice,
    String? primaryColor,
    String? secondaryColor,
    String? logoAssetId,
  }) async {
    final response = await _apiClient.patch(
      'brands/$id',
      body: {
        if (name != null) 'name': name,
        if (description != null) 'description': description,
        if (industry != null) 'industry': industry,
        if (toneOfVoice != null) 'toneOfVoice': toneOfVoice,
        if (primaryColor != null) 'primaryColor': primaryColor,
        if (secondaryColor != null) 'secondaryColor': secondaryColor,
        if (logoAssetId != null) 'logoAssetId': logoAssetId,
      },
    );
    if (response is! Map<String, dynamic>) {
      throw const ApiException(message: 'Server mengirim data brand yang tidak valid.');
    }
    return Brand.fromJson(response);
  }

  Future<void> deleteBrand(String id) async {
    await _apiClient.delete('brands/$id');
  }

  void close() => _apiClient.close();
}
