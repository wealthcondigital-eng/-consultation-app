import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../config/app_config.dart';
import '../logging/auth_logger.dart';

/// Google Play Integrity for sensitive requests: login, booking and payment.
///
/// Before such a request [ApiClient.post] asks this class for headers. On
/// Android it gets a token from Play (through `IntegrityBridge.kt`) bound to
/// the action and a fresh nonce, and sends:
///
///  * `X-Integrity-Token`: the token, which only Google can open.
///  * `X-Integrity-Nonce`: the nonce; the server recomputes the binding from it
///    and the route it is serving.
///  * `X-Integrity-Error`: instead of a token, why there is none.
///
/// **Log only.** The server records what Play says and refuses nothing, and
/// this class never throws or holds a request back for more than [_timeout]:
/// a phone without Play, a slow Play, an iPhone or a test all just send the
/// request without a token.
///
/// The action names must match the server's routes exactly (`otp_request`,
/// `login`, `booking_instant`, `booking_schedule`, `payment_order`,
/// `payment_verify`), or every token is recorded as a mismatch.
abstract final class PlayIntegrity {
  static const _channel = MethodChannel('consult/integrity');

  /// Long enough for Play's first, cold preparation on a slow phone; short
  /// enough that a login never waits noticeably on a check that blocks nothing.
  static const _timeout = Duration(seconds: 4);

  static final Random _random = Random.secure();

  static bool get _supported =>
      !kIsWeb && Platform.isAndroid && AppConfig.playIntegrityProjectNumber > 0;

  static Future<Map<String, String>> headersFor(String action) async {
    if (!_supported) return const {};

    final nonce = _nonce();
    try {
      final token = await _channel
          .invokeMethod<String>('token', {
            'projectNumber': AppConfig.playIntegrityProjectNumber,
            'action': action,
            'nonce': nonce,
          })
          .timeout(_timeout);
      if (token == null || token.isEmpty) {
        return const {'X-Integrity-Error': 'empty_token'};
      }
      return {'X-Integrity-Token': token, 'X-Integrity-Nonce': nonce};
    } on TimeoutException {
      return const {'X-Integrity-Error': 'timeout'};
    } on PlatformException catch (error) {
      AuthLogger.event('INTEGRITY · no token', {
        'action': action,
        'code': error.code,
      });
      return {'X-Integrity-Error': _headerSafe(error.code)};
    } on MissingPluginException {
      return const {'X-Integrity-Error': 'no_bridge'};
    } catch (error) {
      return {'X-Integrity-Error': _headerSafe(error.runtimeType.toString())};
    }
  }

  /// 16 random bytes as hex: unique per request, safe in a header.
  static String _nonce() => List.generate(
    16,
    (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  static String _headerSafe(String value) {
    final cleaned = value.replaceAll(RegExp(r'[^A-Za-z0-9_.\-]'), '_');
    return cleaned.length > 80 ? cleaned.substring(0, 80) : cleaned;
  }
}
