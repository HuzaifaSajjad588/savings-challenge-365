import 'package:google_sign_in/google_sign_in.dart';
import 'drive_rest_client.dart';
import 'drive_sync_types.dart';

const String _googleWebClientId =
    String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

const List<String> _androidScopes = [
  'https://www.googleapis.com/auth/drive.appdata',
  'https://www.googleapis.com/auth/userinfo.email',
];

/// Android Google Sign-In + Drive appDataFolder client.
class AndroidDriveSync {
  AndroidDriveSync._();
  static final AndroidDriveSync instance = AndroidDriveSync._();

  bool _initialized = false;

  Future<void> _ensureInit() async {
    if (_initialized) return;
    await GoogleSignIn.instance.initialize(
      serverClientId:
          _googleWebClientId.trim().isEmpty ? null : _googleWebClientId.trim(),
    );
    _initialized = true;
  }

  Future<GoogleAccountInfo> signIn({String? hintEmail}) async {
    await _ensureInit();
    try {
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: _androidScopes,
      );

      final auth =
          await account.authorizationClient.authorizationForScopes(_androidScopes) ??
              await account.authorizationClient.authorizeScopes(_androidScopes);

      return GoogleAccountInfo(
        accountId: account.id,
        email: account.email,
        accessToken: auth.accessToken,
      );
    } on GoogleSignInException catch (e) {
      throw DriveSyncException(e.description ?? 'Google Sign-In cancelled.');
    } catch (e) {
      throw DriveSyncException('Google Sign-In failed: $e');
    }
  }

  Future<GoogleAccountInfo?> trySilentRefresh(String accountId) async {
    await _ensureInit();
    try {
      final account =
          await GoogleSignIn.instance.attemptLightweightAuthentication();
      if (account == null || account.id != accountId) return null;

      final auth =
          await account.authorizationClient.authorizationForScopes(_androidScopes);
      if (auth == null) return null;

      return GoogleAccountInfo(
        accountId: account.id,
        email: account.email,
        accessToken: auth.accessToken,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> signOut(String accountId) async {
    await _ensureInit();
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }

  Future<void> revokeToken(String token, {String? accountId}) async {
    await _ensureInit();
    try {
      await GoogleSignIn.instance.disconnect();
    } catch (_) {}
  }

  Future<DriveFileMetadata?> findBackupFile(String token) =>
      DriveRestClient.findBackupFile(token);

  Future<DriveFileContent?> downloadBackupFile(String token) =>
      DriveRestClient.downloadBackupFile(token);

  Future<DriveFileMetadata> uploadBackupFile(
    String token, {
    String? existingFileId,
    required String jsonContent,
  }) =>
      DriveRestClient.uploadBackupFile(
        token,
        existingFileId: existingFileId,
        jsonContent: jsonContent,
      );

  Future<void> deleteBackupFile(String token, String fileId) =>
      DriveRestClient.deleteBackupFile(token, fileId);
}
