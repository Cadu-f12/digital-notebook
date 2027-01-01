import 'package:material_ui/material_ui.dart';

const recordsBlue = Color(0xFF2563EB);
const recordsBlueSurface = Color(0xFFEFF6FF);
const recordsInk = Color(0xFF20252B);
const recordsSecondaryInk = Color(0xFF4C5660);
const recordsNeutralSurface = Color(0xFFF2F5F7);

final _thousands = RegExp(r'\B(?=(\d{3})+(?!\d))');

String formatSaleAmount(int cents) => formatBrlCents(BigInt.from(cents));

String formatBrlCents(BigInt cents) {
  final digits = cents.abs().toString().padLeft(3, '0');
  final whole = digits
      .substring(0, digits.length - 2)
      .replaceAll(_thousands, '.');
  final fraction = digits.substring(digits.length - 2);
  return '${cents.isNegative ? '− ' : ''}R\$ $whole,$fraction';
}

String formatBasisPoints(int rate) {
  final fraction = (rate % 100).toString().padLeft(2, '0');
  final decimals = rate % 100 == 0
      ? ''
      : ',${fraction.endsWith('0') ? fraction[0] : fraction}';
  return '${rate ~/ 100}$decimals%';
}

String formatSalesDate(DateTime date) =>
    '${_twoDigits(date.day)}/${_twoDigits(date.month)}/${date.year}';

String formatSalesDay(DateTime date) =>
    '${formatSalesWeekday(date)}, ${formatSalesDate(date)}';

String formatSalesWeekday(DateTime date) => _weekdays[date.weekday - 1];

String _twoDigits(int number) => number.toString().padLeft(2, '0');

const _weekdays = [
  'Segunda-feira',
  'Terça-feira',
  'Quarta-feira',
  'Quinta-feira',
  'Sexta-feira',
  'Sábado',
  'Domingo',
];

Color employeeAccent(String? hex, {Color surface = Colors.white}) {
  if (hex == null || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex)) {
    return recordsInk;
  }
  final original = Color(int.parse('FF${hex.substring(1)}', radix: 16));
  final surfaceLuminance = surface.computeLuminance();
  for (var step = 0; step <= 20; step++) {
    final candidate = Color.lerp(original, Colors.black, step / 20)!;
    final luminance = candidate.computeLuminance();
    final ratio = luminance > surfaceLuminance
        ? (luminance + 0.05) / (surfaceLuminance + 0.05)
        : (surfaceLuminance + 0.05) / (luminance + 0.05);
    if (ratio >= 4.5) return candidate;
  }
  return recordsInk;
}
