import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../shared/empty_states/empty_data_view.dart';
import '../../../../shared/error_states/error_view.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/skavia_search_field.dart';
import '../../../navigation/data/repositories/dashboard_repository.dart';
import '../../data/repositories/booking_history_repository.dart';
import '../widgets/booking_summary_card.dart';
import 'booking_timeline_screen.dart';

typedef BookingPageLoader = Future<List<BookingSummary>> Function(
  BookingGroup group,
  int offset,
);

String bookingSlotText(BookingSummary booking) {
  final at = booking.scheduledAt;
  return at == null
      ? ''
      : Formatters.localizeDate(DateFormat('EEE, d MMM, h:mm a').format(at));
}

/// Every booking the person has made, or every job a specialist has taken.
class MyBookingsScreen extends StatefulWidget {
  final bool asWorker;

  /// Replaces the database in tests.
  final BookingPageLoader? loader;

  const MyBookingsScreen({super.key, this.asWorker = false, this.loader});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<BookingSummary>> _load(BookingGroup group, int offset) {
    final loader = widget.loader;
    if (loader != null) return loader(group, offset);
    final uid = currentAppUserId();
    if (uid == null) {
      throw UserFacingException(
        pickText(
          'Sign in to see your bookings.',
          'আপনার বুকিং দেখতে সাইন ইন করুন।',
        ),
      );
    }
    return const BookingHistoryRepository().fetchPage(
      userId: uid,
      group: group,
      asWorker: widget.asWorker,
      offset: offset,
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: BookingGroup.values.length,
      child: Scaffold(
        appBar: AppAppBar(
          title: widget.asWorker
              ? context.pick('My jobs', 'আমার কাজ')
              : context.pick('My bookings', 'আমার বুকিং'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: context.pick('Active', 'চলমান')),
              Tab(text: context.pick('Completed', 'সম্পন্ন')),
              Tab(text: context.pick('Cancelled', 'বাতিল')),
            ],
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: SkaviaSearchField(
                  controller: _searchController,
                  hintText: widget.asWorker
                      ? context.pick(
                          'Search by job or customer',
                          'কাজ বা গ্রাহকের নাম দিয়ে খুঁজুন',
                        )
                      : context.pick(
                          'Search by service or specialist',
                          'সার্ভিস বা বিশেষজ্ঞের নাম দিয়ে খুঁজুন',
                        ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    for (final group in BookingGroup.values)
                      _BookingList(
                        key: PageStorageKey(group),
                        group: group,
                        asWorker: widget.asWorker,
                        query: _query,
                        load: (offset) => _load(group, offset),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookingList extends StatefulWidget {
  final BookingGroup group;
  final bool asWorker;
  final String query;
  final Future<List<BookingSummary>> Function(int offset) load;

  const _BookingList({
    super.key,
    required this.group,
    required this.asWorker,
    required this.query,
    required this.load,
  });

  @override
  State<_BookingList> createState() => _BookingListState();
}

class _BookingListState extends State<_BookingList>
    with AutomaticKeepAliveClientMixin {
  List<BookingSummary> _items = const [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  bool _opening = false;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final page = await widget.load(0);
      if (!mounted) return;
      setState(() {
        _items = page;
        _hasMore = page.length == BookingHistoryRepository.pageSize;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = userErrorText(e);
        _loading = false;
      });
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _error = null;
    });
    _refresh();
  }

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);
    try {
      final page = await widget.load(_items.length);
      if (!mounted) return;
      final known = _items.map((b) => b.id).toSet();
      setState(() {
        _items = [..._items, ...page.where((b) => !known.contains(b.id))];
        _hasMore = page.length == BookingHistoryRepository.pageSize;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userErrorText(e))));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _open(BookingSummary booking) async {
    if (_opening) return;
    _opening = true;
    try {
      if (widget.asWorker) {
        await _openAsWorker(booking);
      } else {
        await _openAsCustomer(booking);
      }
    } finally {
      _opening = false;
    }
    if (mounted) await _refresh();
  }

  Future<void> _openAsCustomer(BookingSummary booking) async {
    final phone = widget.group == BookingGroup.active
        ? await DashboardRepository().getBookingContactPhone(
            booking.id,
            otherPartyId: booking.otherPartyId,
          )
        : null;
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BookingTimelineScreen(
          requestId: booking.id,
          jobTitle: booking.title,
          workerName: booking.otherPartyName,
          tradeTitle: booking.tradeTitle,
          scheduledSlot: bookingSlotText(booking),
          totalPrice: booking.agreedPrice,
          jobOtp: '',
          address: booking.location,
          workerPhone: phone,
          workerProfileId: booking.workerProfileId,
        ),
      ),
    );
  }

  Future<void> _openAsWorker(BookingSummary booking) async {
    switch (booking.status) {
      case 'Requested' || 'AwaitingPayment':
        await Navigator.pushNamed(context, AppRoutes.incomingRequests);
      case 'Accepted' || 'In Progress':
        final phone = await DashboardRepository().getBookingContactPhone(
          booking.id,
          otherPartyId: booking.otherPartyId,
        );
        if (!mounted) return;
        await Navigator.pushNamed(
          context,
          AppRoutes.activeJob,
          arguments: {
            'requestId': booking.id,
            'clientId': booking.otherPartyId,
            'clientName': booking.otherPartyName,
            'jobTitle': booking.title,
            'location': booking.location,
            'agreedPrice': booking.agreedPrice,
            'expectedOtp': '',
            'scheduledTime': bookingSlotText(booking),
            'serviceNotes': booking.notes,
            'clientPhone': phone,
            'initialStatus': booking.status,
          },
        );
      default:
        await _showJobDetails(booking);
    }
  }

  Future<void> _showJobDetails(BookingSummary booking) {
    final slot = bookingSlotText(booking);
    final rows = <(String, String)>[
      (context.pick('Status', 'অবস্থা'), context.statusLabel(booking.status)),
      (
        context.pick('Customer', 'গ্রাহক'),
        context.localized(booking.otherPartyName),
      ),
      if (slot.isNotEmpty) (context.pick('Scheduled for', 'কাজের সময়'), slot),
      if (booking.location.isNotEmpty)
        (context.pick('Address', 'ঠিকানা'), booking.location),
      if (booking.agreedPrice > 0)
        (
          context.pick('Agreed price', 'চূড়ান্ত দাম'),
          Formatters.formatCurrency(booking.agreedPrice),
        ),
      if (booking.notes.isNotEmpty)
        (context.pick('Notes', 'নোট'), booking.notes),
      (context.pick('Booking ID', 'বুকিং আইডি'), booking.id),
    ];
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                booking.title.isEmpty
                    ? sheetContext.pick('Booking', 'বুকিং')
                    : booking.title,
                style: sheetContext.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              for (final (label, value) in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: sheetContext.textTheme.labelMedium?.copyWith(
                          color: sheetContext.skavia.secondaryText,
                        ),
                      ),
                      SelectableText(
                        value,
                        style: sheetContext.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  Navigator.pushNamed(
                    context,
                    AppRoutes.submitComplaint,
                    arguments: {'serviceRequestId': booking.id},
                  );
                },
                icon: const Icon(Icons.report_problem_outlined, size: 18),
                label: Text(
                  sheetContext.pick('Report a problem', 'সমস্যা জানান'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _bookAgain(BookingSummary booking) {
    Navigator.pushNamed(
      context,
      AppRoutes.bookingConfirmation,
      arguments: {
        'workerProfileId': booking.workerProfileId,
        'workerName': booking.otherPartyName,
        'tradeTitle': booking.tradeTitle,
        'hourlyRate': booking.hourlyRate,
        'jobTitle': booking.title,
        if (booking.location.isNotEmpty) 'location': booking.location,
      },
    );
  }

  void _review(BookingSummary booking) {
    Navigator.pushNamed(
      context,
      AppRoutes.submitReview,
      arguments: {
        'workerProfileId': booking.workerProfileId,
        'workerName': booking.otherPartyName,
        'workerAvatar': booking.otherPartyAvatar,
        'serviceRequestId': booking.id,
      },
    );
  }

  Widget _empty() {
    if (widget.query.trim().isNotEmpty && _items.isNotEmpty) {
      return EmptyDataView(
        icon: Icons.search_off_rounded,
        isFiltered: true,
        title: context.pick('No match found', 'কিছু পাওয়া যায়নি'),
        message: _hasMore
            ? context.pick(
                'Not found in the bookings loaded so far. Load older ones to keep looking.',
                'এ পর্যন্ত আনা বুকিংয়ে পাওয়া যায়নি। আরও খুঁজতে পুরোনোগুলো আনুন।',
              )
            : context.pick(
                'Try another name or service.',
                'অন্য নাম বা সার্ভিস লিখে দেখুন।',
              ),
        actionText: _hasMore
            ? context.pick('Load older', 'পুরোনোগুলো আনুন')
            : null,
        onAction: _hasMore && !_loadingMore ? _loadMore : null,
      );
    }
    final (title, message) = switch (widget.group) {
      BookingGroup.active when widget.asWorker => (
        context.pick('No active jobs', 'চলমান কোনো কাজ নেই'),
        context.pick(
          'Jobs you accept will appear here.',
          'আপনি কাজ গ্রহণ করলে এখানে দেখা যাবে।',
        ),
      ),
      BookingGroup.active => (
        context.pick('No active bookings', 'চলমান কোনো বুকিং নেই'),
        context.pick(
          'Book a service and follow it here until it is done.',
          'সার্ভিস বুক করলে শেষ হওয়া পর্যন্ত এখানে দেখতে পারবেন।',
        ),
      ),
      BookingGroup.completed => (
        context.pick('Nothing completed yet', 'এখনও কিছু সম্পন্ন হয়নি'),
        context.pick(
          'Finished work is kept here.',
          'শেষ হওয়া কাজ এখানে থাকবে।',
        ),
      ),
      BookingGroup.cancelled => (
        context.pick('Nothing cancelled', 'কোনো বাতিল নেই'),
        context.pick(
          'Cancelled and declined bookings are kept here.',
          'বাতিল বা ফিরিয়ে দেওয়া বুকিং এখানে থাকবে।',
        ),
      ),
    };
    final showAction = widget.group == BookingGroup.active;
    return EmptyDataView(
      icon: Icons.event_note_outlined,
      title: title,
      message: message,
      actionText: !showAction
          ? null
          : widget.asWorker
          ? context.pick('See job requests', 'কাজের অনুরোধ দেখুন')
          : context.pick('Browse services', 'সার্ভিস দেখুন'),
      onAction: !showAction
          ? null
          : () => Navigator.pushNamed(
              context,
              widget.asWorker
                  ? AppRoutes.incomingRequests
                  : AppRoutes.categoryCatalog,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null && _items.isEmpty) {
      return ErrorView(
        title: context.pick('Could not load bookings', 'বুকিং লোড করা যায়নি'),
        message: _error!,
        onRetry: _retry,
      );
    }
    final visible = _items.where((b) => b.matches(widget.query)).toList();
    if (visible.isEmpty) {
      return RefreshIndicator(onRefresh: _refresh, child: _empty());
    }
    final canRebook = !widget.asWorker && widget.group != BookingGroup.active;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        itemCount: visible.length + (_hasMore ? 1 : 0),
        separatorBuilder: (_, _) =>
            const SizedBox(height: AppDimensions.space12),
        itemBuilder: (context, index) {
          if (index == visible.length) {
            return Center(
              child: TextButton(
                onPressed: _loadingMore ? null : _loadMore,
                child: Text(
                  _loadingMore
                      ? context.pick('Loading...', 'আনা হচ্ছে...')
                      : context.pick('Load older', 'পুরোনোগুলো আনুন'),
                ),
              ),
            );
          }
          final booking = visible[index];
          return BookingSummaryCard(
            booking: booking,
            slotText: bookingSlotText(booking),
            onOpen: () => _open(booking),
            onBookAgain: canRebook && booking.workerProfileId != null
                ? () => _bookAgain(booking)
                : null,
            onReview: !widget.asWorker && widget.group == BookingGroup.completed
                ? () => _review(booking)
                : null,
          );
        },
      ),
    );
  }
}
