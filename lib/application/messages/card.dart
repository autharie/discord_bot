import 'package:mineral/api.dart';

const _longestText = 3800;
const _buttonsPerRow = 5;

String clip(String text, int length) {
  final characters = text.runes;
  return characters.length <= length
      ? text
      : '${String.fromCharCodes(characters.take(length - 1))}…';
}

String dateIn(DateTime date) => '<t:${date.millisecondsSinceEpoch ~/ 1000}:f>';

List<String> firstOf(List<String> lines, int most) => [
  ...lines.take(most),
  if (lines.length > most) '${lines.length - most} autres',
];

MessageBuilder card(
  String text, {
  Color? color,
  List<Button> buttons = const [],
}) {
  final message = MessageBuilder()
    ..addContainer(
      builder: MessageBuilder.text(clip(text, _longestText)),
      color: color,
    );
  for (var start = 0; start < buttons.length; start += _buttonsPerRow) {
    message.addButtons(buttons.skip(start).take(_buttonsPerRow).toList());
  }
  return message;
}
