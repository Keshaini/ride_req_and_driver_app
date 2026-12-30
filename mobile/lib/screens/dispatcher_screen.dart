import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/trip.dart';
import '../models/trip_status.dart';
import '../services/trip_service.dart';
import '../state/auth_state.dart';
import '../state/trip_list_state.dart';
import '../widgets/trip_list_body.dart';

/// DEMO ONLY: the mock dispatcher. It lets you assign a driver inside the app
/// (sign in as dispatcher1). If no driver is available, the trip stays
/// "Requested" and the passenger sees a clear message.
class DispatcherScreen extends StatefulWidget {
  const DispatcherScreen({super.key});

  @override
  State<DispatcherScreen> createState() => _DispatcherScreenState();
}

class _DispatcherScreenState extends State<DispatcherScreen> {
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
    if (trip.status != TripStatus.requested) return const <Widget>[];
    final busy = _state.isBusy(trip.id);
    return [
      FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
        onPressed: busy ? null : () => _state.runAction(trip, () => _service.assign(trip.id)),
        icon: const Icon(Icons.how_to_reg),
        label: const Text('Assign a driver'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dispatcher (demo)'),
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
            final waiting =
                trips.where((t) => t.status == TripStatus.requested).toList();
            final others =
                trips.where((t) => t.status != TripStatus.requested).toList();
            return TripListBody(
              state: _state,
              actionsFor: _actionsFor,
              sections: [
                TripSection(
                  title: 'Waiting for a driver',
                  trips: waiting,
                  emptyText: 'No trips are waiting.',
                ),
                TripSection(
                  title: 'Other trips',
                  trips: others,
                  emptyText: 'No other trips yet.',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
