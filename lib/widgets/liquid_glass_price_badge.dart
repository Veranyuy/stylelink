import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// Frosted "liquid glass" price pill laid over a showcase image.
///
/// Backdrop blur + a translucent white gradient keep the price legible on any
/// photo without hiding the look underneath it.
class LiquidGlassPriceBadge extends StatelessWidget {
  const LiquidGlassPriceBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(999);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: Colors.white.withValues(alpha: .65),
                width: 1.1,
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: .38),
                  Colors.white.withValues(alpha: .16),
                ],
              ),
            ),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w900,
                color: Color(0xFF1A1620),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
