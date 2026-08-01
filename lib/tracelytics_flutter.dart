import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

class Tracelytics {
  static String? _dsn;
  static String _endpoint = 'http://localhost:8080/api/v1/store';
  static String _environment = 'production';
  static String _release = '1.0.0';
  static bool _enabled = true;

  static void init({
    required String dsn,
    String? endpoint,
    String? environment,
    String? release,
    bool enabled = true,
  }) {
    _dsn = dsn;
    if (endpoint != null) _endpoint = endpoint;
    if (environment != null) _environment = environment;
    if (release != null) _release = release;
    _enabled = enabled;

    // Catch Flutter Framework Errors
    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      captureException(details.exception, stackTrace: details.stack);
    };

    // Catch Asynchronous Errors
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      captureException(error, stackTrace: stack);
      return true;
    };
  }

  static Future<String?> captureException(Object exception, {StackTrace? stackTrace, Map<String, dynamic>? extra}) async {
    if (!_enabled || _dsn == null || _dsn!.isEmpty) return null;

    try {
      final String stStr = stackTrace?.toString() ?? StackTrace.current.toString();
      final List<String> lines = stStr.split('\n');

      final List<Map<String, dynamic>> frames = [];
      for (final String line in lines) {
        if (line.trim().isEmpty) continue;
        frames.add({
          'file': 'main.dart',
          'abs_path': line.trim(),
          'line': 1,
          'function': line.split(' ').firstWhere((e) => e.isNotEmpty, defaultValue: () => 'unknown'),
        });
      }

      final Map<String, dynamic> payload = {
        'title': 'FlutterError: ${exception.toString()}',
        'culprit': 'main.dart:1',
        'severity': 'critical',
        'type': 'error',
        'environment': _environment,
        'release': _release,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
        'stacktrace': {'frames': frames},
        'request_context': extra ?? {},
        'tags': {
          'platform': 'flutter',
          'is_web': kIsWeb.toString(),
        },
      };

      final response = await http.post(
        Uri.parse(_endpoint),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_dsn',
          'X-Tracelytics-SDK': 'tracelytics-flutter/1.0.0',
        },
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 2));

      if (response.statusCode == 201) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        return body['data']?['event_id'] as String?;
      }
    } catch (e) {
      debugPrint('[Tracelytics SDK Exception Report Failed] $e');
    }
    return null;
  }
}
