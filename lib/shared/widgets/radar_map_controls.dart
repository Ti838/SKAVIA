import 'package:flutter/material.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../core/localization/bilingual_text.dart';

/// Floating map layer, zoom, and GPS recenter controls for radar map sheets.
class RadarMapControls extends StatelessWidget {
  final bool isLocatingUser;
  final VoidCallback onRecenter;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback? onCycleLayer;
  final String? layerLabel;

  const RadarMapControls({
    super.key,
    required this.isLocatingUser,
    required this.onRecenter,
    required this.onZoomIn,
    required this.onZoomOut,
    this.onCycleLayer,
    this.layerLabel,
  });

  Widget _buildButton({
    required BuildContext context,
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final tokens = context.skavia;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: tokens.cardBg,
        shape: CircleBorder(side: BorderSide(color: tokens.border)),
        elevation: 3,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Icon(icon, size: 20, color: tokens.brandAccent),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onCycleLayer != null) ...[
          _buildButton(
            context: context,
            icon: Icons.layers_rounded,
            tooltip:
                layerLabel ??
                context.pick(
                  'Switch Map Style (Street / Satellite / Dark)',
                  'ম্যাপের ধরন বদলান (রাস্তা / স্যাটেলাইট / ডার্ক)',
                ),
            onTap: onCycleLayer!,
          ),
          const SizedBox(height: 8),
        ],
        _buildButton(
          context: context,
          icon: isLocatingUser
              ? Icons.hourglass_top_rounded
              : Icons.my_location_rounded,
          tooltip: context.pick(
            'Recenter to My GPS Location',
            'আমার জায়গায় ফিরুন',
          ),
          onTap: onRecenter,
        ),
        const SizedBox(height: 8),
        _buildButton(
          context: context,
          icon: Icons.add,
          tooltip: context.pick('Zoom In', 'বড় করুন'),
          onTap: onZoomIn,
        ),
        const SizedBox(height: 8),
        _buildButton(
          context: context,
          icon: Icons.remove,
          tooltip: context.pick('Zoom Out', 'ছোট করুন'),
          onTap: onZoomOut,
        ),
      ],
    );
  }
}
