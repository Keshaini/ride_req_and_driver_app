import 'package:flutter/material.dart';

import '../core/fare.dart';
import '../models/trip.dart';
import 'status_chip.dart';

/// One trip in a list, with optional action buttons.
class TripCard extends StatelessWidget {
  const TripCard({
    super.key,
    required this.trip,
    this.actions = const <Widget>[],
    this.busy = false,
  });

  final Trip trip;
  final List<Widget> actions;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(trip.reference, style: theme.textTheme.titleMedium),
                ),
                StatusChip(status: trip.status),
              ],
            ),
            const SizedBox(height: 8),
            Text('${trip.pickupLabel} to ${trip.dropoffLabel}'),
            Text(
              '${formatKm(trip.distanceKm)}, '
              '${formatUnits(trip.fareEstimate)} units',
            ),
            if (trip.driverName != null) Text('Driver: ${trip.driverName}'),
            if (trip.dispatchNote != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  trip.dispatchNote!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            if (busy)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(),
              ),
            if (actions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Wrap(spacing: 8, runSpacing: 8, children: actions),
              ),
          ],
        ),
      ),
    );
  }
}
