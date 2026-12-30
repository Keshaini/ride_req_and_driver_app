import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/app_error.dart';
import '../models/trip.dart';
import '../models/trip_request.dart';
import '../services/local_store.dart';
import '../services/trip_service.dart';

enum BookingPhase {
  /// Nothing in progress.
  idle,

  /// The request has been sent and we are waiting.
  sending,

  /// No answer (timeout or lost connection). The server may have created the trip.
  /// The request ID is kept, so a retry is safe.
  unknown,

  /// The server clearly refused the request (for example invalid input).
  failed,

  /// The server created the trip.
  confirmed,
}

/// Handles "confirm booking" safely.
///
/// Rules:
///  1. A client request ID is created once and saved on the phone BEFORE sending.
///  2. Taps are ignored while a request is in flight (no duplicate bookings).
///  3. If the outcome is unknown, the saved ID is kept and the retry uses it again.
///  4. The saved request is removed only when the outcome is known.
class BookingState extends ChangeNotifier {
  BookingState(this._trips, this._store);

  final TripService _trips;
  final LocalStore _store;
  final Uuid _uuid = const Uuid();

  String? _userId;
  PendingRequest? _pending;
  Trip? _confirmedTrip;
  AppError? _error;
  BookingPhase _phase = BookingPhase.idle;
  bool _inFlight = false;

  BookingPhase get phase => _phase;
  bool get isSending => _phase == BookingPhase.sending;
  bool get hasPending => _pending != null;
  PendingRequest? get pending => _pending;
  Trip? get confirmedTrip => _confirmedTrip;
  AppError? get error => _error;

  /// Called after sign in. Loads a request that was left unconfirmed, for
  /// example after the app was closed while waiting for the server.
  void loadPendingFor(String userId) {
    _userId = userId;
    _pending = _store.loadPending(userId);
    _confirmedTrip = null;
    _error = null;
    _phase = _pending == null ? BookingPhase.idle : BookingPhase.unknown;
    notifyListeners();
  }

  /// Called on sign out. The saved request stays on the phone for that user.
  void clearSession() {
    _userId = null;
    _pending = null;
    _confirmedTrip = null;
    _error = null;
    _phase = BookingPhase.idle;
    notifyListeners();
  }

  Future<void> confirm(TripDraft draft) async {
    final userId = _userId;
    if (_inFlight || userId == null) return; // duplicate tap: ignore
    _inFlight = true;
    _phase = BookingPhase.sending;
    _error = null;
    notifyListeners();
    try {
      // A saved request keeps its ID and its original details.
      if (_pending == null) {
        final request = PendingRequest(
          clientRequestId: _uuid.v4(),
          draft: draft,
          createdAt: DateTime.now(),
        );
        _pending = request;
        await _store.savePending(userId, request);
      }
      await _send();
    } finally {
      _inFlight = false;
    }
  }

  /// Sends the saved request again with the SAME request ID.
  Future<void> retry() async {
    if (_inFlight || _pending == null) return;
    _inFlight = true;
    _phase = BookingPhase.sending;
    _error = null;
    notifyListeners();
    try {
      await _send();
    } finally {
      _inFlight = false;
    }
  }

  Future<void> _send() async {
    final userId = _userId;
    final request = _pending;
    if (userId == null || request == null) return;
    try {
      final trip = await _trips.createTrip(request);
      await _store.clearPending(userId);
      _pending = null;
      _confirmedTrip = trip;
      _phase = BookingPhase.confirmed;
    } on AppError catch (e) {
      _error = e;
      if (e.outcomeUnknown) {
        _phase = BookingPhase.unknown; // keep the saved request ID
      } else {
        await _store.clearPending(userId); // clearly refused: nothing was created
        _pending = null;
        _phase = BookingPhase.failed;
      }
    }
    notifyListeners();
  }

  /// The passenger gives up on an unconfirmed request.
  Future<void> discardPending() async {
    final userId = _userId;
    if (_inFlight || userId == null) return;
    await _store.clearPending(userId);
    _pending = null;
    _error = null;
    _phase = BookingPhase.idle;
    notifyListeners();
  }

  /// Clears an old failure message before a new booking attempt.
  void clearFailure() {
    if (_phase == BookingPhase.failed) {
      _phase = BookingPhase.idle;
      _error = null;
      notifyListeners();
    }
  }

  /// Called after the confirmed trip has been shown.
  void acknowledgeConfirmed() {
    _confirmedTrip = null;
    _phase = BookingPhase.idle;
    notifyListeners();
  }
}
