import 'dart:convert';

import 'package:dart_ofrep/dart_ofrep.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  group('OfrepClient.refresh', () {
    test('sends the bulk evaluation request with the bearer token and context',
        () async {
      late http.Request captured;
      final mockClient = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode({'flags': <Object?>[]}), 200);
      });

      final client = OfrepClient(
        baseUrl: 'https://example.test',
        sdkKey: 'test-key',
        httpClient: mockClient,
      );

      await client.refresh(const EvaluationContext(targetingKey: 'user-1'));

      expect(captured.method, 'POST');
      expect(captured.url.path, '/ofrep/v1/evaluate/flags');
      expect(captured.headers['Authorization'], 'Bearer test-key');
      expect(
        jsonDecode(captured.body),
        equals({
          'context': {'targetingKey': 'user-1'},
        }),
      );
    });

    test('skips cache update on 304 Not Modified but sends If-None-Match',
        () async {
      var callCount = 0;
      final mockClient = MockClient((request) async {
        callCount++;
        if (callCount == 1) {
          return http.Response(
            jsonEncode({
              'flags': [
                {
                  'key': 'demo-flag',
                  'value': false,
                  'variant': 'off',
                  'reason': 'STATIC'
                },
              ],
            }),
            200,
            headers: {'etag': '"v1"'},
          );
        }
        expect(request.headers['If-None-Match'], '"v1"');
        return http.Response('', 304);
      });

      final client = OfrepClient(
        baseUrl: 'https://example.test',
        sdkKey: 'k',
        httpClient: mockClient,
      );
      const ctx = EvaluationContext(targetingKey: 'u');
      await client.refresh(ctx);
      await client.refresh(ctx);

      expect(callCount, 2);
      final result = client.getBoolean('demo-flag', true);
      expect(result.value,
          isFalse); // still the value cached from the first response
    });

    test('throws on a non-2xx, non-304 response', () async {
      final mockClient =
          MockClient((request) async => http.Response('boom', 500));
      final client = OfrepClient(
        baseUrl: 'https://example.test',
        sdkKey: 'k',
        httpClient: mockClient,
      );

      expect(
        () => client.refresh(const EvaluationContext(targetingKey: 'u')),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('resolution getters', () {
    late OfrepClient client;

    setUp(() async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'flags': [
              {
                'key': 'demo-flag',
                'value': true,
                'variant': 'on',
                'reason': 'TARGETING_MATCH'
              },
              {
                'key': 'broken-flag',
                'errorCode': 'TYPE_MISMATCH',
                'errorDetails': 'not a string'
              },
            ],
          }),
          200,
        );
      });
      client = OfrepClient(
        baseUrl: 'https://example.test',
        sdkKey: 'k',
        httpClient: mockClient,
      );
      await client.refresh(const EvaluationContext(targetingKey: 'u'));
    });

    test('resolves a successful boolean evaluation', () {
      final result = client.getBoolean('demo-flag', false);
      expect(result.ok, isTrue);
      expect(result.value, isTrue);
      expect(result.variant, 'on');
      expect(result.reason, EvaluationReason.targetingMatch);
    });

    test('surfaces a server-reported error for a flag entry', () {
      final result = client.getString('broken-flag', 'default');
      expect(result.ok, isFalse);
      expect(result.errorCode, 'TYPE_MISMATCH');
    });

    test('returns FLAG_NOT_FOUND for a flag absent from the cache', () {
      final result = client.getBoolean('missing-flag', false);
      expect(result.ok, isFalse);
      expect(result.errorCode, 'FLAG_NOT_FOUND');
    });
  });
}
