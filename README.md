# dart_ofrep

A thin [OFREP](https://openfeature.dev/docs/reference/other-technologies/ofrep/)
(OpenFeature Remote Evaluation Protocol) client for Dart and Flutter apps.

No mature official OpenFeature Dart SDK / OFREP provider exists yet, so this
package talks to the OFREP bulk-evaluation endpoint directly (with
`If-None-Match` polling), in an OpenFeature-flavored API shape to ease a
future migration to an official provider.

Works against **any** OFREP-compliant server — only `baseUrl` and `sdkKey`
are server-specific. Known-compatible servers include:

- [tiifa-openfeature](https://github.com/tfa-lab/tiifa-openfeature), a
  self-hosted OFREP-compliant flag service
- [DevCycle](https://docs.devcycle.com/bucketing-api/), whose Bucketing API
  exposes an OFREP-compatible surface alongside its own SDKs

## Usage

```dart
import 'package:dart_ofrep/dart_ofrep.dart';

final client = OfrepClient(
  baseUrl: 'https://your-ofrep-server.example.com',
  sdkKey: 'ck_...', // a client SDK key issued by your OFREP server
);

final context = EvaluationContext(targetingKey: 'user-123');
await client.refresh(context);           // fetch once...
client.startPolling(context);             // ...or keep polling for updates

final demoFlag = client.getBoolean('demo-flag', false);
print('demo-flag: ${demoFlag.value} (reason: ${demoFlag.reason})');

client.close(); // stop polling and release the HTTP client
```

## Development

```bash
dart pub get
dart analyze
dart test
```
