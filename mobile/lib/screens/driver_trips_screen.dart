import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/trip.dart';
import '../models/trip_status.dart';
import '../services/trip_service.dart';
import '../state/auth_state.dart';
import '../state/trip_list_state.dart';
import '../widgets/trip_list_body.dart';

/// Driver: sees only trips assigned to them and can start or complete them.
/// The buttons are a convenience. The server checks the assignment and the
/// allowed change every time, and the screen shows its answer.
class DriverTripsScreen extends StatefulWidget {
  const DriverTripsScreen({super.key});

  @override
  State<DriverTripsScreen> createState() => _DriverTripsScreenState();
}

class _DriverTripsScreenState extends State<DriverTripsScreen> {
  late final TripService _service;
  late final TripListState _state;

  @override
  void initState() {
    super.initState();
    _service = context.read<TripService>();
    _state = TripListState(_service);
    _state.load();
    _state.startPolling();
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  List<Widget> _actionsFor(Trip trip) {
    final busy = _state.isBusy(trip.id);
    final style = FilledButton.styleFrom(minimumSize: const Size(0, 48));
    if (trip.status == TripStatus.assigned) {
      return [
        FilledButton.icon(
          style: style,
          onPressed: busy
              ? null
              : () => _state.runAction(
                    trip,
                    () => _service.updateStatus(trip.id, TripStatus.inProgress),
                  ),
          icon: const Icon(Icons.play_arrow),
          label: const Text('Start trip'),
        ),
      ];
    }
    if (trip.status == TripStatus.inProgress) {
      return [
        FilledButton.icon(
          style: style,
          onPressed: busy
              ? null
              : () => _state.runAction(
                    trip,
                    () => _service.updateStatus(trip.id, TripStatus.completed),
                  ),
          icon: const Icon(Icons.flag),
          label: const Text('Complete trip'),
        ),
      ];
    }
    return const <Widget>[];
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthState>().user;
    return Scaffold(
      appBar: AppBar(
        title: Text('Driver: ${user?.name ?? ''}'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _state.load,
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthState>().logout(),
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _state,
          builder: (context, _) {
            final trips = _state.trips;
            final current = trips
                .where((t) =>
                    t.status == TripStatus.assigned ||
                    t.status == TripStatus.inProgress)
                .toList();
            final past = trips
                .where((t) =>
                    t.status == TripStatus.completed ||
                    t.status == TripStatus.cancelled)
                .toList();
            return TripListBody(
              state: _state,
              actionsFor: _actionsFor,
              sections: [
                TripSection(
                  title: 'Assigned trips',
                  trips: current,
                  emptyText: 'No assigned trips yet. New assignments '
                      'appear here automatically.',
                ),
                TripSection(
                  title: 'Past trips',
                  trips: past,
                  emptyText: 'No completed or cancelled trips yet.',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
