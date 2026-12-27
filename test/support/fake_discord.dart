import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

typedef PostedMessage = ({
  String id,
  String channelId,
  String text,
  List<String> buttons,
  Map<String, dynamic> mentions,
  Map<String, String> files,
});

final class FakeDiscord {
  final Map<String, List<Map<String, dynamic>>> _channels = {};
  final Map<String, String> threads = {};
  final Set<String> archived = {};
  final List<String> roleChanges = [];
  final List<String> calls = [];
  final Map<String, int> refusals = {};
  int _lastId = 1000;

  late final http.Client client = MockClient(_answer);

  static String directChannelOf(String userId) => '9$userId';

  List<PostedMessage> messagesIn(String channelId) => [
    for (final message in _channels[channelId] ?? const <Never>[])
      (
        id: message['id'] as String,
        channelId: channelId,
        text: _textsOf(message['components']).join('\n'),
        buttons: _buttonsOf(message['components']),
        mentions: message['allowed_mentions'] as Map<String, dynamic>,
        files: message['files'] as Map<String, String>,
      ),
  ];

  int callsTo(String call) => calls.where((made) => made == call).length;

  Future<http.Response> _answer(http.Request request) async {
    final path = request.url.path.replaceFirst('/api/v10', '');
    final call = '${request.method} $path';
    calls.add(call);
    if (refusals[call] case final status?) {
      return _json(request, {'message': 'refused', 'code': 0}, status);
    }

    final segments = path.split('/').skip(1).toList();
    return switch ((request.method, segments)) {
      ('POST', ['channels', final channel, 'messages']) => _json(
        request,
        _post(channel, _payloadOf(request), _filesOf(request)),
      ),
      ('GET', ['channels', final channel, 'messages']) => _json(
        request,
        _page(channel, request.url.queryParameters['before']),
      ),
      ('GET', ['channels', final channel, 'messages', final id]) => _json(
        request,
        message(channel, id),
      ),
      ('PATCH', ['channels', final channel, 'messages', _])
          when archived.contains(channel) =>
        _json(request, {'message': 'Thread is archived', 'code': 50083}, 400),
      ('PATCH', ['channels', final channel, 'messages', final id]) => _json(
        request,
        message(channel, id)..addAll(_payloadOf(request)),
      ),
      ('POST', ['channels', final channel, 'messages', final id, 'threads']) =>
        _openThread(request, channel, id),
      ('PATCH', ['channels', final channel]) => _archive(request, channel),
      ('POST', ['users', '@me', 'channels']) => _json(request, {
        'id': directChannelOf(_payloadOf(request)['recipient_id'] as String),
        'type': 1,
        'recipients': [
          {
            'id': _payloadOf(request)['recipient_id'],
            'username': 'u',
            'discriminator': '0',
            'avatar': null,
          },
        ],
      }),
      (
        final method,
        ['guilds', _, 'members', final member, 'roles', final role],
      ) =>
        _changeRole(request, method, member, role),
      _ => throw StateError(call),
    };
  }

  http.Response _changeRole(
    http.Request request,
    String method,
    String member,
    String role,
  ) {
    roleChanges.add('$method $member $role');
    return http.Response('', 204, request: request);
  }

  Map<String, dynamic> _post(
    String channel,
    Map<String, dynamic> payload,
    Map<String, String> files,
  ) {
    archived.remove(channel);
    final message = <String, dynamic>{
      'id': '${++_lastId}',
      'channel_id': channel,
      'content': '',
      'author': {
        'id': '900',
        'username': 'autharie',
        'discriminator': '0',
        'bot': true,
      },
      'embeds': <dynamic>[],
      'attachments': <dynamic>[],
      'mentions': <dynamic>[],
      'timestamp': '2026-12-20T14:03:11Z',
      ...payload,
      'files': files,
    };
    _channels.putIfAbsent(channel, () => []).add(message);
    return message;
  }

  List<Map<String, dynamic>> _page(String channel, String? before) => [
    for (final message in (_channels[channel] ?? const []).reversed)
      if (before == null ||
          int.parse(message['id'] as String) < int.parse(before))
        message,
  ].take(100).toList();

  Map<String, dynamic> message(String channel, String id) =>
      _channels[channel]!.singleWhere((message) => message['id'] == id);

  http.Response _openThread(http.Request request, String channel, String id) {
    if (threads.containsKey(id)) {
      return _json(request, {
        'message': 'A thread has already been created for this message',
        'code': 160004,
      }, 400);
    }
    threads[id] = _payloadOf(request)['name'] as String;
    return _json(request, _thread(id, channel));
  }

  http.Response _archive(http.Request request, String thread) {
    if (_payloadOf(request)['archived'] == true) {
      archived.add(thread);
    } else {
      archived.remove(thread);
    }
    return _json(request, _thread(thread, '1'));
  }

  Map<String, dynamic> _thread(String id, String parent) => {
    'id': id,
    'type': 11,
    'name': threads[id],
    'guild_id': '100',
    'parent_id': parent,
    'owner_id': '900',
    'thread_metadata': {
      'archived': archived.contains(id),
      'auto_archive_duration': 10080,
      'archive_timestamp': '2026-12-20T14:03:11Z',
      'locked': false,
    },
  };

  static http.Response _json(
    http.Request request,
    Object? body, [
    int status = 200,
  ]) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    request: request,
  );

  static bool _isMultipart(http.Request request) =>
      request.headers['content-type']?.startsWith('multipart/') ?? false;

  static Map<String, dynamic> _payloadOf(http.Request request) {
    final body = utf8.decode(request.bodyBytes);
    if (!_isMultipart(request)) {
      return jsonDecode(body) as Map<String, dynamic>;
    }
    final part = body
        .split(RegExp('--dart-http-boundary-[^\r]*\r\n'))
        .firstWhere((part) => part.contains('name="payload_json"'));
    return jsonDecode(part.substring(part.indexOf('\r\n\r\n')).trim())
        as Map<String, dynamic>;
  }

  static Map<String, String> _filesOf(http.Request request) {
    if (!_isMultipart(request)) {
      return const {};
    }
    final files = <String, String>{};
    for (final part
        in utf8
            .decode(request.bodyBytes)
            .split(RegExp('--dart-http-boundary-[^\r]*\r\n'))) {
      final name = RegExp('filename="([^"]+)"').firstMatch(part)?.group(1);
      if (name != null) {
        files[name] = part.substring(part.indexOf('\r\n\r\n')).trim();
      }
    }
    return files;
  }

  static Iterable<String> _textsOf(Object? components) sync* {
    for (final component in components as List<dynamic>? ?? const []) {
      final json = component as Map<String, dynamic>;
      if (json['content'] case final String content) {
        yield content;
      }
      yield* _textsOf(json['components']);
    }
  }

  static List<String> _buttonsOf(Object? components) => [
    for (final component in components as List<dynamic>? ?? const [])
      if ((component as Map<String, dynamic>)['custom_id']
          case final String id) ...[
        id,
      ] else
        ..._buttonsOf(component['components']),
  ];
}
