import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/core/utils/pdf_invoice_generator.dart';
import 'package:skavia/features/billing/presentation/controllers/payment_controller.dart';
import 'package:skavia/features/chat/data/datasources/chat_remote_datasource.dart';
import 'package:skavia/features/matching/domain/services/matching_scoring_engine.dart';

void main() {
  group('Phase 5 & 6 Verification — PDF Invoice, Matching & Chat Integrity', () {
    test(
      'PdfInvoiceGenerator produces valid PDF 1.4 bytes with itemized figures',
      () {
        final bytes = PdfInvoiceGenerator.generateInvoicePdf(
          invoiceNumber: 'INV-202612-ABCDEF12',
          serviceTitle: 'Industrial HVAC Servicing',
          clientName: 'Tariqul Islam',
          clientPhone: '01711223344',
          specialistName: 'Kamrul Hasan',
          baseAmount: 2125.0,
          platformFee: 375.0,
          totalAmount: 2500.0,
          paymentMethod: 'bKash',
          transactionId: 'SKV-998877',
          paidAt: DateTime(2026, 12, 3),
          status: 'Paid & Escrowed',
        );

        final content = utf8.decode(bytes);
        expect(content, startsWith('%PDF-1.4\n'));
        expect(content, endsWith('%%EOF'));
        expect(content, contains('INV-202612-ABCDEF12'));
        expect(content, contains('BDT 2500.00'));
        expect(content, contains('BDT 2125.00'));
        expect(content, contains('BDT 375.00'));
        expect(content, contains('SKV-998877'));
      },
    );

    test('PaymentController Option A maintains workerAmount + skaviaFee == totalAmount', () {
      final controller = PaymentController();
      final split = controller.calculateFeeSplit(3333.0);
      expect(split['totalAmount'], equals(3333.0));
      expect(
        split['workerAmount']! + split['skaviaFee']!,
        closeTo(3333.0, 0.0001),
      );
    });

    test('MatchingScoringEngine ranks verified higher-rated candidates above unverified', () {
      final matches = MatchingScoringEngine.rankCandidates(
        requirementId: '00000000-0000-4000-8000-000000000001',
        requirementZone: 'Gulshan, Dhaka',
        clientBudget: 2500.0,
        rawWorkers: [
          {
            'worker_profile_id': 'wp-1',
            'user_id': 'u-1',
            'full_name': 'Unverified Tech',
            'title': 'Technician',
            'location': 'Mirpur, Dhaka',
            'expected_rate': 2500.0,
            'rating_average': 3.5,
            'total_reviews': 2,
            'completed_jobs': 1,
            'is_verified': false,
          },
          {
            'worker_profile_id': 'wp-2',
            'user_id': 'u-2',
            'full_name': 'Verified Specialist',
            'title': 'Master Electrician',
            'location': 'Gulshan, Dhaka',
            'expected_rate': 2400.0,
            'rating_average': 4.9,
            'total_reviews': 30,
            'completed_jobs': 45,
            'is_verified': true,
          },
        ],
      );

      expect(matches.length, equals(2));
      expect(matches.first.workerProfileId, equals('wp-2'));
      expect(matches.first.matchScore, greaterThan(matches.last.matchScore));
    });

    test(
      'ChatRemoteDataSource rejects non-backend conversation fallback cleanly',
      () async {
        final ds = ChatRemoteDataSource();
        await expectLater(
          ds.getOrCreateConversation(
            currentUserId: 'worker-u1',
            otherUserId: 'client_Placeholder',
            serviceRequestId: 'non-uuid-req',
          ),
          throwsStateError,
        );
      },
    );
  });
}
