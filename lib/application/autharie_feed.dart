import 'dart:async';

import 'package:discord_bot/application/autharie_api.dart';
import 'package:discord_bot/domain/autharie_event.dart';

abstract interface class EventHandler<T extends AutharieEvent> {
  Future<void> handle(T event);
}

final class AutharieFeed {
  static const _firstPause = Duration(seconds: 1);
  static const _longestPause = Duration(seconds: 30);

  final AutharieApi _api;
  final bool Function(Object error) _isTemporary;
  final void Function(String message, Object error) _report;
  final Future<void> Function(Duration duration) _pause;
  final Map<Type, Future<void> Function(AutharieEvent)> _handlers = {};

  bool _started = false;
  bool _stopped = false;

  AutharieFeed(
    this._api, {
    required bool Function(Object error) isTemporary,
    required void Function(String message, Object error) report,
    Future<void> Function(Duration duration) pause = Future.delayed,
  }) : _isTemporary = isTemporary,
       _report = report,
       _pause = pause;

  void register<T extends AutharieEvent>(EventHandler<T> Function() create) {
    final handler = create();
    _handlers[T] = (event) => handler.handle(event as T);
  }

  Future<void> follow() async {
    if (_started) {
      return;
    }
    _started = true;

    int? position;
    var pause = _firstPause;
    while (!_stopped) {
      try {
        position ??= await _api.cursor();
        final events = await _api.events(after: position);
        pause = _firstPause;
        for (final event in events..sort(_bySequence)) {
          await _settle('event ${event.id}', () => _handle(event));
          await _settle(
            'confirmation of ${event.sequence}',
            () => _api.confirm(event.sequence),
          );
          if (_stopped) {
            return;
          }
          position = event.sequence;
        }
      } on Object catch (error) {
        _report('feed', error);
        await _pause(pause);
        pause = _longer(pause);
      }
    }
  }

  void stop() => _stopped = true;

  Future<void> _handle(AutharieEvent event) async {
    if (event is UnreadableEvent) {
      _report('unreadable event ${event.type} ${event.id}', event.cause);
      return;
    }
    await _handlers[event.runtimeType]?.call(event);
  }

  Future<void> _settle(String what, Future<void> Function() attempt) async {
    var pause = _firstPause;
    while (!_stopped) {
      try {
        return await attempt();
      } on Object catch (error) {
        _report(what, error);
        if (error is! Unavailable && !_isTemporary(error)) {
          return;
        }
        await _pause(pause);
        pause = _longer(pause);
      }
    }
  }

  static int _bySequence(AutharieEvent a, AutharieEvent b) =>
      a.sequence.compareTo(b.sequence);

  static Duration _longer(Duration pause) =>
      pause * 2 < _longestPause ? pause * 2 : _longestPause;
}
