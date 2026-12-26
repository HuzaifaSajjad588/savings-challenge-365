import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'drive_rest_client.dart';
import 'drive_sync_types.dart';

const String _desktopClientId =
    String.fromEnvironment('GOOGLE_DESKTOP_CLIENT_ID');
const String _desktopClientSecret =
    String.fromEnvironment('GOOGLE_DESKTOP_CLIENT_SECRET');

const String _desktopScopes =
    'openid https://www.googleapis.com/auth/userinfo.email https://www.googleapis.com/auth/drive.appdata';

/// Windows, Linux, and macOS OAuth 2.0 client using system browser,
/// loopback HTTP redirect, PKCE (S256), state check, and secure refresh token storage.
class DesktopDriveSync {
  DesktopDriveSync._();
  static final DesktopDriveSync instance = DesktopDriveSync._();

  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  static String _refreshTokenKey(String accountId) =>
      'gullak_refresh_token_$accountId';

  bool get isConfigured => _desktopClientId.trim().isNotEmpty;

  String _randomUrlSafe(int byteLength) {
    final rng = Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  String _codeChallenge(String verifier) {
    final digest = sha256.convert(utf8.encode(verifier));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }

  Future<GoogleAccountInfo> signIn({String? hintEmail}) async {
    if (!isConfigured) {
      throw const DriveSyncException(
        'Desktop Google Sign-In is not configured (missing GOOGLE_DESKTOP_CLIENT_ID).',
      );
    }

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final redirectUri = 'http://127.0.0.1:${server.port}/oauth2redirect';
    final state = _randomUrlSafe(24);
    final codeVerifier = _randomUrlSafe(48);
    final codeChallenge = _codeChallenge(codeVerifier);

    final authUri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
      'client_id': _desktopClientId,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'scope': _desktopScopes,
      'code_challenge': codeChallenge,
      'code_challenge_method': 'S256',
      'state': state,
      'access_type': 'offline',
      'prompt': hintEmail == null ? 'select_account consent' : 'consent',
      'login_hint': ?hintEmail,
    });

    final codeCompleter = Completer<String>();
    final sub = server.listen((HttpRequest req) async {
      if (req.uri.path != '/oauth2redirect') {
        req.response
          ..statusCode = HttpStatus.notFound
          ..close();
        return;
      }

      final params = req.uri.queryParameters;
      final returnedState = params['state'];
      final error = params['error'];
      final code = params['code'];

      req.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.html
        ..write(
          error != null
              ? '<html><body style="font-family:sans-serif;padding:32px;background:#FAF9F5;color:#141413;">'
                  '<h2>Sign-in cancelled</h2><p>You can close this tab and return to Gullak.</p></body></html>'
              : '<html><body style="font-family:sans-serif;padding:32px;background:#FAF9F5;color:#141413;">'
                  '<h2>Signed in to Gullak</h2><p>You can close this browser tab and return to Gullak.</p></body></html>',
        );
      await req.response.close();

      if (codeCompleter.isCompleted) return;
      if (error != null) {
        codeCompleter.completeError(DriveSyncException('Sign-in failed: $error'));
      } else if (returnedState != state || code == null || code.isEmpty) {
        codeCompleter.completeError(
          const DriveSyncException('Invalid OAuth state or missing code.'),
        );
      } else {
        codeCompleter.complete(code);
      }
    });

    try {
      final launched = await launchUrl(
        authUri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw const DriveSyncException('Could not open system browser.');
      }

      final code = await codeCompleter.future.timeout(
        const Duration(minutes: 3),
        onTimeout: () =>
            throw const DriveSyncException('Sign-in timed out. Please retry.'),
      );

      final tokenRes = await http.post(
        Uri.https('oauth2.googleapis.com', '/token'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'code': code,
          'client_id': _desktopClientId,
          if (_desktopClientSecret.trim().isNotEmpty)
            'client_secret': _desktopClientSecret.trim(),
          'redirect_uri': redirectUri,
          'code_verifier': codeVerifier,
          'grant_type': 'authorization_code',
        },
      );

      if (tokenRes.statusCode != 200) {
        throw DriveSyncException(
          'Token exchange failed (${tokenRes.statusCode}).',
        );
      }

      final tokenData = jsonDecode(tokenRes.body) as Map<String, dynamic>;
      final accessToken = tokenData['access_token'] as String? ?? '';
      final refreshToken = tokenData['refresh_token'] as String?;

      if (accessToken.isEmpty) {
        throw const DriveSyncException('No access token returned by Google.');
      }

      final userInfo = await DriveRestClient.fetchUserInfo(accessToken);
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _secureStorage.write(
          key: _refreshTokenKey(userInfo.sub),
          value: refreshToken,
        );
      }

      return GoogleAccountInfo(
        accountId: userInfo.sub,
        email: userInfo.email,
        accessToken: accessToken,
      );
    } finally {
      await sub.cancel();
      await server.close(force: true);
    }
  }

  Future<GoogleAccountInfo?> trySilentRefresh(String accountId) async {
    if (!isConfigured || Platform.environment.containsKey('FLUTTER_TEST')) {
      return null;
    }
    try {
      final refreshToken =
          await _secureStorage.read(key: _refreshTokenKey(accountId));
      if (refreshToken == null || refreshToken.isEmpty) return null;

      final res = await http.post(
        Uri.https('oauth2.googleapis.com', '/token'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'client_id': _desktopClientId,
          if (_desktopClientSecret.trim().isNotEmpty)
            'client_secret': _desktopClientSecret.trim(),
          'refresh_token': refreshToken,
          'grant_type': 'refresh_token',
        },
      );

      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final accessToken = data['access_token'] as String? ?? '';
      if (accessToken.isEmpty) return null;

      final userInfo = await DriveRestClient.fetchUserInfo(accessToken);
      return GoogleAccountInfo(
        accountId: userInfo.sub,
        email: userInfo.email,
        accessToken: accessToken,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> signOut(String accountId) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      await _secureStorage.delete(key: _refreshTokenKey(accountId));
    } catch (_) {}
  }

  Future<void> revokeToken(String token, {String? accountId}) async {
    try {
      String? tokenToRevoke = token;
      if (accountId != null) {
        final refresh =
            await _secureStorage.read(key: _refreshTokenKey(accountId));
        if (refresh != null && refresh.isNotEmpty) {
          tokenToRevoke = refresh;
        }
        await _secureStorage.delete(key: _refreshTokenKey(accountId));
      }
      if (tokenToRevoke.isNotEmpty) {
        await http.post(
          Uri.https('oauth2.googleapis.com', '/revoke'),
          headers: {'Content-Type': 'application/x-www-form-urlencoded'},
          body: {'token': tokenToRevoke},
        );
      }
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
