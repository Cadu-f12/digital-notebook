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

  DateTime today() => dayAt(_now());

  // Use UTC midnight to represent a calendar date, independent of device time.
  DateTime dayAt(DateTime instant) {
    final local = tz.TZDateTime.from(instant, _location);
    return DateTime.utc(local.year, local.month, local.day);
  }

  ({DateTime start, DateTime end}) rangeFor(DateTime day) {
    final next = DateTime.utc(day.year, day.month, day.day + 1);
    return (
      start: tz.TZDateTime(_location, day.year, day.month, day.day).toUtc(),
      end: tz.TZDateTime(_location, next.year, next.month, next.day).toUtc(),
    );
  }
}
