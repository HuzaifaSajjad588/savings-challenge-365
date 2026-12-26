// ignore_for_file: non_constant_identifier_names

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'package:http/http.dart' as http;
import 'drive_sync_types.dart';

const String _googleWebClientId =
    String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

const String _scopes =
    'https://www.googleapis.com/auth/drive.appdata https://www.googleapis.com/auth/userinfo.email';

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
/// Uses Web Client ID only (no client secret).
class GoogleDriveSyncService {
  GoogleDriveSyncService._();
  static final GoogleDriveSyncService instance = GoogleDriveSyncService._();

  static const String backupFileName = 'savings_challenge_backup.json';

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
              DriveSyncException(error.message ?? error.type ?? 'Sign-in cancelled.'),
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
    final userInfo = await _fetchUserInfo(token);
    return GoogleAccountInfo(
      accountId: userInfo.sub,
      email: userInfo.email,
      accessToken: token,
    );
  }

  Future<({String sub, String email})> _fetchUserInfo(String token) async {
    final res = await http.get(
      Uri.parse('https://www.googleapis.com/oauth2/v3/userinfo'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode == 401) {
      throw const DriveSyncException('Session expired.', needsReconnect: true);
    }
    if (res.statusCode != 200) {
      throw DriveSyncException('Failed to read Google account (${res.statusCode}).');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final sub = data['sub'] as String? ?? '';
    final email = data['email'] as String? ?? '';
    if (sub.isEmpty) {
      throw const DriveSyncException('Google account ID missing.');
    }
    return (sub: sub, email: email.isEmpty ? sub : email);
  }

  Future<void> revokeToken(String token) async {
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

  Future<DriveFileMetadata?> findBackupFile(String token) async {
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'spaces': 'appDataFolder',
      'q': "name='$backupFileName' and trashed=false",
      'fields': 'files(id,modifiedTime,md5Checksum)',
      'pageSize': '1',
    });

    final res = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode == 401) {
      throw const DriveSyncException('Google session expired.', needsReconnect: true);
    }
    if (res.statusCode != 200) {
      throw DriveSyncException('Drive lookup failed (${res.statusCode}).');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final files = data['files'] as List<dynamic>? ?? const [];
    if (files.isEmpty) return null;
    final first = files.first as Map<String, dynamic>;
    return DriveFileMetadata(
      fileId: first['id'] as String,
      modifiedTime: first['modifiedTime'] as String? ?? '',
      md5Checksum: first['md5Checksum'] as String?,
    );
  }

  Future<DriveFileContent?> downloadBackupFile(String token) async {
    final meta = await findBackupFile(token);
    if (meta == null) return null;

    final uri = Uri.https(
      'www.googleapis.com',
      '/drive/v3/files/${meta.fileId}',
      {'alt': 'media'},
    );
    final res = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode == 401) {
      throw const DriveSyncException('Google session expired.', needsReconnect: true);
    }
    if (res.statusCode != 200) {
      throw DriveSyncException('Drive download failed (${res.statusCode}).');
    }
    return DriveFileContent(metadata: meta, jsonBody: res.body);
  }

  Future<DriveFileMetadata> uploadBackupFile(
    String token, {
    String? existingFileId,
    required String jsonContent,
  }) async {
    final http.Response res;
    if (existingFileId == null) {
      const boundary = 'tilesave_365_boundary';
      final metadataPart = jsonEncode({
        'name': backupFileName,
        'parents': ['appDataFolder'],
      });
      final body = '--$boundary\r\n'
          'Content-Type: application/json; charset=UTF-8\r\n\r\n'
          '$metadataPart\r\n'
          '--$boundary\r\n'
          'Content-Type: application/json; charset=UTF-8\r\n\r\n'
          '$jsonContent\r\n'
          '--$boundary--';

      res = await http.post(
        Uri.https(
          'www.googleapis.com',
          '/upload/drive/v3/files',
          {
            'uploadType': 'multipart',
            'fields': 'id,modifiedTime,md5Checksum',
          },
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'multipart/related; boundary=$boundary',
        },
        body: body,
      );
    } else {
      res = await http.patch(
        Uri.https(
          'www.googleapis.com',
          '/upload/drive/v3/files/$existingFileId',
          {
            'uploadType': 'media',
            'fields': 'id,modifiedTime,md5Checksum',
          },
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonContent,
      );
    }

    if (res.statusCode == 401) {
      throw const DriveSyncException('Google session expired.', needsReconnect: true);
    }
    if (res.statusCode != 200) {
      throw DriveSyncException('Drive upload failed (${res.statusCode}).');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return DriveFileMetadata(
      fileId: data['id'] as String,
      modifiedTime: data['modifiedTime'] as String? ?? '',
      md5Checksum: data['md5Checksum'] as String?,
    );
  }

  Future<void> deleteBackupFile(String token, String fileId) async {
    final res = await http.delete(
      Uri.https('www.googleapis.com', '/drive/v3/files/$fileId'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode == 401) {
      throw const DriveSyncException('Google session expired.', needsReconnect: true);
    }
    if (res.statusCode != 200 && res.statusCode != 204 && res.statusCode != 404) {
      throw DriveSyncException('Drive delete failed (${res.statusCode}).');
    }
  }
}
