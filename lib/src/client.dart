import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Thin OFREP (OpenFeature Remote Evaluation Protocol) client for Dart and
/// Flutter apps.
///
/// Works against any OFREP-compliant server (e.g. a self-hosted
/// tiifa-openfeature instance, or DevCycle's Bucketing API, which also
/// exposes an OFREP-compatible surface) — only `baseUrl` and `sdkKey` are
/// server-specific. Mirrors what the official web/server OFREP providers
/// do — bulk-evaluate then poll with `If-None-Match` — kept intentionally
/// minimal since no mature official Dart OFREP provider exists yet.
class OfrepClient {
  final Uri _baseUrl;
  final String _sdkKey;
  final http.Client _http;
  final Duration pollInterval;

  String? _etag;
  Map<String, dynamic> _cache = {};
  Timer? _pollTimer;

  OfrepClient({
    required String baseUrl,
    required String sdkKey,
    this.pollInterval = const Duration(seconds: 30),
    http.Client? httpClient,
  })  : _baseUrl = Uri.parse(baseUrl),
        _sdkKey = sdkKey,
        _http = httpClient ?? http.Client();

  /// Fetches the latest bulk evaluation for [context] and caches it. Call
  /// before reading values, and again whenever the context changes.
  Future<void> refresh(EvaluationContext context) async {
    final uri = _baseUrl.resolve('/ofrep/v1/evaluate/flags');
    final res = await _http.post(
      uri,
      headers: {
        'Authorization': 'Bearer $_sdkKey',
        'Content-Type': 'application/json',
        if (_etag != null) 'If-None-Match': _etag!,
      },
      body: jsonEncode({'context': context.toJson()}),
    );

    if (res.statusCode == 304) return;
    if (res.statusCode != 200) {
      throw StateError(
        'OFREP bulk evaluation failed: ${res.statusCode} ${res.body}',
      );
    }

    _etag = res.headers['etag'];
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final flags = (body['flags'] as List).cast<Map<String, dynamic>>();
    _cache = {for (final flag in flags) flag['key'] as String: flag};
  }

  /// Starts calling [refresh] with [context] every [pollInterval] until
  /// [stopPolling] is called. Errors from individual polls are ignored so a
  /// transient network failure doesn't tear down the timer.
  void startPolling(EvaluationContext context) {
    stopPolling();
    _pollTimer = Timer.periodic(pollInterval, (_) {
      unawaited(refresh(context).catchError((_) {}));
    });
  }

  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Resolution<bool> getBoolean(String flagKey, bool defaultValue) =>
      _resolve<bool>(flagKey, defaultValue);

  Resolution<String> getString(String flagKey, String defaultValue) =>
      _resolve<String>(flagKey, defaultValue);

  Resolution<num> getNumber(String flagKey, num defaultValue) =>
      _resolve<num>(flagKey, defaultValue);

  Resolution<T> _resolve<T>(String flagKey, T defaultValue) {
    final entry = _cache[flagKey];
    if (entry == null) {
      return Resolution.failure(
        key: flagKey,
        errorCode: 'FLAG_NOT_FOUND',
        errorDetails: 'flag not evaluated yet, or unknown to the server',
      );
    }
    if (entry.containsKey('errorCode')) {
      return Resolution.failure(
        key: flagKey,
        errorCode: entry['errorCode'] as String,
        errorDetails: entry['errorDetails'] as String? ?? '',
      );
    }
    return Resolution.success(
      key: flagKey,
      value: entry['value'] as T,
      variant: entry['variant'] as String,
      reason: parseEvaluationReason(entry['reason'] as String?),
    );
  }

  /// Stops polling and releases the underlying HTTP client.
  void close() {
    stopPolling();
    _http.close();
  }
}
