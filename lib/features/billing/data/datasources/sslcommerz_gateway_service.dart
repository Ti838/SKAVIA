import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../../../../app/config/app_config.dart';
import '../../../../core/utils/user_error_text.dart';

/// SSLCommerz Gateway Backend Communication Service.
/// Delegates session initialization strictly to the Supabase Edge Function
/// `create-sslcommerz-session` so merchant credentials never touch the client.
class SslCommerzGatewayService {
  static String get sessionEndpoint => AppConfig.sslCommerzSessionUrl;
  static String get ipnUrl => AppConfig.sslCommerzIpnUrl;

  final bool isSandbox;
  final Future<String?> Function()? idTokenProvider;

  SslCommerzGatewayService({bool? isSandbox, this.idTokenProvider})
    : isSandbox = isSandbox ?? AppConfig.sslCommerzIsSandbox;

  Future<String?> _getFirebaseIdToken() async {
    if (idTokenProvider != null) {
      return idTokenProvider!();
    }
    try {
      return await FirebaseAuth.instance.currentUser?.getIdToken();
    } catch (_) {
      return null;
    }
  }

  /// Creates an authoritative SSLCommerz v4 hosted checkout session via backend Edge Function.
  Future<SslCommerzInitResult> createServerSession({
    String? serviceRequestId,
    String? projectId,
    String? milestoneId,
    String preferredChannel = 'SSLCommerz',
    String serviceTitle = 'SKAVIA On-Demand Service',
    String? idempotencyKey,
  }) async {
    final token = await _getFirebaseIdToken();
    if (token == null || token.trim().isEmpty) {
      return SslCommerzInitResult(
        isSuccess: false,
        errorMessage: 'Authentication required to initiate payment session.',
      );
    }

    try {
      final response = await http
          .post(
            Uri.parse(sessionEndpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
              'apikey': AppConfig.supabaseAnonKey,
            },
            body: jsonEncode({
              if (serviceRequestId != null && serviceRequestId.isNotEmpty)
                'serviceRequestId': serviceRequestId,
              if (projectId != null && projectId.isNotEmpty)
                'projectId': projectId,
              if (milestoneId != null && milestoneId.isNotEmpty)
                'milestoneId': milestoneId,
              'preferredChannel': preferredChannel,
              'serviceTitle': serviceTitle,
              if (idempotencyKey != null && idempotencyKey.isNotEmpty)
                'idempotencyKey': idempotencyKey,
            }),
          )
          .timeout(AppConfig.paymentGatewayTimeout);

      final dynamic decoded = response.body.isNotEmpty
          ? jsonDecode(response.body)
          : const <String, dynamic>{};
      final data = decoded is Map
          ? Map<String, dynamic>.from(decoded)
          : const <String, dynamic>{};

      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          data['success'] == true) {
        final alreadyCompleted = data['alreadyCompleted'] == true;
        final gatewayUrl = data['gatewayPageUrl']?.toString();
        if (alreadyCompleted ||
            (gatewayUrl != null && gatewayUrl.trim().isNotEmpty)) {
          return SslCommerzInitResult(
            isSuccess: true,
            alreadyCompleted: alreadyCompleted,
            paymentId: data['paymentId']?.toString(),
            tranId: data['tranId']?.toString(),
            gatewayUrl: gatewayUrl,
            sessionKey: data['sessionKey']?.toString(),
            totalAmount: (data['totalAmount'] as num?)?.toDouble(),
            skaviaFee: (data['skaviaFee'] as num?)?.toDouble(),
            workerAmount: (data['workerAmount'] as num?)?.toDouble(),
            commissionPercent: (data['commissionPercent'] as num?)?.toDouble(),
            isSandbox: data['isSandbox'] as bool? ?? isSandbox,
          );
        }
      }

      return SslCommerzInitResult(
        isSuccess: false,
        errorMessage:
            data['error']?.toString() ??
            'We could not start the payment. Please try again.',
        paymentId: data['paymentId']?.toString(),
      );
    } on TimeoutException {
      return SslCommerzInitResult(
        isSuccess: false,
        errorMessage: 'Payment gateway took too long to respond. Please check your connection and try again.',
      );
    } catch (e) {
      return SslCommerzInitResult(
        isSuccess: false,
        errorMessage:
            'Network exception during payment initialization. ${userErrorText(e)}',
      );
    }
  }

  /// Compatibility entrypoint used by legacy callers/tests; delegates to server session creation.
  Future<SslCommerzInitResult> initiatePayment({
    required String tranId,
    required double totalAmount,
    required String customerName,
    required String customerEmail,
    required String customerPhone,
    String productName = 'SKAVIA On-Demand Service',
    String productCategory = 'Service',
    String? paymentId,
    String? serviceRequestId,
    String? projectId,
    String preferredChannel = 'SSLCommerz',
  }) {
    return createServerSession(
      serviceRequestId: serviceRequestId,
      projectId: projectId,
      preferredChannel: preferredChannel,
      serviceTitle: productName,
      idempotencyKey: paymentId,
    );
  }
}

class SslCommerzInitResult {
  final bool isSuccess;
  final bool alreadyCompleted;
  final String? paymentId;
  final String? tranId;
  final String? gatewayUrl;
  final String? sessionKey;
  final double? totalAmount;
  final double? skaviaFee;
  final double? workerAmount;
  final double? commissionPercent;
  final bool? isSandbox;
  final String? errorMessage;

  SslCommerzInitResult({
    required this.isSuccess,
    this.alreadyCompleted = false,
    this.paymentId,
    this.tranId,
    this.gatewayUrl,
    this.sessionKey,
    this.totalAmount,
    this.skaviaFee,
    this.workerAmount,
    this.commissionPercent,
    this.isSandbox,
    this.errorMessage,
  });
}
