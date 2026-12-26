import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Structured outcome returned when returning from the SSLCommerz checkout WebView.
class GatewayCheckoutResult {
  final String status; // 'success' | 'fail' | 'cancel' | 'abandoned'
  final String paymentId;
  final String? tranId;
  final String? valId;
  final bool verifiedByServer;

  const GatewayCheckoutResult({
    required this.status,
    required this.paymentId,
    this.tranId,
    this.valId,
    this.verifiedByServer = false,
  });

  bool get isSuccess => status.toLowerCase() == 'success';
  bool get isCancelled =>
      status.toLowerCase() == 'cancel' || status.toLowerCase() == 'abandoned';
}

/// Embedded SSLCommerz payment WebView screen.
///
/// Lets the SSLCommerz gateway redirect complete against `/api/public/payments/callback`
/// so server-to-server `val_id` verification triggers before returning to the app.
class GatewayWebViewScreen extends StatefulWidget {
  final String gatewayUrl;
  final String paymentId;
  final String tranId;
  final String title;

  const GatewayWebViewScreen({
    super.key,
    required this.gatewayUrl,
    required this.paymentId,
    required this.tranId,
    this.title = 'Secure SSLCommerz Checkout',
  });

  @override
  State<GatewayWebViewScreen> createState() => _GatewayWebViewScreenState();
}

class _GatewayWebViewScreenState extends State<GatewayWebViewScreen> {
  WebViewController? _controller;
  bool _isLoading = true;
  bool _isFinalizingCallback = false;
  bool _popped = false;
  double _progress = 0.0;
  String? _loadError;

  bool get _useExternalBrowserCheckout =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux;

  @override
  void initState() {
    super.initState();
    if (_useExternalBrowserCheckout) {
      _isLoading = false;
      return;
    }
    final initialUri = Uri.tryParse(widget.gatewayUrl.trim());
    if (initialUri == null ||
        initialUri.scheme.toLowerCase() != 'https' ||
        initialUri.host.isEmpty) {
      _isLoading = false;
      _loadError = pickText(
        'Invalid or insecure payment gateway URL.',
        'পেমেন্ট পেজের ঠিকানা সঠিক বা নিরাপদ নয়।',
      );
      return;
    }
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (!mounted) return;
            setState(() => _progress = progress / 100.0);
          },
          onPageStarted: (url) {
            if (!mounted) return;
            final isCallback = _isCallbackUrl(url);
            setState(() {
              _isLoading = true;
              _loadError = null;
              if (isCallback) _isFinalizingCallback = true;
            });
          },
          onPageFinished: (url) async {
            if (!mounted) return;
            setState(() => _isLoading = false);
            if (_isCallbackUrl(url)) {
              await _handleCallbackPageFinished(url);
            }
          },
          onWebResourceError: (error) {
            if (!mounted || error.isForMainFrame == false) return;
            setState(() {
              _isLoading = false;
              _loadError = error.description;
            });
          },
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri == null) return NavigationDecision.prevent;
            // Allow http/https gateway navigation; allow callback URL to execute server-side.
            if (uri.scheme == 'http' || uri.scheme == 'https') {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(initialUri);
  }

  bool _isCallbackUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    return uri.path.contains('/api/public/payments/callback');
  }

  Future<void> _handleCallbackPageFinished(String url) async {
    if (_popped || !mounted) return;
    final uri = Uri.tryParse(url);
    var status = uri?.queryParameters['status'] ?? 'success';
    var paymentId = uri?.queryParameters['paymentId'] ?? widget.paymentId;
    var valId = uri?.queryParameters['val_id'];
    var tranId = uri?.queryParameters['tran_id'] ?? widget.tranId;
    var verifiedByServer = false;

    try {
      final ctrl = _controller;
      if (ctrl == null) return;
      final raw = await ctrl.runJavaScriptReturningResult(
        'JSON.stringify({'
        'status: document.body?.dataset?.skaviaPaymentStatus || "",'
        'paymentId: document.body?.dataset?.skaviaPaymentId || "",'
        'verified: document.body?.dataset?.skaviaVerified || ""'
        '})',
      );
      final parsed = _decodeJsJson(raw);
      if (parsed != null) {
        final domStatus = parsed['status']?.toString().trim() ?? '';
        final domPaymentId = parsed['paymentId']?.toString().trim() ?? '';
        final domVerified = parsed['verified']?.toString().trim() ?? '';
        if (domStatus.isNotEmpty) status = domStatus;
        if (domPaymentId.isNotEmpty) paymentId = domPaymentId;
        verifiedByServer =
            domVerified == '1' || domVerified.toLowerCase() == 'true';
      }
    } catch (_) {
      // Fall back to query params parsed from callback URL.
    }

    if (!mounted || _popped) return;
    _popWithResult(
      GatewayCheckoutResult(
        status: status,
        paymentId: paymentId.isNotEmpty ? paymentId : widget.paymentId,
        tranId: tranId,
        valId: valId,
        verifiedByServer: verifiedByServer,
      ),
    );
  }

  Map<String, dynamic>? _decodeJsJson(Object? raw) {
    if (raw == null) return null;
    try {
      dynamic decoded = raw is String ? jsonDecode(raw) : raw;
      if (decoded is String) {
        decoded = jsonDecode(decoded);
      }
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return null;
  }

  void _popWithResult(GatewayCheckoutResult result) {
    if (_popped || !mounted) return;
    _popped = true;
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final isBn = context.isBengali;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _popWithResult(
          GatewayCheckoutResult(
            status: 'abandoned',
            paymentId: widget.paymentId,
            tranId: widget.tranId,
          ),
        );
      },
      child: Scaffold(
        backgroundColor: tokens.sheetBg,
        appBar: AppAppBar(
          title: context.localized(widget.title),
          leading: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: () {
              _popWithResult(
                GatewayCheckoutResult(
                  status: 'cancel',
                  paymentId: widget.paymentId,
                  tranId: widget.tranId,
                ),
              );
            },
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: isBn ? 'পুনরায় লোড করুন' : 'Reload',
              onPressed: () {
                if (_useExternalBrowserCheckout) return;
                setState(() {
                  _loadError = null;
                  _isLoading = true;
                });
                _controller?.reload();
              },
            ),
          ],
        ),
        body: Stack(
          children: [
            Column(
              children: [
                if (_isLoading && _progress < 1.0)
                  LinearProgressIndicator(
                    value: _progress > 0 ? _progress : null,
                    minHeight: 3,
                    color: AppColors.primaryRoyal,
                  ),
                Expanded(
                  child: _useExternalBrowserCheckout
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.open_in_browser_rounded,
                                  size: 48,
                                  color: tokens.brandAccent,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  isBn
                                      ? 'ওয়েব ব্রাউজারে নিরাপদ SSLCommerz পেমেন্ট সম্পন্ন করুন'
                                      : 'Open SSLCommerz Gateway in Browser',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  isBn
                                      ? 'পেমেন্ট সম্পন্ন করার পর নিচের "স্ট্যাটাস যাচাই" বোতামে চাপ দিন।'
                                      : 'After completing checkout in your browser, return here and tap Verify Status.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: tokens.mutedText,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                  onPressed: () async {
                                    final uri = Uri.tryParse(widget.gatewayUrl);
                                    if (uri != null &&
                                        uri.scheme.toLowerCase() == 'https') {
                                      await launchUrl(
                                        uri,
                                        mode: LaunchMode.externalApplication,
                                      );
                                    }
                                  },
                                  icon: const Icon(Icons.launch_rounded),
                                  label: Text(
                                    isBn
                                        ? 'পেমেন্ট গেটওয়ে খুলুন'
                                        : 'Launch Payment Gateway',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : WebViewWidget(controller: _controller!),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.cardBg,
                    border: Border(top: BorderSide(color: tokens.border)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 16,
                          color: AppColors.successGreen,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isBn
                                ? 'রেফারেন্স: ${widget.tranId}'
                                : 'SSLCommerz Session • Ref: ${widget.tranId}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: tokens.mutedText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            _popWithResult(
                              GatewayCheckoutResult(
                                status: 'success',
                                paymentId: widget.paymentId,
                                tranId: widget.tranId,
                              ),
                            );
                          },
                          child: Text(
                            isBn ? 'স্ট্যাটাস যাচাই' : 'Verify Status',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (_isFinalizingCallback)
              Container(
                color: colorScheme.surface.withValues(alpha: 0.92),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(
                          isBn
                              ? 'সার্ভারের সাথে পেমেন্ট যাচাই করা হচ্ছে...'
                              : 'Verifying payment settlement with server...',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (_loadError != null)
              Container(
                color: tokens.sheetBg,
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.wifi_off_rounded,
                        size: 48,
                        color: AppColors.errorRed,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isBn
                            ? 'গেটওয়ে পেজ লোড করা যায়নি'
                            : 'Unable to load payment gateway',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _loadError!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: tokens.mutedText,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton(
                            onPressed: () {
                              _popWithResult(
                                GatewayCheckoutResult(
                                  status: 'fail',
                                  paymentId: widget.paymentId,
                                  tranId: widget.tranId,
                                ),
                              );
                            },
                            child: Text(isBn ? 'ফিরে যান' : 'Cancel'),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton(
                            onPressed: () {
                              setState(() {
                                _loadError = null;
                                _isLoading = true;
                              });
                              _controller?.loadRequest(
                                Uri.parse(widget.gatewayUrl),
                              );
                            },
                            child: Text(isBn ? 'আবার চেষ্টা' : 'Retry'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
