import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/fare.dart';
import '../models/trip.dart';
import '../models/trip_status.dart';
import '../services/trip_service.dart';
import '../state/trip_tracker.dart';
import '../widgets/error_banner.dart';
import '../widgets/status_chip.dart';
import '../widgets/status_timeline.dart';

/// Passenger: follows one trip. Updates itself every few seconds, shows the
/// timeline, the assigned driver or a "no driver" message, and allows cancel
/// only before the driver starts. The server makes the final decision.
class TripStatusScreen extends StatefulWidget {
  const TripStatusScreen({super.key, required this.trip});

  final Trip trip;

  @override
  State<TripStatusScreen> createState() => _TripStatusScreenState();
}

class _TripStatusScreenState extends State<TripStatusScreen> {
  late final TripTracker _tracker;

  @override
  void initState() {
    super.initState();
    _tracker = TripTracker(context.read<TripService>(), widget.trip);
    _tracker.startPolling();
    _tracker.refresh();
  }

  @override
  void dispose() {
    _tracker.dispose();
    super.dispose();
  }

  Future<void> _confirmCancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel this trip?'),
        content: const Text(
          'You can cancel only until the driver starts the trip.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep trip'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cancel trip'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _tracker.cancel();
    }
  }

  (IconData, String) _message(Trip trip) {
    switch (trip.status) {
      case TripStatus.requested:
        final note = trip.dispatchNote;
        if (note != null) return (Icons.warning_amber_rounded, note);
        return (Icons.hourglass_top, 'Looking for a driver...');
      case TripStatus.assigned:
        return (
          Icons.how_to_reg,
          '${trip.driverName ?? 'A driver'} is assigned to your trip.',
        );
      case TripStatus.inProgress:
        return (
          Icons.directions_car,
          'Your trip is in progress. It can no longer be cancelled.',
        );
      case TripStatus.completed:
        return (Icons.check_circle, 'Your trip is completed.');
      case TripStatus.cancelled:
        return (Icons.cancel, 'This trip was cancelled.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _tracker,
      builder: (context, _) {
        final trip = _tracker.trip;
        final theme = Theme.of(context);
        final (messageIcon, messageText) = _message(trip);

        return Scaffold(
          appBar: AppBar(
            title: Text('Trip ${trip.reference}'),
            actions: [
              IconButton(
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh),
                onPressed: _tracker.refresh,
              ),
            ],
          ),
          body: SafeArea(
            child: RefreshIndicator(
              onRefresh: _tracker.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Text('Status', style: theme.textTheme.titleMedium),
                      const SizedBox(width: 12),
                      StatusChip(status: trip.status),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Card(
                      color: theme.colorScheme.secondaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Icon(messageIcon),
                            const SizedBox(width: 12),
                            Expanded(child: Text(messageText)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Reference: ${trip.reference}'),
                          Text('From: ${trip.pickupLabel}'),
                          Text('To: ${trip.dropoffLabel}'),
                          Text('Distance: ${formatKm(trip.distanceKm)}'),
                          Text(
                            'Fare estimate: '
                            '${formatUnits(trip.fareEstimate)} units',
                          ),
                          Text(
                            trip.driverName == null
                                ? 'Driver: not assigned yet'
                                : 'Driver: ${trip.driverName}',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_tracker.actionError != null) ...[
                    ErrorBanner(message: _tracker.actionError!.message),
                    const SizedBox(height: 12),
                  ],
                  if (_tracker.pollError != null) ...[
                    const ErrorBanner(
                      icon: Icons.wifi_off,
                      message: 'Could not refresh the status. '
                          'Showing the last known status. Trying again...',
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_tracker.busy) ...[
                    const LinearProgressIndicator(),
                    const SizedBox(height: 12),
                  ],
                  Semantics(
                    header: true,
                    child: Text(
                      'Status timeline',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(height: 8),
                  StatusTimeline(events: trip.timeline),
                  const SizedBox(height: 24),
                  if (trip.status.passengerCanCancel)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: _tracker.busy ? null : _confirmCancel,
                      icon: const Icon(Icons.close),
                      label: const Text('Cancel trip'),
                    ),
                  if (!trip.status.isActive)
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: () => Navigator.of(context)
                          .popUntil((route) => route.isFirst),
                      child: const Text('Back to home'),
                    ),
                  if (trip.status.isActive)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        'This screen updates automatically.',
                        style: theme.textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
