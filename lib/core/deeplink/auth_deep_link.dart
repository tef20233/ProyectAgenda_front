enum AuthDeepLinkAction { verifyEmail, resetPassword, unknown }

class AuthDeepLinkPayload {
  const AuthDeepLinkPayload({
    required this.uri,
    required this.token,
    required this.action,
  });

  final Uri uri;
  final String token;
  final AuthDeepLinkAction action;
}

AuthDeepLinkPayload? parseAuthDeepLink(Uri uri) {
  final token = _extractToken(uri);
  if (token == null || token.isEmpty) {
    return null;
  }

  final action = _resolveAction(uri);
  return AuthDeepLinkPayload(uri: uri, token: token, action: action);
}

String? _extractToken(Uri uri) {
  final direct = uri.queryParameters['token']?.trim();
  if (direct != null && direct.isNotEmpty) {
    return direct;
  }

  final code = uri.queryParameters['code']?.trim();
  if (code != null && code.isNotEmpty) {
    return code;
  }

  final fragment = uri.fragment.trim();
  if (fragment.isEmpty) {
    return null;
  }

  final fragmentUri = Uri.tryParse('scheme://dummy?$fragment');
  final fragmentToken = fragmentUri?.queryParameters['token']?.trim();
  if (fragmentToken != null && fragmentToken.isNotEmpty) {
    return fragmentToken;
  }

  final fragmentCode = fragmentUri?.queryParameters['code']?.trim();
  if (fragmentCode != null && fragmentCode.isNotEmpty) {
    return fragmentCode;
  }

  return null;
}

AuthDeepLinkAction _resolveAction(Uri uri) {
  final path = uri.path.toLowerCase();
  final host = uri.host.toLowerCase();
  final actionParam = (uri.queryParameters['action'] ?? '').toLowerCase();
  final modeParam = (uri.queryParameters['mode'] ?? '').toLowerCase();

  final hint = '$host $path $actionParam $modeParam';

  if (hint.contains('verify-email') ||
      hint.contains('verify') ||
      hint.contains('email-verification') ||
      hint.contains('email_verification')) {
    return AuthDeepLinkAction.verifyEmail;
  }

  if (hint.contains('reset-password') ||
      hint.contains('password-reset') ||
      hint.contains('password_reset') ||
      hint.contains('reset')) {
    return AuthDeepLinkAction.resetPassword;
  }

  return AuthDeepLinkAction.unknown;
}
