import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../services/storage_service.dart';

class ApiClient {
  late final Dio dio;
  // Shared by every instance: several screens create their own ApiClient, and
  // parallel refreshes would race on the single-use rotating refresh token.
  static Future<String?>? _refreshing;

  /// Called after the server rejected the stored refresh token and the local
  /// session was cleared.
  static void Function()? onSessionExpired;

  static bool _isExpiredSession(DioException error) {
    final response = error.response;
    if (response?.statusCode == 401) return true;
    // The backend currently answers an expired access token with HTTP 500
    // "jwt expired" (TokenExpiredError is not mapped to 401).
    final data = response?.data;
    return response?.statusCode == 500 &&
        data is Map &&
        (data['messageEn'] ?? data['message']) == 'jwt expired';
  }

  Future<String?> _refreshAccessToken() {
    return _refreshing ??= _performRefresh().whenComplete(
      () => _refreshing = null,
    );
  }

  Future<String?> _performRefresh() async {
    final refreshToken = await StorageService.getRefreshToken();
    if (refreshToken == null) return null;
    final client = Dio(
      BaseOptions(
        baseUrl: dio.options.baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 15),
      ),
    );
    try {
      final response = await client.post(
        '/v1/auth/refresh-token',
        data: {'refreshToken': refreshToken},
      );
      final data = response.data['data'] as Map<String, dynamic>;
      final token = data['accessToken'] as String;
      // A response arriving after logout must never restore the session.
      if (await StorageService.getRefreshToken() != refreshToken) return null;
      await StorageService.saveToken(token);
      await StorageService.saveRefreshToken(data['refreshToken'] as String?);
      return token;
    } on DioException catch (error) {
      // An expired, revoked or replaced refresh token can never recover; do
      // not leave the app signed in with credentials the server rejects.
      if (error.response?.statusCode == 401 &&
          await StorageService.getRefreshToken() == refreshToken) {
        await StorageService.clearAuth();
        onSessionExpired?.call();
      }
      rethrow;
    } finally {
      client.close();
    }
  }

  ApiClient() {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        // Render services can take longer to answer after an idle cold start.
        connectTimeout: const Duration(seconds: 60),
        sendTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 60),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await StorageService.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onResponse: (response, handler) {
          return handler.next(response);
        },
        onError: (DioException error, handler) async {
          final request = error.requestOptions;
          if (_isExpiredSession(error) &&
              request.headers.containsKey('Authorization') &&
              request.extra['sessionRetried'] != true) {
            try {
              // Another request may already have refreshed the old token.
              var token = await StorageService.getToken();
              if (token == null ||
                  request.headers['Authorization'] == 'Bearer $token') {
                token = await _refreshAccessToken();
              }
              if (token != null) {
                request.extra['sessionRetried'] = true;
                request.headers['Authorization'] = 'Bearer $token';
                if (request.data is FormData) {
                  request.data = (request.data as FormData).clone();
                }
                return handler.resolve(await dio.fetch(request));
              }
            } on DioException catch (refreshError) {
              // A temporary outage while refreshing does not invalidate login.
              return handler.next(refreshError);
            } catch (_) {
              return handler.next(error);
            }
          }
          return handler.next(error);
        },
      ),
    );
  }

  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    return await dio.get(path, queryParameters: queryParameters);
  }

  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return await dio.post(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  Future<Response> put(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return await dio.put(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  Future<Response> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
  }) async {
    return await dio.delete(path, data: data, queryParameters: queryParameters);
  }
}
