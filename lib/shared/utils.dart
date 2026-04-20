/// Safely converts a dynamic value to double.
///
/// TypeORM often returns decimal columns as strings (e.g. "97000.00").
/// This helper handles num, String, and null gracefully.
double toDouble(dynamic value) {
  if (value == null) return 0.0;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0.0;
  return 0.0;
}
