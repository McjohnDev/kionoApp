import "package:flutter/material.dart";

class ParentalControlsPlaceholderScreen extends StatelessWidget {
  const ParentalControlsPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(
        title: const Text("Parental Controls"),
        backgroundColor: primary,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.family_restroom, size: 72, color: primary.withValues(alpha: 0.7)),
              const SizedBox(height: 16),
              const Text(
                "Parental controls coming soon",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                "Tools for guardians of users aged 13–17: content filters, time limits, "
                "and approval workflows. Planned for a future release.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[700], height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
