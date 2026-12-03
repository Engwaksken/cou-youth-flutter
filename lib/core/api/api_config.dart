import 'api_client.dart';
import 'api_endpoint.dart';
import '../../services/connectivity_service.dart';
import '../../services/offline_cache_service.dart';

class ApiConfig {
  ApiConfig._();

  static final ApiClient client = _create();

  static ApiClient _create() {
    final api = ApiClient(
      baseUrl: ApiEndpoint.current,
      connectivity: ConnectivityService.instance,
      cache: OfflineCacheService.instance,
    );
    ApiEndpoint.addListener((url) => api.baseUrl = url);
    return api;
  }
}
