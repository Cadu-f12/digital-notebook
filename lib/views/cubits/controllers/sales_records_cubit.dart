import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../models/daily_sales.dart';
import '../../../models/records_access_denied_exception.dart';
import '../../../repositories/column_order_preferences.dart';
import '../../../services/sales_records_service.dart';
import '../states/sales_records_states.dart';

class SalesRecordsCubit extends Cubit<SalesRecordsState> {
  SalesRecordsCubit(this._service, this._preferences)
    : super(SalesRecordsLoading(_service.calendar.today()));

  final SalesRecordsService _service;
  final ColumnOrderPreferences _preferences;
  StreamSubscription<DailySales>? _subscription;
  int _request = 0;
  List<String>? _order;
  Future<void> _pendingSave = Future<void>.value();
  bool _saveFailed = false;

  DateTime get today => _service.calendar.today();

  DateTime dayAt(DateTime instant) => _service.calendar.dayAt(instant);

  Future<void> initialize() => _load(state.day);

  Future<void> selectDay(DateTime day) async {
    if (day != state.day) await _load(day);
  }

  Future<void> retry() => _load(state.day);

  Future<void> _load(DateTime day) async {
    final request = ++_request;
    emit(SalesRecordsLoading(day));
    final previous = _subscription;
    _subscription = null;
    if (previous != null) unawaited(_cancel(previous));

    if (request != _request || isClosed) return;
    if (_order == null) {
      List<String> storedOrder;
      try {
        storedOrder = await _preferences.read();
      } catch (error, stackTrace) {
        if (request != _request || isClosed) return;
        addError(error, stackTrace);
        storedOrder = const [];
      }
      if (request != _request || isClosed) return;
      _order = storedOrder;
    }

    _subscription = _service
        .watchDay(day)
        .listen(
          (sales) {
            if (request != _request || isClosed) return;
            _showSales(day, sales);
          },
          onError: (Object error, StackTrace stackTrace) {
            if (request != _request || isClosed) return;
            // Stop listening so a later cache event cannot reveal inaccessible data.
            _subscription = null;
            final accessDenied = error is RecordsAccessDeniedException;
            emit(SalesRecordsFailed(day, accessDenied: accessDenied));
            if (!accessDenied) addError(error, stackTrace);
          },
          onDone: () {
            if (request == _request) _subscription = null;
          },
          cancelOnError: true,
        );
  }

  void _showSales(DateTime day, DailySales sales) {
    emit(
      SalesRecordsReady(
        day,
        sales: sales,
        columns: orderSalesColumns(sales.columns, _order ?? const []),
        columnOrderSaveFailed: _saveFailed,
      ),
    );
  }

  Future<void> reorderColumns(String sourceId, String targetId) {
    final current = state;
    if (current is! SalesRecordsReady) return Future<void>.value();

    final saved = _order ?? const <String>[];
    final updated = moveSalesColumn(
      savedOrder: saved,
      visibleIds: current.columns.map((column) => column.id).toList(),
      sourceId: sourceId,
      targetId: targetId,
    );
    if (identical(updated, saved)) return _pendingSave;

    _order = updated;
    _showSales(current.day, current.sales);
    return _queueOrderSave(updated);
  }

  Future<void> retryOrderSave() => _queueOrderSave(_order ?? const []);

  Future<void> _cancel(StreamSubscription<DailySales> subscription) async {
    try {
      await subscription.cancel();
    } catch (error, stackTrace) {
      if (!isClosed) addError(error, stackTrace);
    }
  }

  Future<void> _queueOrderSave(List<String> ids) {
    _pendingSave = _pendingSave.then((_) async {
      var failed = false;
      try {
        await _preferences.save(ids);
      } catch (error, stackTrace) {
        failed = true;
        if (!isClosed) addError(error, stackTrace);
      }
      if (isClosed || failed == _saveFailed) return;
      _saveFailed = failed;
      final current = state;
      if (current is SalesRecordsReady) _showSales(current.day, current.sales);
    });
    return _pendingSave;
  }

  @override
  Future<void> close() async {
    ++_request;
    await _subscription?.cancel();
    await super.close();
  }
}
