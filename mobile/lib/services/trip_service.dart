import '../core/api_client.dart';
import '../models/trip.dart';
import '../models/trip_request.dart';
import '../models/trip_status.dart';

/// The trip endpoints of the mock API.
class TripService {
  TripService(this._api);

  final ApiClient _api;

  /// POST /trips. The same clientRequestId always gives back the same trip.
  Future<Trip> createTrip(PendingRequest request) async {
    final res = await _api.post(
      '/trips',
      body: {
        'clientRequestId': request.clientRequestId,
        ...request.draft.toJson(),
      },
    );
    return Trip.fromJson(res.data as Map<String, dynamic>);
  }

  /// GET /me/active-trip. Null when there is no active trip.
  Future<Trip?> activeTrip() async {
    final res = await _api.get('/me/active-trip');
    final json = (res.data as Map<String, dynamic>)['trip'];
    return json == null ? null : Trip.fromJson(json as Map<String, dynamic>);
  }

  /// GET /trips/{id}
  Future<Trip> getTrip(String id) async {
    final res = await _api.get('/trips/$id');
    return Trip.fromJson(res.data as Map<String, dynamic>);
  }

  /// GET /me/trips. [scope] can be 'history' or 'active'.
  Future<List<Trip>> myTrips({String? scope}) async {
    final query = scope == null ? '' : '?scope=$scope';
    final res = await _api.get('/me/trips$query');
    final list = (res.data as Map<String, dynamic>)['trips'] as List<dynamic>;
    return list.map((e) => Trip.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// PATCH /trips/{id}/status. The server decides whether it is allowed.
  /// When the server refuses, the error carries the real trip so the screen can refresh.
  Future<Trip> updateStatus(
    String id,
    TripStatus status, {
    int? expectedVersion,
  }) async {
    final res = await _api.patch(
      '/trips/$id/status',
      body: {
        'status': status.apiValue,
        'expectedVersion': ?expectedVersion,
      },
    );
    return Trip.fromJson(res.data as Map<String, dynamic>);
  }

  /// POST /dispatch/assign (mock dispatcher). Picks a free available driver
  /// unless [driverId] is given.
  Future<Trip> assign(String tripId, {String? driverId}) async {
    final res = await _api.post(
      '/dispatch/assign',
      body: {
        'tripId': tripId,
        'driverId': ?driverId,
      },
    );
    return Trip.fromJson(res.data as Map<String, dynamic>);
  }
}
