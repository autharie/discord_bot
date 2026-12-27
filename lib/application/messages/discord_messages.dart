import 'dart:async';
import 'dart:io';

import 'package:discord_bot/application/messages/card.dart';
import 'package:mineral/api.dart';
import 'package:mineral/contracts.dart';

bool isTemporaryDiscordFailure(Object error) => switch (error) {
  HttpStatusException(:final statusCode) =>
    statusCode == HttpStatus.unauthorized ||
        statusCode == HttpStatus.tooManyRequests ||
        statusCode >= 500,
  IOException() || TimeoutException() => true,
  _ => false,
};

final class DiscordMessages {
  static const _searchedMessages = 100;
  static const _longestThreadName = 100;
  static const _threadAlreadyExists = '160004';
  static const _threadLifetime = Duration(days: 7);
  static final _reference = RegExp(r'^-# ref (\S+) (\S+)$');

  final DataStoreContract _store;
  final String _guildId;

  DiscordMessages(this._store, this._guildId);

  Future<String> publish({
    required String channelId,
    required String eventId,
    required String objectId,
    required MessageBuilder builder,
    AllowedMentions mentions = const AllowedMentions.none(),
  }) async {
    for (final message in await _recent(channelId)) {
      if (_referenceOf(message)?.group(1) == eventId) {
        return message.id.value;
      }
    }
    final message = await _store.message.send<Message>(
      null,
      channelId,
      builder
        ..addText('-# ref $eventId $objectId')
        ..allowedMentions = mentions,
    );
    return message.id.value;
  }

  Future<bool> publishPrivately({
    required String? discordUserId,
    required String eventId,
    required String objectId,
    required MessageBuilder builder,
  }) async {
    if (discordUserId == null) {
      return false;
    }
    try {
      await publish(
        channelId: await directChannelOf(discordUserId),
        eventId: eventId,
        objectId: objectId,
        builder: builder,
      );
      return true;
    } on HttpStatusException catch (error) {
      if (isTemporaryDiscordFailure(error)) {
        rethrow;
      }
      return false;
    }
  }

  Future<String> directChannelOf(String discordUserId) async =>
      (await _store.channel.createPrivateChannel(
        discordUserId,
        discordUserId,
      ))!.id.value;

  Future<List<String>> about(
    String channelId,
    String objectId, {
    required DateTime since,
  }) async {
    final ids = <String>[];
    Snowflake? before;
    while (true) {
      final messages = await _store.message.fetch<Message>(
        channelId,
        before: before,
        limit: _searchedMessages,
      );
      ids.addAll([
        for (final message in messages.values)
          if (message.authorIsBot &&
              _referenceOf(message)?.group(2) == objectId)
            message.id.value,
      ]);
      final oldest = messages.values.lastOrNull;
      if (oldest == null ||
          messages.length < _searchedMessages ||
          oldest.createdAt.isBefore(since)) {
        return ids;
      }
      before = oldest.id;
    }
  }

  Future<void> edit(
    String channelId,
    String messageId,
    MessageBuilder builder,
  ) async {
    final message = await _read(channelId, messageId);
    if (_referenceOf(message)?.group(0) case final reference?) {
      builder.addText(reference);
    }
    await _update(channelId, messageId, builder);
  }

  Future<void> removeButtons(String channelId, String messageId) async {
    final message = await _read(channelId, messageId);
    await _update(
      channelId,
      messageId,
      MessageBuilder.fromComponents(
        message.components.where((component) => component is! ActionRow),
      ),
    );
  }

  Future<String> openThread(
    String channelId,
    String messageId,
    String name,
  ) async {
    try {
      final thread = await _store.thread.createFromMessage<ThreadChannel>(
        _guildId,
        channelId,
        messageId,
        ChannelBuilder.thread(ChannelType.guildPublicThread)
          ..setName(clip(name, _longestThreadName))
          ..setAutoArchiveDuration(_threadLifetime),
      );
      return thread.id.value;
    } on HttpStatusException catch (error) {
      if (error.body.contains(_threadAlreadyExists)) {
        return messageId;
      }
      rethrow;
    }
  }

  Future<void> setArchived(String threadId, {required bool archived}) =>
      _store.channel.update<Channel>(
        threadId,
        ChannelBuilder(null)..setArchived(archived),
        guildId: _guildId,
      );

  Future<Message> _read(String channelId, String messageId) async =>
      (await _store.message.get<Message>(channelId, messageId, true))!;

  Future<void> _update(
    String channelId,
    String messageId,
    MessageBuilder builder,
  ) => _store.message.update<Message>(
    id: messageId,
    channelId: channelId,
    builder: builder..allowedMentions = const AllowedMentions.none(),
  );

  Future<Iterable<Message>> _recent(String channelId) async {
    final messages = await _store.message.fetch<Message>(
      channelId,
      limit: _searchedMessages,
    );
    return messages.values.where((message) => message.authorIsBot);
  }

  static RegExpMatch? _referenceOf(Message message) {
    final last = message.rawComponents.lastOrNull?['content'];
    return last is String ? _reference.firstMatch(last) : null;
  }
}
