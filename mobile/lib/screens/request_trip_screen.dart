import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/app_error.dart';
import '../core/config.dart';
import '../core/fare.dart';
import '../models/trip.dart';
import '../models/trip_request.dart';
import '../services/trip_service.dart';
import '../state/auth_state.dart';
import '../state/booking_state.dart';
import '../widgets/error_banner.dart';
import '../widgets/trip_card.dart';
import 'history_screen.dart';
import 'review_trip_screen.dart';
import 'trip_status_screen.dart';

/// Passenger home: shows the active trip (loaded from the server, so it is
/// restored after an app restart) and the form to request a new trip.
class RequestTripScreen extends StatefulWidget {
  const RequestTripScreen({super.key});

  @override
  State<RequestTripScreen> createState() => _RequestTripScreenState();
}

class _RequestTripScreenState extends State<RequestTripScreen> {
  static const _distanceChoices = [3, 5, 8, 12];

  final _formKey = GlobalKey<FormState>();
  final _pickup = TextEditingController();
  final _dropoff = TextEditingController();
  final _distance = TextEditingController(text: '5');

  Trip? _activeTrip;
  String? _activeError;
  bool _loadingActive = false;
  bool _autoOpened = false;
  Timer? _activeTimer;

  @override
  void initState() {
    super.initState();
    _distance.addListener(_refresh);
    // Ask the server for the active trip. If there is one, open it once.
    _loadActiveTrip(autoOpen: true);
    _activeTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _loadActiveTrip(),
    );
  }

  @override
  void dispose() {
    _activeTimer?.cancel();
    _distance.removeListener(_refresh);
    _pickup.dispose();
    _dropoff.dispose();
    _distance.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  Future<void> _loadActiveTrip({bool autoOpen = false}) async {
    if (!mounted || _loadingActive) return;
    _loadingActive = true;
    final service = context.read<TripService>();
    try {
      final trip = await service.activeTrip();
      if (!mounted) return;
      setState(() {
        _activeTrip = trip;
        _activeError = null;
      });
      if (autoOpen && trip != null && !_autoOpened) {
        _autoOpened = true;
        _openTrip(trip);
      }
    } on AppError catch (e) {
      if (!mounted) return;
      setState(() => _activeError = e.message);
    } finally {
      _loadingActive = false;
    }
  }

  Future<void> _openTrip(Trip trip) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => TripStatusScreen(trip: trip)),
    );
    if (mounted) _loadActiveTrip();
  }

  double? get _km => double.tryParse(_distance.text.trim());

  bool get _kmIsValid {
    final km = _km;
    return km != null && km > 0 && km <= AppConfig.maxDistanceKm;
  }

  String? _validateLabel(String? value, String missing, String tooLong) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return missing;
    if (text.length > AppConfig.maxLabelLength) return tooLong;
    return null;
  }

  void _continue() {
    if (!_formKey.currentState!.validate()) return;
    final booking = context.read<BookingState>();
    booking.clearFailure();
    final draft = TripDraft(
      pickupLabel: _pickup.text.trim(),
      dropoffLabel: _dropoff.text.trim(),
      distanceKm: double.parse(_distance.text.trim()),
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ReviewTripScreen(draft: draft)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final booking = context.watch<BookingState>();
    final theme = Theme.of(context);
    final km = _km;
    final activeTrip = _activeTrip;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Request a trip'),
        actions: [
          IconButton(
            tooltip: 'Trip history',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HistoryScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthState>().logout(),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Hello, ${auth.user?.name ?? ''}',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              if (_activeError != null && activeTrip == null) ...[
                ErrorBanner(
                  icon: Icons.wifi_off,
                  message: 'Could not check for an active trip. '
                      '$_activeError',
                ),
                const SizedBox(height: 16),
              ],
              if (activeTrip != null) ...[
                Semantics(
                  header: true,
                  child: Text(
                    'Your active trip',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: 8),
                TripCard(
                  trip: activeTrip,
                  actions: [
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => _openTrip(activeTrip),
                      child: const Text('View trip'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              if (booking.hasPending) ...[
                Card(
                  color: theme.colorScheme.tertiaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'You have an unconfirmed request',
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${booking.pending!.draft.pickupLabel} to '
                          '${booking.pending!.draft.dropoffLabel}. '
                          'Review it and retry. This will not create a duplicate.',
                        ),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ReviewTripScreen(
                                  draft: booking.pending!.draft,
                                ),
                              ),
                            );
                          },
                          child: const Text('Review and retry'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Semantics(
                header: true,
                child: Text('New trip', style: theme.textTheme.titleMedium),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _pickup,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Pickup location',
                  hintText: 'For example: Fort Station',
                  prefixIcon: Icon(Icons.trip_origin),
                  border: OutlineInputBorder(),
                ),
                validator: (v) => _validateLabel(
                  v,
                  'Enter a pickup location',
                  'Pickup must be at most ${AppConfig.maxLabelLength} characters',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _dropoff,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Drop-off location',
                  hintText: 'For example: Galle Face Green',
                  prefixIcon: Icon(Icons.place),
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final base = _validateLabel(
                    v,
                    'Enter a drop-off location',
                    'Drop-off must be at most ${AppConfig.maxLabelLength} characters',
                  );
                  if (base != null) return base;
                  if (v!.trim().toLowerCase() ==
                      _pickup.text.trim().toLowerCase()) {
                    return 'Pickup and drop-off must be different';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _distance,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Simulated distance (km)',
                  prefixIcon: Icon(Icons.straighten),
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final value = double.tryParse((v ?? '').trim());
                  if (value == null) return 'Enter a distance in km';
                  if (value <= 0) return 'Distance must be more than 0';
                  if (value > AppConfig.maxDistanceKm) {
                    return 'Distance must be at most '
                        '${AppConfig.maxDistanceKm.toStringAsFixed(0)} km';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final choice in _distanceChoices)
                    ChoiceChip(
                      label: Text('$choice km'),
                      selected: km == choice.toDouble(),
                      onSelected: (_) => _distance.text = '$choice',
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(
                  _kmIsValid
                      ? 'Estimated fare: ${formatUnits(estimateFare(km!))} units'
                      : 'Enter a distance to see the estimated fare',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Fare rule (fictional): ${formatUnits(AppConfig.baseFare)} base '
                '+ ${formatUnits(AppConfig.farePerKm)} per km.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: booking.hasPending ? null : _continue,
                child: const Text('Review trip'),
              ),
              if (booking.hasPending)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Finish the unconfirmed request above before booking another trip.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
