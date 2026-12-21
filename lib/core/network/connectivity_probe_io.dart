import 'dart:io';

Future<bool> hasLiveInternetConnection() async {
  try {
    final List<InternetAddress> result =
        await InternetAddress.lookup('www.youtube.com')
            .timeout(const Duration(milliseconds: 650));
    return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
  } catch (_) {
    return false;
  }
}
