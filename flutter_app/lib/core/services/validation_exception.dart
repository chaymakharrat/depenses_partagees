/// Exception métier levée lors d'une violation des règles de validation (R1 à R6).
class ValidationException implements Exception {
  final String message;

  const ValidationException(this.message);

  @override
  String toString() => message;
}
