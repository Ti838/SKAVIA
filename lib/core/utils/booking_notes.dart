/// A direct booking keeps the address and the customer's note together in
/// `service_notes`, as `Addr:<address> | Notes:<note>`. Any other text is a note.
({String address, String notes}) splitBookingNotes(Object? raw) {
  final text = raw?.toString().trim() ?? '';
  if (!text.startsWith('Addr:')) return (address: '', notes: text);
  final body = text.substring('Addr:'.length);
  const marker = ' | Notes:';
  final split = body.indexOf(marker);
  if (split < 0) return (address: body.trim(), notes: '');
  return (
    address: body.substring(0, split).trim(),
    notes: body.substring(split + marker.length).trim(),
  );
}
