// What the My Business dashboard says, worked out from what the server sent.
// Nothing is filled in: where the data does not say, the figure is left out.

/// When the lead happened, or null when the list does not say.
DateTime? leadDate(dynamic lead) =>
    DateTime.tryParse(lead['created_at']?.toString() ?? '');

/// The counts over one business's leads.
class LeadCounts {
  final int total;

  /// Leads of the last seven days; null when any lead has no date, because the
  /// number could not then be trusted.
  final int? recent;

  /// Leads whose contact has not been opened yet.
  final int notOpened;

  const LeadCounts({
    required this.total,
    required this.recent,
    required this.notOpened,
  });

  factory LeadCounts.of(
    List<dynamic> leads, {
    required bool Function(dynamic lead) isOpened,
    DateTime? now,
  }) {
    final since = (now ?? DateTime.now()).subtract(const Duration(days: 7));
    var recent = 0;
    var allDated = true;
    var notOpened = 0;
    for (final lead in leads) {
      final date = leadDate(lead);
      if (date == null) {
        allDated = false;
      } else if (date.isAfter(since)) {
        recent++;
      }
      if (!isOpened(lead)) notOpened++;
    }
    return LeadCounts(
      total: leads.length,
      recent: allDated ? recent : null,
      notOpened: notOpened,
    );
  }
}

/// Newest first, when every lead has a date; otherwise the server's own order
/// (and [dated] is false, so the list is not called the "latest").
({List<dynamic> leads, bool dated}) newestFirst(List<dynamic> leads) {
  if (leads.any((l) => leadDate(l) == null)) {
    return (leads: leads, dated: false);
  }
  final sorted = [...leads]
    ..sort((a, b) => leadDate(b)!.compareTo(leadDate(a)!));
  return (leads: sorted, dated: true);
}
