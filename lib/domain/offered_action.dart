enum ActionStyle { primary, secondary, success, danger }

enum FieldKind { short, paragraph, select }

final class ActionCall {
  final String method;
  final String path;

  const ActionCall(this.method, this.path);
}

final class OfferedAction {
  final String id;
  final String label;
  final ActionStyle style;
  final ActionCall call;
  final ActionForm? form;

  const OfferedAction({
    required this.id,
    required this.label,
    required this.style,
    required this.call,
    this.form,
  });
}

final class ActionForm {
  final String title;
  final List<ActionField> fields;

  const ActionForm({required this.title, required this.fields});
}

final class ActionField {
  final String name;
  final String label;
  final FieldKind kind;
  final bool isRequired;
  final int? maxLength;
  final List<FieldOption> options;

  const ActionField({
    required this.name,
    required this.label,
    required this.kind,
    required this.isRequired,
    this.maxLength,
    this.options = const [],
  });
}

final class FieldOption {
  final String value;
  final String label;

  const FieldOption({required this.value, required this.label});
}
