import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../data/datasources/worker_remote_datasource.dart';
import '../widgets/cash_commission_note.dart';
import '../widgets/earnings_metric_tile.dart';
import '../widgets/worker_balance_card.dart';
import '../widgets/worker_withdrawal_sheet.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

/// Screen displaying Worker Earnings, Escrow Releases, and bKash/Nagad Payouts.
/// Pulls authoritative live balances from Supabase RPC `get_worker_wallet_summary`
/// and creates real `payout_requests` via `request_worker_payout`.
class WorkerEarningsScreen extends StatefulWidget {
  const WorkerEarningsScreen({super.key});

  @override
  State<WorkerEarningsScreen> createState() => _WorkerEarningsScreenState();
}

class _WorkerEarningsScreenState extends State<WorkerEarningsScreen> {
  double _availableBalance = 0.0;
  double _pendingEscrow = 0.0;
  double _totalEarned = 0.0;
  double _commissionDue = 0.0;
  double _refundRecoveryDue = 0.0;
  bool _isLoading = true;
  bool _isSubmittingWithdrawal = false;
  String? _loadError;
  String? _defaultPhone;
  List<Map<String, dynamic>> _transactions = [];

  @override
  void initState() {
    super.initState();
    _fetchRealEarnings();
  }

  Future<void> _fetchRealEarnings() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      User? user;
      try {
        user = FirebaseAuth.instance.currentUser;
      } catch (_) {
        user = null;
      }

      final client = tryGetSupabaseClient();
      if (user != null && client != null) {
        Map<String, dynamic>? userRow;
        try {
          final privateProfile = await client.rpc('get_my_private_profile');
          if (privateProfile is Map &&
              privateProfile['user_id']?.toString() == user.uid) {
            userRow = Map<String, dynamic>.from(privateProfile);
          }
        } catch (_) {
          try {
            userRow = await client
                .from('users')
                .select('phone')
                .eq('user_id', user.uid)
                .maybeSingle();
          } catch (_) {}
        }
        _defaultPhone = userRow?['phone']?.toString() ?? user.phoneNumber;

        final ds = WorkerRemoteDataSource(client: client);
        String? workerProfileId;
        double available = 0.0;
        double pending = 0.0;
        double total = 0.0;
        double commissionDue = 0.0;
        double refundRecoveryDue = 0.0;
        bool summaryLoaded = false;

        try {
          final summary = await ds.getWalletSummary();
          if (summary['success'] == true) {
            summaryLoaded = true;
            workerProfileId = summary['worker_profile_id']?.toString();
            available =
                (summary['available_balance'] as num?)?.toDouble() ?? 0.0;
            pending = (summary['pending_escrow'] as num?)?.toDouble() ?? 0.0;
            total = (summary['total_earned'] as num?)?.toDouble() ?? 0.0;
            commissionDue =
                (summary['commission_due_balance'] as num?)?.toDouble() ?? 0.0;
            refundRecoveryDue =
                (summary['refund_recovery_due_balance'] as num?)?.toDouble() ??
                0.0;
          }
        } catch (_) {
          // Graceful fallback query when DB is pre-migration
        }

        if (workerProfileId == null) {
          final profileRes = await client
              .from('worker_profiles')
              .select('worker_profile_id')
              .eq('user_id', user.uid)
              .maybeSingle();
          workerProfileId = profileRes?['worker_profile_id']?.toString();
        }

        if (workerProfileId != null && workerProfileId.isNotEmpty) {
          final earningsRes = await client
              .from('worker_earnings')
              .select('earning_id, amount, status, created_at')
              .eq('worker_profile_id', workerProfileId)
              .order('created_at', ascending: false);

          double fallbackAvail = 0.0;
          double fallbackPend = 0.0;
          double fallbackTotal = 0.0;
          final earningsTx = <Map<String, dynamic>>[];

          for (final row in earningsRes) {
            final amount = (row['amount'] as num?)?.toDouble() ?? 0.0;
            final status = row['status']?.toString() ?? 'Pending';
            if (status == 'Available') {
              fallbackAvail += amount;
              fallbackTotal += amount;
            } else if (status == 'Withdrawn') {
              fallbackTotal += amount;
            } else if (status == 'Pending') {
              fallbackPend += amount;
            }
            earningsTx.add({
              'transaction_id': row['earning_id']?.toString() ?? '',
              'amount': amount,
              'transaction_type': pickText(
                'Credit ($status)',
                'জমা (${localizedText((status).toString())})',
              ),
              'status': status,
              'created_at': row['created_at'],
            });
          }

          final payoutRes = await client
              .from('payout_requests')
              .select(
                'payout_id, amount, channel, destination_account, status, created_at',
              )
              .eq('worker_profile_id', workerProfileId)
              .order('created_at', ascending: false)
              .limit(25);

          double openReserves = 0.0;
          final payoutTx = <Map<String, dynamic>>[];
          for (final row in payoutRes) {
            final amt = (row['amount'] as num?)?.toDouble().abs() ?? 0.0;
            final pStatus = row['status']?.toString() ?? 'Requested';
            if (pStatus == 'Requested' ||
                pStatus == 'PendingApproval' ||
                pStatus == 'Approved' ||
                pStatus == 'Processing') {
              openReserves += amt;
            }
            final dest = row['destination_account']?.toString() ?? '';
            payoutTx.add({
              'transaction_id': row['payout_id']?.toString() ?? '',
              'amount': -amt,
              'transaction_type': dest.isNotEmpty
                  ? pickText(
                      'Withdrawal (${row['channel'] ?? 'bKash'} • $dest)',
                      'উত্তোলন (${row['channel'] ?? 'bKash'} • $dest)',
                    )
                  : pickText(
                      'Withdrawal (${row['channel'] ?? 'bKash'})',
                      'উত্তোলন (${row['channel'] ?? 'bKash'})',
                    ),
              'status': pStatus,
              'created_at': row['created_at'],
            });
          }

          double fallbackCommissionDue = 0.0;
          try {
            final ledgerRes = await client
                .from('worker_commission_ledger')
                .select('entry_type, amount_bdt')
                .eq('worker_profile_id', workerProfileId);
            double dueTotal = 0.0;
            double offsetTotal = 0.0;
            for (final row in ledgerRes) {
              final amt = (row['amount_bdt'] as num?)?.toDouble() ?? 0.0;
              if (row['entry_type'] == 'CASH_COMMISSION_DUE') {
                dueTotal += amt;
              } else if (row['entry_type'] == 'EARNINGS_OFFSET_APPLIED') {
                offsetTotal += amt;
              }
            }
            fallbackCommissionDue = (dueTotal - offsetTotal).clamp(
              0.0,
              double.infinity,
            );
          } catch (_) {
            // Optional pre-migration fallback
          }

          double fallbackRefundRecoveryDue = 0.0;
          try {
            final refundLedgerRes = await client
                .from('worker_refund_recovery_ledger')
                .select('entry_type, amount_bdt')
                .eq('worker_profile_id', workerProfileId);
            double dueTotal = 0.0;
            double offsetTotal = 0.0;
            for (final row in refundLedgerRes) {
              final amt = (row['amount_bdt'] as num?)?.toDouble() ?? 0.0;
              if (row['entry_type'] == 'RECOVERY_DUE') {
                dueTotal += amt;
              }
              if (row['entry_type'] == 'EARNINGS_OFFSET_APPLIED') {
                offsetTotal += amt;
              }
            }
            fallbackRefundRecoveryDue = (dueTotal - offsetTotal).clamp(
              0.0,
              double.infinity,
            );
          } catch (_) {
            // New recovery ledger is optional until the refund migration is applied.
          }

          if (!summaryLoaded) {
            available = (fallbackAvail - openReserves - fallbackCommissionDue)
                .clamp(0.0, double.infinity);
            pending = fallbackPend;
            total = fallbackTotal;
            commissionDue = fallbackCommissionDue;
            refundRecoveryDue = fallbackRefundRecoveryDue;
          }

          final recoveryTx = <Map<String, dynamic>>[];
          try {
            final recoveryRows = await client
                .from('worker_refund_recovery_ledger')
                .select('ledger_id, entry_type, amount_bdt, created_at')
                .eq('worker_profile_id', workerProfileId)
                .eq('entry_type', 'EARNINGS_OFFSET_APPLIED')
                .order('created_at', ascending: false)
                .limit(50);
            for (final row in recoveryRows) {
              final amount = (row['amount_bdt'] as num?)?.toDouble() ?? 0.0;
              recoveryTx.add({
                'transaction_id': row['ledger_id']?.toString() ?? '',
                'amount': -amount,
                'transaction_type': pickText(
                  'Refund recovery offset',
                  'রিফান্ড বাবদ সমন্বয়',
                ),
                'status': 'Applied to verified earnings',
                'created_at': row['created_at'],
              });
            }
          } catch (_) {
            // Keep the wallet summary usable if the recovery ledger is unavailable.
          }

          final merged = [...payoutTx, ...earningsTx, ...recoveryTx];
          merged.sort((a, b) {
            final da =
                DateTime.tryParse(a['created_at']?.toString() ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0);
            final db =
                DateTime.tryParse(b['created_at']?.toString() ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0);
            return db.compareTo(da);
          });

          _transactions = merged;
          _availableBalance = available;
          _pendingEscrow = pending;
          _totalEarned = total;
          _commissionDue = commissionDue;
          _refundRecoveryDue = refundRecoveryDue;
        }
      }
    } catch (e) {
      debugPrint('Error fetching worker earnings: $e');
      _loadError = e.toString();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submitRealWithdrawal(
    double amount,
    String method,
    String destination,
  ) async {
    if (_isSubmittingWithdrawal) return;
    final client = tryGetSupabaseClient();
    if (client == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Active connection required to submit a payout request.',
              'টাকা তোলার অনুরোধ পাঠাতে ইন্টারনেট সংযোগ লাগবে।',
            ),
          ),
          backgroundColor: context.skavia.error,
        ),
      );
      return;
    }

    setState(() => _isSubmittingWithdrawal = true);
    try {
      final ds = WorkerRemoteDataSource(client: client);
      final res = await ds.requestPayout(
        amount: amount,
        channel: method,
        destinationAccount: destination,
      );

      if (!mounted) return;
      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              pickText(
                'Payout request of ৳ ${Formatters.localizeDigits(amount.toStringAsFixed(0))} via $method ($destination) queued for Maker-Checker review.',
                '$method ($destination)-এ ৳ ${Formatters.toBengaliDigits(amount.toStringAsFixed(0))} তোলার অনুরোধ পর্যালোচনার অপেক্ষায় আছে।',
              ),
            ),
            backgroundColor: context.skavia.success,
          ),
        );
        await _fetchRealEarnings();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              localizedOrNull(res['error']) ??
                  pickText(
                    'Could not submit withdrawal request.',
                    'টাকা তোলার অনুরোধ জমা দেওয়া যায়নি।',
                  ),
            ),
            backgroundColor: context.skavia.error,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Withdrawal request failed. ${userErrorText(e)}',
              'টাকা তোলার অনুরোধ হয়নি। ${userErrorText(e)}',
            ),
          ),
          backgroundColor: context.skavia.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmittingWithdrawal = false);
    }
  }

  void _showWithdrawModal() {
    if (_availableBalance <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'No available settled balance to withdraw yet. Complete jobs or wait for escrow release.',
              'তোলার মতো টাকা এখনও জমা হয়নি। কাজ শেষ করুন অথবা এসক্রো ছাড় হওয়া পর্যন্ত অপেক্ষা করুন।',
            ),
          ),
        ),
      );
      return;
    }
    WorkerWithdrawalSheet.show(
      context,
      availableBalance: _availableBalance,
      initialDestination: _defaultPhone,
      onSubmitWithdrawal: _submitRealWithdrawal,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    return Scaffold(
      backgroundColor: tokens.canvasBg,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          context.pick('Earnings & Payouts', 'আয় ও টাকা উত্তোলন'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverToBoxAdapter(
            child: Column(
              children: [
                WorkerBalanceCard(
                  availableBalance: _availableBalance,
                  pendingEscrow: _pendingEscrow,
                  totalEarned: _totalEarned,
                  commissionDue: _commissionDue,
                  refundRecoveryDue: _refundRecoveryDue,
                ),
                const SizedBox(height: AppDimensions.paddingSmall),
              ],
            ),
          ),
        ],
        body: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: tokens.sheetBg,
            borderRadius: AppDimensions.roundedSheetTop,
          ),
          child: _isLoading
              ? Center(
                  child: CircularProgressIndicator(color: tokens.brandAccent),
                )
              : RefreshIndicator(
                  onRefresh: _fetchRealEarnings,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppDimensions.paddingLarge),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_loadError != null)
                          Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.errorBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  color: tokens.error,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    context.pick(
                                      'Could not refresh wallet summary.',
                                      'ওয়ালেটের হিসাব রিফ্রেশ করা যায়নি।',
                                    ),
                                    style: TextStyle(fontSize: 12.5),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _fetchRealEarnings,
                                  child: Text(
                                    context.pick('Retry', 'আবার চেষ্টা করুন'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        SizedBox(
                          width: double.infinity,
                          child: AppButton(
                            text: _availableBalance > 0
                                ? context.pick(
                                    'Request payout',
                                    'টাকা তোলার অনুরোধ করুন',
                                  )
                                : context.pick(
                                    'No balance to withdraw',
                                    'তোলার মতো টাকা নেই',
                                  ),
                            isLoading: _isSubmittingWithdrawal,
                            onPressed: _isSubmittingWithdrawal
                                ? null
                                : _showWithdrawModal,
                          ),
                        ),
                        if (_commissionDue > 0) ...[
                          const SizedBox(height: AppDimensions.paddingMedium),
                          CashCommissionNote(due: _commissionDue),
                        ],
                        const SizedBox(height: AppDimensions.paddingXLarge),

                        Text(
                          context.pick(
                            'Recent Transactions & Escrow',
                            'সাম্প্রতিক লেনদেন ও এসক্রো',
                          ),
                          style: AppTypography.titleMedium.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: AppDimensions.paddingMedium),

                        if (_transactions.isEmpty)
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 32),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.receipt_long_rounded,
                                    size: 56,
                                    color: tokens.mutedText,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    context.pick(
                                      'No transactions yet',
                                      'এখনও কোনো লেনদেন নেই',
                                    ),
                                    textAlign: TextAlign.center,
                                    style: AppTypography.titleMedium.copyWith(
                                      color: colorScheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    context.pick(
                                      'When you complete jobs, earnings will appear here.',
                                      'কাজ শেষ করলে আপনার আয় এখানে দেখা যাবে।',
                                    ),
                                    style: AppTypography.bodySmall.copyWith(
                                      color: tokens.secondaryText,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          ..._transactions.map(
                            (tx) => EarningsTransactionTile(transaction: tx),
                          ),
                        const SizedBox(height: AppDimensions.paddingLarge),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
