import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/app_error.dart';
import '../models/trip.dart';
import '../services/trip_service.dart';

/// A list of trips that refreshes itself. Used by the driver screen
/// (assigned trips) and the demo dispatcher screen (all trips).
class TripListState extends ChangeNotifier {
  TripListState(this._service, {this.scope});

  final TripService _service;
  final String? scope;

  List<Trip> _trips = const [];
  bool _loading = false;
  bool _loaded = false;
  bool _disposed = false;
  AppError? _loadError;
  String? _notice;
  final Set<String> _busy = <String>{};
  Timer? _timer;

  List<Trip> get trips => _trips;
  bool get loaded => _loaded;
  AppError? get loadError => _loadError;

  /// Message from the last rejected action, for example "This trip is not assigned to you."
  String? get notice => _notice;
  bool isBusy(String tripId) => _busy.contains(tripId);

  void startPolling([Duration every = const Duration(seconds: 4)]) {
    _timer?.cancel();
    _timer = Timer.periodic(every, (_) => load());
  }

  void clearNotice() {
    _notice = null;
    _notify();
  }

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    try {
      _trips = await _service.myTrips(scope: scope);
      _loadError = null;
      _loaded = true;
    } on AppError catch (e) {
      _loadError = e;
    } finally {
      _loading = false;
      _notify();
    }
  }

  /// Runs one action on one trip (start, complete or assign).
  /// If the server refuses, the message is shown and the real state is loaded again.
  Future<void> runAction(Trip trip, Future<Trip> Function() action) async {
    if (_busy.contains(trip.id)) return; // ignore repeated taps
    _busy.add(trip.id);
    _notice = null;
    _notify();
    try {
      _replace(await action());
    } on AppError catch (e) {
      _notice = e.message;
      final real = e.trip;
      if (real != null) _replace(real);
    } finally {
      _busy.remove(trip.id);
      _notify();
    }
    await load(); // always show the actual status after an action
  }

  void _replace(Trip updated) {
    final list = List<Trip>.of(_trips);
    final index = list.indexWhere((t) => t.id == updated.id);
    if (index >= 0) {
      list[index] = updated;
    } else {
      list.insert(0, updated);
    }
    _trips = list;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
