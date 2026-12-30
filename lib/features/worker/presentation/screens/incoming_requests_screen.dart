import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../shared/empty_states/empty_data_view.dart';
import '../../../../shared/error_states/error_view.dart';
import '../../../customer/presentation/screens/live_job_feed_screen.dart';
import '../../data/datasources/worker_remote_datasource.dart';
import '../widgets/cancel_job_dialog.dart';
import '../widgets/incoming_request_card.dart';
import '../widgets/incoming_requests_segment_header.dart';
import '../../../chat/data/datasources/chat_remote_datasource.dart';
import '../../../chat/presentation/screens/chat_room_screen.dart';
import 'active_job_screen.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/booking_notes.dart';

/// Screen for Workers to review, accept, or reject incoming live service requests.
/// Aligned with SKAVIA SRS Section 3.1.H (FR-H02) and table `service_requests`.
class IncomingRequestsScreen extends StatefulWidget {
  final bool isTab;

  const IncomingRequestsScreen({super.key, this.isTab = false});

  @override
  State<IncomingRequestsScreen> createState() => _IncomingRequestsScreenState();
}

class _IncomingRequestsScreenState extends State<IncomingRequestsScreen> {
  bool _isLoading = false;
  bool _hasError = false;
  int _selectedSegment = 0; // 0: Direct Requests, 1: Open Jobs Feed
  List<Map<String, dynamic>> _requests = [];

  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _fetchIncomingRequests();
  }

  @override
  void dispose() {
    final channel = _channel;
    if (channel != null) tryGetSupabaseClient()?.removeChannel(channel);
    super.dispose();
  }

  /// Keeps the list current while the screen is open.
  void _subscribe(SupabaseClient client, String workerProfileId) {
    if (_channel != null || !mounted) return;
    _channel = client
        .channel('incoming_requests_$workerProfileId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'service_requests',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'worker_profile_id',
            value: workerProfileId,
          ),
          callback: (_) {
            if (mounted) _fetchIncomingRequests(silent: true);
          },
        )
        .subscribe();
  }

  Future<void> _fetchIncomingRequests({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _hasError = false;
      });
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      final client = tryGetSupabaseClient();
      if (user == null || client == null) {
        if (mounted) {
          setState(() {
            _requests = [];
            _isLoading = false;
          });
        }
        return;
      }

      final wpRow = await client
          .from('worker_profiles')
          .select('worker_profile_id')
          .eq('user_id', user.uid)
          .maybeSingle();
      final workerProfileId = wpRow?['worker_profile_id']?.toString();
      if (workerProfileId == null || workerProfileId.isEmpty) {
        _requests = [];
        return;
      }

      _subscribe(client, workerProfileId);

      final res = await client
          .from('service_requests')
          .select(
            'service_request_id, client_id, branch_id, status, negotiation_status, estimated_price, scheduled_at, agreed_price, '
            'service_notes, created_at, '
            'requirements(title, location), '
            'users!service_requests_client_id_fkey(full_name)',
          )
          .inFilter('status', ['Requested', 'AwaitingPayment'])
          .eq('worker_profile_id', workerProfileId)
          .order('created_at', ascending: false)
          .limit(20);

      _requests = res.map<Map<String, dynamic>>((row) {
        final map = Map<String, dynamic>.from(row);
        final req = map['requirements'] as Map<String, dynamic>?;
        final clientUser = map['users'] as Map<String, dynamic>?;
        map['job_title'] =
            req?['title']?.toString() ??
            pickText('Service Request', 'সার্ভিস অনুরোধ');
        final booked = splitBookingNotes(map['service_notes']);
        map['service_notes'] = booked.notes;
        map['location'] =
            req?['location']?.toString() ??
            (booked.address.isNotEmpty ? booked.address : null) ??
            pickText('Location not provided', 'ঠিকানা দেওয়া হয়নি');
        map['client_name'] =
            clientUser?['full_name']?.toString() ??
            pickText('Client', 'গ্রাহক');
        return map;
      }).toList();
    } catch (e) {
      debugPrint('Error fetching requests: $e');
      // A background refresh that fails keeps the list already on screen.
      if (!silent) {
        _requests = [];
        _hasError = true;
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openRequestChat(Map<String, dynamic> request) async {
    final user = FirebaseAuth.instance.currentUser;
    final reqId = request['service_request_id']?.toString() ?? '';
    final clientId = request['client_id']?.toString() ?? '';
    final clientName = request['client_name']?.toString() ?? 'Client';
    if (user == null || clientId.isEmpty || !UuidUtil.isValidUuid(reqId)) {
      return;
    }
    try {
      final conv = await ChatRemoteDataSource().getOrCreateConversation(
        currentUserId: user.uid,
        otherUserId: clientId,
        serviceRequestId: reqId,
      );
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            conversationId: conv.conversationId,
            otherParticipantName: clientName,
            otherParticipantId: clientId,
            serviceRequestId: reqId,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Could not open booking chat. ${userErrorText(e)}',
              'বুকিং চ্যাট খোলা যায়নি। ${userErrorText(e)}',
            ),
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _acceptRequest(Map<String, dynamic> request) async {
    final reqId = request['service_request_id']?.toString() ?? '';
    if (UuidUtil.isValidUuid(reqId)) {
      final res = await WorkerRemoteDataSource().transitionBookingStatus(
        serviceRequestId: reqId,
        newStatus: 'Accepted',
      );
      if (!mounted) return;
      if (res['success'] != true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              localizedOrNull(res['error']) ??
                  pickText(
                    'Unable to accept booking.',
                    'বুকিং গ্রহণ করা যায়নি।',
                  ),
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }
    }

    if (!mounted) return;
    setState(() {
      _requests.removeWhere(
        (r) => r['service_request_id'] == request['service_request_id'],
      );
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          pickText(
            'Accepted job: ${request['job_title'] ?? 'Service Request'}',
            'কাজ গ্রহণ করেছেন: ${request['job_title'] ?? 'Service Request'}',
          ),
        ),
        backgroundColor: AppColors.success,
      ),
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ActiveJobScreen(
          requestId: reqId,
          clientId: request['client_id']?.toString(),
          clientName: request['client_name']?.toString() ?? 'Client',
          jobTitle: request['job_title']?.toString() ?? 'Service Job',
          location: request['location']?.toString() ?? '',
          agreedPrice: (request['agreed_price'] as num?)?.toDouble() ?? 0.0,
          expectedOtp: '',
          scheduledTime: request['scheduled_at']?.toString() ?? '',
          serviceNotes: request['service_notes']?.toString() ?? '',
        ),
      ),
    );
  }

  Future<void> _cancelRequest(Map<String, dynamic> request) async {
    final reqId = request['service_request_id']?.toString() ?? '';
    if (!await confirmAndCancelJob(context, reqId)) return;
    if (mounted) await _fetchIncomingRequests(silent: true);
  }

  Future<void> _declineRequest(Map<String, dynamic> request) async {
    final reqId = request['service_request_id']?.toString() ?? '';
    if (UuidUtil.isValidUuid(reqId)) {
      final res = await WorkerRemoteDataSource().transitionBookingStatus(
        serviceRequestId: reqId,
        newStatus: 'Rejected',
        reason: 'Declined by specialist',
      );
      if (!mounted) return;
      if (res['success'] != true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              localizedOrNull(res['error']) ??
                  pickText(
                    'Unable to decline booking.',
                    'বুকিং ফিরিয়ে দেওয়া যায়নি।',
                  ),
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }
    }

    if (!mounted) return;
    setState(() {
      _requests.removeWhere(
        (r) => r['service_request_id'] == request['service_request_id'],
      );
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          pickText(
            'Request declined. Dispatched to next available specialist in pool.',
            'অনুরোধ ফিরিয়ে দেওয়া হয়েছে। এটি অন্য বিশেষজ্ঞের কাছে যাবে।',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;

    return Scaffold(
      backgroundColor: tokens.canvasBg,
      appBar: AppBar(
        primary: !widget.isTab,
        toolbarHeight: widget.isTab ? 48 : null,
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        centerTitle: false,
        leading: widget.isTab
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                onPressed: () => Navigator.of(context).pop(),
              ),
        title: Text(
          context.pick('Incoming Job Requests', 'নতুন কাজের অনুরোধ'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverToBoxAdapter(
            child: IncomingRequestsSegmentHeader(
              selectedSegment: _selectedSegment,
              directCount: _requests.length,
              onSegmentChanged: (seg) => setState(() => _selectedSegment = seg),
            ),
          ),
        ],
        body: _selectedSegment == 1
            ? const ClipRRect(
                borderRadius: AppDimensions.roundedSheetTop,
                child: LiveJobFeedScreen(isTab: true),
              )
            : Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: tokens.sheetBg,
                  borderRadius: AppDimensions.roundedSheetTop,
                ),
                child: _isLoading
                    ? Center(
                        child: CircularProgressIndicator(
                          color: tokens.brandAccent,
                        ),
                      )
                    : _hasError
                    ? ErrorView(
                        title: context.pick(
                          'Could Not Load Requests',
                          'অনুরোধ লোড করা যায়নি',
                        ),
                        message: context.pick(
                          'We had trouble fetching incoming requests. Please try again.',
                          'নতুন অনুরোধ আনতে সমস্যা হয়েছে। আবার চেষ্টা করুন।',
                        ),
                        onRetry: _fetchIncomingRequests,
                      )
                    : _requests.isEmpty
                    ? EmptyDataView(
                        icon: Icons.inbox_rounded,
                        title: context.pick(
                          'No pending requests right now',
                          'এখন কোনো অনুরোধ অপেক্ষায় নেই',
                        ),
                        message: context.pick(
                          'Keep your availability active to receive direct dispatches from clients.',
                          'গ্রাহকের সরাসরি অনুরোধ পেতে নিজেকে "কাজে আছি" অবস্থায় রাখুন।',
                        ),
                        actionText: context.pick(
                          'Refresh Queue',
                          'তালিকা রিফ্রেশ করুন',
                        ),
                        onAction: _fetchIncomingRequests,
                      )
                    : RefreshIndicator(
                        onRefresh: _fetchIncomingRequests,
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(
                            AppDimensions.paddingLarge,
                          ),
                          itemCount: _requests.length,
                          itemBuilder: (context, index) {
                            final req = _requests[index];
                            return IncomingRequestCard(
                              request: req,
                              onAccept: () => _acceptRequest(req),
                              onDecline: () => _declineRequest(req),
                              onChat: () => _openRequestChat(req),
                              onCancel: () => _cancelRequest(req),
                            );
                          },
                        ),
                      ),
              ),
      ),
    );
  }
}
