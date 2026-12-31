import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ride_app/core/api_client.dart';
import 'package:ride_app/core/fare.dart';
import 'package:ride_app/models/trip.dart';
import 'package:ride_app/models/trip_request.dart';
import 'package:ride_app/models/trip_status.dart';
import 'package:ride_app/services/local_store.dart';
import 'package:ride_app/services/trip_service.dart';
import 'package:ride_app/state/booking_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> tripJson({String status = 'REQUESTED'}) => {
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
      'version': 1,
      'createdAt': '2026-12-30T10:00:00.000Z',
      'updatedAt': '2026-12-30T10:00:00.000Z',
      'driver': status == 'REQUESTED'
          ? null
          : {'id': 'u_d1', 'name': 'Driver Ruwan'},
      'timeline': [],
    };

const draft = TripDraft(
  pickupLabel: 'Fort Station',
  dropoffLabel: 'Galle Face Green',
  distanceKm: 5,
);

Future<(BookingState, LocalStore)> makeBooking(
  MockClient client,
) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final store = LocalStore(prefs);
  final api = ApiClient(client: client, baseUrl: 'http://test');
  final booking = BookingState(TripService(api), store);
  booking.loadPendingFor('u_p1');
  return (booking, store);
}

void main() {
  test('fare rule: a 5 km trip costs 200 units', () {
    expect(estimateFare(5), 200);
    expect(estimateFare(10), 300);
    expect(formatUnits(200), '200');
    expect(formatUnits(212.5), '212.50');
  });

  test('Trip.fromJson reads the status and the driver', () {
    final trip = Trip.fromJson(tripJson(status: 'IN_PROGRESS'));
    expect(trip.status, TripStatus.inProgress);
    expect(trip.status.label, 'In progress');
    expect(trip.driverName, 'Driver Ruwan');
    expect(trip.fareEstimate, 200);
    expect(TripStatus.inProgress.passengerCanCancel, isFalse);
    expect(TripStatus.assigned.passengerCanCancel, isTrue);
  });

  test('double tap on confirm sends only one request', () async {
    final bodies = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(
        jsonEncode(tripJson()),
        201,
        headers: {'content-type': 'application/json'},
      );
    });
    final (booking, _) = await makeBooking(client);

    final first = booking.confirm(draft);
    final second = booking.confirm(draft); // second tap while the first is running
    await Future.wait([first, second]);

    expect(bodies.length, 1);
    expect(booking.phase, BookingPhase.confirmed);
  });

  test('lost response: retry uses the same request ID and creates one trip',
      () async {
    final bodies = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
      if (bodies.length == 1) {
        throw http.ClientException('connection lost'); // response never arrives
      }
      return http.Response(
        jsonEncode(tripJson()),
        200,
        headers: {
          'content-type': 'application/json',
          'idempotent-replayed': 'true',
        },
      );
    });
    final (booking, store) = await makeBooking(client);

    await booking.confirm(draft);
    expect(booking.phase, BookingPhase.unknown);
    expect(store.loadPending('u_p1'), isNotNull); // saved on the phone

    await booking.retry();
    expect(booking.phase, BookingPhase.confirmed);
    expect(bodies.length, 2);
    expect(bodies[0]['clientRequestId'], bodies[1]['clientRequestId']);
    expect(store.loadPending('u_p1'), isNull); // cleared once the result is known
  });

  test('pending request survives an app restart', () async {
    final client = MockClient((request) async {
      throw http.ClientException('connection lost');
    });
    final (booking, store) = await makeBooking(client);
    await booking.confirm(draft);
    final savedId = store.loadPending('u_p1')!.clientRequestId;

    // A new BookingState simulates the app being reopened.
    final reopened = BookingState(
      TripService(ApiClient(client: client, baseUrl: 'http://test')),
      store,
    );
    reopened.loadPendingFor('u_p1');
    expect(reopened.phase, BookingPhase.unknown);
    expect(reopened.pending!.clientRequestId, savedId);
  });

  test('a clear refusal (400) clears the saved request', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'error': {'code': 'VALIDATION_ERROR', 'message': 'Bad input'},
          'fieldErrors': {'pickupLabel': 'Pickup is required.'},
        }),
        400,
        headers: {'content-type': 'application/json'},
      );
    });
    final (booking, store) = await makeBooking(client);

    await booking.confirm(draft);
    expect(booking.phase, BookingPhase.failed);
    expect(booking.error!.fieldErrors['pickupLabel'], 'Pickup is required.');
    expect(store.loadPending('u_p1'), isNull);
  });
}