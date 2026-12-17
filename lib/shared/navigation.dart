import 'package:flutter/material.dart';

import '../core/services/app_settings.dart';
import '../core/services/content_filter.dart';
import '../features/post/data/post_repository.dart'
    show PostRepository, ViewSource;
import '../features/post/presentation/post_detail_screen.dart';
import '../features/post/presentation/comments_sheet.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/reels/presentation/clips_screen.dart';
import 'models/post.dart';

void openProfile(BuildContext context, String uid) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ProfileScreen(uid: uid, standalone: true),
    ),
  );
}

/// Photo -> detail page. Clip -> full-screen clips player (swipe through clips).
/// Opens a clip (full screen list) or a post page.
/// [source] tells Analytics where the view came from.
void openPost(
  BuildContext context,
  List<Post> posts,
  int index, {
  String source = ViewSource.profile,
}) {
  final post = posts[index];
  if (post.isClip) {
    final clips = posts.where((p) => p.isClip).toList();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ClipsScreen(
          clips: clips,
          initialIndex: clips.indexWhere((p) => p.id == post.id),
          source: source,
        ),
      ),
    );
  } else {
    AppSettings.instance.addHistory(post.id, isClip: false);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PostDetailScreen(postId: post.id, source: source),
      ),
    );
  }
}

/// Opens a post or clip by id (e.g. from a chat message).
Future<void> openPostById(BuildContext context, String postId,
    {String? commentId, bool sharedLink = false}) async {
  final nav = Navigator.of(context);
  if (sharedLink) {
    final ready = await ContentFilter.instance.ready.timeout(
        const Duration(seconds: 15), onTimeout: () => false);
    if (!context.mounted || !nav.mounted) return;
    if (!ready) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not check access. Please try this link again.')));
      return;
    }
  }
  Post? post;
  try {
    post = await PostRepository.instance.watch(postId).first;
  } catch (_) {
    post = null;
  }
  if (!context.mounted || !nav.mounted) return;
  final item = post;
  bool openedComments = false;
  nav.push(MaterialPageRoute(builder: (routeContext) {
    if (!openedComments && item != null && !item.isClip && commentId != null) {
      openedComments = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (routeContext.mounted) {
          showComments(routeContext, item, initialCommentId: commentId);
        }
      });
    }
    return item != null && item.isClip
        ? ClipsScreen(clips: [item], source: ViewSource.other,
            initialCommentId: commentId)
        : PostDetailScreen(postId: postId);
  }));
}
