import 'dart:convert';
import 'dart:typed_data';

import '../../app/config/app_config.dart';

/// Zero-dependency pure-Dart single-page PDF 1.4 generator for SKAVIA Official Invoices & Documents.
/// Uses built-in PDF Helvetica / Helvetica-Bold Type1 fonts and embeds the public verification link.
class PdfInvoiceGenerator {
  static String _escapePdfText(String input) {
    final asciiSafe = input
        .replaceAll('৳', 'BDT ')
        .replaceAll('\r', ' ')
        .replaceAll('\n', ' ')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), ' ');
    return asciiSafe
        .replaceAll(r'\', r'\\')
        .replaceAll('(', r'\(')
        .replaceAll(')', r'\)');
  }

  static Uint8List generateInvoicePdf({
    required String invoiceNumber,
    required String serviceTitle,
    required String clientName,
    required String clientPhone,
    required String specialistName,
    required double baseAmount,
    required double platformFee,
    required double totalAmount,
    required String paymentMethod,
    required String transactionId,
    required DateTime paidAt,
    required String status,
  }) {
    final issuedDate =
        '${paidAt.year.toString().padLeft(4, '0')}-${paidAt.month.toString().padLeft(2, '0')}-${paidAt.day.toString().padLeft(2, '0')}';
    final platformPercent = totalAmount > 0
        ? (platformFee / totalAmount * 100)
        : 0.0;
    final specialistPercent = 100 - platformPercent;
    final verifyUrl =
        '${AppConfig.releaseApiBaseUrl}/verify/${Uri.encodeComponent(invoiceNumber)}';

    final lines = <String>[
      'BT',
      '/F2 18 Tf 50 770 Td (${_escapePdfText("SKAVIA OFFICIAL INVOICE")}) Tj',
      '/F1 10 Tf 0 -18 Td (${_escapePdfText("Every Skill. Every Opportunity. | Escrow Protected Service Receipt")}) Tj',
      '0 -22 Td (${_escapePdfText("Invoice Number: $invoiceNumber")}) Tj',
      '0 -16 Td (${_escapePdfText("Status: $status")}) Tj',
      '0 -16 Td (${_escapePdfText("Issued Date: $issuedDate")}) Tj',
      '0 -24 Td (${_escapePdfText("--------------------------------------------------------------------------")}) Tj',
      '/F2 12 Tf 0 -18 Td (${_escapePdfText("Parties & Service")}) Tj',
      '/F1 10 Tf 0 -16 Td (${_escapePdfText("Client: $clientName${clientPhone.isNotEmpty ? ' ($clientPhone)' : ''}")}) Tj',
      '0 -15 Td (${_escapePdfText("Specialist: $specialistName")}) Tj',
      '0 -15 Td (${_escapePdfText("Service / Milestone: $serviceTitle")}) Tj',
      '0 -24 Td (${_escapePdfText("--------------------------------------------------------------------------")}) Tj',
      '/F2 12 Tf 0 -18 Td (${_escapePdfText("Financial Breakdown (BDT)")}) Tj',
      '/F1 10 Tf 0 -16 Td (${_escapePdfText("Specialist Net Share (${specialistPercent.toStringAsFixed(1)}%): BDT ${baseAmount.toStringAsFixed(2)}")}) Tj',
      '0 -15 Td (${_escapePdfText("SKAVIA Platform & Trust Escrow (${platformPercent.toStringAsFixed(1)}%): BDT ${platformFee.toStringAsFixed(2)}")}) Tj',
      '0 -15 Td (${_escapePdfText("VAT / Tax (Tax Reg. Unconfigured): BDT 0.00")}) Tj',
      '/F2 12 Tf 0 -20 Td (${_escapePdfText("Total Paid ($paymentMethod): BDT ${totalAmount.toStringAsFixed(2)}")}) Tj',
      '/F1 10 Tf 0 -20 Td (${_escapePdfText("Transaction Ref: ${transactionId.isNotEmpty ? transactionId : 'N/A'}")}) Tj',
      '0 -20 Td (${_escapePdfText("Verify Authenticity (non-PII): $verifyUrl")}) Tj',
      '0 -24 Td (${_escapePdfText("Compliant with SKAVIA Marketplace Standards. Escrow released upon Job OTP.")}) Tj',
      'ET',
    ];

    final streamBody = lines.join('\n');
    final objects = <String>[
      '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
      '2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n',
      '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 4 0 R /F2 5 0 R >> >> /Contents 6 0 R >>\nendobj\n',
      '4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n',
      '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>\nendobj\n',
      '6 0 obj\n<< /Length ${utf8.encode(streamBody).length} >>\nstream\n$streamBody\nendstream\nendobj\n',
    ];

    final buffer = StringBuffer('%PDF-1.4\n');
    final offsets = <int>[0];
    for (final obj in objects) {
      offsets.add(utf8.encode(buffer.toString()).length);
      buffer.write(obj);
    }

    final xrefStart = utf8.encode(buffer.toString()).length;
    buffer.writeln('xref');
    buffer.writeln('0 ${objects.length + 1}');
    buffer.writeln('0000000000 65535 f ');
    for (var i = 1; i < offsets.length; i++) {
      buffer.writeln('${offsets[i].toString().padLeft(10, '0')} 00000 n ');
    }
    buffer.writeln('trailer');
    buffer.writeln('<< /Size ${objects.length + 1} /Root 1 0 R >>');
    buffer.writeln('startxref');
    buffer.writeln('$xrefStart');
    buffer.write('%%EOF');

    return Uint8List.fromList(utf8.encode(buffer.toString()));
  }
}
