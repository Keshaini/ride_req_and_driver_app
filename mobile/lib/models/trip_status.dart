enum TripStatus { requested, assigned, inProgress, completed, cancelled }

/// Converts the server value (for example IN_PROGRESS) into a [TripStatus].
TripStatus parseTripStatus(String value) {
  switch (value) {
    case 'REQUESTED':
      return TripStatus.requested;
    case 'ASSIGNED':
      return TripStatus.assigned;
    case 'IN_PROGRESS':
      return TripStatus.inProgress;
    case 'COMPLETED':
      return TripStatus.completed;
    case 'CANCELLED':
      return TripStatus.cancelled;
    default:
      throw FormatException('Unknown trip status: $value');
  }
}

extension TripStatusInfo on TripStatus {
  String get apiValue => switch (this) {
        TripStatus.requested => 'REQUESTED',
        TripStatus.assigned => 'ASSIGNED',
        TripStatus.inProgress => 'IN_PROGRESS',
        TripStatus.completed => 'COMPLETED',
        TripStatus.cancelled => 'CANCELLED',
      };

  String get label => switch (this) {
        TripStatus.requested => 'Requested',
        TripStatus.assigned => 'Assigned',
        TripStatus.inProgress => 'In progress',
        TripStatus.completed => 'Completed',
        TripStatus.cancelled => 'Cancelled',
      };

  /// A trip that is not finished yet.
  bool get isActive =>
      this == TripStatus.requested ||
      this == TripStatus.assigned ||
      this == TripStatus.inProgress;

  /// Passengers can cancel only before the driver starts the trip.
  bool get passengerCanCancel =>
      this == TripStatus.requested || this == TripStatus.assigned;
}
