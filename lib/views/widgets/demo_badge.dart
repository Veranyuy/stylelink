import 'package:flutter/material.dart';

import '../../services/mock_data.dart';

/// Amber "DEMO" pill shown in every demo shell so a fixtures build can never be
/// mistaken for the live app. Renders nothing in normal builds.
class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key});

  @override
  Widget build(BuildContext context) {
    if (!MockData.enabled) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFFFE8A3),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0x55B26A00)),
        ),
        child: const Text(
          'DEMO',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: Color(0xFF8A5A00),
          ),
        ),
      ),
    );
  }
}
