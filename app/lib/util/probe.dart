import 'dart:io';

/// Minimal HTTP reachability probe shared by onboarding, the remote settings
/// page and the web home retry path.
class ServerProbe {
  static Future<bool> check(String baseUrl) async {
    if (baseUrl.isEmpty) return false;
    try {
      final uri = Uri.parse(baseUrl);
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
      final request = await client.getUrl(uri);
      final response = await request.close().timeout(const Duration(seconds: 6));
      await response.drain<void>();
      client.close(force: true);
      return response.statusCode >= 200 && response.statusCode < 500;
    } catch (_) {
      return false;
    }
  }
}
