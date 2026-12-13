import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';

typedef IdTokenReader = Future<String?> Function();

/// Transport policy applies to generated clients; tokens never follow redirects.
BookwellSdk createClinicClient(IdTokenReader readToken, {Dio? transport}) {
  final dio = transport ?? Dio();
  dio.options = BaseOptions(
    baseUrl: 'https://api.bookwell.aladdinpop.com/v1',
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 15),
    followRedirects: false,
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final target = options.uri;
        if (target.scheme != 'https' ||
            target.host != 'api.bookwell.aladdinpop.com' ||
            target.userInfo.isNotEmpty ||
            (target.hasPort && target.port != 443) ||
            !target.path.startsWith('/v1/')) {
          handler.reject(
            DioException(
              requestOptions: options,
              error: 'untrusted_api_origin',
            ),
          );
          return;
        }
        options.followRedirects = false;
        options.headers['Cache-Control'] = 'no-store';
        final secure = options.extra['secure'];
        if (secure is List && secure.isNotEmpty) {
          try {
            final token = await readToken();
            if (token == null ||
                token.isEmpty ||
                token.contains(RegExp(r'\s'))) {
              throw StateError('sign_in_required');
            }
            options.headers['Authorization'] = 'Bearer $token';
          } catch (_) {
            handler.reject(
              DioException(requestOptions: options, error: 'sign_in_required'),
            );
            return;
          }
        }
        handler.next(options);
      },
    ),
  );
  return BookwellSdk(dio: dio, interceptors: []);
}
