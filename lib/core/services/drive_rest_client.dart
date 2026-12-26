import 'dart:convert';
import 'package:http/http.dart' as http;
import 'drive_sync_types.dart';

/// Shared Google Drive v3 appDataFolder REST client used across Web, Android, and Desktop.
class DriveRestClient {
  DriveRestClient._();

  static const String backupFileName = 'savings_challenge_backup.json';

  static Future<({String sub, String email})> fetchUserInfo(
    String token,
  ) async {
    final res = await http.get(
      Uri.parse('https://www.googleapis.com/oauth2/v3/userinfo'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode == 401) {
      throw const DriveSyncException('Session expired.', needsReconnect: true);
    }
    if (res.statusCode != 200) {
      throw DriveSyncException(
        'Failed to read Google account (${res.statusCode}).',
      );
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final sub = data['sub'] as String? ?? '';
    final email = data['email'] as String? ?? '';
    if (sub.isEmpty) {
      throw const DriveSyncException('Google account ID missing.');
    }
    return (sub: sub, email: email.isEmpty ? sub : email);
  }

  static Future<DriveFileMetadata?> findBackupFile(String token) async {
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
      throw const DriveSyncException(
        'Google session expired.',
        needsReconnect: true,
      );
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

  static Future<DriveFileContent?> downloadBackupFile(String token) async {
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
      throw const DriveSyncException(
        'Google session expired.',
        needsReconnect: true,
      );
    }
    if (res.statusCode != 200) {
      throw DriveSyncException('Drive download failed (${res.statusCode}).');
    }
    return DriveFileContent(metadata: meta, jsonBody: res.body);
  }

  static Future<DriveFileMetadata> uploadBackupFile(
    String token, {
    String? existingFileId,
    required String jsonContent,
  }) async {
    final http.Response res;
    if (existingFileId == null) {
      const boundary = 'gullak_365_boundary';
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
      throw const DriveSyncException(
        'Google session expired.',
        needsReconnect: true,
      );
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

  static Future<void> deleteBackupFile(String token, String fileId) async {
    final res = await http.delete(
      Uri.https('www.googleapis.com', '/drive/v3/files/$fileId'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode == 401) {
      throw const DriveSyncException(
        'Google session expired.',
        needsReconnect: true,
      );
    }
    if (res.statusCode != 200 && res.statusCode != 204 && res.statusCode != 404) {
      throw DriveSyncException('Drive delete failed (${res.statusCode}).');
    }
  }
}
