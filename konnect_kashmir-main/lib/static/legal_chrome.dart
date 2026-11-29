import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Space around the scrolling content of every legal page, so Terms, Privacy,
/// Refund, Grievance and Contact all start at the same distance from the bar.
const EdgeInsets kLegalPagePadding = EdgeInsets.fromLTRB(20, 12, 20, 32);

/// The top block of a legal page (its title is in the app bar): a "last
/// updated" pill, an optional line of text and an optional highlighted note.
class LegalHeader extends StatelessWidget {
  final String? updated;
  final String? subtitle;
  final String? note;
  final String? noteTitle;

  const LegalHeader({
    super.key,
    this.updated,
    this.subtitle,
    this.note,
    this.noteTitle,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (updated != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.event_note_outlined,
                    size: 14,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    updated!,
                    style: const TextStyle(
                      fontSize: AppText.caption,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          if (subtitle != null) ...[
            if (updated != null) const SizedBox(height: 12),
            Text(
              subtitle!,
              style: TextStyle(
                fontSize: AppText.body,
                height: 1.5,
                color: cs.onSurface.withValues(alpha: 0.65),
              ),
            ),
          ],
          if (note != null) ...[
            if (updated != null || subtitle != null) const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.22),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 20,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (noteTitle != null) ...[
                          Text(
                            noteTitle!,
                            style: TextStyle(
                              fontSize: AppText.body,
                              fontWeight: FontWeight.w700,
                              color: cs.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        Text(
                          note!,
                          style: TextStyle(
                            fontSize: AppText.secondary,
                            height: 1.5,
                            color: cs.onSurface.withValues(alpha: 0.78),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
