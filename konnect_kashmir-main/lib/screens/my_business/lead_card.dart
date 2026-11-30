import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';

/// One lead as a slim row: who, when, and on the right what can be done. Until
/// the contact is opened that is "Get Lead"; afterwards the number is shown,
/// with Call and WhatsApp. The dashboard and the full list share it.
class LeadCard extends StatelessWidget {
  final String name;

  /// "2 hours ago"; null when the lead has no date.
  final String? time;

  /// From the last day: its time is drawn in the app's colour.
  final bool fresh;

  /// The number as shown; null while the contact is not open.
  final String? phone;

  /// The contact is being opened.
  final bool busy;

  /// The full list's cards: a little more room than on the dashboard.
  final bool roomy;
  final VoidCallback onGetLead;
  final VoidCallback onCall;
  final VoidCallback onWhatsApp;

  const LeadCard({
    super.key,
    required this.name,
    required this.time,
    this.fresh = false,
    required this.phone,
    this.busy = false,
    this.roomy = false,
    required this.onGetLead,
    required this.onCall,
    required this.onWhatsApp,
  });

  static const Color _whatsAppGreen = Color(0xFF25D366);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: roomy
          ? const EdgeInsets.fromLTRB(14, 15, 12, 15)
          : const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.solid(cs),
        borderRadius:
            BorderRadius.circular(roomy ? AppRadius.lg : AppRadius.md),
        border: Border.all(color: cs.onSurface.withValues(alpha: 0.10)),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          // Where the button would leave the name too little room (a narrow
          // card, large text, a longer language), it goes underneath.
          final avatarAndGaps = _avatarRadius * 2 + 12 + 8;
          final forName = box.maxWidth - avatarAndGaps - _actionWidth(context);
          final tight = forName < 112;
          final action = _smallAction(context);
          if (!tight) {
            return Row(children: [
              _avatar(context),
              const SizedBox(width: 12),
              Expanded(child: _who(context)),
              const SizedBox(width: 8),
              action,
            ]);
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              _avatar(context),
              const SizedBox(width: 12),
              Expanded(child: _who(context)),
            ]),
            const SizedBox(height: 8),
            Align(alignment: Alignment.centerRight, child: action),
          ]);
        },
      ),
    );
  }

  /// How wide the small action will be, in this language and text size.
  double _actionWidth(BuildContext context) {
    if (phone != null) return 96; // Call and WhatsApp
    final label = TextPainter(
      text: TextSpan(
        text: context.l10n.getLead,
        // The button's own text style, so what is measured is what is drawn.
        style: AppButtons.compact(AppButtons.primary)
            .textStyle
            ?.resolve(const <WidgetState>{}),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = label.width;
    label.dispose();
    return width + 56; // its icon, gap and padding
  }

  double get _avatarRadius => roomy ? 23 : 20;

  Widget _avatar(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return CircleAvatar(
      radius: _avatarRadius,
      backgroundColor: context.brand.withValues(alpha: 0.12),
      child: Text(initial,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
              color: context.brand,
              fontSize: AppText.heading,
              fontWeight: FontWeight.w800)),
    );
  }

  Widget _who(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final timeColor =
        fresh ? context.brand : cs.onSurface.withValues(alpha: 0.7);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // A long name takes more lines rather than being cut off.
        Text(name,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: cs.onSurface,
                fontSize: AppText.body,
                height: 1.25,
                fontWeight: FontWeight.w700)),
        if (time != null) ...[
          const SizedBox(height: 2),
          Row(children: [
            Icon(Icons.access_time_rounded, size: 13, color: timeColor),
            const SizedBox(width: 4),
            Flexible(
              child: Text(time!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: AppText.secondary,
                      fontWeight: fresh ? FontWeight.w600 : FontWeight.w400,
                      color: timeColor)),
            ),
          ]),
        ],
        if (phone != null) ...[
          const SizedBox(height: 4),
          InkWell(
            onTap: onCall,
            // A number is never cut off: it is drawn smaller if it must be.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(phone!,
                  maxLines: 1,
                  style: TextStyle(
                      color: cs.onSurface,
                      fontSize: AppText.body,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4)),
            ),
          ),
        ],
      ],
    );
  }

  Widget _spinner(Color color) => SizedBox(
        width: 16,
        height: 16,
        child: CircularProgressIndicator(strokeWidth: 2, color: color),
      );

  Widget _smallAction(BuildContext context) {
    if (phone != null) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          onPressed: onCall,
          tooltip: context.l10n.call,
          icon: Icon(Icons.call_rounded,
              color: context.brand, size: 22),
        ),
        IconButton(
          onPressed: onWhatsApp,
          tooltip: context.l10n.chatOnWhatsapp,
          icon: const FaIcon(FontAwesomeIcons.whatsapp,
              color: _whatsAppGreen, size: 25),
        ),
      ]);
    }
    return ElevatedButton.icon(
      onPressed: busy ? null : onGetLead,
      style: AppButtons.compact(AppButtons.primary),
      icon: busy
          ? _spinner(Colors.white)
          : const Icon(Icons.lock_open_rounded, size: 17),
      label: Text(context.l10n.getLead),
    );
  }
}
