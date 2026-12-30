import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/fare.dart';
import '../models/trip_request.dart';
import '../state/booking_state.dart';
import '../widgets/error_banner.dart';
import 'trip_status_screen.dart';

/// Shows every value before the passenger confirms, and handles the
/// pending / unknown / failed states of the booking request.
class ReviewTripScreen extends StatelessWidget {
  const ReviewTripScreen({super.key, required this.draft});

  final TripDraft draft;

  Future<void> _confirm(
    BuildContext context,
    BookingState booking, {
    required bool retry,
  }) async {
    final navigator = Navigator.of(context);
    if (retry) {
      await booking.retry();
    } else {
      await booking.confirm(draft);
    }
    if (!context.mounted) return;
    final trip = booking.confirmedTrip;
    if (booking.phase == BookingPhase.confirmed && trip != null) {
      booking.acknowledgeConfirmed();
      navigator.pushReplacement(
        MaterialPageRoute<void>(builder: (_) => TripStatusScreen(trip: trip)),
      );
    }
  }

  String _failureText(BookingState booking) {
    final error = booking.error;
    if (error == null) return 'The booking could not be completed.';
    if (error.fieldErrors.isNotEmpty) return error.fieldErrors.values.join('\n');
    return error.message;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<BookingState>(
      builder: (context, booking, _) {
        // After an unconfirmed attempt the saved request's details are shown.
        final shown = booking.pending?.draft ?? draft;
        final sending = booking.isSending;
        final unknown = booking.phase == BookingPhase.unknown;
        final failed = booking.phase == BookingPhase.failed;
        final theme = Theme.of(context);

        return PopScope(
          canPop: !sending,
          child: Scaffold(
            appBar: AppBar(title: const Text('Review your trip')),
            body: SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Check the details, then confirm your booking.',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          _SummaryRow(label: 'Pickup', value: shown.pickupLabel),
                          _SummaryRow(
                            label: 'Drop-off',
                            value: shown.dropoffLabel,
                          ),
                          _SummaryRow(
                            label: 'Distance',
                            value: formatKm(shown.distanceKm),
                          ),
                          const Divider(),
                          _SummaryRow(
                            label: 'Estimated fare',
                            value:
                                '${formatUnits(estimateFare(shown.distanceKm))} units',
                            bold: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (sending) ...[
                    const LinearProgressIndicator(),
                    const SizedBox(height: 8),
                    Semantics(
                      liveRegion: true,
                      child: const Text('Sending your request...'),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (unknown) ...[
                    ErrorBanner(
                      icon: Icons.sync_problem,
                      message: '${booking.error?.message ?? 'No answer from the server.'}\n\n'
                          'We could not confirm that your booking was received. '
                          'Retrying is safe: your request is saved, so it will '
                          'not create a duplicate trip.',
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: sending
                          ? null
                          : () => _confirm(context, booking, retry: true),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: sending
                          ? null
                          : () async {
                              final navigator = Navigator.of(context);
                              await booking.discardPending();
                              navigator.pop();
                            },
                      child: const Text('Discard this request'),
                    ),
                  ] else if (failed) ...[
                    ErrorBanner(message: _failureText(booking)),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: () {
                        booking.clearFailure();
                        Navigator.of(context).pop();
                      },
                      child: const Text('Back to edit'),
                    ),
                  ] else
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: sending
                          ? null
                          : () => _confirm(context, booking, retry: false),
                      child: const Text('Confirm booking'),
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

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = bold
        ? Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(fontWeight: FontWeight.bold)
        : Theme.of(context).textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Semantics(
        label: '$label: $value',
        excludeSemantics: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 120, child: Text(label)),
            Expanded(child: Text(value, style: style)),
          ],
        ),
      ),
    );
  }
}
