import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Stores goal photos inside the app's documents directory using only file names.
class GoalPhotoService {
  GoalPhotoService._();

  static Future<Directory> _photoDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final sep = Platform.pathSeparator;
    final dir = Directory('${docs.path}${sep}goal_photos');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static String _extensionOf(String path) {
    final dot = path.lastIndexOf('.');
    final slash = path.lastIndexOf(RegExp(r'[/\\]'));
    if (dot > slash && dot != -1 && dot < path.length - 1) {
      return path.substring(dot);
    }
    return '.jpg';
  }

  /// Copies [sourcePath] into the app's goal_photos folder with a new unique name,
  /// deletes [oldFileName] if present, and returns the new file name.
  static Future<String> saveNewPhoto({
    required String sourcePath,
    String? oldFileName,
  }) async {
    final dir = await _photoDir();
    final ext = _extensionOf(sourcePath);
    final newFileName = 'goal_${DateTime.now().microsecondsSinceEpoch}$ext';
    final destPath = '${dir.path}${Platform.pathSeparator}$newFileName';

    await File(sourcePath).copy(destPath);
    if (oldFileName != null && oldFileName.isNotEmpty) {
      await deletePhoto(oldFileName);
    }
    return newFileName;
  }

  static Future<void> deletePhoto(String? fileName) async {
    if (fileName == null || fileName.trim().isEmpty) return;
    try {
      final dir = await _photoDir();
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore file-system cleanup errors.
    }
  }

  static Future<File?> resolvePhotoFile(String? fileName) async {
    if (fileName == null || fileName.trim().isEmpty) return null;
    try {
      final dir = await _photoDir();
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      if (await file.exists()) return file;
    } catch (_) {}
    return null;
  }
}
