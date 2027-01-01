import 'package:timezone/data/latest.dart' as data;
import 'package:timezone/timezone.dart' as tz;

class StoreCalendar {
  StoreCalendar({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static final _location = _loadLocation();
  final DateTime Function() _now;

  static tz.Location _loadLocation() {
    data.initializeTimeZones();
    return tz.getLocation('America/Sao_Paulo');
  }

  DateTime now() => _now();

  DateTime? changeSaleDay(DateTime soldAt, DateTime day) {
    final original = tz.TZDateTime.from(soldAt, _location);
    final wallTime = DateTime.utc(
      day.year,
      day.month,
      day.day,
      original.hour,
      original.minute,
      original.second,
      original.millisecond,
      original.microsecond,
    );
    final offsets = {
      for (final days in [-1, 0, 1])
        _location
            .timeZone(wallTime.add(Duration(days: days)).millisecondsSinceEpoch)
            .offset,
    };
    final matches = <DateTime>[];
    for (final offset in offsets) {
      final candidate = wallTime.subtract(offset);
      final local = tz.TZDateTime.from(candidate, _location);
      if (local.timeZoneOffset == offset) matches.add(candidate);
    }
    return matches.length == 1 ? matches.single : null;
  }

  DateTime today() => dayAt(_now());

  // Use UTC midnight to represent a calendar date, independent of device time.
  DateTime dayAt(DateTime instant) {
    final local = tz.TZDateTime.from(instant, _location);
    return DateTime.utc(local.year, local.month, local.day);
  }

  ({DateTime start, DateTime end}) rangeFor(DateTime day, {DateTime? endDay}) {
    final next = endDay ?? DateTime.utc(day.year, day.month, day.day + 1);
    return (
      start: tz.TZDateTime(_location, day.year, day.month, day.day).toUtc(),
      end: tz.TZDateTime(_location, next.year, next.month, next.day).toUtc(),
    );
  }
}
