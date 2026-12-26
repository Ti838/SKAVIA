part of 'nid_verification_screen.dart';

/// The status banner, the details and the form.
mixin _NidVerificationScreenStateSections
    on _NidVerificationScreenStateBase, _NidVerificationScreenStateActions {
  Widget _buildStatusOverviewBanner(
    BuildContext context,
    NidStatus status,
    bool isBn,
  ) {
    final tokens = context.skavia;
    final colorScheme = Theme.of(context).colorScheme;

    final (color, icon, title, desc) = switch (status) {
      NidStatus.verified => (
        AppColors.successGreen,
        Icons.verified_rounded,
        isBn ? 'এনআইডি সফলভাবে যাচাইকৃত' : 'National ID Verified',
        isBn
            ? 'আপনার প্রোফাইলে অফিসিয়াল ভেরিফাইড ব্যাজ সক্রিয় রয়েছে।'
            : 'Your account is officially verified with government-issued NID.',
      ),
      NidStatus.pending => (
        AppColors.warningAmber,
        Icons.hourglass_top_rounded,
        isBn ? 'ভেরিফিকেশন পর্যালোচনায় রয়েছে' : 'Verification Under Review',
        isBn ? 'আমাদের ট্রাস্ট অ্যান্ড সেফটি টিম আপনার ডকুমেন্ট পরীক্ষা করছে।' : 'Your submitted NID documents are currently being checked by our compliance desk.',
      ),
      NidStatus.rejected => (
        AppColors.errorRed,
        Icons.error_outline_rounded,
        isBn ? 'ভেরিফিকেশন বাতিল হয়েছে' : 'Verification Action Needed',
        isBn
            ? 'তথ্য বা ডকুমেন্টে সমস্যা ছিল। অনুগ্রহ করে সঠিক তথ্যসহ পুনরায় সাবমিট করুন।'
            : 'Review feedback was provided. Please inspect the remarks and resubmit valid NID.',
      ),
      NidStatus.unverified => (
        AppColors.primaryRoyal,
        Icons.shield_outlined,
        isBn ? 'এনআইডি যাচাই সম্পন্ন করুন' : 'Verify Your Identity',
        isBn
            ? 'স্মার্ট এনআইডি যাচাই করে প্রোফাইলে ট্রাস্ট ব্যাজ ও নিরাপদ সেবা নিশ্চিত করুন।'
            : 'Send your NID so our team can review your profile.',
      ),
    };

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: AppTypography.headingFont,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 12,
                    color: tokens.secondaryText,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusDetails(
    BuildContext context,
    NidStatus status,
    bool isBn,
  ) {
    final tokens = context.skavia;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isBn ? 'যাচাইকরণ বিবরণ' : 'Verification Record Details',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 16),
          _buildInfoRow(
            isBn ? 'এনআইডি নম্বর' : 'National ID Number',
            _statusModel?.maskedNid ?? '••••••••••',
            tokens,
            colorScheme,
          ),
          const Divider(height: 24),
          _buildInfoRow(
            isBn ? 'নাম (এনআইডি অনুযায়ী)' : 'Full Name (as on NID)',
            _statusModel?.fullName ??
                _effectiveController.profile?.fullName ??
                context.pick('Citizen Member', 'নাগরিক সদস্য'),
            tokens,
            colorScheme,
          ),
          const Divider(height: 24),
          _buildInfoRow(
            isBn ? 'সাবমিট করার তারিখ' : 'Submitted On',
            _statusModel?.submittedAt != null
                ? '${_statusModel!.submittedAt!.year}-${_statusModel!.submittedAt!.month.toString().padLeft(2, '0')}-${_statusModel!.submittedAt!.day.toString().padLeft(2, '0')}'
                : context.pick('Recent', 'সাম্প্রতিক'),
            tokens,
            colorScheme,
          ),
          if (_statusModel?.reviewNotes != null &&
              _statusModel!.reviewNotes!.isNotEmpty) ...[
            const Divider(height: 24),
            Text(
              isBn
                  ? 'কমপ্লায়েন্স নোট / পর্যালোচনা'
                  : 'Compliance Review Remarks',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: tokens.mutedText,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.subtleCardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tokens.border),
              ),
              child: Text(
                _statusModel!.reviewNotes!,
                style: TextStyle(fontSize: 12, color: colorScheme.onSurface),
              ),
            ),
          ],
          const SizedBox(height: 24),
          if (status == NidStatus.pending)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  setState(() => _isLoading = true);
                  _loadInitialStatus();
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  isBn
                      ? 'স্ট্যাটাস রিফ্রেশ করুন'
                      : 'Refresh Verification Status',
                ),
              ),
            )
          else if (status == NidStatus.rejected)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  setState(() => _isResubmitting = true);
                },
                icon: const Icon(Icons.replay_rounded, size: 18),
                label: Text(
                  isBn ? 'পুনরায় এনআইডি সাবমিট করুন' : 'Resubmit Valid NID',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    String label,
    String value,
    dynamic tokens,
    ColorScheme colorScheme,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: tokens.secondaryText),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _buildVerificationForm(BuildContext context, bool isBn) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Name Field
          AppTextField(
            controller: _nameController,
            label: isBn
                ? 'পূর্ণ নাম (এনআইডি অনুযায়ী)'
                : 'Full Name (as printed on NID)',
            hint: context.pick(
              'e.g. Mohammad Abdullah',
              'যেমন: মোহাম্মদ আবদুল্লাহ',
            ),
            validator: (v) {
              if (v == null || v.trim().length < 3) {
                return context.pick(
                  'Please enter your full legal name as on your NID card',
                  'এনআইডি কার্ড অনুযায়ী পুরো নাম লিখুন',
                );
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // NID Number Field
          AppTextField(
            controller: _nidController,
            label: isBn
                ? 'জাতীয় পরিচয়পত্র নম্বর (১০ বা ১৭ ডিজিট)'
                : 'NID Card Number (10 or 17 digits)',
            hint: 'e.g. 19942692512000342',
            keyboardType: TextInputType.number,
            validator: (v) {
              final clean = (v ?? '').replaceAll(RegExp(r'\D'), '');
              if (clean.length != 10 && clean.length != 17) {
                return context.pick(
                  'Enter valid 10-digit Smart NID or 17-digit Classic NID',
                  '১০-সংখ্যার স্মার্ট এনআইডি বা ১৭-সংখ্যার পুরোনো এনআইডি নম্বর লিখুন',
                );
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // Date of Birth Field
          InkWell(
            onTap: _pickDateOfBirth,
            child: IgnorePointer(
              child: AppTextField(
                controller: _dobController,
                label: isBn
                    ? 'জন্ম তারিখ (এনআইডি অনুযায়ী)'
                    : 'Date of Birth (as on NID)',
                hint: 'YYYY-MM-DD',
                prefixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return context.pick(
                      'Please enter or select your date of birth',
                      'জন্মতারিখ লিখুন বা বেছে নিন',
                    );
                  }
                  return null;
                },
              ),
            ),
          ),
          const SizedBox(height: 22),

          // Photo Upload Strip (Front and Back)
          Text(
            isBn
                ? 'এনআইডি কার্ডের ছবি সংযুক্ত করুন'
                : 'Attach NID Card Photographs',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildDocUploadCard(
                  title: isBn ? 'এনআইডি সামনের দিক' : 'NID Front Side',
                  isAttached: _frontPhotoAttached,
                  isUploading: _uploadingFront,
                  onTap: () => _captureAndUploadDoc(true),
                  tokens: tokens,
                  colorScheme: colorScheme,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildDocUploadCard(
                  title: isBn ? 'এনআইডি পেছনের দিক' : 'NID Back Side',
                  isAttached: _backPhotoAttached,
                  isUploading: _uploadingBack,
                  onTap: () => _captureAndUploadDoc(false),
                  tokens: tokens,
                  colorScheme: colorScheme,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Privacy Assurance Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: tokens.subtleCardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: tokens.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 20,
                  color: AppColors.successGreen,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isBn
                        ? 'আপনার এনআইডি তথ্য সম্পূর্ণ সুরক্ষিত ও এনক্রিপ্টেড। এটি শুধুমাত্র নিরাপত্তা যাচাইয়ের জন্য ব্যবহৃত হয়।'
                        : 'Your NID details are stored privately and used only to check your identity.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: tokens.secondaryText,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Submit Button
          AppButton(
            text: isBn
                ? 'ভেরিফিকেশনের জন্য জমা দিন'
                : 'Submit for Verification',
            isLoading: _isSubmitting,
            onPressed: _handleSubmit,
          ),
          if (_isResubmitting) ...[
            const SizedBox(height: 10),
            Center(
              child: TextButton(
                onPressed: _isSubmitting
                    ? null
                    : () => setState(() => _isResubmitting = false),
                child: Text(isBn ? 'বাতিল করুন' : 'Cancel Resubmission'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDocUploadCard({
    required String title,
    required bool isAttached,
    bool isUploading = false,
    required VoidCallback onTap,
    required dynamic tokens,
    required ColorScheme colorScheme,
  }) {
    return InkWell(
      onTap: isUploading ? null : onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
        decoration: BoxDecoration(
          color: isAttached
              ? AppColors.successGreen.withValues(alpha: 0.08)
              : tokens.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isAttached ? AppColors.successGreen : tokens.border,
            width: isAttached ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            if (isUploading)
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            else
              Icon(
                isAttached
                    ? Icons.check_circle_rounded
                    : Icons.add_a_photo_outlined,
                color: isAttached ? AppColors.successGreen : tokens.brandAccent,
                size: 28,
              ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isAttached
                    ? AppColors.successGreen
                    : colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isUploading
                  ? context.pick('Uploading...', 'আপলোড হচ্ছে...')
                  : (isAttached
                        ? context.pick('Uploaded ✓', 'আপলোড হয়েছে ✓')
                        : context.pick('Tap to upload', 'আপলোড করতে চাপুন')),
              style: TextStyle(
                fontSize: 11,
                color: isAttached ? AppColors.successGreen : tokens.mutedText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
