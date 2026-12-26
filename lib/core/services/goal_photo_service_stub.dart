/// Web stub: local file-path goal photo storage is disabled on web.
class GoalPhotoService {
  GoalPhotoService._();

  static Future<String> saveNewPhoto({
    required String sourcePath,
    String? oldFileName,
  }) async {
    throw UnsupportedError('Goal photo storage is not supported on web.');
  }

  static Future<void> deletePhoto(String? fileName) async {}

  static Future<String?> resolvePhotoPath(String? fileName) async => null;
}
