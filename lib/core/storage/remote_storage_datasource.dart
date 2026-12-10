import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/database_tables.dart';
import '../utils/supabase_guard.dart';

class StorageUploadResult {
  final String? url;
  final String? errorMessage;

  const StorageUploadResult({this.url, this.errorMessage});
  bool get isSuccess => url != null && url!.isNotEmpty;
}

/// Remote storage datasource managing media, documents, and avatar uploads.
/// Uses authenticated UID-scoped paths and canonical [StorageBuckets] buckets.
class RemoteStorageDataSource {
  final FirebaseStorage? _firebaseStorage;
  final SupabaseClient? _supabase;

  static const Set<String> _allowedBuckets = {
    StorageBuckets.userProfiles,
    StorageBuckets.organizationAssets,
    StorageBuckets.projectFiles,
    StorageBuckets.messageAttachments,
    StorageBuckets.systemAssets,
    StorageBuckets.appReleases,
    'avatars',
    'portfolios',
    'certificates',
    'verifications',
    'attachments',
  };

  static const Set<String> _privateBuckets = {
    StorageBuckets.userProfiles,
    StorageBuckets.organizationAssets,
    StorageBuckets.projectFiles,
    StorageBuckets.messageAttachments,
    StorageBuckets.appReleases,
    'verifications',
    'certificates',
    'attachments',
  };

  static final RegExp _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  static final Map<String, ({String url, DateTime expiresAt})> _signedUrlCache =
      {};

  static void clearSignedUrlCache() {
    _signedUrlCache.clear();
  }

  RemoteStorageDataSource({
    FirebaseStorage? firebaseStorage,
    SupabaseClient? supabaseClient,
  }) : _firebaseStorage = firebaseStorage ?? _tryGetFirebaseStorage(),
       _supabase = supabaseClient ?? tryGetSupabaseClient();

  static FirebaseStorage? _tryGetFirebaseStorage() {
    try {
      return FirebaseStorage.instance;
    } catch (_) {
      return null;
    }
  }

  Future<void> _recordFileMetadata({
    required String ownerUserId,
    required String bucket,
    required String objectPath,
    String? mimeType,
    int? fileSizeBytes,
    String? entityType,
    String? entityId,
  }) async {
    final supabase = _supabase;
    if (supabase == null || ownerUserId.isEmpty || objectPath.isEmpty) return;
    try {
      await supabase.from(DatabaseTables.fileMetadata).upsert({
        'owner_user_id': ownerUserId,
        'bucket_id': bucket,
        'object_path': objectPath,
        'mime_type': mimeType,
        'file_size_bytes': fileSizeBytes,
        'entity_type': entityType,
        'entity_id': entityId,
        'is_private': _privateBuckets.contains(bucket),
      }, onConflict: 'bucket_id,object_path');
    } catch (e) {
      debugPrint('[RemoteStorageDataSource] file_metadata notice: $e');
    }
  }

  /// Uploads a file with explicit bucket selection and returns a structured result
  /// surfacing clear failure reasons when authentication or upload fails.
  Future<StorageUploadResult> uploadFileDetailed({
    required File file,
    required String path,
    String bucket = StorageBuckets.attachments,
    String? mimeType,
    String? entityType,
    String? entityId,
    void Function(double progress)? onProgress,
  }) async {
    String? currentUid;
    try {
      currentUid = FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {}
    currentUid ??= _supabase?.auth.currentUser?.id;
    if (currentUid == null || currentUid.isEmpty) {
      return const StorageUploadResult(
        errorMessage: 'Sign in required before uploading files.',
      );
    }

    if (!_allowedBuckets.contains(bucket)) {
      return StorageUploadResult(
        errorMessage: 'Unsupported storage bucket: $bucket',
      );
    }

    final cleanRelativePath = path.replaceFirst(RegExp(r'^/+'), '');
    final segments = cleanRelativePath.split('/');
    final firstSegment = segments.isNotEmpty ? segments.first : '';
    final String scopedPath;
    if (bucket == StorageBuckets.messageAttachments ||
        bucket == StorageBuckets.organizationAssets ||
        bucket == StorageBuckets.systemAssets) {
      scopedPath = cleanRelativePath;
    } else if (bucket == StorageBuckets.projectFiles) {
      scopedPath =
          (firstSegment == currentUid || _uuidPattern.hasMatch(firstSegment))
          ? cleanRelativePath
          : '$currentUid/$cleanRelativePath';
    } else {
      scopedPath = cleanRelativePath.startsWith('$currentUid/')
          ? cleanRelativePath
          : '$currentUid/$cleanRelativePath';
    }

    try {
      final fbStorage = _firebaseStorage;
      if (fbStorage == null) {
        throw StateError('Firebase Storage unavailable');
      }
      final ref = fbStorage.ref().child('$bucket/$scopedPath');
      final metadata = SettableMetadata(contentType: mimeType);
      final task = ref.putFile(file, metadata);
      if (onProgress != null) {
        task.snapshotEvents.listen((snapshot) {
          if (snapshot.totalBytes > 0) {
            onProgress(snapshot.bytesTransferred / snapshot.totalBytes);
          }
        });
      }
      final uploadTask = await task;
      final downloadUrl = await uploadTask.ref.getDownloadURL();
      final bytesLen = await file.length().catchError((_) => 0);
      await _recordFileMetadata(
        ownerUserId: currentUid,
        bucket: bucket,
        objectPath: scopedPath,
        mimeType: mimeType,
        fileSizeBytes: bytesLen > 0 ? bytesLen : null,
        entityType: entityType,
        entityId: entityId,
      );
      return StorageUploadResult(url: downloadUrl);
    } catch (e) {
      debugPrint('[RemoteStorageDataSource] Firebase upload notice: $e');
      final supabase = _supabase;
      if (supabase == null) {
        return const StorageUploadResult(
          errorMessage: 'Storage service unavailable.',
        );
      }
      try {
        final bytes = await file.readAsBytes();
        await supabase.storage
            .from(bucket)
            .uploadBinary(
              scopedPath,
              bytes,
              fileOptions: FileOptions(contentType: mimeType, upsert: true),
            );
        final isPrivateBucket = _privateBuckets.contains(bucket);
        final resolvedUrl = isPrivateBucket
            ? '$bucket/$scopedPath'
            : supabase.storage.from(bucket).getPublicUrl(scopedPath);
        await _recordFileMetadata(
          ownerUserId: currentUid,
          bucket: bucket,
          objectPath: scopedPath,
          mimeType: mimeType,
          fileSizeBytes: bytes.length,
          entityType: entityType,
          entityId: entityId,
        );
        return StorageUploadResult(url: resolvedUrl);
      } catch (err) {
        debugPrint('[RemoteStorageDataSource] Supabase fallback error: $err');
        return const StorageUploadResult(
          errorMessage: 'Upload failed. Check network or storage permissions.',
        );
      }
    }
  }

  /// Backward-compatible convenience helper returning URL or null on failure.
  Future<String?> uploadFile({
    required File file,
    required String path,
    String bucket = StorageBuckets.projectFiles,
    String? mimeType,
  }) async {
    final result = await uploadFileDetailed(
      file: file,
      path: path,
      bucket: bucket,
      mimeType: mimeType,
    );
    return result.url;
  }

  /// Resolves either a remote HTTPS URL (Firebase / public CDN) or a private
  /// Supabase Storage `bucket/objectPath` reference into a displayable URL.
  static Future<String?> resolveDisplayUrl(
    String? rawPathOrUrl, {
    SupabaseClient? supabaseClient,
  }) async {
    final trimmed = rawPathOrUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }

    final slashIdx = trimmed.indexOf('/');
    if (slashIdx <= 0 || slashIdx >= trimmed.length - 1) {
      return null;
    }
    final bucket = trimmed.substring(0, slashIdx);
    final objectPath = trimmed.substring(slashIdx + 1);
    if (!_allowedBuckets.contains(bucket)) {
      return null;
    }

    final cached = _signedUrlCache[trimmed];
    if (cached != null && cached.expiresAt.isAfter(DateTime.now())) {
      return cached.url;
    }

    final client = supabaseClient ?? tryGetSupabaseClient();
    if (client == null) return null;

    if (!_privateBuckets.contains(bucket)) {
      return client.storage.from(bucket).getPublicUrl(objectPath);
    }

    try {
      final signedUrl = await client.storage
          .from(bucket)
          .createSignedUrl(objectPath, 3600);
      if (signedUrl.isNotEmpty) {
        _signedUrlCache[trimmed] = (
          url: signedUrl,
          expiresAt: DateTime.now().add(const Duration(minutes: 45)),
        );
        return signedUrl;
      }
    } catch (e) {
      debugPrint('[RemoteStorageDataSource] createSignedUrl notice: $e');
    }
    return null;
  }
}
