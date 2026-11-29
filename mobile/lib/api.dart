import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

typedef Json = Map<String, dynamic>;

class ApiException implements Exception {
  final String message;
  final int status;
  const ApiException(this.message, [this.status = 0]);
  @override
  String toString() => message;
}

/// A single HTTP boundary. Tokens stay in memory and never enter URLs/logs.
class ApiClient {
  final String baseUrl;
  final http.Client client;
  String? token;
  ApiClient({String? baseUrl, http.Client? client})
    : baseUrl =
          (baseUrl ??
                  (kIsWeb
                      ? Uri.base.resolve('/api').toString()
                      : const String.fromEnvironment(
                          'API_BASE_URL',
                          defaultValue: 'http://127.0.0.1:8000/api',
                        )))
              .replaceAll(RegExp(r'/$'), ''),
      client = client ?? http.Client();

  Uri uri(String path, [Map<String, dynamic>? query]) =>
      Uri.parse('$baseUrl$path').replace(
        queryParameters: query == null
            ? null
            : {
                for (final e in query.entries)
                  if (e.value != null && e.value.toString().isNotEmpty)
                    e.key: e.value.toString(),
              },
      );
  Map<String, String> get headers => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  Future<dynamic> request(
    String method,
    String path, {
    Json? body,
    Map<String, dynamic>? query,
  }) async {
    try {
      final request = http.Request(method, uri(path, query))
        ..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final response = await http.Response.fromStream(
        await client.send(request).timeout(const Duration(seconds: 20)),
      );
      return decode(response.statusCode, response.body);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'Le serveur ne répond pas. Réessayer dans un instant.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Le service est momentanément indisponible. Veuillez réessayer.',
      );
    }
  }

  dynamic decode(int status, String text) {
    dynamic payload;
    try {
      payload = text.isEmpty ? <String, dynamic>{} : jsonDecode(text);
    } catch (_) {
      throw ApiException('Réponse serveur inattendue ($status).', status);
    }
    if (status >= 200 && status < 300) {
      return payload is Map ? payload['data'] ?? payload : payload;
    }
    final errors = payload is Map ? payload['errors'] : null;
    final details = errors is Map
        ? errors.values.expand((v) => v is List ? v : [v]).join('\n')
        : '';
    throw ApiException(
      details.isNotEmpty
          ? details
          : (payload is Map ? payload['message']?.toString() : null) ??
                'La requête a échoué ($status).',
      status,
    );
  }

  Future<dynamic> get(String path, [Map<String, dynamic>? query]) =>
      request('GET', path, query: query);
  Future<dynamic> post(String path, [Json? body]) =>
      request('POST', path, body: body);
  Future<dynamic> patch(String path, Json body) =>
      request('PATCH', path, body: body);
  Future<dynamic> delete(String path) => request('DELETE', path);
  Future<Json> uploadAvatar(Uint8List bytes, String name) async {
    if (bytes.length > 2 * 1024 * 1024) {
      throw const ApiException('L’image doit faire moins de 2 Mo.');
    }
    final request = http.MultipartRequest('POST', uri('/me/avatar'))
      ..headers.addAll({
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      })
      ..files.add(http.MultipartFile.fromBytes('image', bytes, filename: name));
    try {
      final response = await http.Response.fromStream(
        await client.send(request).timeout(const Duration(seconds: 30)),
      );
      return Json.from(decode(response.statusCode, response.body) as Map);
    } on http.ClientException {
      throw const ApiException('Envoi impossible. Vérifier la connexion.');
    }
  }

  void dispose() => client.close();
}

List<Json> rows(dynamic value) => value is List
    ? value.whereType<Map>().map((e) => Json.from(e)).toList()
    : <Json>[];
Json obj(dynamic value) =>
    value is Map ? Json.from(value) : <String, dynamic>{};
int number(dynamic value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;
String money(dynamic value) =>
    '${(double.tryParse('$value') ?? 0).toStringAsFixed(0)} €';
