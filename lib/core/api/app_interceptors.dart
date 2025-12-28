 import 'package:bakeDelivary/app.dart';
import 'package:dio/dio.dart';
import 'package:bakeDelivary/injection_container.dart';
import 'package:bakeDelivary/core/app_constants/local_cache_keys.dart';
import 'package:bakeDelivary/core/helpers/shared_prefrences.dart';
import 'package:bakeDelivary/core/network/netwok_info.dart';
import 'package:easy_localization/easy_localization.dart';

class AppInterceptors extends Interceptor {
  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    // Always set language header regardless of network status
    try {
      final locale = navigatorKey.currentContext?.locale;
      final languageCode = locale?.languageCode ?? 'en';
      options.headers['Content-Language'] = languageCode;
      options.headers['Accept-Language'] = languageCode;
    } catch (e) {
      // Fallback if context is not available
      options.headers['Content-Language'] = 'en';
      options.headers['Accept-Language'] = 'en';
    }

    if (await getIt<NetworkInfo>().isConnected) {
      String? token = getIt<CacheHelper>().getData(key: AppLocalCacheKey.token);
      if (token != null) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    
    handler.next(options);
  }
}
