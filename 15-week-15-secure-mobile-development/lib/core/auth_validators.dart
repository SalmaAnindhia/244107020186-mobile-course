/// Aturan validasi form autentikasi kampus (murni Dart, mudah diunit-test).
bool isValidCampusEmail(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return false;
  final atIndex = trimmed.indexOf('@');
  if (atIndex <= 0 || atIndex == trimmed.length - 1) return false;
  final domain = trimmed.substring(atIndex + 1);
  return domain.contains('.') && !trimmed.contains(' ');
}

bool isValidPassword(String value) => value.length >= 6;

String? validateCampusEmail(String? value) {
  if (value == null || !isValidCampusEmail(value)) {
    return 'Format email tidak valid';
  }
  return null;
}

String? validatePassword(String? value) {
  if (value == null || !isValidPassword(value)) {
    return 'Kata sandi minimal 6 karakter';
  }
  return null;
}
