part of 'nid_verification_screen.dart';

/// Loading the status, taking pictures and sending them in.
mixin _NidVerificationScreenStateActions on _NidVerificationScreenStateBase {
  Future<void> _loadInitialStatus() async {
    if (_effectiveController.profile == null) {
      await _effectiveController.loadCurrentUserIfNeeded();
    }
    final profile = _effectiveController.profile;
    final userId = profile?.id ?? '';

    if (profile != null && profile.fullName != 'SKAVIA Member') {
      _nameController.text = profile.fullName;
    }
    if (profile?.dateOfBirth != null) {
      _dobController.text = profile!.dateOfBirth!.toIso8601String().split(
        'T',
      )[0];
    }

    if (userId.isNotEmpty) {
      final status = await _datasource.fetchStatus(userId);
      if (mounted) {
        setState(() {
          _statusModel = status;
          _isLoading = false;
        });
      }
    } else {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final initialDate = DateTime(now.year - 24, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1940),
      lastDate: DateTime(now.year - 14),
      helpText: pickText(
        'Select Date of Birth (as on NID)',
        'জন্মতারিখ বেছে নিন (এনআইডি অনুযায়ী)',
      ),
    );
    if (picked != null) {
      setState(() {
        _dobController.text = picked.toIso8601String().split('T')[0];
      });
    }
  }

  Future<void> _captureAndUploadDoc(bool isFront) async {
    if ((isFront && _uploadingFront) || (!isFront && _uploadingBack)) return;

    final fromCamera = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: Text(
                isFront
                    ? pickText(
                        'Take NID Front Photo',
                        'এনআইডির সামনের ছবি তুলুন',
                      )
                    : pickText(
                        'Take NID Back Photo',
                        'এনআইডির পেছনের ছবি তুলুন',
                      ),
              ),
              onTap: () => Navigator.pop(ctx, true),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(
                pickText('Choose from Gallery', 'গ্যালারি থেকে বেছে নিন'),
              ),
              onTap: () => Navigator.pop(ctx, false),
            ),
          ],
        ),
      ),
    );
    if (fromCamera == null || !mounted) return;

    setState(() {
      if (isFront) {
        _uploadingFront = true;
      } else {
        _uploadingBack = true;
      }
    });

    try {
      final rawFile = await MediaPickerService.pickImage(
        fromCamera: fromCamera,
      );
      if (rawFile == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                pickText('No image selected.', 'কোনো ছবি বাছাই করা হয়নি।'),
              ),
            ),
          );
        }
        return;
      }

      final compressed = await MediaPickerService.compressToJpeg(rawFile);
      final side = isFront ? 'front' : 'back';
      final uploadRes = await RemoteStorageDataSource().uploadFileDetailed(
        file: compressed,
        path:
            'verification-documents/nid_${side}_${DateTime.now().millisecondsSinceEpoch}.jpg',
        bucket: StorageBuckets.userProfiles,
        mimeType: 'image/jpeg',
      );

      if (!mounted) return;
      if (uploadRes.isSuccess) {
        setState(() {
          if (isFront) {
            _frontImageUrl = uploadRes.url;
          } else {
            _backImageUrl = uploadRes.url;
          }
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uploadRes.errorMessage ??
                  pickText(
                    'NID document upload failed.',
                    'এনআইডি আপলোড করা যায়নি।',
                  ),
            ),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          if (isFront) {
            _uploadingFront = false;
          } else {
            _uploadingBack = false;
          }
        });
      }
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    if (!_frontPhotoAttached || !_backPhotoAttached) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Please upload real front and back photographs of your National ID card.',
              'আপনার জাতীয় পরিচয়পত্রের সামনে ও পেছনের আসল ছবি আপলোড করুন।',
            ),
          ),
          backgroundColor: AppColors.accentCoral,
        ),
      );
      return;
    }

    final userId = _effectiveController.profile?.id ?? '';
    if (userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Please sign in to submit your NID verification.',
              'এনআইডি যাচাইয়ের জন্য সাইন ইন করুন।',
            ),
          ),
          backgroundColor: AppColors.errorRed,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final cleanNid = _nidController.text.replaceAll(RegExp(r'\D'), '');

    final success = await _datasource.submitVerification(
      userId: userId,
      nidNumber: cleanNid,
      fullName: _nameController.text.trim(),
      dateOfBirth: _dobController.text.trim(),
      frontImageUrl: _frontImageUrl,
      backImageUrl: _backImageUrl,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'National ID submitted successfully. Our trust & safety team will review your verification.',
              'জাতীয় পরিচয়পত্র জমা হয়েছে। আমাদের নিরাপত্তা টিম এটি যাচাই করবে।',
            ),
          ),
          backgroundColor: AppColors.statusActive,
        ),
      );
      _loadInitialStatus();
      setState(() => _isResubmitting = false);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Failed to submit verification. Please check network connection and try again.',
              'যাচাইয়ের জন্য জমা দেওয়া যায়নি। ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
            ),
          ),
          backgroundColor: AppColors.statusCancelled,
        ),
      );
    }
  }
}
