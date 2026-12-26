import 'package:flutter/foundation.dart';

import '../../../../app/config/app_config.dart';
import '../../data/datasources/payment_remote_datasource.dart';
import '../../data/datasources/sslcommerz_gateway_service.dart';
import '../../data/models/payment_transaction_model.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';

enum PaymentState {
  initial,
  loading,
  sessionCreated,
  processing,
  success,
  failed,
}

/// Controller managing Payment, Checkout, and Invoice operations.
/// Uses the 15% default unless an approved booking rule sets another rate.
/// The backend remains authoritative for every payment split and settlement.
class PaymentController extends ChangeNotifier {
  final PaymentRemoteDataSource _remoteDataSource;
  final SslCommerzGatewayService _gatewayService;

  PaymentController({
    PaymentRemoteDataSource? remoteDataSource,
    SslCommerzGatewayService? gatewayService,
  }) : _remoteDataSource = remoteDataSource ?? PaymentRemoteDataSource(),
       _gatewayService = gatewayService ?? SslCommerzGatewayService();

  PaymentState _state = PaymentState.initial;
  PaymentState get state => _state;

  bool get isLoading =>
      _state == PaymentState.loading || _state == PaymentState.processing;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  PaymentModel? _currentPayment;
  PaymentModel? get currentPayment => _currentPayment;

  TransactionModel? _currentTransaction;
  TransactionModel? get currentTransaction => _currentTransaction;

  InvoiceModel? _currentInvoice;
  InvoiceModel? get currentInvoice => _currentInvoice;

  WorkerEarningModel? _currentWorkerEarning;
  WorkerEarningModel? get currentWorkerEarning => _currentWorkerEarning;

  String? _gatewayPageUrl;
  String? get gatewayPageUrl => _gatewayPageUrl;

  String? _tranId;
  String? get tranId => _tranId;

  SslCommerzInitResult? _lastSessionResult;
  SslCommerzInitResult? get lastSessionResult => _lastSessionResult;

  // Default estimate until the server returns this booking's approved rate.
  double _platformFeePercentage = AppConfig.skaviaPlatformFeePercent;
  double get platformFeePercentage => _platformFeePercentage;

  void setPlatformFeePercentage(double percentage) {
    _platformFeePercentage = percentage;
    notifyListeners();
  }

  /// Calculates Option A fee split transparently (SRS FR-O01 & FR-P01):
  /// Client pays the agreed amount (0% surcharge); the approved platform fee
  /// comes from the specialist share at the rate stored for this booking.
  /// Total Amount = Worker Amount + SKAVIA Fee.
  Map<String, double> calculateFeeSplit(double totalAmount) {
    final skaviaFee = totalAmount * _platformFeePercentage;
    final workerAmount = totalAmount - skaviaFee;
    return {
      'totalAmount': totalAmount,
      'workerAmount': workerAmount,
      'skaviaFee': skaviaFee,
    };
  }

  /// Primary production flow: creates/reuses an authoritative server-side payment
  /// row and SSLCommerz v4 hosted checkout session via `create-sslcommerz-session`.
  Future<SslCommerzInitResult?> initiateServerCheckout({
    required String clientId,
    String? serviceRequestId,
    String? projectId,
    String? milestoneId,
    required String preferredChannel,
    String serviceTitle = 'SKAVIA On-Demand Service',
    String? idempotencyKey,
  }) async {
    if (isLoading) {
      return null;
    }

    _state = PaymentState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _gatewayService.createServerSession(
        serviceRequestId: serviceRequestId,
        projectId: projectId,
        milestoneId: milestoneId,
        preferredChannel: preferredChannel,
        serviceTitle: serviceTitle,
        idempotencyKey: idempotencyKey,
      );
      _lastSessionResult = result;

      if (!result.isSuccess || result.paymentId == null) {
        _state = PaymentState.failed;
        _errorMessage =
            result.errorMessage ??
            pickText(
              'Failed to initialize payment session.',
              'পেমেন্ট শুরু করা যায়নি।',
            );
        notifyListeners();
        return result;
      }

      final totalAmount = result.totalAmount ?? 0.0;
      final skaviaFee =
          result.skaviaFee ?? (totalAmount * _platformFeePercentage);
      final serverRate =
          result.commissionPercent ??
          (totalAmount > 0 ? skaviaFee / totalAmount : null);
      if (serverRate != null &&
          serverRate.isFinite &&
          serverRate >= 0 &&
          serverRate <= 0.5) {
        _platformFeePercentage = serverRate;
      }

      _currentPayment = PaymentModel(
        paymentId: result.paymentId!,
        serviceRequestId: serviceRequestId,
        projectId: projectId,
        clientId: clientId,
        totalAmount: totalAmount,
        skaviaFee: skaviaFee,
        status: result.alreadyCompleted ? 'Completed' : 'Pending',
        createdAt: DateTime.now(),
      );
      _tranId = result.tranId;
      _gatewayPageUrl = result.gatewayUrl;

      if (result.alreadyCompleted) {
        await verifyGatewayReturn(paymentId: result.paymentId!);
        return result;
      }

      _state = PaymentState.sessionCreated;
      notifyListeners();
      return result;
    } catch (e) {
      _state = PaymentState.failed;
      _errorMessage = pickText(
        'Payment initialization failed. ${userErrorText(e)}',
        'পেমেন্ট শুরু করা যায়নি। ${userErrorText(e)}',
      );
      notifyListeners();
      return SslCommerzInitResult(
        isSuccess: false,
        errorMessage: _errorMessage,
      );
    }
  }

  /// Authoritatively verifies backend IPN settlement after returning from GatewayWebViewScreen.
  /// Never marks a payment completed from a WebView redirect alone.
  Future<bool> verifyGatewayReturn({
    required String paymentId,
    int maxAttempts = 8,
    Duration retryInterval = const Duration(milliseconds: 1500),
  }) async {
    if (paymentId.trim().isEmpty) {
      _errorMessage = pickText(
        'No active payment session found.',
        'কোনো চলমান পেমেন্ট পাওয়া যায়নি।',
      );
      _state = PaymentState.failed;
      notifyListeners();
      return false;
    }

    _state = PaymentState.processing;
    _errorMessage = null;
    notifyListeners();

    try {
      final settled = await _remoteDataSource.verifyBackendSettlement(
        paymentId: paymentId,
        maxAttempts: maxAttempts,
        retryInterval: retryInterval,
      );

      if (settled != null) {
        _currentPayment = settled.payment;
        _currentTransaction = settled.transaction;
        _currentInvoice = settled.invoice;
        _currentWorkerEarning = settled.workerEarning;
        _state = PaymentState.success;
        notifyListeners();
        return true;
      }

      final latest = await _remoteDataSource.getPayment(paymentId);
      if (latest != null) {
        _currentPayment = latest;
      }
      _state = PaymentState.failed;
      if (latest?.status == 'Failed' || latest?.status == 'Cancelled') {
        _errorMessage = pickText(
          'Payment was declined or cancelled at SSLCommerz.',
          'SSLCommerz-এ পেমেন্ট হয়নি বা বাতিল হয়েছে।',
        );
      } else {
        _errorMessage = pickText(
          'Gateway verification is still pending server IPN confirmation. Tap "Re-check Status" in a moment.',
          'পেমেন্ট এখনও সার্ভারে নিশ্চিত হয়নি। একটু পরে "পেমেন্ট স্ট্যাটাস পুনরায় যাচাই করুন" চাপুন।',
        );
      }
      notifyListeners();
      return false;
    } catch (e) {
      _state = PaymentState.failed;
      _errorMessage = pickText(
        'Unable to verify backend settlement. ${userErrorText(e)}',
        'পেমেন্ট যাচাই করা যায়নি। ${userErrorText(e)}',
      );
      notifyListeners();
      return false;
    }
  }

  /// Compatibility method used by security/unit suites and legacy callers.
  Future<String?> initiateCheckout({
    required String clientId,
    String? serviceRequestId,
    String? projectId,
    required double totalAmount,
    required String customerName,
    required String customerEmail,
    required String customerPhone,
    String? workerProfileId,
    String serviceTitle = 'SKAVIA On-Demand Service',
  }) async {
    if (isLoading) {
      return null;
    }

    _state = PaymentState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final feeSplit = calculateFeeSplit(totalAmount);
      final skaviaFee = feeSplit['skaviaFee']!;

      _currentPayment = await _remoteDataSource.createPendingPayment(
        clientId: clientId,
        serviceRequestId: serviceRequestId,
        projectId: projectId,
        totalAmount: totalAmount,
        skaviaFee: skaviaFee,
      );

      final tranId = 'SKV-${DateTime.now().millisecondsSinceEpoch}';
      _tranId = tranId;

      final result = await _gatewayService.initiatePayment(
        tranId: tranId,
        totalAmount: totalAmount,
        customerName: customerName,
        customerEmail: customerEmail,
        customerPhone: customerPhone,
        productName: serviceTitle,
        paymentId: _currentPayment!.paymentId,
        serviceRequestId: serviceRequestId,
        projectId: projectId,
      );

      if (result.isSuccess && result.gatewayUrl != null) {
        _gatewayPageUrl = result.gatewayUrl;
        _tranId = result.tranId ?? tranId;
        _state = PaymentState.sessionCreated;
        notifyListeners();
        return _gatewayPageUrl;
      } else {
        _state = PaymentState.failed;
        _errorMessage =
            result.errorMessage ??
            pickText(
              'Failed to initialize payment gateway session.',
              'পেমেন্ট পেজ চালু করা যায়নি।',
            );
        notifyListeners();
        return null;
      }
    } catch (e) {
      _state = PaymentState.failed;
      _errorMessage = pickText(
        'Payment error. ${userErrorText(e)}',
        'পেমেন্টে সমস্যা হয়েছে। ${userErrorText(e)}',
      );
      notifyListeners();
      return null;
    }
  }

  /// Authoritatively verify backend settlement (legacy entrypoint).
  Future<bool> handlePaymentSuccess({
    required String gatewayTxId,
    required String gatewayName,
    required String clientName,
    String? workerProfileId,
  }) async {
    if (_currentPayment == null) {
      _errorMessage = pickText(
        'No active payment session found.',
        'কোনো চলমান পেমেন্ট পাওয়া যায়নি।',
      );
      _state = PaymentState.failed;
      notifyListeners();
      return false;
    }

    _state = PaymentState.processing;
    notifyListeners();

    try {
      final backendSettlement = await _remoteDataSource.verifyBackendSettlement(
        paymentId: _currentPayment!.paymentId,
        maxAttempts: 3,
        retryInterval: const Duration(seconds: 1),
      );

      if (backendSettlement != null) {
        _currentPayment = backendSettlement.payment;
        _currentTransaction = backendSettlement.transaction;
        _currentInvoice = backendSettlement.invoice;
        _currentWorkerEarning = backendSettlement.workerEarning;
        _state = PaymentState.success;
        notifyListeners();
        return true;
      }

      final feeSplit = calculateFeeSplit(_currentPayment!.totalAmount);
      final workerAmount = feeSplit['workerAmount']!;
      final skaviaFee = feeSplit['skaviaFee']!;

      final result = await _remoteDataSource.completePaymentTransaction(
        paymentId: _currentPayment!.paymentId,
        gatewayTxId: gatewayTxId,
        gatewayName: gatewayName,
        totalAmount: _currentPayment!.totalAmount,
        workerAmount: workerAmount,
        skaviaFee: skaviaFee,
        clientName: clientName,
        workerProfileId: workerProfileId,
      );

      _currentPayment = result.payment;
      _currentTransaction = result.transaction;
      _currentInvoice = result.invoice;
      _currentWorkerEarning = result.workerEarning;

      _state = PaymentState.success;
      notifyListeners();
      return true;
    } catch (e) {
      _state = PaymentState.failed;
      _errorMessage = pickText(
        'Failed to record completed payment. ${userErrorText(e)}',
        'পেমেন্টের রেকর্ড রাখা যায়নি। ${userErrorText(e)}',
      );
      notifyListeners();
      return false;
    }
  }

  /// Authoritatively check payment status from backend (for app reopen, refresh, or delayed callback).
  Future<PaymentModel?> checkPaymentStatus(String paymentId) async {
    final payment = await _remoteDataSource.getPayment(paymentId);
    if (payment != null) {
      _currentPayment = payment;
      if (payment.status == 'Completed') {
        _state = PaymentState.success;
        _currentInvoice = await _remoteDataSource.getInvoiceByPaymentId(
          paymentId,
        );
        _currentTransaction = await _remoteDataSource.getTransactionByPaymentId(
          paymentId,
        );
      } else if (payment.status == 'Failed' || payment.status == 'Cancelled') {
        _state = PaymentState.failed;
        _errorMessage = pickText(
          'Payment failed at gateway.',
          'পেমেন্ট হয়নি।',
        );
      }
      notifyListeners();
    }
    return payment;
  }

  void handlePaymentFailure(String reason) {
    _state = PaymentState.failed;
    _errorMessage = reason;
    notifyListeners();
  }

  void reset() {
    _state = PaymentState.initial;
    _errorMessage = null;
    _gatewayPageUrl = null;
    _tranId = null;
    _lastSessionResult = null;
    notifyListeners();
  }
}
