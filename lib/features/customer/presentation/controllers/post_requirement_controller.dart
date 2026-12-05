import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../data/datasources/customer_remote_datasource.dart';
import '../../domain/entities/requirement_entity.dart';

/// Controller handling creating, editing, and attaching media to customer requirements.
class PostRequirementController extends ChangeNotifier {
  final CustomerRemoteDataSource _dataSource;

  PostRequirementController({CustomerRemoteDataSource? dataSource})
    : _dataSource = dataSource ?? CustomerRemoteDataSource();

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  String? _createdRequirementId;
  String? get createdRequirementId => _createdRequirementId;

  String? _lastError;
  String? get lastError => _lastError;

  Future<String?> submitRequirement({
    String? existingRequirementId,
    required String clientId,
    required String title,
    required String description,
    required String categoryId,
    required String location,
    required double budget,
    bool isComplex = false,
    String urgency = 'Medium',
    DateTime? requiredDate,
    List<String> existingAttachmentUrls = const [],
    List<File> newAttachmentFiles = const [],
    List<String> requiredSkills = const [],
    Map<String, dynamic>? analysisData,
  }) async {
    _isSubmitting = true;
    _lastError = null;
    notifyListeners();

    try {
      final uploadedUrls = <String>[...existingAttachmentUrls];
      for (final file in newAttachmentFiles) {
        final url = await _dataSource.uploadRequirementAttachment(file: file);
        uploadedUrls.add(url);
      }

      final req = RequirementEntity(
        requirementId: existingRequirementId ?? '',
        clientId: clientId,
        title: title,
        description: description,
        categoryId: categoryId,
        location: location,
        budget: budget,
        urgency: urgency,
        requiredDate: requiredDate,
        createdAt: DateTime.now(),
        isComplexProject: isComplex,
        attachmentUrls: uploadedUrls,
      );

      if (existingRequirementId != null && existingRequirementId.isNotEmpty) {
        await _dataSource.updateRequirement(req);
        _createdRequirementId = existingRequirementId;
      } else {
        _createdRequirementId = await _dataSource.createRequirement(
          req,
          requiredSkills: requiredSkills,
          analysisData: analysisData,
        );
      }
      return _createdRequirementId;
    } catch (e) {
      _lastError = e.toString();
      debugPrint('[PostRequirementController] submitRequirement error: $e');
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }
}
