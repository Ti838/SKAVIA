part of 'worker_edit_profile_screen.dart';

/// Loads the profile, or its draft, and saves it.
mixin _WorkerEditProfileScreenStateData on _WorkerEditProfileScreenStateBase {
  void _loadCachedDraft() {
    final uid = _authController.user?.uid ?? '';
    final draft = _dataSource.loadCachedDraft(userId: uid);
    if (draft == null) return;
    if (draft['title'] is String) {
      _titleController.text = draft['title'] as String;
    }
    if (draft['rate'] != null) {
      _rateController.text = draft['rate'].toString();
    }
    if (draft['bio'] is String) _bioController.text = draft['bio'] as String;
    if (draft['experienceYears'] != null) {
      _experienceController.text = draft['experienceYears'].toString();
    }
    if (draft['categoryId'] is String) {
      _selectedCategoryId = draft['categoryId'] as String;
    }
    if (draft['branchId'] is String) {
      _selectedBranchId = draft['branchId'] as String;
    }
    if (draft['selectedSkillIds'] is List) {
      _selectedSkillIds = (draft['selectedSkillIds'] as List)
          .map((e) => e.toString())
          .toSet();
    }
    if (draft['workingArea'] is String &&
        _workingZones.contains(draft['workingArea'])) {
      _workingArea = draft['workingArea'] as String;
    }
    if (draft['isAvailable'] is bool) {
      _isAvailable = draft['isAvailable'] as bool;
    }
    if (draft['nidUploaded'] is bool) {
      _nidUploaded = draft['nidUploaded'] as bool;
    }
    if (draft['certUploaded'] is bool) {
      _certUploaded = draft['certUploaded'] as bool;
    }
  }

  Future<void> _fetchWorkerProfile() async {
    final metadataFuture = _dataSource.fetchCatalogSkillsAndCategories();
    final user = _authController.user;
    final profileFuture = user != null
        ? _dataSource.fetchWorkerProfile(user.uid)
        : Future<Map<String, dynamic>?>.value(null);
    final certsFuture = user != null
        ? _dataSource.fetchCertificates(user.uid)
        : Future<List<Map<String, dynamic>>>.value(const []);

    final metadata = await metadataFuture;
    final response = await profileFuture;
    final certs = await certsFuture;

    if (!mounted) return;
    setState(() {
      _categories = metadata.categories;
      _allSkills = metadata.skills;
      _certificates = certs;
      _certUploaded = certs.isNotEmpty || _certUploaded;
      _isMetadataLoading = false;

      if (response != null) {
        if (response['title'] != null) {
          _titleController.text = response['title'].toString();
        }
        if (response['expected_rate'] != null) {
          _rateController.text = response['expected_rate'].toString();
        }
        final expVal =
            response['years_experience'] ?? response['experience_years'];
        if (expVal != null) {
          _experienceController.text = expVal.toString();
        }
        if (response['bio'] != null) {
          _bioController.text = response['bio'].toString();
        }
        if (response['category_id'] != null) {
          _selectedCategoryId = response['category_id'].toString();
        }
        if (response['branch_id'] != null) {
          _selectedBranchId = response['branch_id'].toString();
        }
        final area = response['working_area']?.toString();
        if (area != null && _workingZones.contains(area)) {
          _workingArea = area;
        }
        _verificationStatus =
            response['verification_status']?.toString() ?? _verificationStatus;
        _nidStatus = response['nid_status']?.toString() ?? _nidStatus;
        _nidUploaded =
            _nidStatus == 'verified' || _nidStatus == 'pending' || _nidUploaded;
        _isAvailable = response['is_available'] ?? true;

        final ws = response['worker_skills'];
        if (ws is List) {
          _selectedSkillIds = ws
              .whereType<Map>()
              .map((row) => row['skill_id']?.toString() ?? '')
              .where((id) => id.isNotEmpty)
              .toSet();
        }
      }
    });
  }

  List<Map<String, dynamic>> get _filteredSkills {
    if (_selectedCategoryId == null || _selectedCategoryId!.isEmpty) {
      return _allSkills;
    }
    final matched = _allSkills
        .where((s) => s['category_id']?.toString() == _selectedCategoryId)
        .toList();
    return matched.isNotEmpty ? matched : _allSkills;
  }

  Future<void> _handleSaveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final user = _authController.user;
      final rate = double.tryParse(_rateController.text.trim()) ?? 0.0;
      final expYears = int.tryParse(_experienceController.text.trim()) ?? 1;

      await _dataSource.saveWorkerProfile(
        userId: user?.uid,
        title: _titleController.text.trim(),
        expectedRate: rate,
        experienceYears: expYears,
        workingArea: _workingArea,
        bio: _bioController.text.trim(),
        isAvailable: _isAvailable,
        categoryId: _selectedCategoryId,
        branchId: _selectedBranchId,
        selectedSkillIds: _selectedSkillIds,
        nidUploaded: _nidUploaded,
        certUploaded: _certUploaded,
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              'Worker profile updated successfully!',
              'কর্মী প্রোফাইল আপডেট হয়েছে!',
            ),
          ),
          backgroundColor: AppColors.statusActive,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              pickText(
                'Error saving profile. ${userErrorText(e)}',
                'প্রোফাইল সংরক্ষণ করা যায়নি। ${userErrorText(e)}',
              ),
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }
}
