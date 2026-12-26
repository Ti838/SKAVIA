import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../../../../app/config/app_config.dart';

class FinancialDocumentModel {
  final String documentId;
  final String documentNumber;
  final String documentType;
  final String status;
  final String currency;
  final double subtotalBdt;
  final double platformFeeBdt;
  final double taxBdt;
  final double totalBdt;
  final DateTime issuedAt;

  const FinancialDocumentModel({
    required this.documentId,
    required this.documentNumber,
    required this.documentType,
    required this.status,
    required this.currency,
    required this.subtotalBdt,
    required this.platformFeeBdt,
    required this.taxBdt,
    required this.totalBdt,
    required this.issuedAt,
  });

  factory FinancialDocumentModel.fromJson(Map<String, dynamic> json) {
    return FinancialDocumentModel(
      documentId: json['document_id']?.toString() ?? '',
      documentNumber: json['document_number']?.toString() ?? '',
      documentType: json['document_type']?.toString() ?? 'payment_receipt',
      status: json['status']?.toString() ?? 'Issued',
      currency: json['currency']?.toString() ?? 'BDT',
      subtotalBdt: (json['subtotal_bdt'] as num?)?.toDouble() ?? 0.0,
      platformFeeBdt: (json['platform_fee_bdt'] as num?)?.toDouble() ?? 0.0,
      taxBdt: (json['tax_bdt'] as num?)?.toDouble() ?? 0.0,
      totalBdt: (json['total_bdt'] as num?)?.toDouble() ?? 0.0,
      issuedAt:
          DateTime.tryParse(json['issued_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  String get verificationUrl =>
      '${AppConfig.releaseApiBaseUrl}/verify/${Uri.encodeComponent(documentNumber)}';
}

class FinancialDocumentsRemoteDataSource {
  final http.Client _httpClient;

  FinancialDocumentsRemoteDataSource({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

  Future<String?> _getBearerToken() async {
    try {
      return await FirebaseAuth.instance.currentUser?.getIdToken();
    } catch (_) {
      return null;
    }
  }

  Future<List<FinancialDocumentModel>> fetchMyDocuments({
    String? documentType,
  }) async {
    final token = await _getBearerToken();
    if (token == null || token.isEmpty) return const [];

    final query = (documentType != null && documentType.isNotEmpty)
        ? '?documentType=${Uri.encodeQueryComponent(documentType)}'
        : '';
    final uri = Uri.parse(
      '${AppConfig.releaseApiBaseUrl}/api/public/documents$query',
    );
    final res = await _httpClient
        .get(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(AppConfig.receiveTimeout);

    if (res.statusCode != 200) {
      throw Exception('Could not load your documents. Please try again.');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final list = decoded['documents'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map>()
        .map(
          (m) => FinancialDocumentModel.fromJson(Map<String, dynamic>.from(m)),
        )
        .toList();
  }

  Future<Uint8List> downloadOfficialPdf(
    String documentIdOrNumber, {
    String layout = 'a4',
  }) async {
    final token = await _getBearerToken();
    if (token == null || token.isEmpty) {
      throw Exception('Authentication required to download official PDFs.');
    }
    final safeId = Uri.encodeComponent(documentIdOrNumber);
    final uri = Uri.parse(
      '${AppConfig.releaseApiBaseUrl}/api/public/documents/$safeId/pdf?layout=${Uri.encodeQueryComponent(layout)}',
    );
    final res = await _httpClient
        .get(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/pdf',
          },
        )
        .timeout(AppConfig.receiveTimeout);

    if (res.statusCode != 200) {
      throw Exception('Could not create the PDF. Please try again.');
    }
    return res.bodyBytes;
  }
}
