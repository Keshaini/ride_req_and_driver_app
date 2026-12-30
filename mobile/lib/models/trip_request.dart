/// What the passenger typed: pickup, drop-off and the simulated distance.
class TripDraft {
  const TripDraft({
    required this.pickupLabel,
    required this.dropoffLabel,
    required this.distanceKm,
  });

  final String pickupLabel;
  final String dropoffLabel;
  final double distanceKm;

  factory TripDraft.fromJson(Map<String, dynamic> json) => TripDraft(
        pickupLabel: json['pickupLabel'] as String,
        dropoffLabel: json['dropoffLabel'] as String,
        distanceKm: (json['distanceKm'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'pickupLabel': pickupLabel,
        'dropoffLabel': dropoffLabel,
        'distanceKm': distanceKm,
      };
}

/// A booking request that has been sent but whose result is not known yet.
/// It is saved on the phone so a retry always uses the SAME request ID and
/// the SAME details. That is what makes retrying safe.
class PendingRequest {
  const PendingRequest({
    required this.clientRequestId,
    required this.draft,
    required this.createdAt,
  });

  final String clientRequestId;
  final TripDraft draft;
  final DateTime createdAt;

  factory PendingRequest.fromJson(Map<String, dynamic> json) => PendingRequest(
        clientRequestId: json['clientRequestId'] as String,
        draft: TripDraft.fromJson(json['draft'] as Map<String, dynamic>),
        createdAt: DateTime.parse(json['createdAt'] as String),
      );

  Map<String, dynamic> toJson() => {
        'clientRequestId': clientRequestId,
        'draft': draft.toJson(),
        'createdAt': createdAt.toIso8601String(),
      };
}
