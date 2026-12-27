import 'package:discord_bot/domain/offered_action.dart';
import 'package:discord_bot/presentation/discord/card.dart';
import 'package:mineral/api.dart';

const _longestTitle = 45;
const _longestOption = 100;
const _mostOptions = 25;

ModalBuilder modalOf(ActionForm form, {required String customId}) {
  final modal = ModalBuilder(customId)
    ..setTitle(clip(form.title, _longestTitle));
  for (final field in form.fields) {
    final label = clip(field.label, _longestTitle);
    if (field.kind == FieldKind.select) {
      modal.addSelectMenu(
        label: label,
        isRequired: field.isRequired,
        menu: SelectMenu.text(field.name, [
          for (final option in field.options.take(_mostOptions))
            SelectMenuOption(
              label: clip(option.label, _longestOption),
              value: option.value,
            ),
        ]),
      );
    } else {
      modal.addTextInput(
        customId: field.name,
        label: label,
        style: field.kind == FieldKind.paragraph
            ? TextInputStyle.paragraph
            : TextInputStyle.short,
        maxLength: field.maxLength,
        isRequired: field.isRequired,
      );
    }
  }
  return modal;
}

Map<String, Object?> valuesOf(ActionForm form, Map<String, dynamic> data) => {
  for (final field in form.fields) field.name: ?fieldValue(data[field.name]),
};

String? fieldValue(Object? value) {
  final text = value is List ? value.firstOrNull : value;
  return text is String && text.isNotEmpty ? text : null;
}
