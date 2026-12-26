import 'drive_sync_types.dart';

/// Non-web stub for Google Drive sync (Android remains 100% offline).
class GoogleDriveSyncService {
  GoogleDriveSyncService._();
  static final GoogleDriveSyncService instance = GoogleDriveSyncService._();

  bool get isConfigured => false;

  Future<GoogleAccountInfo> signIn({String? hintEmail}) async {
    throw const DriveSyncException('Google Drive sync is only available on web.');
  }

  Future<void> revokeToken(String token) async {}

  Future<DriveFileMetadata?> findBackupFile(String token) async => null;

  Future<DriveFileContent?> downloadBackupFile(String token) async => null;

  Future<DriveFileMetadata> uploadBackupFile(
    String token, {
    String? existingFileId,
    required String jsonContent,
  }) async {
    throw const DriveSyncException('Google Drive sync is only available on web.');
  }

  Future<void> deleteBackupFile(String token, String fileId) async {}
}
