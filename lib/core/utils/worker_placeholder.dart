/// NID submission creates an empty worker profile titled "Citizen Member" to
/// hang the review on. Its owner is a customer, not a specialist.
bool isPlaceholderWorker(Map<String, dynamic> row) =>
    row['title'] == 'Citizen Member' &&
    (num.tryParse('${row['expected_rate'] ?? 0}') ?? 0) == 0 &&
    row['category_id'] == null;

/// The same rule as a PostgREST `or` filter that keeps real specialists.
const String realSpecialistFilter =
    'title.neq."Citizen Member",expected_rate.gt.0,category_id.not.is.null';

/// Whether this `worker_profiles` row puts its owner in the Specialist role.
/// The row auto-created at sign-in ("Skilled Technician") counts only once it
/// is verified.
bool enrolsAsWorker(Map<String, dynamic> row) {
  if (isPlaceholderWorker(row)) return false;
  final title = row['title']?.toString().trim() ?? '';
  return row['verification_status'] == 'Verified' ||
      (title.isNotEmpty && title != 'Skilled Technician');
}
