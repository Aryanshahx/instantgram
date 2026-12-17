import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:instantgram/features/post/presentation/comments_sheet.dart';
import 'package:instantgram/core/services/deep_links.dart';
import 'package:instantgram/core/utils/share.dart';
import 'package:instantgram/shared/models/post.dart';

void main() {
  test('only actual Yapyard links dispatch, with safe IDs', () {
    String? profile, post, commentId;
    void route(String s) => dispatchYapyardLink(Uri.parse(s),
      onProfile: (name) => profile = name, onPost: (id, comment) { post = id; commentId = comment; });
    route('https://instantgram-backend.vercel.app/p/AbC_123');
    expect(post, 'AbC_123');
    route('instantgram://p/AbC_123?comment=reply_7');
    expect(commentId, 'reply_7');
    post = null;
    route('instantgram://p/AbC_123?comment=a%2Fb');
    expect(post, isNull);
    route('instantgram://p/AbC_123?comment=a&comment=b');
    expect(post, isNull);
    post = null;
    route('instantgram://p/Z9');
    expect(post, 'Z9');
    post = null;
    route('https://evil.example/p/Z9');
    route('https://instantgram-backend.vercel.app/p/a%2Fb');
    route('instantgram://p/first/second');
    expect(post, isNull);
    route('https://instantgram-backend.vercel.app/u/riya');
    expect(profile, 'riya');
    profile = null;
    route('https://evil.example/u/riya');
    route('https://instantgram-backend.vercel.app/u/riya/extra');
    expect(profile, isNull);
  });
  test('sharing a post links to the post rather than the media', () {
    final p = Post(id:'abc123', authorId:'a', authorUsername:'author',
      authorPhotoUrl:'', type:Post.photo, mediaUrl:'https://media.example/pic.jpg',
      mediaKey:'key', caption:'hello', aspectRatio:1, likesCount:0,
      commentsCount:0, repostsCount:0, viewsCount:0, pinned:false,
      createdAt:DateTime(2026));
    expect(postLink(p), 'https://instantgram-backend.vercel.app/p/abc123');
    expect(postLink(p), isNot(contains('media.example')));
    expect(commentLink(p, 'reply_7'), 'https://instantgram-backend.vercel.app/p/abc123?comment=reply_7');
  });
  testWidgets('shared reply opens its thread at the top', (tester) async {
    CommentTile.debugLiked = (_) => Stream.value(false);
    addTearDown(() => CommentTile.debugLiked = null);
    final p = Post(id:'abc123', authorId:'a', authorUsername:'author',
      authorPhotoUrl:'', type:Post.photo, mediaUrl:'https://media.example/pic.jpg',
      mediaKey:'key', caption:'hello', aspectRatio:1, likesCount:0,
      commentsCount:0, repostsCount:0, viewsCount:0, pinned:false,
      createdAt:DateTime(2026));
    Comment c(String id, {String parent = ''}) => Comment(id:id,
      authorId:'u', authorUsername:'user', authorPhotoUrl:'', text:id,
      createdAt:DateTime(2026), parentId:parent);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CommentsSheet(
      post:p, myUid:'me', initialCommentId:'target',
      stream:Stream.value([c('other'),c('parent'),c('r1',parent:'parent'),
        c('r2',parent:'parent'),c('target',parent:'parent')])))));
    await tester.pump(); await tester.pump();
    expect(find.byKey(const ValueKey('comment-target')), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const ValueKey('comment-target'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const ValueKey('comment-other'))).dy));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
