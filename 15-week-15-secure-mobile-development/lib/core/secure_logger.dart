import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import '../monitoring/telemetry_service.dart';

/// Logger aman: hanya aktif pada mode debug dan selalu menyensor PII/token.
void logSecureEvent(String message, {String name = 'app.debug'}) {
  if (!kDebugMode) return;
  developer.log(TelemetryService.sanitizeLogText(message), name: name);
}
