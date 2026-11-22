import '../../../core/config/app_config.dart';
import '../../../core/services/app_info_service.dart';
import '../../../core/services/link_opening_service.dart';

enum PrivacyOpenResult { opened, notConfigured, offline, failed }

class PrivacyPolicyService {
  const PrivacyPolicyService({
    this.url = AppConfig.privacyPolicyUrl,
    this.appInfo = const AppInfoService(),
    this.linkOpening = const LinkOpeningService(),
  });

  final String url;
  final AppInfoService appInfo;
  final LinkOpeningService linkOpening;

  Future<PrivacyOpenResult> open() async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return PrivacyOpenResult.notConfigured;
    }
    try {
      if (await appInfo.hasInternet() == false) {
        return PrivacyOpenResult.offline;
      }
      return await linkOpening.open(uri.toString())
          ? PrivacyOpenResult.opened
          : PrivacyOpenResult.failed;
    } catch (_) {
      // Platform errors must not leak URLs or native diagnostics to the user.
      return PrivacyOpenResult.failed;
    }
  }
}
