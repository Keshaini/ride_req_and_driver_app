import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/app_error.dart';
import '../models/trip.dart';
import '../models/trip_status.dart';
import '../services/trip_service.dart';

class TripTracker extends ChangeNotifier {
  TripTracker(this._service, Trip initial) : _trip = initial;

  final TripService _service;

  Trip _trip;
  AppError? _actionError;
  AppError? _pollError;
  bool _busy = false;
  bool _refreshing = false;
  bool _disposed = false;
  Timer? _timer;

  Trip get trip => _trip;

  AppError? get actionError => _actionError;

  /// Set when the last automatic refresh failed.
  AppError? get pollError => _pollError;
  bool get busy => _busy;

  void startPolling([Duration every = const Duration(seconds: 3)]) {
    _timer?.cancel();
    _timer = Timer.periodic(every, (_) {
      if (!_trip.status.isActive) {
        _timer?.cancel(); // finished trips do not change any more
        return;
      }
      refresh();
    });
  }

  Future<void> refresh() async {
    if (_refreshing || _busy) return;
    _refreshing = true;
    try {
      final fresh = await _service.getTrip(_trip.id);
      if (fresh.version >= _trip.version) {
        _trip = fresh;
      }
      _pollError = null;
    } on AppError catch (e) {
      _pollError = e;
    } finally {
      _refreshing = false;
      _notify();
    }
  }

  Future<void> cancel() async {
    if (_busy) return;
    _busy = true;
    _actionError = null;
    _notify();
    try {
      _trip = await _service.updateStatus(_trip.id, TripStatus.cancelled);
    } on AppError catch (e) {
      _actionError = e;
      final real = e.trip;
      if (real != null) _trip = real; // show what the server says
    } finally {
      _busy = false;
      _notify();
    }
    final error = _actionError;
    if (error != null && error.trip == null) {
      await refresh();
    }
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
