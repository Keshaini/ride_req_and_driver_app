import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/trip.dart';
import '../services/trip_service.dart';
import '../state/trip_list_state.dart';
import '../widgets/trip_list_body.dart';

/// Completed and cancelled trips, loaded from the server.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late final TripListState _state;

  @override
  void initState() {
    super.initState();
    _state = TripListState(context.read<TripService>(), scope: 'history');
    _state.load();
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trip history'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _state.load,
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _state,
          builder: (context, _) {
            final List<Trip> trips = _state.trips;
            return TripListBody(
              state: _state,
              actionsFor: (trip) => const <Widget>[],
              sections: [
                TripSection(
                  title: 'Completed and cancelled trips',
                  trips: trips,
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
