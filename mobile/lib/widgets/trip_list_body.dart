import 'package:flutter/material.dart';

import '../models/trip.dart';
import '../state/trip_list_state.dart';
import 'error_banner.dart';
import 'trip_card.dart';

class TripSection {
  const TripSection({
    required this.title,
    required this.trips,
    required this.emptyText,
  });

  final String title;
  final List<Trip> trips;
  final String emptyText;
}

/// Shared body for the driver and dispatcher screens: sections of trips,
/// pull to refresh, and clear messages when the server refuses an action.
class TripListBody extends StatelessWidget {
  const TripListBody({
    super.key,
    required this.state,
    required this.sections,
    required this.actionsFor,
  });

  final TripListState state;
  final List<TripSection> sections;
  final List<Widget> Function(Trip trip) actionsFor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (!state.loaded) {
      if (state.loadError != null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ErrorBanner(message: state.loadError!.message),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: state.load,
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        );
      }
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: state.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (state.notice != null) ...[
            ErrorBanner(message: state.notice!),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: state.clearNotice,
                child: const Text('Dismiss'),
              ),
            ),
          ],
          if (state.loadError != null) ...[
            ErrorBanner(
              icon: Icons.wifi_off,
              message: 'Could not refresh: ${state.loadError!.message} '
                  'Showing the last known trips.',
            ),
            const SizedBox(height: 12),
          ],
          for (final section in sections) ...[
            Semantics(
              header: true,
              child: Text(section.title, style: theme.textTheme.titleMedium),
            ),
            const SizedBox(height: 8),
            if (section.trips.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(section.emptyText),
              )
            else
              for (final trip in section.trips)
                TripCard(
                  trip: trip,
                  busy: state.isBusy(trip.id),
                  actions: actionsFor(trip),
                ),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}
