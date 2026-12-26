import 'package:web/web.dart' as web;

void openRelativePage(String relativePath) {
  web.window.open(relativePath, '_blank');
}
