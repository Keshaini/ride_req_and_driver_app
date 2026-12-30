import 'status_event.dart';
import 'trip_status.dart';

class Trip {
  const Trip({
    required this.id,
    required this.reference,
    required this.clientRequestId,
    required this.passengerId,
    required this.pickupLabel,
    required this.dropoffLabel,
    required this.distanceKm,
    required this.fareEstimate,
    required this.status,
    required this.dispatchNote,
    required this.version,
    required this.createdAt,
    required this.updatedAt,
    required this.driverId,
    required this.driverName,
    required this.timeline,
  });

  final String id;

  /// Short reference shown to people, for example TRP-0001.
  final String reference;
  final String clientRequestId;
  final String passengerId;
  final String pickupLabel;
  final String dropoffLabel;
  final double distanceKm;
  final double fareEstimate;
  final TripStatus status;

  /// For example "No driver is available right now."
  final String? dispatchNote;

  /// Increases on every change. Sent back as expectedVersion to detect stale screens.
  final int version;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? driverId;
  final String? driverName;
  final List<StatusEvent> timeline;

  factory Trip.fromJson(Map<String, dynamic> json) {
    final driver = json['driver'];
    final driverMap = driver is Map<String, dynamic> ? driver : null;
    final events = (json['timeline'] as List<dynamic>? ?? const [])
        .map((e) => StatusEvent.fromJson(e as Map<String, dynamic>))
        .toList();

    return Trip(
      id: json['id'] as String,
      reference: json['reference'] as String,
      clientRequestId: json['clientRequestId'] as String,
      passengerId: json['passengerId'] as String,
      pickupLabel: json['pickupLabel'] as String,
      dropoffLabel: json['dropoffLabel'] as String,
      distanceKm: (json['distanceKm'] as num).toDouble(),
      fareEstimate: (json['fareEstimate'] as num).toDouble(),
      status: parseTripStatus(json['status'] as String),
      dispatchNote: json['dispatchNote'] as String?,
      version: json['version'] as int,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      driverId: driverMap?['id'] as String?,
      driverName: driverMap?['name'] as String?,
      timeline: events,
    );
  }
}
