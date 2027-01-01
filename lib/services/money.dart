final _brlAmount = RegExp(r'^(\d+|\d{1,3}(?:\.\d{3})+)(?:,(\d{1,2}))?$');

BigInt? parseBrlCents(String input) {
  final match = _brlAmount.firstMatch(input.trim());
  if (match == null) return null;
  final whole = BigInt.parse(match[1]!.replaceAll('.', ''));
  final fraction = BigInt.parse((match[2] ?? '').padRight(2, '0'));
  return whole * BigInt.from(100) + fraction;
}
