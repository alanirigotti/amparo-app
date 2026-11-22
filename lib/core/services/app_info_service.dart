import 'package:flutter/services.dart';

class AppInfoService {
  const AppInfoService();
  static const _channel = MethodChannel('amparo/app_info');

  Future<String> installedVersion() async {
    try {
      return await _channel.invokeMethod<String>('installedVersion') ??
          'Não disponível neste dispositivo';
    } on PlatformException {
      return 'Não disponível neste dispositivo';
    } on MissingPluginException {
      return 'Não disponível neste dispositivo';
    }
  }

  // null means the platform cannot report connectivity. No probe is sent.
  Future<bool?> hasInternet() async {
    try {
      return await _channel.invokeMethod<bool>('hasInternet');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
