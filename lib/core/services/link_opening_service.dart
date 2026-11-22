import 'package:url_launcher/url_launcher.dart';

class LinkOpeningService {
  const LinkOpeningService();

  Future<bool> open(String value) async {
    final uri = Uri.tryParse(value);
    if (uri == null || !{'http', 'https'}.contains(uri.scheme.toLowerCase())) {
      return false;
    }
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
