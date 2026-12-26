import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../data/datasources/booking_schedule_datasource.dart';

String _timeText(DateTime time) =>
    Formatters.localizeDate(DateFormat('EEE, d MMM, h:mm a').format(time));

/// Shows when a booking takes place and lets either side ask to move it.
class BookingScheduleCard extends StatefulWidget {
  final String bookingId;
  final BookingScheduleDataSource dataSource;
  final ValueChanged<String>? onTimeText;

  const BookingScheduleCard({
    super.key,
    required this.bookingId,
    this.dataSource = const BookingScheduleDataSource(),
    this.onTimeText,
  });

  @override
  State<BookingScheduleCard> createState() => _BookingScheduleCardState();
}

class _BookingScheduleCardState extends State<BookingScheduleCard> {
  BookingSchedule? _schedule;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final schedule = await widget.dataSource.fetch(widget.bookingId);
      if (!mounted || schedule == null) return;
      setState(() => _schedule = schedule);
      final at = schedule.scheduledAt;
      if (at != null) widget.onTimeText?.call(_timeText(at));
    } catch (_) {
      // The rest of the booking stays usable without this card.
    }
  }

  Future<void> _run(Future<String> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    String message;
    try {
      message = await action();
    } catch (e) {
      message = userErrorText(e);
    }
    await _load();
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _change() async {
    final now = DateTime.now();
    final current = _schedule?.scheduledAt;
    final start = current != null && current.isAfter(now)
        ? current
        : now.add(const Duration(days: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 89)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(start),
    );
    if (time == null || !mounted) return;
    final chosen = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    await _run(() async {
      final applied = await widget.dataSource.propose(widget.bookingId, chosen);
      return applied
          ? pickText('The time was changed.', 'সময় বদলানো হয়েছে।')
          : pickText(
              'Sent. The time changes once the other person accepts.',
              'পাঠানো হয়েছে। অন্যজন রাজি হলে সময় বদলাবে।',
            );
    });
  }

  Future<void> _respond(String id, String action, String done) =>
      _run(() async {
        await widget.dataSource.respond(id, action);
        return done;
      });

  Widget _pending(BuildContext context, RescheduleProposal proposal) {
    final time = _timeText(proposal.proposedAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          proposal.isMine
              ? context.pick('You proposed $time', 'আপনি চেয়েছেন: $time')
              : context.pick(
                  'New time proposed: $time',
                  'নতুন সময় চাওয়া হয়েছে: $time',
                ),
          style: context.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        if (proposal.isMine)
          Text(
            context.pick('Waiting for an answer.', 'উত্তরের অপেক্ষায়।'),
            style: context.textTheme.bodySmall?.copyWith(
              color: context.skavia.secondaryText,
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: proposal.isMine
              ? [
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _respond(
                            proposal.id,
                            'withdraw',
                            pickText(
                              'Your proposal was withdrawn.',
                              'আপনার প্রস্তাব ফিরিয়ে নেওয়া হয়েছে।',
                            ),
                          ),
                    child: Text(context.pick('Withdraw', 'ফিরিয়ে নিন')),
                  ),
                ]
              : [
                  FilledButton(
                    onPressed: _busy
                        ? null
                        : () => _respond(
                            proposal.id,
                            'accept',
                            pickText(
                              'The time was changed.',
                              'সময় বদলানো হয়েছে।',
                            ),
                          ),
                    child: Text(context.pick('Accept', 'রাজি আছি')),
                  ),
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _respond(
                            proposal.id,
                            'decline',
                            pickText(
                              'The earlier time stays.',
                              'আগের সময়ই থাকল।',
                            ),
                          ),
                    child: Text(context.pick('Decline', 'রাজি নই')),
                  ),
                ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final schedule = _schedule;
    if (schedule == null) return const SizedBox.shrink();
    final tokens = context.skavia;
    final pending = schedule.canChange ? schedule.pending : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 20, color: tokens.brandAccent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  schedule.scheduledAt == null
                      ? context.pick('No time set yet', 'সময় ঠিক হয়নি')
                      : _timeText(schedule.scheduledAt!),
                  style: context.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (pending != null) ...[
            const Divider(height: 24),
            _pending(context, pending),
          ] else if (schedule.canChange)
            TextButton(
              onPressed: _busy ? null : _change,
              child: Text(context.pick('Change time', 'সময় বদলান')),
            ),
        ],
      ),
    );
  }
}
