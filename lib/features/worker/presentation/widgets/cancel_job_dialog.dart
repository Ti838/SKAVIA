import 'package:flutter/material.dart';

import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/uuid_util.dart';
import '../../../../shared/dialogs/confirmation_dialog.dart';
import '../../data/datasources/worker_remote_datasource.dart';

/// Lets a specialist give up a booking before the work starts. The database
/// tells the customer and raises a refund for an online payment. Returns true
/// when the booking was cancelled.
Future<bool> confirmAndCancelJob(BuildContext context, String bookingId) async {
  if (!UuidUtil.isValidUuid(bookingId)) return false;
  final confirmed = await ConfirmationDialog.show(
    context,
    title: pickText('Cancel this job?', 'কাজটি বাতিল করবেন?'),
    message: pickText(
      'The customer is told at once, and any online payment goes to refund.',
      'গ্রাহক সঙ্গে সঙ্গে জানতে পারবেন, আর অনলাইন পেমেন্ট থাকলে রিফান্ডে যাবে।',
    ),
    confirmText: pickText('Cancel job', 'কাজ বাতিল করুন'),
    cancelText: pickText('Keep job', 'কাজ রাখুন'),
    isDestructive: true,
  );
  if (confirmed != true || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  final result = await WorkerRemoteDataSource().transitionBookingStatus(
    serviceRequestId: bookingId,
    newStatus: 'Cancelled',
    reason: 'Cancelled by specialist',
  );
  final done = result['success'] == true;
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        done
            ? pickText('Job cancelled.', 'কাজ বাতিল হয়েছে।')
            : localizedOrNull(result['error']) ??
                  pickText(
                    'Could not cancel the job.',
                    'কাজ বাতিল করা যায়নি।',
                  ),
      ),
    ),
  );
  return done;
}
