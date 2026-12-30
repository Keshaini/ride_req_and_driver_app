import 'package:flutter/material.dart';

import '../core/format.dart';
import '../models/status_event.dart';
import '../models/trip_status.dart';

/// The list of status changes, oldest first.
class StatusTimeline extends StatelessWidget {
  const StatusTimeline({super.key, required this.events});

  final List<StatusEvent> events;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (events.isEmpty) {
      return const Text('No updates yet.');
    }
    return Column(
      children: [
        for (var i = 0; i < events.length; i++)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    i == events.length - 1
                        ? Icons.radio_button_checked
                        : Icons.check_circle,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          events[i].toStatus.label,
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          _detail(events[i]),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  String _detail(StatusEvent event) {
    final parts = <String>[formatTime(event.at), event.actorRole];
    final note = event.note;
    if (note != null && note.isNotEmpty) parts.add(note);
    return parts.join(' - ');
  }
}
