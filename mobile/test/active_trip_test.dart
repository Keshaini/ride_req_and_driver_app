// Unit tests for step 6: restoring the active trip and loading history from the server.
//
// IMPORTANT: the imports use the package name `ride_app`.
// If your pubspec.yaml has a different `name:`, change `ride_app` to that name.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ride_app/core/api_client.dart';
import 'package:ride_app/models/trip_status.dart';
import 'package:ride_app/services/trip_service.dart';

Map<String, dynamic> tripJson({String status = 'ASSIGNED'}) => {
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
      'version': 2,
      'createdAt': '2026-12-30T10:00:00.000Z',
      'updatedAt': '2026-12-30T10:00:00.000Z',
      'driver': {'id': 'u_d1', 'name': 'Driver Ruwan'},
      'timeline': [],
    };

const jsonHeaders = {'content-type': 'application/json'};

TripService serviceFor(MockClient client) =>
    TripService(ApiClient(client: client, baseUrl: 'http://test'));

void main() {
  test('after a restart the active trip comes from the server', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/me/active-trip');
      return http.Response(
        jsonEncode({'trip': tripJson()}),
        200,
        headers: jsonHeaders,
      );
    });

    final trip = await serviceFor(client).activeTrip();

    expect(trip, isNotNull);
    expect(trip!.reference, 'TRP-0001');
    expect(trip.status, TripStatus.assigned);
    expect(trip.driverName, 'Driver Ruwan');
  });

  test('no active trip gives null', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({'trip': null}),
        200,
        headers: jsonHeaders,
      );
    });

    expect(await serviceFor(client).activeTrip(), isNull);
  });

  test('history asks the server for completed and cancelled trips', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/me/trips');
      expect(request.url.query, 'scope=history');
      return http.Response(
        jsonEncode({
          'trips': [tripJson(status: 'COMPLETED'), tripJson(status: 'CANCELLED')],
        }),
        200,
        headers: jsonHeaders,
      );
    });

    final trips = await serviceFor(client).myTrips(scope: 'history');

    expect(trips.length, 2);
    expect(trips.first.status, TripStatus.completed);
    expect(trips.last.status, TripStatus.cancelled);
  });
}
