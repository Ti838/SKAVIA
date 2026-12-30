import 'package:flutter/foundation.dart';

@immutable
class BookingQuoteModel {
  final String quoteId;
  final String serviceRequestId;
  final String? conversationId;
  final String proposedByUserId;
  final String proposerRole; // 'worker' | 'customer'
  final String? parentQuoteId;
  final double amountBdt;
  final String? breakdown;
  final String? terms;
  final String
  status; // 'Pending' | 'Accepted' | 'Rejected' | 'Countered' | 'Expired'
  final String? respondedByUserId;
  final DateTime? respondedAt;
  final String? rejectionReason;
  final DateTime? expiresAt;
  final DateTime createdAt;

  const BookingQuoteModel({
    required this.quoteId,
    required this.serviceRequestId,
    this.conversationId,
    required this.proposedByUserId,
    required this.proposerRole,
    this.parentQuoteId,
    required this.amountBdt,
    this.breakdown,
    this.terms,
    required this.status,
    this.respondedByUserId,
    this.respondedAt,
    this.rejectionReason,
    this.expiresAt,
    required this.createdAt,
  });

  bool get isPending => status == 'Pending';
  bool get isAccepted => status == 'Accepted';
  bool get isRejected => status == 'Rejected';
  bool get isWorkerProposal => proposerRole == 'worker';
  bool get isCustomerCounter => proposerRole == 'customer';

  factory BookingQuoteModel.fromJson(Map<String, dynamic> json) {
    return BookingQuoteModel(
      quoteId: json['quote_id']?.toString() ?? '',
      serviceRequestId: json['service_request_id']?.toString() ?? '',
      conversationId: json['conversation_id']?.toString(),
      proposedByUserId: json['proposed_by_user_id']?.toString() ?? '',
      proposerRole: json['proposer_role']?.toString() ?? 'worker',
      parentQuoteId: json['parent_quote_id']?.toString(),
      amountBdt: (json['amount_bdt'] as num?)?.toDouble() ?? 0.0,
      breakdown: json['breakdown']?.toString(),
      terms: json['terms']?.toString(),
      status: json['status']?.toString() ?? 'Pending',
      respondedByUserId: json['responded_by_user_id']?.toString(),
      respondedAt: json['responded_at'] != null
          ? DateTime.tryParse(json['responded_at'].toString())
          : null,
      rejectionReason: json['rejection_reason']?.toString(),
      expiresAt: json['expires_at'] != null
          ? DateTime.tryParse(json['expires_at'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

@immutable
class BookingNegotiationSummary {
  final String serviceRequestId;
  final String clientId;
  final String? workerProfileId;
  final String? workerUserId;
  final String? branchId;
  final String? branchName;
  final String status;
  final String paymentStatus;
  final String negotiationStatus;
  final double? estimatedPrice;
  final double agreedPrice;
  final DateTime? agreedPriceAcceptedAt;
  final String? acceptedQuoteId;
  final DateTime? scheduledAt;
  final String? serviceNotes;

  const BookingNegotiationSummary({
    required this.serviceRequestId,
    required this.clientId,
    this.workerProfileId,
    this.workerUserId,
    this.branchId,
    this.branchName,
    required this.status,
    required this.paymentStatus,
    required this.negotiationStatus,
    this.estimatedPrice,
    required this.agreedPrice,
    this.agreedPriceAcceptedAt,
    this.acceptedQuoteId,
    this.scheduledAt,
    this.serviceNotes,
  });

  bool get isPaid =>
      paymentStatus == 'EscrowHeld' ||
      paymentStatus == 'Released' ||
      paymentStatus == 'Paid';

  /// The customer chose to pay cash when the work is done.
  bool get isCashPending => paymentStatus == 'CashPending';

  bool get isPriceAgreed =>
      agreedPrice > 0 &&
      (negotiationStatus == 'Agreed' ||
          (negotiationStatus == 'None' && agreedPriceAcceptedAt != null));

  bool get canActivatePayment =>
      isPriceAgreed &&
      !isPaid &&
      !isCashPending &&
      status != 'Cancelled' &&
      status != 'Rejected' &&
      status != 'Completed';

  bool get canNegotiate =>
      !isPaid &&
      !isPriceAgreed &&
      status != 'Cancelled' &&
      status != 'Rejected' &&
      status != 'Completed';

  factory BookingNegotiationSummary.fromJson(Map<String, dynamic> json) {
    final wp = json['worker_profiles'];
    final wpMap = wp is Map ? Map<String, dynamic>.from(wp) : null;
    final br = json['branches'];
    final brMap = br is Map ? Map<String, dynamic>.from(br) : null;
    return BookingNegotiationSummary(
      serviceRequestId: json['service_request_id']?.toString() ?? '',
      clientId: json['client_id']?.toString() ?? '',
      workerProfileId: json['worker_profile_id']?.toString(),
      workerUserId: wpMap?['user_id']?.toString(),
      branchId: json['branch_id']?.toString(),
      branchName: brMap?['branch_name']?.toString(),
      status: json['status']?.toString() ?? 'Requested',
      paymentStatus: json['payment_status']?.toString() ?? 'Unpaid',
      negotiationStatus: json['negotiation_status']?.toString() ?? 'None',
      estimatedPrice: (json['estimated_price'] as num?)?.toDouble(),
      agreedPrice: (json['agreed_price'] as num?)?.toDouble() ?? 0.0,
      agreedPriceAcceptedAt: json['agreed_price_accepted_at'] != null
          ? DateTime.tryParse(json['agreed_price_accepted_at'].toString())
          : null,
      acceptedQuoteId: json['accepted_quote_id']?.toString(),
      scheduledAt: json['scheduled_at'] != null
          ? DateTime.tryParse(json['scheduled_at'].toString())
          : null,
      serviceNotes: json['service_notes']?.toString(),
    );
  }
}
