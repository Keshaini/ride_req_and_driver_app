import 'package:flutter/material.dart';

import '../models/trip_status.dart';

/// Status shown with text AND an icon, so it does not rely on colour alone.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final TripStatus status;

  @override
  Widget build(BuildContext context) {
    final (background, foreground, icon) = switch (status) {
      TripStatus.requested => (
          const Color(0xFFFFF3CD),
          const Color(0xFF664D03),
          Icons.hourglass_top,
        ),
      TripStatus.assigned => (
          const Color(0xFFD0E4FF),
          const Color(0xFF0B3C7A),
          Icons.how_to_reg,
        ),
      TripStatus.inProgress => (
          const Color(0xFFCFF4E6),
          const Color(0xFF0B5345),
          Icons.directions_car,
        ),
      TripStatus.completed => (
          const Color(0xFFD4EDDA),
          const Color(0xFF155724),
          Icons.check_circle,
        ),
      TripStatus.cancelled => (
          const Color(0xFFE2E3E5),
          const Color(0xFF383D41),
          Icons.cancel,
        ),
    };

    return Semantics(
      label: 'Status: ${status.label}',
      excludeSemantics: true,
      child: Chip(
        avatar: Icon(icon, size: 18, color: foreground),
        label: Text(
          status.label,
          style: TextStyle(color: foreground, fontWeight: FontWeight.w600),
        ),
        backgroundColor: background,
        side: BorderSide.none,
      ),
    );
  }
}
