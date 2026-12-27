import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/core/services/app_language_service.dart';
import 'package:skavia/features/customer/data/datasources/catalog_remote_datasource.dart';
import 'package:skavia/features/customer/data/models/branch_model.dart';
import 'package:skavia/features/customer/data/models/category_model.dart';
import 'package:skavia/features/customer/data/models/service_model.dart';
import 'package:skavia/features/customer/data/models/specialist_search_result.dart';
import 'package:skavia/features/customer/presentation/controllers/catalog_controller.dart';

class _Source extends CatalogRemoteDataSource {
  _Source({this.services = const []});

  final List<ServiceModel> services;
  final List<String?> workerCategories = [];

  @override
  Future<List<BranchModel>> getBranches() async => const [];

  @override
  Future<List<CategoryModel>> getCategories({String? branchId}) async =>
      const [];

  @override
  Future<List<ServiceModel>> getServices({
    String? categoryId,
    List<String>? allowedCategoryIds,
  }) async => services;

  @override
  Future<List<ServiceModel>> searchServices(String query) async => services;

  @override
  Future<List<SpecialistSearchResult>> searchSpecialists({
    String query = '',
    String? branchId,
    String? categoryId,
    String? workingArea,
    bool availableOnly = false,
    bool verifiedOnly = false,
    double minRating = 0.0,
    double? maxRate,
    int limit = 25,
  }) async {
    workerCategories.add(categoryId);
    return const [];
  }
}

const _service = ServiceModel(
  serviceId: 's1',
  categoryId: 'c1',
  name: 'Fan repair',
  description: 'Repair of ceiling fans',
  basePrice: 0,
);

void main() {
  test('shows workers when no service is published', () async {
    final source = _Source();
    final controller = CatalogController(dataSource: source);
    await pumpEventQueue();
    expect(controller.viewMode, CatalogViewMode.specialists);
    expect(controller.isLoading, isFalse);

    await controller.filterByCategory('c2');
    expect(source.workerCategories.last, 'c2');
    controller.dispose();
  });

  test('shows services when there are some', () async {
    final controller = CatalogController(
      dataSource: _Source(services: [_service]),
    );
    await pumpEventQueue();
    expect(controller.viewMode, CatalogViewMode.services);
    expect(controller.services, hasLength(1));
    controller.dispose();
  });

  test('keeps the service list when the person chooses it', () async {
    final controller = CatalogController(dataSource: _Source());
    await pumpEventQueue();
    await controller.setViewMode(CatalogViewMode.services);
    expect(controller.viewMode, CatalogViewMode.services);
    await controller.filterByCategory('c2');
    expect(controller.viewMode, CatalogViewMode.services);
    controller.dispose();
  });

  test('names categories correctly in Bengali', () async {
    final before = AppLanguageService.localeNotifier.value;
    AppLanguageService.localeNotifier.value = 'bn';
    addTearDown(() => AppLanguageService.localeNotifier.value = before);
    expect(
      AppLanguageService.getCategoryName('carpentry', 'Carpentry'),
      'কাঠের কাজ ও আসবাব',
    );
    expect(
      AppLanguageService.getCategoryName('event-setup', 'Events'),
      contains('অনুষ্ঠান'),
    );
  });
}
