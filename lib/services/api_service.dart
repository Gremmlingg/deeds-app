import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'storage_service.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;
  final dynamic errors;

  ApiException(this.message, [this.statusCode = 0, this.errors]);

  @override
  String toString() => message;
}

class ApiService {
  static final http.Client _client = http.Client();

  static Future<Map<String, String>> _getHeaders({bool isJson = true}) async {
    final headers = <String, String>{
      'Accept': 'application/json',
    };
    if (isJson) {
      headers['Content-Type'] = 'application/json';
    }

    final lang = await StorageService.getLanguage();
    if (lang != null && lang.isNotEmpty) {
      headers['Accept-Language'] = lang;
    }

    final token = await StorageService.getToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    return headers;
  }

  static Uri _buildUri(String endpoint, [Map<String, dynamic>? queryParameters]) {
    final cleanEndpoint = endpoint.startsWith('/') ? endpoint.substring(1) : endpoint;
    final urlStr = '${ApiConfig.baseUrl}/$cleanEndpoint';

    if (queryParameters != null && queryParameters.isNotEmpty) {
      final cleanParams = <String, String>{};
      queryParameters.forEach((k, v) {
        if (v != null) cleanParams[k] = v.toString();
      });
      return Uri.parse(urlStr).replace(queryParameters: cleanParams);
    }

    return Uri.parse(urlStr);
  }

  static dynamic _handleResponse(http.Response res) {
    dynamic jsonBody;
    try {
      jsonBody = jsonDecode(res.body);
    } catch (_) {
      jsonBody = null;
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (jsonBody is Map<String, dynamic> && jsonBody.containsKey('data')) {
        return jsonBody['data'];
      }
      return jsonBody;
    }

    // Handle error response
    String errorMessage = 'Request failed (${res.statusCode})';
    dynamic errors;

    if (jsonBody is Map<String, dynamic>) {
      if (jsonBody['message'] != null) {
        errorMessage = jsonBody['message'].toString();
      }
      errors = jsonBody['errors'];
    }

    throw ApiException(errorMessage, res.statusCode, errors);
  }

  static const Duration _defaultTimeout = Duration(seconds: 10);

  static Future<dynamic> get(String endpoint, {Map<String, dynamic>? query}) async {
    final uri = _buildUri(endpoint, query);
    final headers = await _getHeaders();
    try {
      final res = await _client.get(uri, headers: headers).timeout(_defaultTimeout);
      return _handleResponse(res);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }

  static Future<http.Response> getRaw(String endpoint, {Map<String, dynamic>? query}) async {
    final uri = _buildUri(endpoint, query);
    final headers = await _getHeaders(isJson: false);
    headers['Accept'] = '*/*';
    try {
      final res = await _client.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return res;
      }
      dynamic jsonBody;
      try {
        jsonBody = jsonDecode(res.body);
      } catch (_) {}
      String errorMessage = 'Download failed (${res.statusCode})';
      if (jsonBody is Map<String, dynamic> && jsonBody['message'] != null) {
        errorMessage = jsonBody['message'].toString();
      }
      throw ApiException(errorMessage, res.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }

  static Future<dynamic> post(String endpoint, {dynamic body}) async {
    final uri = _buildUri(endpoint);
    final headers = await _getHeaders(isJson: true);
    try {
      final res = await _client.post(
        uri,
        headers: headers,
        body: body != null ? jsonEncode(body) : null,
      ).timeout(_defaultTimeout);
      return _handleResponse(res);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }

  static Future<dynamic> put(String endpoint, {dynamic body}) async {
    final uri = _buildUri(endpoint);
    final headers = await _getHeaders(isJson: true);
    try {
      final res = await _client.put(
        uri,
        headers: headers,
        body: body != null ? jsonEncode(body) : null,
      ).timeout(_defaultTimeout);
      return _handleResponse(res);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }

  static Future<dynamic> delete(String endpoint) async {
    final uri = _buildUri(endpoint);
    final headers = await _getHeaders();
    try {
      final res = await _client.delete(uri, headers: headers).timeout(_defaultTimeout);
      return _handleResponse(res);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }
}
