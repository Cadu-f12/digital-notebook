class EmployeeRecord {
  const EmployeeRecord({
    required this.id,
    required this.name,
    required this.shortName,
    required this.color,
    this.active = false,
  });

  final String id;
  final String name;
  final String shortName;
  final String color;
  final bool active;
}
