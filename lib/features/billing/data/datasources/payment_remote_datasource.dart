import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/utils/supabase_guard.dart';
import '../../../../data/tables/database_tables.dart';
import '../models/payment_transaction_model.dart';

/// Remote DataSource for handling authoritative payment queries and verification in Supabase.
class PaymentRemoteDataSource {
  final SupabaseClient? _client;

  PaymentRemoteDataSource([this._client]);

  SupabaseClient get _safeClient {
    final client = _client ?? tryGetSupabaseClient();
    if (client != null) return client;
    throw Exception('Supabase client is not initialized.');
  }

  /// Create a new payment record in 'Pending' status (legacy / test helper).
  /// Live gateway flows use `create-sslcommerz-session` Edge Function instead.
  Future<PaymentModel> createPendingPayment({
    required String clientId,
    String? serviceRequestId,
    String? projectId,
    required double totalAmount,
    required double skaviaFee,
  }) async {
    final activeClient = _client ?? tryGetSupabaseClient();
    if (activeClient == null) {
      // Uninitialized unit-test fallback only (when Supabase is offline/not booted).
      final generatedId = 'pay-${DateTime.now().millisecondsSinceEpoch}';
      return PaymentModel(
        paymentId: generatedId,
        serviceRequestId: serviceRequestId,
        projectId: projectId,
        clientId: clientId,
        totalAmount: totalAmount,
        skaviaFee: skaviaFee,
        status: 'Pending',
        createdAt: DateTime.now(),
      );
    }

    final paymentData = {
      'client_id': clientId,
      if (serviceRequestId != null && serviceRequestId.isNotEmpty)
        'service_request_id': serviceRequestId,
      if (projectId != null && projectId.isNotEmpty) 'project_id': projectId,
      'total_amount': totalAmount,
      'skavia_fee': skaviaFee,
      'status': 'Pending',
    };

    final response = await activeClient
        .from(DatabaseTables.payments)
        .insert(paymentData)
        .select()
        .single();

    return PaymentModel.fromJson(response);
  }

  /// Complete payment using hardened server-only RPC `complete_payment_transaction`.
  /// Client callers are denied by PostgreSQL REVOKE; server IPN Edge Function holds service_role.
  Future<PaymentCompletionResult> completePaymentTransaction({
    required String paymentId,
    required String gatewayTxId,
    required String gatewayName,
    required double totalAmount,
    required double workerAmount,
    required double skaviaFee,
    required String clientName,
    String? workerProfileId,
  }) async {
    final now = DateTime.now();

    try {
      final rpcResult = await _safeClient.rpc(
        'complete_payment_transaction',
        params: {
          'p_payment_id': paymentId,
          'p_gateway_name': gatewayName,
          'p_gateway_tx_id': gatewayTxId,
          'p_val_id': gatewayTxId,
          'p_verified_amount': totalAmount,
        },
      );
      final data = Map<String, dynamic>.from(rpcResult as Map);

      final invoiceNumber =
          data['invoice_number'] as String? ??
          'INV-${now.year}${now.month}-${now.millisecondsSinceEpoch}';
      final invoiceId =
          data['invoice_id'] as String? ?? 'inv-${now.millisecondsSinceEpoch}';
      final txId =
          data['transaction_id'] as String? ??
          'tx-${now.millisecondsSinceEpoch}';
      final earningId = data['earning_id'] as String?;

      return PaymentCompletionResult(
        payment: PaymentModel(
          paymentId: paymentId,
          clientId: clientName,
          totalAmount: totalAmount,
          skaviaFee: skaviaFee,
          status: 'Completed',
          paidAt: now,
          createdAt: now,
        ),
        transaction: TransactionModel(
          transactionId: txId,
          paymentId: paymentId,
          gatewayName: gatewayName,
          gatewayTxId: gatewayTxId,
          amount: totalAmount,
          status: 'Completed',
          createdAt: now,
        ),
        invoice: InvoiceModel(
          invoiceId: invoiceId,
          paymentId: paymentId,
          invoiceNumber: invoiceNumber,
          clientName: clientName,
          workerAmount: workerAmount,
          skaviaFee: skaviaFee,
          totalAmount: totalAmount,
          issuedAt: now,
        ),
        workerEarning: workerProfileId != null
            ? WorkerEarningModel(
                earningId: earningId ?? 'earn-${now.millisecondsSinceEpoch}',
                workerProfileId: workerProfileId,
                paymentId: paymentId,
                amount: workerAmount,
                status: 'Pending',
                createdAt: now,
              )
            : null,
      );
    } catch (e) {
      throw Exception(
        'Server settlement required: Payment must be confirmed by SSLCommerz IPN Edge Function. Details: $e',
      );
    }
  }

  /// Authoritatively retrieve payment record from Supabase.
  Future<PaymentModel?> getPayment(String paymentId) async {
    try {
      final response = await _safeClient
          .from(DatabaseTables.payments)
          .select()
          .eq('payment_id', paymentId)
          .maybeSingle();
      if (response == null) return null;
      return PaymentModel.fromJson(response);
    } catch (_) {
      return null;
    }
  }

  /// Retrieve latest payment associated with a booking or project.
  Future<PaymentModel?> getLatestPaymentForTarget({
    String? serviceRequestId,
    String? projectId,
  }) async {
    try {
      var query = _safeClient.from(DatabaseTables.payments).select();
      if (serviceRequestId != null && serviceRequestId.isNotEmpty) {
        query = query.eq('service_request_id', serviceRequestId);
      } else if (projectId != null && projectId.isNotEmpty) {
        query = query.eq('project_id', projectId);
      } else {
        return null;
      }
      final response = await query
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (response == null) return null;
      return PaymentModel.fromJson(response);
    } catch (_) {
      return null;
    }
  }

  /// Authoritatively retrieve invoice record associated with payment.
  Future<InvoiceModel?> getInvoiceByPaymentId(String paymentId) async {
    try {
      final response = await _safeClient
          .from(DatabaseTables.invoices)
          .select()
          .eq('payment_id', paymentId)
          .maybeSingle();
      if (response == null) return null;
      return InvoiceModel.fromJson(response);
    } catch (_) {
      return null;
    }
  }

  /// Authoritatively retrieve transaction record associated with payment.
  Future<TransactionModel?> getTransactionByPaymentId(String paymentId) async {
    try {
      final response = await _safeClient
          .from(DatabaseTables.transactions)
          .select()
          .eq('payment_id', paymentId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (response == null) return null;
      return TransactionModel.fromJson(response);
    } catch (_) {
      return null;
    }
  }

  /// Polls for backend IPN settlement with bounded retries.
  /// Stops early on definitive 'Failed' or 'Cancelled' status.
  Future<PaymentCompletionResult?> verifyBackendSettlement({
    required String paymentId,
    int maxAttempts = 8,
    Duration retryInterval = const Duration(milliseconds: 1500),
  }) async {
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      final payment = await getPayment(paymentId);
      if (payment != null) {
        if (payment.status == 'Completed') {
          final invoice = await getInvoiceByPaymentId(paymentId);
          final transaction = await getTransactionByPaymentId(paymentId);
          final effectiveInvoice =
              invoice ??
              InvoiceModel(
                invoiceId: 'inv-${payment.paymentId}',
                paymentId: payment.paymentId,
                invoiceNumber: 'INV-${payment.paymentId.substring(0, payment.paymentId.length >= 8 ? 8 : payment.paymentId.length).toUpperCase()}',
                clientName: 'Verified Client',
                workerAmount: payment.workerAmount,
                skaviaFee: payment.skaviaFee,
                totalAmount: payment.totalAmount,
                issuedAt: payment.paidAt ?? payment.createdAt,
              );
          final effectiveTx =
              transaction ??
              TransactionModel(
                transactionId: payment.paymentId,
                paymentId: payment.paymentId,
                gatewayName: 'sslcommerz',
                amount: payment.totalAmount,
                status: 'Completed',
                createdAt: payment.paidAt ?? payment.createdAt,
              );
          return PaymentCompletionResult(
            payment: payment,
            transaction: effectiveTx,
            invoice: effectiveInvoice,
          );
        }
        if (payment.status == 'Failed' || payment.status == 'Cancelled') {
          return null;
        }
      }
      if (attempt < maxAttempts) {
        await Future.delayed(retryInterval);
      }
    }
    return null;
  }
}

class PaymentCompletionResult {
  final PaymentModel payment;
  final TransactionModel transaction;
  final InvoiceModel invoice;
  final WorkerEarningModel? workerEarning;

  PaymentCompletionResult({
    required this.payment,
    required this.transaction,
    required this.invoice,
    this.workerEarning,
  });
}
