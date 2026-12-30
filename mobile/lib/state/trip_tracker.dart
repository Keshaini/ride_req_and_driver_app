import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/app_error.dart';
import '../models/trip.dart';
import '../models/trip_status.dart';
import '../services/trip_service.dart';

/// Follows ONE trip for the passenger: polls the server for updates and
/// sends the cancel request. The server's answer always wins.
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

  /// Error from the last action (for example "cannot cancel after in progress").
  AppError? get actionError => _actionError;

  /// Set when the last automatic refresh failed (for example no connection).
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

  /// Loads the real status from the server.
  Future<void> refresh() async {
    if (_refreshing || _busy) return;
    _refreshing = true;
    try {
      final fresh = await _service.getTrip(_trip.id);
      // Ignore an older answer that arrives late.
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

  /// Passenger cancels. Allowed only before the driver starts the trip; the
  /// server enforces that and returns the real trip if it refuses.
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
