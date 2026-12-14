class LocalStreamProxy {
  LocalStreamProxy._();

  static final LocalStreamProxy instance = LocalStreamProxy._();

  Future<String> registerUrl(
    String remoteUrl, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    return remoteUrl;
  }

  Future<void> dispose() async {}
}
