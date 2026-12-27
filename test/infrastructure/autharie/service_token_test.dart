import 'dart:convert';

import 'package:discord_bot/infrastructure/autharie/service_token.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  late List<http.Request> requests;
  late DateTime now;
  late ServiceToken token;

  setUp(() {
    requests = [];
    now = DateTime.utc(2026, 12, 20, 14);
    token = ServiceToken(
      MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode({
            'access_token': 'token-${requests.length}',
            'expires_in': 300,
          }),
          200,
        );
      }),
      url: Uri.parse('https://auth.test/token'),
      clientId: 'bot',
      clientSecret: 's3cret',
      now: () => now,
    );
  });

  test('asks for a token with the client credentials', () async {
    expect(await token.read(), 'token-1');

    expect(requests.single.url, Uri.parse('https://auth.test/token'));
    expect(requests.single.bodyFields, {
      'grant_type': 'client_credentials',
      'client_id': 'bot',
      'client_secret': 's3cret',
    });
  });

  test('keeps the token until it is about to expire', () async {
    await token.read();
    now = now.add(const Duration(seconds: 200));
    expect(await token.read(), 'token-1');

    now = now.add(const Duration(seconds: 80));
    expect(await token.read(), 'token-2');
  });

  test('asks again once the token is dropped', () async {
    await token.read();
    token.drop();

    expect(await token.read(), 'token-2');
  });
}
