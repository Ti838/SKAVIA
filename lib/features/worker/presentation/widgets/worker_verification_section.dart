import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/formatters.dart';

class WorkerVerificationBanner extends StatelessWidget {
  final String verificationStatus;

  const WorkerVerificationBanner({super.key, required this.verificationStatus});

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final norm = verificationStatus.trim().toLowerCase();
    final isVerified = norm == 'verified';
    final isPending = norm == 'pending';
    final isRejected = norm == 'rejected';

    final Color bg = isVerified
        ? tokens.softMintBg
        : (isRejected
              ? tokens.errorBg
              : (isPending ? tokens.warningBg : tokens.softBlueBg));
    final Color fg = isVerified
        ? tokens.tealAccent
        : (isRejected
              ? tokens.error
              : (isPending ? tokens.warning : tokens.brandAccent));
    final IconData icon = isVerified
        ? Icons.verified_rounded
        : (isRejected
              ? Icons.error_outline_rounded
              : (isPending
                    ? Icons.hourglass_top_rounded
                    : Icons.badge_outlined));
    final String heading = isVerified
        ? context.pick('Verified Specialist', 'যাচাইকৃত বিশেষজ্ঞ')
        : (isRejected
              ? context.pick(
                  'Verification Resubmission Needed',
                  'আবার কাগজপত্র জমা দিতে হবে',
                )
              : (isPending
                    ? context.pick('Verification Under Review', 'যাচাই চলছে')
                    : context.pick(
                        'Identity Not Verified Yet',
                        'পরিচয় এখনও যাচাই হয়নি',
                      )));
    final String subtitle = isVerified
        ? context.pick(
            'Your identity and trade credentials are verified by SKAVIA.',
            'আপনার পরিচয় ও কাজের কাগজপত্র SKAVIA যাচাই করেছে।',
          )
        : (isRejected
              ? context.pick(
                  'Please review and resubmit valid NID or trade documentation.',
                  'দেখে নিয়ে সঠিক এনআইডি বা কাজের কাগজপত্র আবার জমা দিন।',
                )
              : (isPending
                    ? context.pick(
                        'Your submitted documents are being reviewed by SKAVIA.',
                        'আপনার জমা দেওয়া কাগজপত্র SKAVIA যাচাই করছে।',
                      )
                    : context.pick(
                        'Submit your NID and trade documents to unlock verified status.',
                        'যাচাইকৃত হতে আপনার এনআইডি ও কাজের কাগজপত্র জমা দিন।',
                      )));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: fg.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, color: fg, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  heading,
                  style: TextStyle(
                    fontFamily: AppTypography.headingFont,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: tokens.secondaryText,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class WorkerDocumentUploadSection extends StatelessWidget {
  final bool nidUploaded;
  final String nidStatusLabel;
  final VoidCallback onToggleNid;
  final bool certUploaded;
  final int certificateCount;
  final VoidCallback onToggleCert;

  const WorkerDocumentUploadSection({
    super.key,
    required this.nidUploaded,
    this.nidStatusLabel = '',
    required this.onToggleNid,
    required this.certUploaded,
    this.certificateCount = 0,
    required this.onToggleCert,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.pick(
            'Verification Documents & Identity',
            'পরিচয় ও যাচাইয়ের কাগজপত্র',
          ),
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final stackVertically =
                constraints.maxWidth < 300 || textScale > 1.3;

            final nidCard = _buildDocUploadCard(
              context,
              title: context.pick('NID Card', 'এনআইডি কার্ড'),
              statusText: nidStatusLabel.isNotEmpty
                  ? nidStatusLabel
                  : (nidUploaded
                        ? context.pick('Submitted', 'জমা হয়েছে')
                        : context.pick('Tap to Verify', 'যাচাই করতে চাপুন')),
              isUploaded: nidUploaded,
              icon: Icons.badge_rounded,
              onTap: onToggleNid,
            );

            final certCard = _buildDocUploadCard(
              context,
              title: context.pick('Trade Certificates', 'কাজের সার্টিফিকেট'),
              statusText: certificateCount > 0
                  ? context.pick(
                      '$certificateCount Uploaded • Add',
                      '${Formatters.toBengaliDigits(certificateCount)}টি আপলোড হয়েছে • যোগ করুন',
                    )
                  : (certUploaded
                        ? context.pick(
                            'Submitted • Add',
                            'জমা হয়েছে • যোগ করুন',
                          )
                        : context.pick('Tap to Upload', 'আপলোড করতে চাপুন')),
              isUploaded: certUploaded || certificateCount > 0,
              icon: Icons.assignment_turned_in_rounded,
              onTap: onToggleCert,
            );

            if (stackVertically) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [nidCard, const SizedBox(height: 10), certCard],
              );
            }

            return Row(
              children: [
                Expanded(child: nidCard),
                const SizedBox(width: 12),
                Expanded(child: certCard),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildDocUploadCard(
    BuildContext context, {
    required String title,
    required String statusText,
    required bool isUploaded,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUploaded ? tokens.softBlueBg : tokens.subtleCardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isUploaded ? tokens.brandAccent : tokens.border,
          ),
        ),
        child: Column(
          children: [
            Icon(
              isUploaded ? Icons.check_circle_rounded : icon,
              color: isUploaded ? AppColors.statusActive : tokens.secondaryText,
              size: 26,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTypography.headingFont,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              statusText,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isUploaded ? AppColors.statusActive : tokens.brandAccent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
