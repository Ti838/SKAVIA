part of 'post_requirement_screen.dart';

/// Categories, pictures, AI help and sending the request.
mixin _PostRequirementScreenStateActions on _PostRequirementScreenStateBase {
  Future<void> _loadCategories() async {
    try {
      final rows = await CatalogRemoteDataSource().getCategories();
      if (!mounted) return;
      final requested =
          widget.existingRequirement?.categoryId ??
          widget.preselectedCategory ??
          _selectedCategory;
      final lower = requested.trim().toLowerCase();
      final matches = rows
          .where(
            (category) =>
                category.categoryId == requested ||
                category.slug.toLowerCase() == lower ||
                category.name.toLowerCase() == lower,
          )
          .toList();
      setState(() {
        _categories = rows;
        _selectedCategory = matches.isNotEmpty
            ? matches.first.categoryId
            : rows.isNotEmpty
            ? rows.first.categoryId
            : '';
        _loadingCategories = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _categories = const [];
        _loadingCategories = false;
      });
    }
  }

  String _resolveCategoryOption(String raw) {
    final lower = raw.trim().toLowerCase();
    for (final category in _categories) {
      if (category.categoryId == raw ||
          category.slug.toLowerCase() == lower ||
          category.name.toLowerCase() == lower) {
        return category.categoryId;
      }
    }
    return _selectedCategory;
  }

  Future<void> _pickAttachment() async {
    if (_existingAttachmentUrls.length + _pendingAttachmentFiles.length >= 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Maximum 4 photos/files per requirement.',
              'একটি অনুরোধে সর্বোচ্চ ৪টি ছবি/ফাইল দেওয়া যায়।',
            ),
          ),
        ),
      );
      return;
    }
    final picked = await MediaPickerService.pickImage();
    if (picked != null && mounted) {
      final compressed = await MediaPickerService.compressToJpeg(picked);
      if (!mounted) return;
      setState(() => _pendingAttachmentFiles.add(compressed));
    }
  }

  Future<void> _runAiDiagnosis() async {
    if (_isDiagnosing) return; // Prevent duplicate submissions
    final text = _descriptionController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Write a short description first, then tap Fill in with SKAVIA AI.',
              'আগে সংক্ষেপে সমস্যাটি লিখুন, তারপর এআই দিয়ে যাচাই করুন।',
            ),
          ),
        ),
      );
      return;
    }

    setState(() => _isDiagnosing = true);
    try {
      final diag = await SkaviaAiService().diagnoseRequirement(
        text,
        allowOfflineFallback: false,
      );
      if (diag != null && mounted) {
        final catId = diag['category_id'] as String?;
        final title = diag['suggested_title'] as String?;
        final diagSkills =
            (diag['skills'] as List?)
                ?.map((e) => e.toString().trim())
                .where((e) => e.isNotEmpty)
                .toList() ??
            const <String>[];
        final summary =
            diag['technical_summary'] as String? ??
            pickText('Analysis complete', 'বিশ্লেষণ শেষ');
        final providerLabel =
            (diag['provider']?.toString().trim().isNotEmpty == true)
            ? diag['provider'].toString().toUpperCase()
            : 'LIVE AI';

        setState(() {
          _lastAiAnalysis = diag;
          _candidateSkills = diagSkills;
          if (catId != null && catId.trim().isNotEmpty) {
            _selectedCategory = _resolveCategoryOption(catId);
          }
          if (title != null && title.isNotEmpty) {
            _titleController.text = title;
          }
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('SKAVIA AI ($providerLabel): $summary'),
            backgroundColor: AppColors.primaryBlue,
            duration: const Duration(seconds: 4),
          ),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              pickText(
                'AI diagnosis returned empty result. Please enter details manually.',
                'এআই কোনো ফলাফল দেয়নি। বিস্তারিত নিজে লিখুন।',
              ),
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              pickText(
                'AI Diagnosis Error. ${userErrorText(e)}',
                'এআই বিশ্লেষণে সমস্যা হয়েছে। ${userErrorText(e)}',
              ),
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isDiagnosing = false);
    }
  }

  Future<void> _handleSubmitRequirement() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isSubmitting) return;

    if (!_categories.any(
      (category) => category.categoryId == _selectedCategory,
    )) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'No active service category is available. Please try again later.',
              'এখন কোনো সার্ভিসের ধরন চালু নেই। পরে আবার চেষ্টা করুন।',
            ),
          ),
        ),
      );
      return;
    }

    final user = _authController.user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Please sign in to post a service requirement.',
              'সার্ভিস অনুরোধ পোস্ট করতে সাইন ইন করুন।',
            ),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final client = tryGetSupabaseClient();
    if (client == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Offline mode: service posting requires an active backend connection.',
              'আপনি অফলাইনে আছেন। অনুরোধ পোস্ট করতে ইন্টারনেট সংযোগ লাগবে।',
            ),
          ),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final budget = double.tryParse(_budgetController.text.trim()) ?? 0;
      if (budget <= 0) {
        throw StateError(
          pickText(
            'Enter the actual budget for this request.',
            'এই অনুরোধের আসল বাজেট লিখুন।',
          ),
        );
      }
      final normalizedType = CategoryResolver.normalizeRequirementType(
        _requirementType,
      );

      final resultId = await _reqController.submitRequirement(
        existingRequirementId: widget.existingRequirement?.requirementId,
        clientId: user.uid,
        title: _titleController.text.trim(),
        description: _descriptionMediaMarker.isEmpty
            ? _descriptionController.text.trim()
            : '$_descriptionMediaMarker\n${_descriptionController.text.trim()}',
        categoryId: _selectedCategory,
        location: _locationController.text.trim(),
        budget: budget,
        isComplex: _requirementType == 'Team Project',
        urgency: _selectedUrgency,
        requiredDate: _selectedDeadline,
        existingAttachmentUrls: _existingAttachmentUrls,
        newAttachmentFiles: _pendingAttachmentFiles,
        requiredSkills: _candidateSkills,
        analysisData: _lastAiAnalysis,
      );

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (resultId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _reqController.lastError ??
                  pickText(
                    'Failed to save requirement.',
                    'অনুরোধটি সংরক্ষণ করা যায়নি।',
                  ),
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      if (_isEditMode) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              pickText(
                'Requirement updated successfully.',
                'অনুরোধটি আপডেট হয়েছে।',
              ),
            ),
          ),
        );
        Navigator.pop(context, true);
        return;
      }

      // Show Success Dialog only on genuine database success
      await PostRequirementSuccessDialog.show(
        context,
        requirementId: resultId,
        title: _titleController.text.trim(),
        budget: budget,
        selectedLocation: _locationController.text.trim(),
        requirementType: normalizedType,
        categoryId: _selectedCategory,
        requiredSkills: _candidateSkills,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              pickText(
                'Failed to post requirement. ${userErrorText(e)}',
                'অনুরোধটি পোস্ট করা যায়নি। ${userErrorText(e)}',
              ),
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }
}
