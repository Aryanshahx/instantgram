import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../shared/models/post.dart';
import 'hyper_intelligence.dart';

/// Decides what the signed-in user may see:
/// blocked users, private accounts and post audience.
class ContentFilter {
  ContentFilter._();
  static final ContentFilter instance = ContentFilter._();

  String _me = '';
  Set<String> _following = {};
  Set<String> _blocked = {};
  Set<String> _private = {};

  /// Changes every time one of the lists changes (use to rebuild).
  final ValueNotifier<int> version = ValueNotifier(0);

  final List<StreamSubscription<dynamic>> _subs = [];
  Completer<bool>? _ready;
  Future<bool> get ready => _ready?.future ?? Future.value(false);

  String get me => _me;

  /// Signed-in uid ('' when signed out / in tests). Never throws.
  String get uid {
    if (_me.isNotEmpty) return _me;
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  Set<String> get following => _following;
  Set<String> get blocked => _blocked;
  bool isBlocked(String uid) => _blocked.contains(uid);
  bool isFollowing(String uid) => _following.contains(uid);
  bool isPrivate(String uid) => _private.contains(uid);

  void _bump() => version.value++;

  /// v0.18: re-filter open lists (Hyper Intelligence settings changed).
  void refresh() => _bump();

  /// Start listening for [uid] (called when the main screen opens).
  void start(String uid) {
    if (_me == uid && _subs.isNotEmpty) return;
    stop();
    _me = uid;
    final db = FirebaseFirestore.instance;
    final user = db.collection('users').doc(uid);
    final ready = _ready = Completer<bool>();
    final loaded = <int>{};
    void loadedPart(int part, int count) {
      if (ready.isCompleted) return;
      // The existing queries are capped: a truncated list cannot prove access.
      if (count >= 1000) { ready.complete(false); return; }
      loaded.add(part);
      if (loaded.length == 3) ready.complete(true);
    }
    void onErr(Object _) { if (!ready.isCompleted) ready.complete(false); }
    _subs.add(
      user.collection('following').limit(1000).snapshots(includeMetadataChanges: true).listen((s) {
        _following = s.docs.map((d) => d.id).toSet();
        _bump();
        if (!s.metadata.isFromCache && !s.metadata.hasPendingWrites) {
          loadedPart(0, s.docs.length);
        }
      }, onError: onErr),
    );
    _subs.add(
      user.collection('blocked').limit(1000).snapshots(includeMetadataChanges: true).listen((s) {
        _blocked = s.docs.map((d) => d.id).toSet();
        _bump();
        if (!s.metadata.isFromCache && !s.metadata.hasPendingWrites) {
          loadedPart(1, s.docs.length);
        }
      }, onError: onErr),
    );
    _subs.add(
      db
          .collection('users')
          .where('isPrivate', isEqualTo: true)
          .limit(1000)
          .snapshots(includeMetadataChanges: true)
          .listen((s) {
            _private = s.docs.map((d) => d.id).toSet();
            _bump();
            if (!s.metadata.isFromCache && !s.metadata.hasPendingWrites) {
              loadedPart(2, s.docs.length);
            }
          }, onError: onErr),
    );
  }

  void stop() {
    final ready = _ready;
    if (ready != null && !ready.isCompleted) ready.complete(false);
    _ready = null;
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _me = '';
    _following = {};
    _blocked = {};
    _private = {};
    _bump();
  }

  /// For tests.
  @visibleForTesting
  void debugSet({
    String me = 'me',
    Set<String> following = const {},
    Set<String> blocked = const {},
    Set<String> private = const {},
  }) {
    _me = me;
    _following = {...following};
    _blocked = {...blocked};
    _private = {...private};
    _bump();
  }

  /// Can I see content from [authorId] with this [audience]?
  bool canSeeFrom(String authorId, String audience) {
    if (authorId == uid) return true;
    if (_blocked.contains(authorId)) return false;
    switch (audience) {
      case Audience.onlyMe:
        return false;
      case Audience.followers:
        return _following.contains(authorId);
    }
    if (_private.contains(authorId)) return _following.contains(authorId);
    return true;
  }

  // v0.18: + Hyper Intelligence (hidden content, sensitive for under 18 /
  // "Hide" in Settings)
  bool canSee(Post p) =>
      canSeeFrom(p.authorId, p.audience) &&
      !HyperIntelligence.instance.hides(p);
  bool canSeeStory(Story s) =>
      canSeeFrom(s.authorId, s.audience) &&
      !HyperIntelligence.instance.hidesStory(s);

  List<Post> filter(List<Post> list) => list.where(canSee).toList();

  /// Re-filters [source] whenever the lists change.
  Stream<List<T>> watch<T>(Stream<List<T>> source, bool Function(T item) test) {
    // v0.12: every listener gets its own subscription, so the same stream
    // can be listened again (tabs on the profile rebuild their lists).
    // Before, a second listen crashed: "Stream has already been listened to".
    List<T>? last;
    return Stream<List<T>>.multi((c) {
      var closed = false;
      StreamSubscription<List<T>>? sub;
      void emit() {
        final l = last;
        if (l != null && !closed) c.add(l.where(test).toList());
      }

      // newest list right away (a shared source only sends changes later)
      emit();
      version.addListener(emit);
      try {
        sub = source.listen(
          (v) {
            last = v;
            emit();
          },
          onError: (Object e, StackTrace st) {
            if (!closed) c.addError(e, st);
          },
          onDone: () {
            closed = true;
            version.removeListener(emit);
            c.close();
          },
        );
      } on StateError {
        // a one-time source that is already in use: keep the last list
      }
      c.onPause = () => sub?.pause();
      c.onResume = () => sub?.resume();
      c.onCancel = () {
        closed = true;
        version.removeListener(emit);
        return sub?.cancel();
      };
    });
  }

  Stream<List<Post>> visiblePosts(Stream<List<Post>> source) =>
      watch<Post>(source, canSee);

  /// v0.16: feeds, Explore, Clips and search leave out "profile only"
  /// posts (they are still on the profile grid).
  /// v0.18: sensitive posts are only in feeds of people who follow the
  /// author (blurred) - never recommended to others (Explore, Clips,
  /// hashtags, search).
  bool canSeeInFeeds(Post p) =>
      canSee(p) &&
      !p.profileOnly &&
      (!p.sensitive || p.authorId == uid || _following.contains(p.authorId));

  Stream<List<Post>> feedPosts(Stream<List<Post>> source) =>
      watch<Post>(source, canSeeInFeeds);
}
