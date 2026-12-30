import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/app/theme/app_theme.dart';
import 'package:skavia/core/constants/database_tables.dart';
import 'package:skavia/features/billing/presentation/screens/checkout_escrow_screen.dart';
import 'package:skavia/features/chat/data/models/booking_quote_model.dart';
import 'package:skavia/features/chat/data/models/chat_message_model.dart';
import 'package:skavia/features/chat/presentation/widgets/booking_quote_card.dart';
import 'package:skavia/features/chat/presentation/widgets/quote_proposal_sheet.dart';
import 'package:skavia/features/customer/presentation/screens/booking_confirmation_screen.dart';

Widget _wrapWithTheme(Widget child) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    home: Scaffold(body: child),
  );
}

void main() {
  group('Booking -> Chat -> Quote -> Payment Workflow Tests', () {
    test('DatabaseTables exposes bookingQuotes table constant', () {
      expect(DatabaseTables.bookingQuotes, 'booking_quotes');
    });

    test('ChatMessageModel parses quote_id and message_type cleanly', () {
      final msg = ChatMessageModel.fromJson({
        'message_id': 'm-1',
        'conversation_id': 'c-1',
        'sender_id': 'u-worker',
        'message_text': 'Price Proposal: BDT 2,500',
        'quote_id': 'q-1',
        'message_type': 'quote',
        'is_read': false,
        'created_at': '2026-12-20T08:00:00Z',
      });
      expect(msg.quoteId, 'q-1');
      expect(msg.messageType, 'quote');
    });

    test('BookingQuoteModel parses status flags and metadata accurately', () {
      final pending = BookingQuoteModel.fromJson({
        'quote_id': 'q-1',
        'service_request_id': 'sr-1',
        'proposed_by_user_id': 'u-worker',
        'proposer_role': 'worker',
        'amount_bdt': 2500,
        'breakdown': 'Labor 2000 + Cable 500',
        'terms': 'Includes 7-day warranty',
        'status': 'Pending',
        'created_at': '2026-12-20T08:00:00Z',
      });
      expect(pending.isPending, isTrue);
      expect(pending.isAccepted, isFalse);
      expect(pending.isWorkerProposal, isTrue);
      expect(pending.amountBdt, 2500);
      expect(pending.breakdown, 'Labor 2000 + Cable 500');
      expect(pending.terms, 'Includes 7-day warranty');

      final accepted = BookingQuoteModel.fromJson({
        'quote_id': 'q-2',
        'service_request_id': 'sr-1',
        'proposed_by_user_id': 'u-worker',
        'proposer_role': 'worker',
        'amount_bdt': 2200,
        'status': 'Accepted',
        'created_at': '2026-12-20T08:05:00Z',
      });
      expect(accepted.isAccepted, isTrue);
      expect(accepted.isPending, isFalse);
    });

    test(
      'BookingNegotiationSummary enforces payment gate before price agreement',
      () {
        for (final st in [
          'PendingWorkerQuote',
          'AwaitingCustomerAcceptance',
          'CounteredByCustomer',
          'Rejected',
        ]) {
          final summary = BookingNegotiationSummary(
            serviceRequestId: 'sr-1',
            clientId: 'u-client',
            status: 'Requested',
            negotiationStatus: st,
            paymentStatus: 'Pending',
            agreedPrice: st == 'AwaitingCustomerAcceptance' ? 0 : 1500,
            estimatedPrice: 1500,
          );
          expect(
            summary.canActivatePayment,
            isFalse,
            reason: 'Payment must stay blocked when negotiation_status=$st',
          );
          expect(summary.canNegotiate, isTrue);
        }
      },
    );

    test('BookingNegotiationSummary unlocks payment only after mutual agreement and locks after payment', () {
      final agreed = BookingNegotiationSummary(
        serviceRequestId: 'sr-1',
        clientId: 'u-client',
        status: 'AwaitingPayment',
        negotiationStatus: 'Agreed',
        paymentStatus: 'Pending',
        agreedPrice: 2200,
        agreedPriceAcceptedAt: DateTime.utc(2026, 12, 20, 8, 10),
      );
      expect(agreed.isPriceAgreed, isTrue);
      expect(agreed.isPaid, isFalse);
      expect(agreed.canActivatePayment, isTrue);
      expect(agreed.canNegotiate, isFalse);

      final paid = BookingNegotiationSummary(
        serviceRequestId: 'sr-1',
        clientId: 'u-client',
        status: 'Accepted',
        negotiationStatus: 'Agreed',
        paymentStatus: 'EscrowHeld',
        agreedPrice: 2200,
        agreedPriceAcceptedAt: DateTime.utc(2026, 12, 20, 8, 10),
      );
      expect(paid.isPaid, isTrue);
      expect(paid.canActivatePayment, isFalse);
      expect(paid.canNegotiate, isFalse);

      final cash = BookingNegotiationSummary(
        serviceRequestId: 'sr-1',
        clientId: 'u-client',
        status: 'Accepted',
        negotiationStatus: 'Agreed',
        paymentStatus: 'CashPending',
        agreedPrice: 2200,
        agreedPriceAcceptedAt: DateTime.utc(2026, 12, 20, 8, 10),
      );
      expect(cash.isCashPending, isTrue);
      expect(cash.canActivatePayment, isFalse);
    });

    testWidgets(
      'BookingQuoteCard shows Accept/Counter/Reject for Customer on pending Worker quote',
      (tester) async {
        var accepted = false;
        var countered = false;
        var rejected = false;

        final quote = BookingQuoteModel(
          quoteId: 'q-1',
          serviceRequestId: 'sr-1',
          proposedByUserId: 'u-worker',
          proposerRole: 'worker',
          amountBdt: 2500,
          breakdown: 'Diagnostic + Capacitor replacement',
          terms: 'Same-day completion',
          status: 'Pending',
          createdAt: DateTime.utc(2026, 12, 20, 8, 0),
        );

        await tester.pumpWidget(
          _wrapWithTheme(
            BookingQuoteCard(
              quote: quote,
              isCurrentUserCustomer: true,
              onAccept: () => accepted = true,
              onCounterOrRevise: () => countered = true,
              onReject: () => rejected = true,
            ),
          ),
        );

        expect(find.text('Accept'), findsOneWidget);
        expect(find.text('Counter'), findsOneWidget);
        expect(find.text('Reject'), findsOneWidget);

        await tester.tap(find.text('Accept'));
        expect(accepted, isTrue);
        await tester.tap(find.text('Counter'));
        expect(countered, isTrue);
        await tester.tap(find.text('Reject'));
        expect(rejected, isTrue);
      },
    );

    testWidgets(
      'BookingQuoteCard hides Accept button when Worker views own pending quote',
      (tester) async {
        final quote = BookingQuoteModel(
          quoteId: 'q-1',
          serviceRequestId: 'sr-1',
          proposedByUserId: 'u-worker',
          proposerRole: 'worker',
          amountBdt: 2500,
          status: 'Pending',
          createdAt: DateTime.utc(2026, 12, 20, 8, 0),
        );

        await tester.pumpWidget(
          _wrapWithTheme(
            BookingQuoteCard(
              quote: quote,
              isCurrentUserCustomer: false,
              onAccept: () {},
            ),
          ),
        );

        expect(find.text('Accept'), findsNothing);
      },
    );

    testWidgets(
      'BookingQuoteCard shows Revise Quote & Reject when Worker views pending Customer counter-offer',
      (tester) async {
        var revised = false;
        final quote = BookingQuoteModel(
          quoteId: 'q-2',
          serviceRequestId: 'sr-1',
          proposedByUserId: 'u-customer',
          proposerRole: 'customer',
          amountBdt: 2000,
          status: 'Pending',
          createdAt: DateTime.utc(2026, 12, 20, 8, 2),
        );

        await tester.pumpWidget(
          _wrapWithTheme(
            BookingQuoteCard(
              quote: quote,
              isCurrentUserCustomer: false,
              onCounterOrRevise: () => revised = true,
              onReject: () {},
            ),
          ),
        );

        expect(find.text('Revise Quote'), findsOneWidget);
        expect(find.text('Reject'), findsOneWidget);
        await tester.tap(find.text('Revise Quote'));
        expect(revised, isTrue);
      },
    );

    testWidgets(
      'QuoteProposalSheet validates positive amount before returning result',
      (tester) async {
        await tester.pumpWidget(
          _wrapWithTheme(const QuoteProposalSheet(isCounterOffer: false)),
        );

        await tester.tap(find.text('Send Quote Proposal'));
        await tester.pump();
        expect(find.textContaining('valid amount'), findsOneWidget);
      },
    );

    testWidgets(
      'BookingConfirmationScreen provides Date/Time pickers, Estimated Rate label, and opens Chat without upfront payment',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const BookingConfirmationScreen(
              workerProfileId: 'wp-1',
              workerName: 'Jahangir Alam Sikder',
              tradeTitle: 'Industrial & Home Electrical Engineer',
              hourlyRate: 2000,
              jobTitle: 'Panel Wiring',
              location: 'Dhanmondi, Dhaka',
            ),
          ),
        );

        expect(find.text('Preferred Schedule'), findsOneWidget);
        expect(find.text('Date'), findsOneWidget);
        expect(find.text('Time'), findsOneWidget);
        expect(find.text('Estimated Rate (Not Final Price)'), findsOneWidget);
        expect(find.text('Send Request & Open Chat'), findsOneWidget);
        expect(find.text('How would you like to pay?'), findsNothing);
      },
    );

    testWidgets(
      'CheckoutEscrowScreen renders and disables Pay button when amount is zero',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const CheckoutEscrowScreen(
              title: 'Electrical Service',
              amount: 0,
              specialistName: 'Jahangir Alam Sikder',
              location: 'Dhaka',
            ),
          ),
        );

        expect(find.text('Checkout & Payment'), findsOneWidget);
        final button = tester.widget<ElevatedButton>(
          find.byType(ElevatedButton).first,
        );
        expect(button.onPressed, isNull);
      },
    );

    for (final entry in <String, Size>{
      'desktop 1280x720': const Size(1280, 720),
      'desktop 1440x900': const Size(1440, 900),
      'desktop 1920x1080': const Size(1920, 1080),
      'mobile 360x800': const Size(360, 800),
      'mobile 390x844': const Size(390, 844),
      'mobile 412x915': const Size(412, 915),
    }.entries) {
      testWidgets(
        'BookingConfirmationScreen & CheckoutEscrowScreen render cleanly at ${entry.key}',
        (tester) async {
          tester.view.physicalSize = entry.value;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() => tester.view.resetPhysicalSize());

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.lightTheme,
              home: const BookingConfirmationScreen(
                workerProfileId: 'wp-1',
                workerName: 'Jahangir Alam Sikder',
                tradeTitle: 'Industrial & Home Electrical Engineer',
                hourlyRate: 2000,
                jobTitle: 'Panel Wiring',
                location: 'Dhanmondi, Dhaka',
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.text('Send Request & Open Chat'), findsOneWidget);

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.darkTheme,
              home: const CheckoutEscrowScreen(
                title: 'Electrical Service',
                amount: 2000,
                specialistName: 'Jahangir Alam Sikder',
                location: 'Dhaka',
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.text('Checkout & Payment'), findsOneWidget);
        },
      );
    }
  });
}
