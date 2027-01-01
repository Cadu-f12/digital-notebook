import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../models/employee_record.dart';
import '../../../models/payment_method_record.dart';
import '../../../models/records_access_denied_exception.dart';
import '../../../models/records_snapshot.dart';
import '../../../models/reporting.dart';
import '../../../models/sale_record.dart';
import '../../../services/reporting_service.dart';
import '../../../services/sale_mutation_service.dart';
import '../states/reporting_state.dart';

class ReportingCubit extends Cubit<ReportingState> {
  ReportingCubit(this._service)
    : _date = _service.calendar.today(),
      super(
        ReportingState(
          period: ReportPeriod.day,
          date: _service.calendar.today(),
        ),
      );

  final ReportingService _service;
  ReportPeriod _period = ReportPeriod.day;
  DateTime _date;
  String? _employeeId;
  String? _commissionEmployeeId;
  bool _calculating = false;
  bool _visible = false;
  bool _opened = false;
  bool _closing = false;
  ReportingStatus? _failure;
  int _generation = 0;
  final _referenceSubscriptions = <StreamSubscription<dynamic>>[];
  final _histories = <String, _EmployeeHistory>{};
  final _windows = <ReportDateRange, _SalesWindow>{};
  final _days = <DateTime>{};
  final _dailyInputs = <String, Map<DateTime, String>>{};
  List<SaleChange> _pending = const [];
  RecordsSnapshot<EmployeeRecord>? _employees;
  RecordsSnapshot<PaymentMethodRecord>? _methods;

  DateTime get today => _service.calendar.today();

  void setVisible(bool visible) {
    if (_visible == visible) return;
    _visible = visible;
    if (visible && !_opened) {
      _date = today;
      _opened = true;
    }
    if (visible && _referenceSubscriptions.isEmpty && _failure == null) {
      _startCatalog();
    }
    _updateWindows();
  }

  void selectPeriod(ReportPeriod period) {
    if (period == _period) return;
    _period = period;
    _updateWindows();
  }

  void selectDate(DateTime date) {
    if (date == _date ||
        date.year < ReportPeriod.firstYear ||
        date.year > ReportPeriod.lastYear) {
      return;
    }
    _date = date;
    _updateWindows();
  }

  void stepPeriod(int offset) =>
      selectDate(_period.step(_period.startOf(_date), offset));

  void selectEmployee(String? id) {
    _employeeId = id;
    _publish();
  }

  void openCalculation() {
    _calculating = true;
    _commissionEmployeeId = _employeeId;
    _updateWindows();
  }

  void closeCalculation() {
    if (_closing) return;
    _calculating = false;
    _commissionEmployeeId = null;
    _days.clear();
    _dailyInputs.clear();
    _updateWindows();
  }

  void selectCommissionEmployee(String? id) {
    _commissionEmployeeId = id;
    _updateWindows();
  }

  void toggleDay(DateTime day) {
    if (!_days.remove(day)) {
      _days.add(day);
    } else {
      for (final inputs in _dailyInputs.values) {
        inputs.remove(day);
      }
    }
    _updateWindows();
  }

  void clearDays() {
    _days.clear();
    _dailyInputs.clear();
    _updateWindows();
  }

  void setDailyPay(DateTime day, String input) {
    final id = _commissionEmployeeId;
    if (id == null || !_days.contains(day)) return;
    (_dailyInputs[id] ??= {})[day] = input;
    _publish();
  }

  void setPendingChanges(List<SaleChange> changes) {
    _pending = changes;
    if (_visible) _publish();
  }

  void retry() {
    _failure = null;
    unawaited(_stopSubscriptions());
    _employees = null;
    _methods = null;
    if (_visible) _startCatalog();
    _updateWindows();
  }

  void _startCatalog() {
    final generation = _generation;
    void fail(Object error, StackTrace stack) {
      if (generation == _generation) _fail(error, stack);
    }

    _referenceSubscriptions.addAll([
      _service.watchEmployees().listen((snapshot) {
        if (generation != _generation) return;
        _employees = snapshot;
        _watchInactiveHistory(snapshot.records);
        _publish();
      }, onError: fail),
      _service.watchPaymentMethods().listen((snapshot) {
        if (generation != _generation) return;
        _methods = snapshot;
        _publish();
      }, onError: fail),
    ]);
  }

  void _watchInactiveHistory(List<EmployeeRecord> employees) {
    final inactive = {
      for (final employee in employees)
        if (!employee.active) employee.id,
    };
    for (final id in _histories.keys.toList()) {
      if (!inactive.contains(id)) {
        unawaited(_histories.remove(id)!.subscription.cancel());
      }
    }
    for (final id in inactive) {
      if (_histories.containsKey(id)) continue;
      final entry = _EmployeeHistory();
      _histories[id] = entry;
      entry.subscription = _service
          .watchEmployeeHistory(id)
          .listen(
            (hasSales) {
              if (_histories[id] != entry) return;
              entry.hasSales = hasSales;
              _publish();
            },
            onError: (Object error, StackTrace stack) {
              if (_histories[id] == entry) _fail(error, stack);
            },
          );
    }
  }

  void _updateWindows() {
    final ranges = !_visible || _failure != null
        ? const <ReportDateRange>[]
        : _calculating
        ? _commissionEmployeeId == null
              ? const <ReportDateRange>[]
              : _service.selectedRanges(_days)
        : [_period.rangeFor(_date)];
    for (final range in _windows.keys.toList()) {
      if (!ranges.contains(range)) {
        unawaited(_windows.remove(range)!.subscription.cancel());
      }
    }
    for (final range in ranges) {
      if (_windows.containsKey(range)) continue;
      final window = _SalesWindow();
      _windows[range] = window;
      window.subscription = _service
          .watchSales(range)
          .listen(
            (snapshot) {
              if (_windows[range] != window) return;
              window.data = snapshot;
              _publish();
            },
            onError: (Object error, StackTrace stack) {
              if (_windows[range] == window) _fail(error, stack);
            },
          );
    }
    _publish();
  }

  void _publish() {
    if (_closing) return;
    final employeeData = _employees;
    final methodData = _methods;
    final sales = [for (final window in _windows.values) ?window.data];
    final visibleIds = {
      for (final snapshot in sales)
        for (final sale in snapshot.records) sale.employeeId,
      ?_employeeId,
      ?_commissionEmployeeId,
    };
    final people =
        (employeeData?.records ?? const <EmployeeRecord>[])
            .where(
              (employee) =>
                  employee.active ||
                  visibleIds.contains(employee.id) ||
                  _histories[employee.id]?.hasSales == true,
            )
            .toList()
          ..sort(
            (first, second) =>
                first.name.toLowerCase().compareTo(second.name.toLowerCase()),
          );
    final commissionEmployee = _commissionEmployeeId;
    final days = _calculating
        ? _service.dailyPayRows(
            _days,
            _dailyInputs[commissionEmployee] ?? const {},
          )
        : const <DailyPay>[];
    final ready =
        _visible &&
        _failure == null &&
        sales.length == _windows.length &&
        employeeData != null &&
        methodData != null;
    final employee = _calculating ? commissionEmployee : _employeeId;
    final pending = _service.hasPendingChanges(
      _pending,
      _windows.keys,
      employee,
    );
    emit(
      ReportingState(
        period: _period,
        date: _date,
        employeeId: _employeeId,
        employees: _failure == ReportingStatus.accessDenied
            ? const []
            : List.unmodifiable(people),
        status:
            _failure ??
            (ready ? ReportingStatus.ready : ReportingStatus.loading),
        report: _failure == null && _calculating
            ? state.report
            : ready
            ? _service.report(
                sales: sales,
                employees: employeeData,
                methods: methodData,
                selectableEmployees: people,
                employeeId: _employeeId,
                pending: pending,
              )
            : null,
        calculation: _calculating
            ? CommissionState(
                employeeId: commissionEmployee,
                days: days,
                dailyPay: _service.totalDailyPay(days),
                totals: ready && commissionEmployee != null
                    ? _service.commission(
                        sales: sales,
                        employees: employeeData,
                        methods: methodData,
                        employeeId: commissionEmployee,
                        days: days,
                        pending: pending,
                      )
                    : null,
              )
            : null,
      ),
    );
  }

  void _fail(Object error, StackTrace stack) {
    if (_closing) return;
    if (error is RecordsAccessDeniedException) {
      _failure = ReportingStatus.accessDenied;
      _employees = null;
      _methods = null;
      _dailyInputs.clear();
      _days.clear();
    } else {
      _failure = ReportingStatus.failed;
      addError(error, stack);
    }
    unawaited(_stopSubscriptions());
    _publish();
  }

  Future<void> _stopSubscriptions() {
    _generation++;
    final subscriptions = [
      ..._referenceSubscriptions,
      for (final entry in _histories.values) entry.subscription,
      for (final window in _windows.values) window.subscription,
    ];
    _referenceSubscriptions.clear();
    _histories.clear();
    _windows.clear();
    return Future.wait(
      subscriptions.map((subscription) => subscription.cancel()),
    );
  }

  @override
  Future<void> close() async {
    _closing = true;
    await _stopSubscriptions();
    await super.close();
  }
}

class _SalesWindow {
  late final StreamSubscription<RecordsSnapshot<SaleRecord>> subscription;
  RecordsSnapshot<SaleRecord>? data;
}

class _EmployeeHistory {
  late final StreamSubscription<bool> subscription;
  bool hasSales = false;
}
