import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/services/content_filter.dart';
import '../../core/theme/app_colors.dart';
import '../models/user_profile.dart';
import '../navigation.dart';
import 'avatar.dart';
import 'follow_chip.dart';
import 'verified_badge.dart';

/// Filter popular accounts without recommending the viewer, blocks or follows.
List<UserProfile> pickSuggestedAccounts(
  Iterable<UserProfile> people, {
  required String me,
  required Set<String> blocked,
  required Set<String> following,
}) {
  if (me.isEmpty) return const [];
  return people.where((p) =>
      p.uid != me && p.username.isNotEmpty &&
      !blocked.contains(p.uid) && !following.contains(p.uid)).take(10).toList();
}

/// A small list of real accounts, excluding the viewer, follows and blocks.
class SuggestedAccounts extends StatefulWidget {
  const SuggestedAccounts({super.key, this.vertical = false});

  final bool vertical;

  @override
  State<SuggestedAccounts> createState() => _SuggestedAccountsState();
}

class _SuggestedAccountsState extends State<SuggestedAccounts> {
  late final Future<List<UserProfile>> _people = _load();

  Future<List<UserProfile>> _load() async {
    final result = await FirebaseFirestore.instance
        .collection('users')
        .orderBy('followersCount', descending: true)
        .limit(50)
        .get();
    final people = result.docs.map(UserProfile.fromDoc).toList();
    people.shuffle();
    return people;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<UserProfile>>(
      future: _people,
      builder: (context, snapshot) {
        final people = snapshot.data;
        if (people == null) return const SizedBox.shrink();
        return ValueListenableBuilder<int>(
          valueListenable: ContentFilter.instance.version,
          builder: (context, version, child) {
            final filter = ContentFilter.instance;
            final shown = pickSuggestedAccounts(
              people, me: filter.uid, blocked: filter.blocked,
              following: filter.following,
            );
            if (shown.isEmpty || filter.uid.isEmpty) {
              return const SizedBox.shrink();
            }
            if (widget.vertical) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Text('Suggested accounts', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ),
                for (final p in shown.take(5))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                    child: Row(children: [
                      InkWell(onTap: () => openProfile(context, p.uid),
                        child: Avatar(url: p.photoUrl, name: p.displayName, size: 38)),
                      const SizedBox(width: 8),
                      Expanded(child: InkWell(onTap: () => openProfile(context, p.uid),
                        child: NameBadge(p.username, uid: p.uid,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)))),
                      FollowChip(targetUid: p.uid),
                    ]),
                  ),
              ]);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Text('Suggested accounts',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ),
                SizedBox(
                  height: 160,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: shown.length,
                    separatorBuilder: (context, index) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final p = shown[i];
                      return Container(
                        width: 132,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: () => openProfile(context, p.uid),
                              child: Avatar(url: p.photoUrl, name: p.displayName, size: 44),
                            ),
                            const SizedBox(height: 5),
                            NameBadge(p.username, uid: p.uid,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 5),
                            FollowChip(targetUid: p.uid),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
