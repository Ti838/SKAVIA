import 'package:flutter/foundation.dart';

import '../../data/datasources/catalog_remote_datasource.dart';
import '../../data/models/branch_model.dart';
import '../../data/models/category_model.dart';
import '../../data/models/service_model.dart';
import '../../data/models/specialist_search_result.dart';
import '../../../../core/localization/bilingual_text.dart';

enum CatalogViewMode { services, specialists }

class CatalogController extends ChangeNotifier {
  final CatalogRemoteDataSource _dataSource;

  List<BranchModel> _branches = [];
  List<CategoryModel> _categories = [];
  List<ServiceModel> _services = [];
  List<SpecialistSearchResult> _specialists = [];

  bool _isLoading = false;
  String? _selectedBranchId = 'all';
  String? _selectedCategoryId = 'all';
  String _searchQuery = '';
  CatalogViewMode _viewMode = CatalogViewMode.services;
  bool _availableOnly = false;
  bool _verifiedOnly = false;
  double _minRating = 0.0;
  double? _maxRate;
  String? _workingAreaFilter;

  bool _isDisposed = false;
  String? _errorMessage;
  int _requestSequence = 0;

  CatalogController({
    CatalogRemoteDataSource? dataSource,
    String? initialBranchId,
    String? initialCategoryId,
    String? initialSearchQuery,
  }) : _dataSource = dataSource ?? CatalogRemoteDataSource() {
    if (initialBranchId != null && initialBranchId.isNotEmpty) {
      _selectedBranchId = initialBranchId;
    }
    if (initialCategoryId != null && initialCategoryId.isNotEmpty) {
      _selectedCategoryId = initialCategoryId;
    }
    if (initialSearchQuery != null && initialSearchQuery.trim().isNotEmpty) {
      _searchQuery = initialSearchQuery.trim();
    }
    initCatalog();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_isDisposed) {
      super.notifyListeners();
    }
  }

  List<BranchModel> get branches => _branches;
  List<CategoryModel> get categories => _categories;
  List<ServiceModel> get services => _services;
  List<SpecialistSearchResult> get specialists => _specialists;
  bool get isLoading => _isLoading;
  String? get selectedBranchId => _selectedBranchId;
  String? get selectedCategoryId => _selectedCategoryId;
  String get searchQuery => _searchQuery;
  CatalogViewMode get viewMode => _viewMode;
  bool get availableOnly => _availableOnly;
  bool get verifiedOnly => _verifiedOnly;
  double get minRating => _minRating;
  double? get maxRate => _maxRate;
  String? get workingAreaFilter => _workingAreaFilter;
  String? get errorMessage => _errorMessage;

  bool get hasActiveFilter =>
      (_selectedBranchId != null && _selectedBranchId != 'all') ||
      (_selectedCategoryId != null && _selectedCategoryId != 'all') ||
      _searchQuery.isNotEmpty ||
      _availableOnly ||
      _verifiedOnly ||
      _minRating > 0 ||
      (_maxRate != null && _maxRate! > 0) ||
      (_workingAreaFilter != null && _workingAreaFilter!.isNotEmpty);

  Future<void> initCatalog() async {
    final seq = ++_requestSequence;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final fetchedBranches = await _dataSource.getBranches();
      final fetchedCategories = await _dataSource.getCategories(
        branchId: _selectedBranchId == 'all' ? null : _selectedBranchId,
      );
      final fetchedServices = await _fetchServicesForCurrentFilters(
        fetchedCategories,
      );
      final fetchedSpecialists = _viewMode == CatalogViewMode.specialists
          ? await _fetchSpecialistsForCurrentFilters()
          : const <SpecialistSearchResult>[];

      if (seq != _requestSequence) return;
      _branches = fetchedBranches;
      _categories = fetchedCategories;
      _services = fetchedServices;
      _specialists = fetchedSpecialists;
    } catch (e) {
      if (seq != _requestSequence) return;
      _errorMessage = pickText(
        'Could not load the service catalogue. Please try again.',
        'সার্ভিসের তালিকা লোড করা যায়নি। আবার চেষ্টা করুন।',
      );
    } finally {
      if (seq == _requestSequence) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<List<ServiceModel>> _fetchServicesForCurrentFilters(
    List<CategoryModel> activeCategories,
  ) async {
    final branchCategoryIds =
        (_selectedBranchId != null && _selectedBranchId != 'all')
        ? activeCategories.map((c) => c.categoryId).toList()
        : null;

    if (_searchQuery.isNotEmpty) {
      var results = await _dataSource.searchServices(_searchQuery);
      if (_selectedCategoryId != null && _selectedCategoryId != 'all') {
        results = results
            .where((s) => s.categoryId == _selectedCategoryId)
            .toList();
      } else if (branchCategoryIds != null && branchCategoryIds.isNotEmpty) {
        results = results
            .where((s) => branchCategoryIds.contains(s.categoryId))
            .toList();
      }
      if (_maxRate != null && _maxRate! > 0) {
        results = results.where((s) => s.basePrice <= _maxRate!).toList();
      }
      if (_minRating > 0) {
        results = results.where((s) => s.ratingAverage >= _minRating).toList();
      }
      return results;
    }

    var results = await _dataSource.getServices(
      categoryId: _selectedCategoryId == 'all' ? null : _selectedCategoryId,
      allowedCategoryIds: _selectedCategoryId == 'all'
          ? branchCategoryIds
          : null,
    );
    if (_maxRate != null && _maxRate! > 0) {
      results = results.where((s) => s.basePrice <= _maxRate!).toList();
    }
    if (_minRating > 0) {
      results = results.where((s) => s.ratingAverage >= _minRating).toList();
    }
    return results;
  }

  Future<List<SpecialistSearchResult>> _fetchSpecialistsForCurrentFilters() {
    return _dataSource.searchSpecialists(
      query: _searchQuery,
      branchId: _selectedBranchId == 'all' ? null : _selectedBranchId,
      categoryId: _selectedCategoryId == 'all' ? null : _selectedCategoryId,
      workingArea: _workingAreaFilter,
      availableOnly: _availableOnly,
      verifiedOnly: _verifiedOnly,
      minRating: _minRating,
      maxRate: _maxRate,
    );
  }

  Future<void> _reloadFilteredResults() async {
    final seq = ++_requestSequence;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (_viewMode == CatalogViewMode.services) {
        final fetched = await _fetchServicesForCurrentFilters(_categories);
        if (seq != _requestSequence) return;
        _services = fetched;
      } else {
        final fetched = await _fetchSpecialistsForCurrentFilters();
        if (seq != _requestSequence) return;
        _specialists = fetched;
      }
    } catch (_) {
      if (seq != _requestSequence) return;
      _errorMessage = pickText(
        'Could not filter results. Please try again.',
        'ফিল্টার করা যায়নি। আবার চেষ্টা করুন।',
      );
    } finally {
      if (seq == _requestSequence) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> setViewMode(CatalogViewMode mode) async {
    if (_viewMode == mode) return;
    _viewMode = mode;
    await _reloadFilteredResults();
  }

  Future<void> filterByBranch(String? branchId) async {
    final seq = ++_requestSequence;
    _selectedBranchId = (branchId == null || branchId.isEmpty)
        ? 'all'
        : branchId;
    _selectedCategoryId = 'all';
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final fetchedCategories = await _dataSource.getCategories(
        branchId: _selectedBranchId == 'all' ? null : _selectedBranchId,
      );
      if (seq != _requestSequence) return;
      _categories = fetchedCategories;
      if (_viewMode == CatalogViewMode.services) {
        final fetched = await _fetchServicesForCurrentFilters(
          fetchedCategories,
        );
        if (seq != _requestSequence) return;
        _services = fetched;
      } else {
        final fetched = await _fetchSpecialistsForCurrentFilters();
        if (seq != _requestSequence) return;
        _specialists = fetched;
      }
    } catch (_) {
      if (seq != _requestSequence) return;
      _errorMessage = pickText(
        'Could not filter by branch. Please try again.',
        'শাখা দিয়ে ফিল্টার করা যায়নি। আবার চেষ্টা করুন।',
      );
    } finally {
      if (seq == _requestSequence) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> filterByCategory(String? categoryId) async {
    _selectedCategoryId = (categoryId == null || categoryId.isEmpty)
        ? 'all'
        : categoryId;
    await _reloadFilteredResults();
  }

  Future<void> toggleAvailableOnly() async {
    _availableOnly = !_availableOnly;
    if (_viewMode != CatalogViewMode.specialists) {
      _viewMode = CatalogViewMode.specialists;
    }
    await _reloadFilteredResults();
  }

  Future<void> toggleVerifiedOnly() async {
    _verifiedOnly = !_verifiedOnly;
    if (_viewMode != CatalogViewMode.specialists) {
      _viewMode = CatalogViewMode.specialists;
    }
    await _reloadFilteredResults();
  }

  Future<void> toggleMinRatingFilter() async {
    _minRating = _minRating >= 4.0 ? 0.0 : 4.0;
    await _reloadFilteredResults();
  }

  Future<void> toggleMaxRateFilter() async {
    _maxRate = _maxRate != null ? null : 1500.0;
    await _reloadFilteredResults();
  }

  Future<void> setWorkingAreaFilter(String? area) async {
    _workingAreaFilter = (area == null || area.isEmpty || area == 'All')
        ? null
        : area;
    if (_viewMode != CatalogViewMode.specialists) {
      _viewMode = CatalogViewMode.specialists;
    }
    await _reloadFilteredResults();
  }

  Future<void> search(String query) async {
    _searchQuery = query.trim();
    await _reloadFilteredResults();
  }

  void clearSearch() {
    _searchQuery = '';
    _reloadFilteredResults();
  }

  void resetFilters() {
    _searchQuery = '';
    _selectedBranchId = 'all';
    _selectedCategoryId = 'all';
    _availableOnly = false;
    _verifiedOnly = false;
    _minRating = 0.0;
    _maxRate = null;
    _workingAreaFilter = null;
    initCatalog();
  }
}
