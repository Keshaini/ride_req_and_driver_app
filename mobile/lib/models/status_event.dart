import 'trip_status.dart';

/// One line of the status timeline.
class StatusEvent {
  const StatusEvent({
    required this.id,
    required this.fromStatus,
    required this.toStatus,
    required this.actorRole,
    required this.note,
    required this.at,
  });

  final String id;
  final TripStatus? fromStatus;
  final TripStatus toStatus;
  final String actorRole;
  final String? note;
  final DateTime at;

  factory StatusEvent.fromJson(Map<String, dynamic> json) {
    final from = json['fromStatus'] as String?;
    return StatusEvent(
      id: json['id'] as String,
      fromStatus: from == null ? null : parseTripStatus(from),
      toStatus: parseTripStatus(json['toStatus'] as String),
      actorRole: json['actorRole'] as String,
      note: json['note'] as String?,
      at: DateTime.parse(json['at'] as String),
    );
  }
}
