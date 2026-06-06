import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../faithlink_palette.dart';

/// Renders post/comment text with @mentions and #verse tags highlighted.
class FeedRichText extends StatelessWidget {
  const FeedRichText({
    super.key,
    required this.text,
    this.style,
    this.maxLines,
    this.overflow,
    this.onMentionTap,
    this.onVerseTap,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final void Function(String mention)? onMentionTap;
  final void Function(String verse)? onVerseTap;

  static final _pattern = RegExp(
    r'(@[A-Za-z][\w.]*)|(#[A-Za-z0-9]+(?::\d+(?:-\d+)?)?)|(\b[1-3]?\s?[A-Z][a-z]+(?:\s[A-Z][a-z]+)?\s+\d+:\d+(?:-\d+)?\b)',
  );

  @override
  Widget build(BuildContext context) {
    final base = style ?? const TextStyle(fontSize: 14, height: 1.45, color: FaithlinkPalette.text);
    final spans = <InlineSpan>[];
    var last = 0;

    for (final m in _pattern.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start), style: base));
      }
      final raw = m.group(0)!;
      if (raw.startsWith('@')) {
        spans.add(TextSpan(
          text: raw,
          style: base.copyWith(color: FaithlinkPalette.blue, fontWeight: FontWeight.w600),
          recognizer: onMentionTap != null
              ? (TapGestureRecognizer()..onTap = () => onMentionTap!(raw.substring(1)))
              : null,
        ));
      } else {
        spans.add(TextSpan(
          text: raw,
          style: base.copyWith(color: FaithlinkPalette.green, fontWeight: FontWeight.w600),
          recognizer: onVerseTap != null
              ? (TapGestureRecognizer()..onTap = () => onVerseTap!(raw))
              : null,
        ));
      }
      last = m.end;
    }

    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last), style: base));
    }

    if (spans.isEmpty) {
      return Text(text, style: base, maxLines: maxLines, overflow: overflow);
    }

    return Text.rich(
      TextSpan(children: spans),
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}

/// Hint shown above comment composers for @mention and #verse syntax.
class FeedComposerHints extends StatelessWidget {
  const FeedComposerHints({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(bottom: 6),
      child: Text(
        'Tip: @name to mention · #John3:16 or Psalm 23:1 for verses',
        style: TextStyle(fontSize: 11, color: FaithlinkPalette.text3),
      ),
    );
  }
}
