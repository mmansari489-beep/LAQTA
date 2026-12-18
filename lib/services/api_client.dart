import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/services/api_config.dart';

/// An error already phrased for the user in Saudi Arabic.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Thin HTTP client for the Laqta proxy. Holds no secrets.
///
/// When signed in, every call carries the Firebase ID token as
/// `Authorization: Bearer …`. Replies that include `credits` (the server
/// ledger) are handed to [onCredits] so the balance on screen stays in sync.
class ApiClient {
  ApiClient({
    http.Client? httpClient,
    required this.baseUrlProvider,
    this.tokenProvider,
    this.onCredits,
  }) : _http = httpClient ?? http.Client();

  final http.Client _http;
  final String Function() baseUrlProvider;
  final Future<String?> Function()? tokenProvider;
  final void Function(Map<String, dynamic> credits)? onCredits;

  Future<Map<String, String>> _headers({bool json = false}) async {
    final token = tokenProvider == null ? null : await tokenProvider!();
    return {
      if (json) 'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
      if (ApiConfig.proxyToken.isNotEmpty)
        'X-Laqta-Token': ApiConfig.proxyToken,
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final uri = Uri.parse('${baseUrlProvider()}$path');
    final headers = await _headers();
    return _send(() => _http.get(uri, headers: headers).timeout(timeout));
  }

  Future<Map<String, dynamic>> postJson(
    String path,
    Map<String, dynamic> body, {
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final uri = Uri.parse('${baseUrlProvider()}$path');
    final headers = await _headers(json: true);
    return _send(
      () => _http
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(timeout),
    );
  }

  Future<Map<String, dynamic>> deleteJson(
    String path, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final uri = Uri.parse('${baseUrlProvider()}$path');
    final headers = await _headers();
    return _send(() => _http.delete(uri, headers: headers).timeout(timeout));
  }

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function() request,
  ) async {
    final http.Response response;
    try {
      response = await request();
    } on TimeoutException {
      throw ApiException(AppStrings.errTimeout);
    } on SocketException {
      throw ApiException(AppStrings.errNetwork);
    } on http.ClientException {
      throw ApiException(AppStrings.errNetwork);
    } on HandshakeException {
      throw ApiException(AppStrings.errNetwork);
    }

    final code = response.statusCode;
    if (code < 200 || code >= 300) {
      throw ApiException(_messageFor(code), statusCode: code);
    }
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final credits = decoded['credits'];
        if (credits is Map<String, dynamic>) onCredits?.call(credits);
        return decoded;
      }
    } on FormatException {
      // fall through
    }
    throw ApiException(AppStrings.errAi, statusCode: code);
  }

  static String _messageFor(int code) => switch (code) {
    401 => AppStrings.errAuth,
    402 => AppStrings.errNoCredits,
    413 => AppStrings.errTooBig,
    429 => AppStrings.errBusy,
    504 => AppStrings.errTimeout,
    _ => AppStrings.errServer,
  };
}
