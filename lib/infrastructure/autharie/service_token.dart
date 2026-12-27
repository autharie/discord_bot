import 'dart:convert';

import 'package:discord_bot/application/autharie_contract.dart';
import 'package:http/http.dart' as http;

final class ServiceToken {
  static const _margin = Duration(seconds: 30);

  final http.Client _client;
  final Uri _url;
  final String _clientId;
  final String _clientSecret;
  final DateTime Function() _now;

  ({String value, DateTime expiresAt})? _current;

  ServiceToken(
    this._client, {
    required Uri url,
    required String clientId,
    required String clientSecret,
    DateTime Function() now = DateTime.now,
  }) : _url = url,
       _clientId = clientId,
       _clientSecret = clientSecret,
       _now = now;

  Future<String> read() async {
    if (_current case final current?
        when _now().isBefore(current.expiresAt.subtract(_margin))) {
      return current.value;
    }

    final response = await _client.post(
      _url,
      body: {
        'grant_type': 'client_credentials',
        'client_id': _clientId,
        'client_secret': _clientSecret,
      },
    );
    if (response.statusCode != 200) {
      throw Unavailable('token ${response.statusCode}');
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final value = body['access_token'] as String;
    final lifetime = Duration(seconds: body['expires_in'] as int);
    _current = (value: value, expiresAt: _now().add(lifetime));
    return value;
  }

  void drop() => _current = null;
}
