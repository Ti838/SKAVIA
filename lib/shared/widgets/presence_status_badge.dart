import 'package:flutter/material.dart';

import '../../core/services/presence_service.dart';

/// Compact online/away/busy/offline status indicator for Chat headers,
/// Worker profiles, and Team rosters.
class PresenceStatusBadge extends StatelessWidget {
  final UserPresenceSnapshot? snapshot;
  final bool isBengali;
  final bool compact;

  const PresenceStatusBadge({
    super.key,
    required this.snapshot,
    this.isBengali = false,
    this.compact = false,
  });

  Color _dotColor(UserPresenceStatus status) {
    switch (status) {
      case UserPresenceStatus.online:
        return const Color(0xFF10B981);
      case UserPresenceStatus.away:
        return const Color(0xFFF59E0B);
      case UserPresenceStatus.busy:
      case UserPresenceStatus.doNotDisturb:
        return const Color(0xFFEF4444);
      case UserPresenceStatus.offline:
        return const Color(0xFF94A3B8);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (snapshot == null) return const SizedBox.shrink();
    final eff = snapshot!.effectiveStatus();
    final color = _dotColor(eff);
    final text = snapshot!.formattedLastSeen(isBengali: isBengali);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: compact ? 8 : 9,
          height: compact ? 8 : 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w500,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
