// Unit tests for step 5: cancel rules, polling and rejected driver actions.
//
// IMPORTANT: the imports use the package name `ride_app`.
// If your pubspec.yaml has a different `name:`, change `ride_app` to that name.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ride_app/core/api_client.dart';
import 'package:ride_app/models/trip.dart';
import 'package:ride_app/models/trip_status.dart';
import 'package:ride_app/services/trip_service.dart';
import 'package:ride_app/state/trip_list_state.dart';
import 'package:ride_app/state/trip_tracker.dart';

Map<String, dynamic> tripJson({String status = 'ASSIGNED', int version = 2}) => {
      'id': 'trip-1',
      'reference': 'TRP-0001',
      'clientRequestId': 'abc',
      'passengerId': 'u_p1',
      'pickupLabel': 'Fort Station',
      'dropoffLabel': 'Galle Face Green',
      'distanceKm': 5,
      'fareEstimate': 200,
      'status': status,
      'dispatchNote': null,
      'version': version,
      'createdAt': '2026-12-30T10:00:00.000Z',
      'updatedAt': '2026-12-30T10:00:00.000Z',
      'driver': {'id': 'u_d1', 'name': 'Driver Ruwan'},
      'timeline': [],
    };

const jsonHeaders = {'content-type': 'application/json'};

TripService serviceFor(MockClient client) =>
    TripService(ApiClient(client: client, baseUrl: 'http://test'));

void main() {
  test('cancel after IN_PROGRESS is refused and the real status is shown',
      () async {
    final client = MockClient((request) async {
      expect(request.method, 'PATCH');
      return http.Response(
        jsonEncode({
          'error': {
            'code': 'CANCEL_NOT_ALLOWED',
            'message': 'A trip cannot be cancelled once it is in progress.',
          },
          'trip': tripJson(status: 'IN_PROGRESS', version: 3),
        }),
        409,
        headers: jsonHeaders,
      );
    });
    // The passenger's screen is out of date: it still shows ASSIGNED.
    final tracker =
        TripTracker(serviceFor(client), Trip.fromJson(tripJson()));

    await tracker.cancel();

    expect(tracker.actionError?.code, 'CANCEL_NOT_ALLOWED');
    expect(tracker.trip.status, TripStatus.inProgress);
    expect(tracker.busy, isFalse);
    tracker.dispose();
  });

  test('refresh takes the newer status and ignores an older late answer',
      () async {
    var call = 0;
    final client = MockClient((request) async {
      call++;
      final body = call == 1
          ? tripJson(status: 'COMPLETED', version: 5)
          : tripJson(status: 'ASSIGNED', version: 2); // old answer arriving late
      return http.Response(jsonEncode(body), 200, headers: jsonHeaders);
    });
    final tracker =
        TripTracker(serviceFor(client), Trip.fromJson(tripJson()));

    await tracker.refresh();
    expect(tracker.trip.status, TripStatus.completed);

    await tracker.refresh();
    expect(tracker.trip.status, TripStatus.completed); // not rolled back
    tracker.dispose();
  });

  test('a failed refresh keeps the last known trip and reports the problem',
      () async {
    final client = MockClient((request) async {
      throw http.ClientException('offline');
    });
    final tracker =
        TripTracker(serviceFor(client), Trip.fromJson(tripJson()));

    await tracker.refresh();

    expect(tracker.pollError, isNotNull);
    expect(tracker.trip.status, TripStatus.assigned);
    tracker.dispose();
  });

  test('a driver action the server rejects shows the message and reloads',
      () async {
    final client = MockClient((request) async {
      if (request.method == 'PATCH') {
        return http.Response(
          jsonEncode({
            'error': {
              'code': 'NOT_ASSIGNED_DRIVER',
              'message': 'This trip is not assigned to you.',
            },
          }),
          403,
          headers: jsonHeaders,
        );
      }
      return http.Response(
        jsonEncode({'trips': []}),
        200,
        headers: jsonHeaders,
      );
    });
    final service = serviceFor(client);
    final state = TripListState(service);
    final trip = Trip.fromJson(tripJson());

    await state.runAction(
      trip,
      () => service.updateStatus(trip.id, TripStatus.inProgress),
    );

    expect(state.notice, 'This trip is not assigned to you.');
    expect(state.isBusy(trip.id), isFalse);
    expect(state.loaded, isTrue); // the list was loaded again from the server
    expect(state.trips, isEmpty);
    state.dispose();
  });

  test('a driver can start a trip: the list shows the new status', () async {
    final client = MockClient((request) async {
      if (request.method == 'PATCH') {
        return http.Response(
          jsonEncode(tripJson(status: 'IN_PROGRESS', version: 3)),
          200,
          headers: jsonHeaders,
        );
      }
      return http.Response(
        jsonEncode({
          'trips': [tripJson(status: 'IN_PROGRESS', version: 3)],
        }),
        200,
        headers: jsonHeaders,
      );
    });
    final service = serviceFor(client);
    final state = TripListState(service);
    final trip = Trip.fromJson(tripJson());

    await state.runAction(
      trip,
      () => service.updateStatus(trip.id, TripStatus.inProgress),
    );

    expect(state.notice, isNull);
    expect(state.trips.single.status, TripStatus.inProgress);
    state.dispose();
  });
}
