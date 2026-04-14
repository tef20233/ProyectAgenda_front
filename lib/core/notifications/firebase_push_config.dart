import 'package:flutter/foundation.dart';

class FirebasePushConfig {
  FirebasePushConfig._();

  static bool get shouldAttemptInitialization =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
}
