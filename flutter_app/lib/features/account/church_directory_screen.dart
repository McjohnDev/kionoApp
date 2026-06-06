import "package:flutter/material.dart";

class ChurchDirectoryPlaceholderScreen extends StatelessWidget {
  const ChurchDirectoryPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(
        title: const Text("Church Directory"),
        backgroundColor: primary,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.church, size: 72, color: primary.withValues(alpha: 0.7)),
              const SizedBox(height: 16),
              const Text(
                "Church directory coming soon",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                "Browse local churches, service times, and connect with your community. "
                "This feature is planned for a future release.",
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
