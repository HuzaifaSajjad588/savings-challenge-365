import 'dart:io';
import 'drive_sync_types.dart';
import 'google_drive_sync_android.dart';
import 'google_drive_sync_desktop.dart';

/// IO implementation dispatching to Android (google_sign_in) or Desktop (loopback + PKCE).
class GoogleDriveSyncService {
  GoogleDriveSyncService._();
  static final GoogleDriveSyncService instance = GoogleDriveSyncService._();

  bool get _isAndroid => Platform.isAndroid;

  bool get isConfigured =>
      _isAndroid ? true : DesktopDriveSync.instance.isConfigured;

  Future<GoogleAccountInfo> signIn({String? hintEmail}) => _isAndroid
      ? AndroidDriveSync.instance.signIn(hintEmail: hintEmail)
      : DesktopDriveSync.instance.signIn(hintEmail: hintEmail);

  Future<GoogleAccountInfo?> trySilentRefresh(String accountId) => _isAndroid
      ? AndroidDriveSync.instance.trySilentRefresh(accountId)
      : DesktopDriveSync.instance.trySilentRefresh(accountId);

  Future<void> signOut(String accountId) => _isAndroid
      ? AndroidDriveSync.instance.signOut(accountId)
      : DesktopDriveSync.instance.signOut(accountId);

  Future<void> revokeToken(String token, {String? accountId}) => _isAndroid
      ? AndroidDriveSync.instance.revokeToken(token, accountId: accountId)
      : DesktopDriveSync.instance.revokeToken(token, accountId: accountId);

  Future<DriveFileMetadata?> findBackupFile(String token) => _isAndroid
      ? AndroidDriveSync.instance.findBackupFile(token)
      : DesktopDriveSync.instance.findBackupFile(token);

  Future<DriveFileContent?> downloadBackupFile(String token) => _isAndroid
      ? AndroidDriveSync.instance.downloadBackupFile(token)
      : DesktopDriveSync.instance.downloadBackupFile(token);

  Future<DriveFileMetadata> uploadBackupFile(
    String token, {
    String? existingFileId,
    required String jsonContent,
  }) =>
      _isAndroid
          ? AndroidDriveSync.instance.uploadBackupFile(
              token,
              existingFileId: existingFileId,
              jsonContent: jsonContent,
            )
          : DesktopDriveSync.instance.uploadBackupFile(
              token,
              existingFileId: existingFileId,
              jsonContent: jsonContent,
            );

  Future<void> deleteBackupFile(String token, String fileId) => _isAndroid
      ? AndroidDriveSync.instance.deleteBackupFile(token, fileId)
      : DesktopDriveSync.instance.deleteBackupFile(token, fileId);
}
