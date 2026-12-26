part of 'worker_profile_remote_datasource.dart';

/// Certificates and work samples.
mixin _WorkerProfileRemoteDataSourcePortfolio
    on _WorkerProfileRemoteDataSourceBase {
  // ---------------------------------------------------------------------------
  // Private Trade Certificates (`certificates` + `verifications` queue)
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> fetchCertificates(String userId) async {
    final client = _supabase;
    if (client == null || userId.isEmpty) return const [];
    try {
      final wpId = await ensureWorkerProfileId(userId);
      if (wpId == null) return const [];
      final res = await client
          .from(DatabaseTables.certificates)
          .select(
            'certificate_id, title, issuing_organization:issuing_authority, issue_date:issued_date, certificate_url:document_url, is_verified, created_at',
          )
          .eq('worker_profile_id', wpId)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(res as List);
    } catch (e) {
      debugPrint('[WorkerProfileRemoteDataSource] Cert fetch notice: $e');
      return const [];
    }
  }

  Future<void> uploadAndAddCertificate({
    required String userId,
    required String title,
    required String issuingOrganization,
    File? documentFile,
  }) async {
    final client = _supabase;
    if (client == null || userId.isEmpty) {
      throw StateError('Active connection required to upload certificates.');
    }
    if (documentFile == null) {
      throw StateError('Attach a photo or PDF of the certificate.');
    }

    final wpId = await ensureWorkerProfileId(userId);
    if (wpId == null) {
      throw StateError('Worker profile could not be initialized.');
    }

    final fileName =
        'cert_${DateTime.now().millisecondsSinceEpoch}_${documentFile.uri.pathSegments.last}';
    final uploadRes = await _effectiveStorage.uploadFileDetailed(
      file: documentFile,
      path: 'verification-documents/certificates/$fileName',
      bucket: StorageBuckets.userProfiles,
    );
    if (!uploadRes.isSuccess) {
      throw StateError(uploadRes.errorMessage ?? 'Certificate upload failed.');
    }
    final certRef = uploadRes.url!;

    await client.from(DatabaseTables.certificates).insert({
      'worker_profile_id': wpId,
      'title': title.trim(),
      'issuing_authority': issuingOrganization.trim(),
      'document_url': certRef,
      'is_verified': false,
    });

    await client.from(DatabaseTables.verifications).insert({
      'worker_profile_id': wpId,
      'document_type': 'Trade_Certificate',
      'document_number': 'CERT-${DateTime.now().millisecondsSinceEpoch}',
      'document_file_url': certRef,
      'status': 'Pending',
    });
  }

  // ---------------------------------------------------------------------------
  // Portfolio Items (`portfolio_items` + `portfolios` Storage bucket)
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> fetchPortfolioItems(String userId) async {
    final client = _supabase;
    if (client != null && userId.isNotEmpty) {
      try {
        final wpId = await ensureWorkerProfileId(userId);
        if (wpId != null) {
          final rows = await client
              .from(DatabaseTables.portfolioItems)
              .select(
                'portfolio_id, title, description, image_url, project_date:created_at, created_at',
              )
              .eq('worker_profile_id', wpId)
              .order('created_at', ascending: false);

          final mapped = (rows as List).map<Map<String, dynamic>>((row) {
            final dateStr = row['project_date']?.toString() ?? '';
            final parsed =
                WorkerProfileRemoteDataSource.parseSkillsFromDescription(
                  row['description']?.toString() ?? '',
                );
            return {
              'portfolio_id': row['portfolio_id']?.toString(),
              'title': row['title']?.toString() ?? 'Completed Project',
              'category': 'Verified Work Sample',
              'year': dateStr.length >= 4
                  ? dateStr.substring(0, 4)
                  : DateTime.now().year.toString(),
              'description': parsed.description,
              'image_url': row['image_url']?.toString() ?? '',
              'skills': parsed.skills,
              'verified': true,
            };
          }).toList();

          LocalCacheService.instance.put(
            WorkerProfileRemoteDataSource._portfolioCacheKey(userId),
            mapped,
          );
          return mapped;
        }
      } catch (e) {
        debugPrint(
          '[WorkerProfileRemoteDataSource] Portfolio fetch notice: $e',
        );
      }
    }

    final cached = LocalCacheService.instance.get(
      WorkerProfileRemoteDataSource._portfolioCacheKey(userId),
    );
    if (cached is List) {
      return cached
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return const [];
  }

  Future<void> addPortfolioItem({
    required String userId,
    required String title,
    required String description,
    List<String> tags = const [],
    File? imageFile,
  }) async {
    final client = _supabase;
    if (client == null || userId.isEmpty) {
      throw StateError('Active connection required to publish work samples.');
    }
    final wpId = await ensureWorkerProfileId(userId);
    if (wpId == null) {
      throw StateError('Worker profile not found.');
    }

    String imageUrl = '';
    if (imageFile != null) {
      final fileName =
          'sample_${DateTime.now().millisecondsSinceEpoch}_${imageFile.uri.pathSegments.last}';
      final uploadRes = await _effectiveStorage.uploadFileDetailed(
        file: imageFile,
        path: 'portfolio/$fileName',
        bucket: StorageBuckets.projectFiles,
      );
      if (!uploadRes.isSuccess) {
        throw StateError(
          uploadRes.errorMessage ?? 'Portfolio image upload failed.',
        );
      }
      imageUrl = uploadRes.url!;
    }

    final fullDesc = tags.isNotEmpty
        ? '${description.trim()} | Skills: ${tags.join(', ')}'
        : description.trim();

    await client.from(DatabaseTables.portfolioItems).insert({
      'worker_profile_id': wpId,
      'title': title.trim(),
      'description': fullDesc,
      'image_url': imageUrl,
    });
  }

  Future<void> deletePortfolioItem(String portfolioId) async {
    final client = _supabase;
    if (client == null || portfolioId.isEmpty) return;
    await client
        .from(DatabaseTables.portfolioItems)
        .delete()
        .eq('portfolio_id', portfolioId);
  }
}
