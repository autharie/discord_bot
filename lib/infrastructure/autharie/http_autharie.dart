import 'dart:async';
import 'dart:convert';

import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/domain/actor.dart';
import 'package:discord_bot/domain/autharie_event.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/domain/schedule.dart';
import 'package:discord_bot/domain/signal.dart';
import 'package:discord_bot/infrastructure/autharie/autharie_json.dart';
import 'package:discord_bot/infrastructure/autharie/service_token.dart';
import 'package:http/http.dart' as http;

final class HttpAutharie implements AutharieContract {
  static const _feedWait = Duration(seconds: 25);
  static const _pageSize = '100';
  static final _callablePath = RegExp(r'^/platform(/[A-Za-z0-9_-]+)+$');

  final http.Client _client;
  final Uri _baseUrl;
  final ServiceToken _token;
  final Duration _patience;

  HttpAutharie(
    this._client, {
    required Uri baseUrl,
    required ServiceToken token,
    Duration patience = const Duration(seconds: 10),
  }) : _baseUrl = baseUrl,
       _token = token,
       _patience = patience;

  @override
  Future<int> cursor() => _send(
    'GET',
    '/platform/oncall/events/cursor',
    read: (json) => json['sequence'] as int,
  );

  @override
  Future<List<AutharieEvent>> events({required int after}) => _send(
    'GET',
    '/platform/oncall/events',
    query: {
      'after': '$after',
      'wait': '${_feedWait.inSeconds}',
      'limit': _pageSize,
    },
    patience: _feedWait + _patience,
    read: (json) => listOf(json['data'], readEvent),
  );

  @override
  Future<void> confirm(int sequence) => _send(
    'POST',
    '/platform/oncall/events/ack',
    body: {'sequence': sequence},
    read: _ignore,
  );

  @override
  Stream<Incident> incidents({required bool openOnly}) async* {
    String? cursor;
    do {
      final page = await _send(
        'GET',
        '/platform/incidents',
        query: {
          'state': openOnly ? 'open' : 'all',
          'limit': _pageSize,
          'cursor': ?cursor,
        },
        read: (json) => (
          incidents: listOf(json['data'], readIncident),
          next: json['next_cursor'] as String?,
        ),
      );
      yield* Stream.fromIterable(page.incidents);
      cursor = page.next;
    } while (cursor != null);
  }

  @override
  Future<IncidentDetail> incident(String id) =>
      _send('GET', '/platform/incidents/$id', read: readIncidentDetail);

  @override
  Future<Signal> signal(String id) =>
      _send('GET', '/platform/signals/$id', read: readSignal);

  @override
  Future<PostmortemDraft> postmortem(String incidentId) => _send(
    'GET',
    '/platform/incidents/$incidentId/postmortem',
    read: (json) => PostmortemDraft(
      filename: json['filename'] as String,
      markdown: json['markdown'] as String,
    ),
  );

  @override
  Future<OnCallNow> onCallNow() =>
      _send('GET', '/platform/oncall/now', read: readOnCallNow);

  @override
  Future<List<Shift>> schedule({
    required DateTime from,
    required DateTime to,
  }) => _send(
    'GET',
    '/platform/oncall/schedule',
    query: {'from': _instant(from), 'to': _instant(to)},
    read: (json) => listOf(json['segments'], readShift),
  );

  @override
  Future<List<Person>> rotation() => _send(
    'GET',
    '/platform/oncall/rotation',
    read: (json) => listOf(json['members'], readPerson),
  );

  @override
  Future<void> linkIncident(String incidentId, DiscordLink link) => _send(
    'PUT',
    '/platform/incidents/$incidentId/links/discord',
    body: {
      'channel_id': link.channelId,
      'message_id': link.messageId,
      'thread_id': link.threadId,
    },
    read: _ignore,
  );

  @override
  Future<AccountLink> startAccountLink(Actor actor) => _send(
    'POST',
    '/platform/oncall/links',
    body: {'chat_user_id': actor.discordUserId},
    read: (json) => AccountLink(
      url: Uri.parse(json['url'] as String),
      expiresAt: DateTime.parse(json['expires_at'] as String),
    ),
  );

  @override
  Future<void> removeAccountLink(Actor actor) => _send(
    'DELETE',
    '/platform/oncall/links/discord/${actor.discordUserId}',
    actor: actor,
    read: _ignore,
  );

  @override
  Future<void> perform(
    Actor actor,
    ActionCall call, [
    Map<String, Object?> values = const {},
  ]) async {
    if (!const {'POST', 'PUT', 'DELETE'}.contains(call.method) ||
        !_callablePath.hasMatch(call.path)) {
      throw Refused('${call.method} ${call.path}');
    }
    await _send(
      call.method,
      call.path,
      actor: actor,
      body: values,
      read: _ignore,
    );
  }

  @override
  Future<Incident> openIncident(Actor actor, NewIncident incident) => _send(
    'POST',
    '/platform/incidents',
    actor: actor,
    body: {
      'title': incident.title,
      'severity': incident.severity.name,
      'description': ?incident.description,
      if (incident.subject case final subject?)
        'subject': {'kind': subject.kind, 'id': subject.id},
    },
    read: readIncident,
  );

  @override
  Future<void> addNote(
    Actor actor,
    String incidentId,
    String text, {
    required NoteSource source,
  }) => _send(
    'POST',
    '/platform/incidents/$incidentId/notes',
    actor: actor,
    body: {
      'text': text,
      'source': {
        'author': source.author,
        'written_at': _instant(source.writtenAt),
      },
    },
    read: _ignore,
  );

  @override
  Future<void> publishPostmortem(Actor actor, String incidentId, Uri url) =>
      _send(
        'POST',
        '/platform/incidents/$incidentId/postmortem/published',
        actor: actor,
        body: {'url': '$url'},
        read: _ignore,
      );

  @override
  Future<void> replace(Actor actor, Replacement replacement) => _send(
    'POST',
    '/platform/oncall/overrides',
    actor: actor,
    body: {
      'role': replacement.role.name,
      'person': {'discord_user_id': replacement.discordUserId},
      'starts_at': _instant(replacement.startsAt),
      'ends_at': _instant(replacement.endsAt),
    },
    read: _ignore,
  );

  @override
  Future<void> requestSwap(Actor actor, SwapRequest request) => _send(
    'POST',
    '/platform/oncall/swaps',
    actor: actor,
    body: {
      'role': request.role.name,
      'shift_starts_at': _instant(request.shiftStartsAt),
      'target': {'discord_user_id': request.targetDiscordUserId},
    },
    read: _ignore,
  );

  Future<T> _send<T>(
    String method,
    String path, {
    required T Function(Json json) read,
    Actor? actor,
    Map<String, String>? query,
    Map<String, Object?>? body,
    Duration? patience,
  }) async {
    Future<http.Response> attempt() async {
      final request =
          http.Request(
              method,
              _baseUrl.replace(
                path: '${_baseUrl.path}$path',
                queryParameters: query,
              ),
            )
            ..headers['authorization'] = 'Bearer ${await _token.read()}'
            ..headers['content-type'] = 'application/json';
      if (actor != null) {
        request.headers['x-autharie-acting-for'] =
            'discord:${actor.discordUserId}';
      }
      if (body != null) {
        request.body = jsonEncode(body);
      }
      return http.Response.fromStream(await _client.send(request));
    }

    final Json json;
    try {
      final limit = patience ?? _patience;
      var response = await attempt().timeout(limit);
      if (response.statusCode == 401) {
        _token.drop();
        response = await attempt().timeout(limit);
      }
      _requireSuccess(response);
      json = _decode(response);
    } on AutharieFailure {
      rethrow;
    } on Object catch (error) {
      throw Unavailable('$method $path: $error');
    }

    try {
      return read(json);
    } on Object catch (error) {
      throw Refused('$method $path: $error');
    }
  }

  static void _requireSuccess(http.Response response) {
    final status = response.statusCode;
    if (status >= 200 && status < 300) {
      return;
    }
    if (status == 401 || status == 429 || status >= 500) {
      throw Unavailable('HTTP $status');
    }
    final error = _errorOf(response);
    if (error?['code'] == 'E_CHAT_ACCOUNT_NOT_LINKED') {
      throw const NotLinked();
    }
    throw Refused(error?['message']?.toString() ?? 'HTTP $status');
  }

  static Json? _errorOf(http.Response response) {
    try {
      return _decode(response);
    } on Object {
      return null;
    }
  }

  static Json _decode(http.Response response) => response.bodyBytes.isEmpty
      ? const {}
      : jsonDecode(utf8.decode(response.bodyBytes)) as Json;

  static String _instant(DateTime date) => date.toUtc().toIso8601String();

  static void _ignore(Json _) {}
}
