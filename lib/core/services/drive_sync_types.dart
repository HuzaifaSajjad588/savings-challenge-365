/// Public metadata for a signed-in Google account (web only).
class GoogleAccountInfo {
  const GoogleAccountInfo({
    required this.accountId,
    required this.email,
    required this.accessToken,
  });

  final String accountId;
  final String email;
  final String accessToken;
}

class DriveFileMetadata {
  const DriveFileMetadata({
    required this.fileId,
    required this.modifiedTime,
    this.md5Checksum,
  });

  final String fileId;
  final String modifiedTime;
  final String? md5Checksum;
}

class DriveFileContent {
  const DriveFileContent({
    required this.metadata,
    required this.jsonBody,
  });

  final DriveFileMetadata metadata;
  final String jsonBody;
}

class DriveSyncException implements Exception {
  const DriveSyncException(this.message, {this.needsReconnect = false});

  final String message;
  final bool needsReconnect;

  @override
  String toString() => message;
}
