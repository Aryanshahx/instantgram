import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

import '../utils/profile_link.dart';
import '../config/app_config.dart';

/// A post identifier from this app's links, or null.
String? postIdFromLink(Uri uri) {
  final segments = uri.pathSegments;
  String? id;
  if (uri.scheme == kAppScheme && uri.host == 'p' && segments.length == 1) {
    id = segments.single;
  } else if (uri.scheme == 'https' &&
      uri.host == Uri.tryParse(AppConfig.apiBaseUrl)?.host &&
      segments.length == 2 && segments.first == 'p') {
    id = segments.last;
  }
  return id != null && RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id) ? id : null;
}

/// Dispatch only links issued for the configured backend or the app scheme.
@visibleForTesting
void dispatchYapyardLink(Uri uri, {required void Function(String) onProfile, required void Function(String, String?) onPost}) {
  final postId = postIdFromLink(uri);
  if (postId != null) {
    final comments = uri.queryParametersAll['comment'];
    if (comments != null && (comments.length != 1 ||
        !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(comments.single))) {
      return;
    }
    onPost(postId, comments?.single);
    return;
  }
  final isApp = uri.scheme == kAppScheme && uri.host == 'u';
  final isWeb = uri.scheme == 'https' && uri.host == Uri.tryParse(AppConfig.apiBaseUrl)?.host;
  if (!isApp && !isWeb) return;
  final segments = uri.pathSegments;
  if ((isApp && segments.length != 1) ||
      (isWeb && (segments.length != 2 || segments.first != 'u'))) {
    return;
  }
  final name = usernameFromLink(uri.toString());
  if (name != null) onProfile(name);
}

/// Opens profiles from links: `instantgram://u/<username>` (from the web
/// page of a shared profile link or a QR code).
class DeepLinks {
  DeepLinks._();
  static final DeepLinks instance = DeepLinks._();

  /// Tests switch this off (no plugin).
  static bool disabled = false;

  StreamSubscription<Uri>? _sub;
  void Function(String)? _profile;
  void Function(String, String?)? _post;
  Uri? _pending;

  /// Start before the login screen so links received while signed out survive.
  void initialize() {
    if (disabled || kIsWeb || _sub != null) return;
    try {
      _sub = AppLinks().uriLinkStream.listen((uri) {
        if (_profile == null) {
          _pending = uri;
        } else {
          _dispatch(uri);
        }
      }, onError: (Object e) => debugPrint('deep link: $e'));
    } catch (e) {
      debugPrint('deep links off: $e');
    }
  }

  void _dispatch(Uri uri) {
    dispatchYapyardLink(uri, onProfile: (name) => _profile?.call(name),
        onPost: (id, comment) => _post?.call(id, comment));
  }

  void start(void Function(String username) onProfile, {
    void Function(String postId, String? commentId)? onPost,
  }) {
    if (disabled || kIsWeb) return;
    _profile = onProfile;
    _post = onPost;
    initialize();
    final pending = _pending;
    _pending = null;
    if (pending != null) {
      scheduleMicrotask(() {
      if (_profile != null) {
        _dispatch(pending);
      } else {
        _pending = pending;
      }
      });
    }
  }

  /// Detach the signed-in screen but keep listening through login/account switch.
  void stop() {
    _profile = null;
    _post = null;
  }
}
