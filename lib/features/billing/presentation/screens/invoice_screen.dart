import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../app/config/app_config.dart';
import '../../../../core/utils/pdf_invoice_generator.dart';
import '../../data/datasources/financial_documents_datasource.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/skavia_badge.dart';
import '../widgets/invoice_breakdown_section.dart';
import '../widgets/invoice_parties_section.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Official itemized digital invoice screen with tax breakdown, payment rail details, and sharing.
class InvoiceScreen extends StatelessWidget {
  final String invoiceNumber;
  final String serviceTitle;
  final String clientName;
  final String clientPhone;
  final String specialistName;
  final double baseAmount;
  final double platformFee;
  final double totalAmount;
  final String paymentMethod;
  final String transactionId;
  final DateTime paidAt;
  final String status;

  const InvoiceScreen({
    super.key,
    required this.invoiceNumber,
    required this.serviceTitle,
    required this.clientName,
    required this.clientPhone,
    required this.specialistName,
    required this.baseAmount,
    required this.platformFee,
    required this.totalAmount,
    required this.paymentMethod,
    required this.transactionId,
    required this.paidAt,
    this.status = 'Paid',
  });

  SkaviaBadgeTone _statusTone(String normalized) {
    if (normalized.contains('paid') ||
        normalized.contains('settled') ||
        normalized.contains('completed')) {
      return SkaviaBadgeTone.success;
    }
    if (normalized.contains('pending') || normalized.contains('escrow')) {
      return SkaviaBadgeTone.warning;
    }
    if (normalized.contains('refund') ||
        normalized.contains('fail') ||
        normalized.contains('cancel')) {
      return SkaviaBadgeTone.error;
    }
    return SkaviaBadgeTone.neutral;
  }

  IconData _statusIcon(String normalized) {
    if (normalized.contains('paid') ||
        normalized.contains('settled') ||
        normalized.contains('completed')) {
      return Icons.check_circle_rounded;
    }
    if (normalized.contains('pending') || normalized.contains('escrow')) {
      return Icons.schedule_rounded;
    }
    return Icons.info_outline_rounded;
  }

  String _shareSummary() {
    return [
      'SKAVIA ${_isDocumentExportable ? 'Invoice' : 'Payment Summary'} $invoiceNumber',
      'Service: $serviceTitle',
      'Client: $clientName',
      'Specialist: $specialistName',
      'Total: ${Formatters.formatCurrency(totalAmount)}',
      'Status: $status',
      'Method: $paymentMethod',
      if (transactionId.isNotEmpty) 'Ref: $transactionId',
      'Date: ${Formatters.formatDate(paidAt)}',
    ].join('\n');
  }

  bool get _isDocumentExportable {
    final normStatus = status.trim().toLowerCase();
    final settled =
        normStatus.contains('paid') ||
        normStatus.contains('completed') ||
        normStatus.contains('escrow') ||
        normStatus.contains('released') ||
        normStatus.contains('settled');
    final hasValidNum =
        invoiceNumber.isNotEmpty &&
        !invoiceNumber.startsWith('ORDER-') &&
        !invoiceNumber.startsWith('PAYOUT-') &&
        !invoiceNumber.startsWith('AWAITING-');
    return settled && hasValidNum;
  }

  Future<void> _exportPdf(BuildContext context) async {
    if (!_isDocumentExportable) {
      if (context.mounted) {
        UiFeedbackHelper.showError(
          context,
          pickText(
            'Official PDF receipts can only be generated after verified payment settlement.',
            'পেমেন্ট যাচাই হওয়ার পরই PDF রসিদ তৈরি করা যায়।',
          ),
        );
      }
      return;
    }
    if (kIsWeb) {
      if (context.mounted) {
        UiFeedbackHelper.showInfo(
          context,
          pickText(
            'Use your browser print dialog or Copy Summary on Web.',
            'ওয়েবে ব্রাউজারের প্রিন্ট অপশন অথবা সারাংশ কপি ব্যবহার করুন।',
          ),
        );
      }
      return;
    }
    final box = context.findRenderObject();
    final origin = box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    try {
      Uint8List bytes;
      try {
        bytes = await FinancialDocumentsRemoteDataSource().downloadOfficialPdf(
          invoiceNumber,
          layout: 'a4',
        );
      } catch (_) {
        bytes = PdfInvoiceGenerator.generateInvoicePdf(
          invoiceNumber: invoiceNumber,
          serviceTitle: serviceTitle,
          clientName: clientName,
          clientPhone: clientPhone,
          specialistName: specialistName,
          baseAmount: baseAmount,
          platformFee: platformFee,
          totalAmount: totalAmount,
          paymentMethod: paymentMethod,
          transactionId: transactionId,
          paidAt: paidAt,
          status: status,
        );
      }
      final safeNum = invoiceNumber.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      final file = File('${Directory.systemTemp.path}/SKAVIA_$safeNum.pdf');
      await file.writeAsBytes(bytes, flush: true);
      // The app's own folder is hidden from the person, so hand the file to
      // the share sheet: from there it can be saved, printed or sent.
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')],
          subject: 'SKAVIA $invoiceNumber',
          sharePositionOrigin: origin,
        ),
      );
    } catch (e) {
      if (context.mounted) {
        UiFeedbackHelper.showError(
          context,
          pickText(
            'Failed exporting PDF. ${userErrorText(e)}',
            'PDF তৈরি করা যায়নি। ${userErrorText(e)}',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;
    final l10n = context.l10n;
    final normalizedStatus = status.trim().toLowerCase();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppAppBar(
        title: _isDocumentExportable
            ? l10n.invoiceTitle
            : context.pick('Payment summary', 'পেমেন্টের সারাংশ'),
        actions: [
          IconButton(
            icon: Icon(
              Icons.picture_as_pdf_rounded,
              size: 20,
              color: colorScheme.onSurface,
            ),
            tooltip: context.pick(
              'Save or share PDF',
              'PDF সেভ বা শেয়ার করুন',
            ),
            onPressed: _isDocumentExportable ? () => _exportPdf(context) : null,
          ),
          if (_isDocumentExportable)
            IconButton(
              icon: Icon(
                Icons.verified_outlined,
                size: 20,
                color: colorScheme.onSurface,
              ),
              tooltip: context.pick(
                'Copy Verification Link',
                'যাচাই লিংক কপি করুন',
              ),
              onPressed: () async {
                final url =
                    '${AppConfig.releaseApiBaseUrl}/verify/${Uri.encodeComponent(invoiceNumber)}';
                await Clipboard.setData(ClipboardData(text: url));
                if (context.mounted) {
                  UiFeedbackHelper.showSuccess(
                    context,
                    context.pick(
                      'Public verification link copied to clipboard.',
                      'যাচাই লিংক কপি হয়েছে।',
                    ),
                  );
                }
              },
            ),
          IconButton(
            icon: Icon(
              Icons.copy_rounded,
              size: 20,
              color: colorScheme.onSurface,
            ),
            tooltip: l10n.invoiceCopySummary,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _shareSummary()));
              if (context.mounted) {
                UiFeedbackHelper.showSuccess(
                  context,
                  l10n.invoiceSummaryCopied,
                );
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.paddingLarge),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: tokens.cardBg,
            borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
            border: Border.all(color: tokens.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SKAVIA',
                          style: TextStyle(
                            fontFamily: AppTypography.headingFont,
                            fontWeight: FontWeight.w900,
                            fontSize: 22,
                            color: tokens.brandAccent,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          'Every Skill. Every Opportunity.',
                          style: TextStyle(
                            fontSize: 11,
                            color: tokens.mutedText,
                          ),
                        ),
                      ],
                    ),
                    SkaviaBadge(
                      label: status.trim().isEmpty
                          ? context.pick('PAID', 'পরিশোধিত')
                          : context.localized(status).trim().toUpperCase(),
                      icon: _statusIcon(normalizedStatus),
                      tone: _statusTone(normalizedStatus),
                    ),
                  ],
                ),
              ),
              Divider(height: 32, color: tokens.border),

              InvoicePartiesSection(
                clientName: clientName,
                clientPhone: clientPhone,
                invoiceNumber: invoiceNumber,
                paidAt: paidAt,
              ),
              const SizedBox(height: 20),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tokens.subtleCardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: tokens.border),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      context.pick(
                        'Transaction Reference:',
                        'লেনদেন রেফারেন্স:',
                      ),
                      style: TextStyle(fontSize: 11.5, color: tokens.mutedText),
                    ),
                    Text(
                      transactionId,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              InvoiceBreakdownSection(
                serviceTitle: serviceTitle,
                specialistName: specialistName,
                baseAmount: baseAmount,
                platformFee: platformFee,
                totalAmount: totalAmount,
                paymentMethod: paymentMethod,
                isEstimate: status.trim().toLowerCase() == 'cash pending',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
