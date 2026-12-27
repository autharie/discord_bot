final class Subject {
  final String kind;
  final String id;

  const Subject({required this.kind, required this.id});

  @override
  String toString() => '$kind:$id';
}
