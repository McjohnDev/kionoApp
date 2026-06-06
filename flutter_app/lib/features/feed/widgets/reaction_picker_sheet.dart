import 'package:flutter/material.dart';

import '../faithlink_palette.dart';

class FeedReactionOption {
  const FeedReactionOption({
    required this.type,
    required this.label,
    required this.icon,
    required this.color,
  });

  final String type;
  final String label;
  final IconData icon;
  final Color color;
}

const kFaithReactions = [
  FeedReactionOption(type: 'amen', label: 'Amen', icon: Icons.volunteer_activism, color: FaithlinkPalette.greenLight),
  FeedReactionOption(type: 'praying', label: 'Pray', icon: Icons.wb_twilight, color: FaithlinkPalette.gold),
  FeedReactionOption(type: 'love', label: 'Love', icon: Icons.favorite, color: Color(0xFFE85D75)),
  FeedReactionOption(type: 'thankful', label: 'Thankful', icon: Icons.celebration, color: FaithlinkPalette.purple),
  FeedReactionOption(type: 'careful', label: 'Careful', icon: Icons.self_improvement, color: FaithlinkPalette.blue),
];

Future<String?> showReactionPicker(BuildContext context, {String? current}) async {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'React with faith',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: FaithlinkPalette.text),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final r in kFaithReactions)
                  _ReactionChip(
                    option: r,
                    selected: current == r.type,
                    onTap: () => Navigator.pop(ctx, r.type),
                  ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _ReactionChip extends StatelessWidget {
  const _ReactionChip({required this.option, required this.selected, required this.onTap});

  final FeedReactionOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 88,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? option.color.withValues(alpha: 0.12) : FaithlinkPalette.bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? option.color : FaithlinkPalette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(option.icon, color: option.color, size: 26),
            const SizedBox(height: 4),
            Text(
              option.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: FaithlinkPalette.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
