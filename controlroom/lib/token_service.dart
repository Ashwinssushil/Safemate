import 'dart:io';
import 'dart:convert';

class TokenService {
  Future<String> fetchToken() async {
    try {
      HttpClient client = HttpClient()
        ..badCertificateCallback = (X509Certificate cert, String host, int port) => true;

      // Get base URL
      final baseRequest = await client.getUrl(Uri.parse('https://raw.githubusercontent.com/Ashwinssushil/URL/main/url.txt'));
      final baseResponse = await baseRequest.close();
      final baseUrl = await baseResponse.transform(utf8.decoder).join();

      if (baseResponse.statusCode != 200) {
        throw Exception('Failed to fetch base URL: ${baseResponse.statusCode}');
      }

      // Combine URL and fetch token
      final completeUrl = '${baseUrl.trim()}/token?uid=0';
      final tokenRequest = await client.getUrl(Uri.parse(completeUrl));
      final tokenResponse = await tokenRequest.close();
      final jsonString = await tokenResponse.transform(utf8.decoder).join();

      if (tokenResponse.statusCode == 200) {
        final jsonData = jsonDecode(jsonString);
        final token = jsonData['token'] as String?;

        if (token == null) {
          throw Exception('Token not found in response');
        }

        print('Token: $token....................................!');
        return token;
      } else {
        throw Exception('Token fetch error: ${tokenResponse.statusCode}');
      }
    } catch (e) {
      print('Error: $e....................................!');
      rethrow;
    }
  }
}