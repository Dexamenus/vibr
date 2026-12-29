import '../../core/models/dashboard_home.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';

class DashboardRepository {
  DashboardRepository({
    ApiClient? apiClient,
    Future<String?> Function()? tokenReader,
  }) : _apiClient = apiClient ?? ApiClient(tokenProvider: tokenReader);

  final ApiClient _apiClient;

  Future<DashboardHome> home(String brandId, {String? timezone}) async {
    final response = await _apiClient.get(
      'brands/$brandId/dashboard/home',
      query: {if (timezone != null) 'timezone': timezone},
    );
    if (response is! Map<String, dynamic>) {
      throw const ApiException(message: 'Data dashboard tidak valid.');
    }
    return DashboardHome.fromJson(response);
  }

  void close() => _apiClient.close();
}
