// ignore_for_file: non_constant_identifier_names

import 'dart:async';
import 'dart:js_interop';
import 'drive_rest_client.dart';
import 'drive_sync_types.dart';

const String _googleWebClientId =
    String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

const String _scopes =
    'openid https://www.googleapis.com/auth/userinfo.email https://www.googleapis.com/auth/drive.appdata';

@JS('google.accounts.oauth2.initTokenClient')
external _GisTokenClient _initTokenClient(_GisTokenClientConfig config);

@JS('google.accounts.oauth2.revoke')
external void _revokeToken(String token, JSFunction callback);

@JS()
@anonymous
extension type _GisTokenClientConfig._(JSObject _) implements JSObject {
  external factory _GisTokenClientConfig({
    required String client_id,
    required String scope,
    required JSFunction callback,
    required JSFunction error_callback,
  });
}

@JS()
@anonymous
extension type _GisRequestConfig._(JSObject _) implements JSObject {
  external factory _GisRequestConfig({String? prompt, String? hint});
}

@JS()
extension type _GisTokenClient._(JSObject _) implements JSObject {
  external void requestAccessToken([_GisRequestConfig? config]);
}

@JS()
extension type _GisTokenResponse._(JSObject _) implements JSObject {
  external String? get access_token;
  external String? get error;
  external String? get error_description;
}

@JS()
extension type _GisError._(JSObject _) implements JSObject {
  external String? get type;
  external String? get message;
}

/// Web implementation of Google Drive appDataFolder sync using Google Identity Services.
class GoogleDriveSyncService {
  GoogleDriveSyncService._();
  static final GoogleDriveSyncService instance = GoogleDriveSyncService._();

  bool get isConfigured => _googleWebClientId.trim().isNotEmpty;

  Future<GoogleAccountInfo> signIn({String? hintEmail}) async {
    if (!isConfigured) {
      throw const DriveSyncException(
        'Google Sign-In is not configured yet (missing GOOGLE_WEB_CLIENT_ID).',
      );
    }

    final completer = Completer<String>();
    try {
      final client = _initTokenClient(
        _GisTokenClientConfig(
          client_id: _googleWebClientId,
          scope: _scopes,
          callback: ((_GisTokenResponse response) {
            if (completer.isCompleted) return;
            if (response.error != null) {
              completer.completeError(
                DriveSyncException(
                  response.error_description ?? response.error!,
                ),
              );
              return;
            }
            final token = response.access_token;
            if (token == null || token.isEmpty) {
              completer.completeError(
                const DriveSyncException('No access token returned by Google.'),
              );
              return;
            }
            completer.complete(token);
          }).toJS,
          error_callback: ((_GisError error) {
            if (completer.isCompleted) return;
            completer.completeError(
              DriveSyncException(
                error.message ?? error.type ?? 'Sign-in cancelled.',
              ),
            );
          }).toJS,
        ),
      );

      client.requestAccessToken(
        _GisRequestConfig(
          prompt: hintEmail == null ? 'select_account' : '',
          hint: hintEmail,
        ),
      );
    } catch (e) {
      if (!completer.isCompleted) {
        completer.completeError(
          const DriveSyncException(
            'Google Sign-In script is not loaded. Check your connection and try again.',
          ),
        );
      }
    }

    final token = await completer.future;
    final userInfo = await DriveRestClient.fetchUserInfo(token);
    return GoogleAccountInfo(
      accountId: userInfo.sub,
      email: userInfo.email,
      accessToken: token,
    );
  }

  /// GIS does not persist refresh tokens across browser restarts; user taps Reconnect.
  Future<GoogleAccountInfo?> trySilentRefresh(String accountId) async => null;

  Future<void> signOut(String accountId) async {}

  Future<void> revokeToken(String token, {String? accountId}) async {
    if (token.isEmpty) return;
    final completer = Completer<void>();
    try {
      _revokeToken(
        token,
        (() {
          if (!completer.isCompleted) completer.complete();
        }).toJS,
      );
      await completer.future.timeout(
        const Duration(seconds: 4),
        onTimeout: () {},
      );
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
