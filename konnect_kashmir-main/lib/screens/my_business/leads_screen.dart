import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/error_retry.dart';

enum LeadFilter { all, notOpened, opened }

/// One business's leads as they stand now.
typedef LeadListNow = ({
  List<dynamic> leads,
  bool Function(dynamic lead) isOpened,
  bool loading,
  bool failed,
  String? error,
});

/// Every lead of one business: three filters in one bar, then a slim card for
/// each lead.
///
/// It keeps no leads of its own: My Business holds them and opens contacts (so
/// credits are charged in one place only), and this screen redraws when they
/// change.
class LeadsScreen extends StatefulWidget {
  final String businessName;
  final LeadFilter filter;

  /// Fires whenever what [now] answers may have changed.
  final Listenable changes;
  final LeadListNow Function() now;
  final Widget Function(dynamic lead) card;
  final Future<void> Function() onRefresh;

  const LeadsScreen({
    super.key,
    required this.businessName,
    required this.changes,
    required this.now,
    required this.card,
    required this.onRefresh,
    this.filter = LeadFilter.all,
  });

  @override
  State<LeadsScreen> createState() => _LeadsScreenState();
}

class _LeadsScreenState extends State<LeadsScreen> {
  late LeadFilter _filter = widget.filter;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.leads),
          Text(widget.businessName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: AppText.caption,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.7))),
        ]),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListenableBuilder(
            listenable: widget.changes,
            builder: (context, _) => _body(context, widget.now()),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, LeadListNow now) {
    final l = context.l10n;
    final cs = Theme.of(context).colorScheme;
    final opened = [for (final x in now.leads) if (now.isOpened(x)) x];
    final notOpened = [for (final x in now.leads) if (!now.isOpened(x)) x];
    final shown = switch (_filter) {
      LeadFilter.all => now.leads,
      LeadFilter.notOpened => notOpened,
      LeadFilter.opened => opened,
    };
    final known = !now.loading && !now.failed;
    String counted(String label, int count) =>
        known ? '$label ($count)' : label;

    return RefreshIndicator(
      color: context.brand,
      onRefresh: widget.onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
            16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          _FilterBar(
            selected: _filter,
            onSelect: (f) => setState(() => _filter = f),
            labels: {
              LeadFilter.all: counted(l.categoryAll, now.leads.length),
              LeadFilter.notOpened: counted(l.bizNotOpened, notOpened.length),
              LeadFilter.opened: counted(l.bizOpened, opened.length),
            },
          ),
          const SizedBox(height: 12),
          if (now.loading)
            for (var i = 0; i < 4; i++) ...const [
              Skeleton(height: 76, radius: AppRadius.lg),
              SizedBox(height: 10),
            ]
          else if (now.failed)
            ErrorRetry.fromError(
              now.error,
              title: ErrorRetry.isOfflineError(now.error)
                  ? null
                  : l.bizLeadsFailed,
              onRetry: widget.onRefresh,
            )
          else if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Column(children: [
                Icon(Icons.people_outline_rounded,
                    size: 40, color: cs.onSurface.withValues(alpha: 0.5)),
                const SizedBox(height: 10),
                Text(now.leads.isEmpty ? l.noLeadsYet : l.bizNoneHere,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: AppText.body, fontWeight: FontWeight.w700)),
                if (now.leads.isEmpty) ...[
                  const SizedBox(height: 4),
                  Text(l.noLeadsHint,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: AppText.secondary,
                          color: cs.onSurface.withValues(alpha: 0.7))),
                ],
              ]),
            )
          else ...[
            if (shown.any((x) => !now.isOpened(x))) ...[
              Text(l.revealCostsCredit,
                  style: TextStyle(
                      fontSize: AppText.caption,
                      color: cs.onSurface.withValues(alpha: 0.7))),
              const SizedBox(height: 10),
            ],
            for (final lead in shown) ...[
              widget.card(lead),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }
}

/// The three filters as one bar of equal parts, the chosen one filled.
class _FilterBar extends StatelessWidget {
  final LeadFilter selected;
  final ValueChanged<LeadFilter> onSelect;
  final Map<LeadFilter, String> labels;

  const _FilterBar({
    required this.selected,
    required this.onSelect,
    required this.labels,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.solid(cs),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cs.onSurface.withValues(alpha: 0.10)),
      ),
      child: Row(children: [
        for (final entry in labels.entries)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Semantics(
                button: true,
                selected: entry.key == selected,
                child: Material(
                  color: entry.key == selected
                      ? AppColors.primary
                      : cs.onSurface.withValues(alpha: 0.06),
                  shape: const StadiumBorder(),
                  child: InkWell(
                    key: ValueKey('leads-filter-${entry.key.name}'),
                    customBorder: const StadiumBorder(),
                    onTap: () => onSelect(entry.key),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 42),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 8),
                        child: Center(
                          // A long label is drawn a little smaller, not cut.
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(entry.value,
                                maxLines: 1,
                                style: TextStyle(
                                    fontSize: AppText.secondary,
                                    fontWeight: FontWeight.w700,
                                    color: entry.key == selected
                                        ? Colors.white
                                        : cs.onSurface)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
