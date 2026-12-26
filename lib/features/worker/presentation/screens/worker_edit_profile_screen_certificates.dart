part of 'worker_edit_profile_screen.dart';

/// Adding a certificate.
mixin _WorkerEditProfileScreenStateCertificates
    on _WorkerEditProfileScreenStateBase, _WorkerEditProfileScreenStateData {
  Future<void> _openCertificateUploadSheet() async {
    final user = _authController.user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Please sign in to upload trade certificates.',
              'কাজের সার্টিফিকেট আপলোড করতে সাইন ইন করুন।',
            ),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final certTitleController = TextEditingController();
    final issuerController = TextEditingController();
    dynamic pickedFile;
    bool isUploading = false;
    final tokens = context.skavia;
    final colorScheme = context.colorScheme;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          decoration: BoxDecoration(
            color: tokens.sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: tokens.border)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pickText(
                    'Upload Private Trade Certificate',
                    'কাজের সার্টিফিকেট আপলোড করুন',
                  ),
                  style: TextStyle(
                    fontFamily: AppTypography.headingFont,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  pickText(
                    'Stored privately in SKAVIA encrypted certificates vault for Admin verification.',
                    'অ্যাডমিন যাচাইয়ের জন্য SKAVIA-তে গোপনে সংরক্ষিত থাকবে।',
                  ),
                  style: TextStyle(fontSize: 12, color: tokens.secondaryText),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: certTitleController,
                  decoration: InputDecoration(
                    labelText: pickText(
                      'Certificate / License Title',
                      'সার্টিফিকেট / লাইসেন্সের নাম',
                    ),
                    hintText: pickText(
                      'e.g. BTEB Electrical Installation Level-2',
                      'যেমন: BTEB Electrical Installation Level-2',
                    ),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: issuerController,
                  decoration: InputDecoration(
                    labelText: pickText(
                      'Issuing Organization',
                      'প্রদানকারী প্রতিষ্ঠান',
                    ),
                    hintText: pickText(
                      'e.g. Bangladesh Technical Education Board',
                      'যেমন: বাংলাদেশ কারিগরি শিক্ষা বোর্ড',
                    ),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: isUploading
                      ? null
                      : () async {
                          final file = await MediaPickerService.pickImage();
                          if (file != null) {
                            setSheetState(() => pickedFile = file);
                          }
                        },
                  icon: Icon(
                    pickedFile != null
                        ? Icons.check_circle_rounded
                        : Icons.upload_file_rounded,
                  ),
                  label: Text(
                    pickedFile != null
                        ? pickText(
                            'Document Photo Attached',
                            'সার্টিফিকেটের ছবি যুক্ত হয়েছে',
                          )
                        : pickText(
                            'Select Certificate Photo',
                            'সার্টিফিকেটের ছবি বেছে নিন',
                          ),
                  ),
                ),
                const SizedBox(height: 18),
                AppButton(
                  text: isUploading
                      ? pickText('Uploading...', 'আপলোড হচ্ছে...')
                      : pickText(
                          'Submit Certificate for Verification',
                          'যাচাইয়ের জন্য সার্টিফিকেট জমা দিন',
                        ),
                  isLoading: isUploading,
                  onPressed: isUploading
                      ? null
                      : () async {
                          if (certTitleController.text.trim().isEmpty ||
                              issuerController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  pickText(
                                    'Enter certificate title and issuing organization.',
                                    'সার্টিফিকেটের নাম ও প্রদানকারী প্রতিষ্ঠান লিখুন।',
                                  ),
                                ),
                              ),
                            );
                            return;
                          }
                          if (pickedFile == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  pickText(
                                    'Please attach a clear photo of your certificate.',
                                    'সার্টিফিকেটের পরিষ্কার ছবি যোগ করুন।',
                                  ),
                                ),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }
                          setSheetState(() => isUploading = true);
                          try {
                            await _dataSource.uploadAndAddCertificate(
                              userId: user.uid,
                              title: certTitleController.text.trim(),
                              issuingOrganization: issuerController.text.trim(),
                              documentFile: pickedFile,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            await _fetchWorkerProfile();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    pickText(
                                      'Certificate uploaded securely and queued for verification.',
                                      'সার্টিফিকেট আপলোড হয়েছে এবং যাচাইয়ের অপেক্ষায় আছে।',
                                    ),
                                  ),
                                  backgroundColor: AppColors.statusActive,
                                ),
                              );
                            }
                          } catch (e) {
                            setSheetState(() => isUploading = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    pickText(
                                      'Upload failed. ${userErrorText(e)}',
                                      'আপলোড করা যায়নি। ${userErrorText(e)}',
                                    ),
                                  ),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                            }
                          }
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      certTitleController.dispose();
      issuerController.dispose();
    });
  }
}
