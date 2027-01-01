import '../../core/format.dart';
import '../../domain/domain.dart';
import '../gym_queries.dart';
import 'base.dart';

/// Profiles, messages, notices and the community.
mixin SocialCommands on GymCommands {
  /// Updates an account. People can edit their own.
  void savePerson(Person person) {
    needFor(
      person.id,
      person.role.isStaff ? Permission.manageStaff : Permission.editMembers,
    );
    if (person.name.trim().isEmpty) throw const GymRule('Add a name first.');
    // Roles change through setRole only.
    setPerson(person.copyWith(role: state.person(person.id).role));
    if (person.id != me.id) {
      log(AuditKind.people, 'Edited ${person.name}');
    }
  }

  void saveProfile(MemberProfile profile) {
    needFor(profile.id, Permission.editMembers);
    setProfile(profile);
  }

  /// Gives a member a trainer or a nutritionist.
  void assignCoach(String memberId, String staffId) {
    needFor(memberId, Permission.editMembers);
    final p = state.profileOf(memberId);
    final food = state.person(staffId).role == Role.nutritionist;
    setProfile(
      food
          ? p.copyWith(nutritionistId: staffId)
          : p.copyWith(trainerId: staffId),
    );
    tell(
      staffId,
      'New client: ${state.person(memberId).name}',
      kind: NoticeKind.training,
      route: food ? '/nutrition/client/$memberId' : '/trainer/client/$memberId',
    );
  }

  // Messages and notices -------------------------------------------------------

  void sendMessage(String to, String text, {String? from}) {
    final body = text.trim();
    if (body.isEmpty) return;
    final sender = from ?? me.id;
    set(
      state.copyWith(
        messages: [
          ...state.messages,
          Message(id: newId('g'), from: sender, to: to, at: now(), text: body),
        ],
      ),
    );
  }

  /// Marks everything from [other] as read. The demo club passes [reader] when
  /// someone else opens your message.
  void readThread(String other, {String? reader}) {
    final id = reader ?? meId;
    if (id == null ||
        !state.messages.any((m) => m.from == other && m.to == id && !m.seen)) {
      return;
    }
    set(
      state.copyWith(
        messages: [
          for (final m in state.messages)
            m.from == other && m.to == id && !m.seen ? m.read : m,
        ],
      ),
    );
  }

  void readNotice(String id) => set(
    state.copyWith(
      notices: [for (final n in state.notices) n.id == id ? n.read : n],
    ),
  );

  void readAllNotices() {
    final id = me.id;
    set(
      state.copyWith(
        notices: [
          for (final n in state.notices) n.to == id && !n.seen ? n.read : n,
        ],
      ),
    );
  }

  void clearNotice(String id) => set(
    state.copyWith(
      notices: [
        for (final n in state.notices)
          if (n.id != id) n,
      ],
    ),
  );

  /// Puts back a notice that was cleared, in its old place.
  void restoreNotice(Notice notice) {
    if (state.notices.any((n) => n.id == notice.id)) return;
    set(
      state.copyWith(
        notices: [...state.notices, notice]
          ..sort((a, b) => b.at.compareTo(a.at)),
      ),
    );
  }

  void clearNotices() {
    final id = me.id;
    set(
      state.copyWith(
        notices: [
          for (final n in state.notices)
            if (n.to != id) n,
        ],
      ),
    );
  }

  // Community -----------------------------------------------------------------

  /// Gives or takes back a high five.
  void cheer(String postId) {
    final id = me.id;
    set(
      state.copyWith(
        feed: [
          for (final p in state.feed)
            p.id != postId
                ? p
                : p.withCheers(
                    p.cheers.contains(id)
                        ? [
                            for (final c in p.cheers)
                              if (c != id) c,
                          ]
                        : [...p.cheers, id],
                  ),
        ],
      ),
    );
  }

  void sharePost(String text) {
    if (text.trim().isEmpty) throw const GymRule('Write something first.');
    post(PostKind.note, text.trim());
  }

  /// Joins or leaves a challenge.
  void toggleChallenge(String challengeId) {
    final id = me.id;
    set(
      state.copyWith(
        challenges: [
          for (final c in state.challenges)
            c.id != challengeId
                ? c
                : c.withJoined(
                    c.joined.contains(id)
                        ? [
                            for (final j in c.joined)
                              if (j != id) j,
                          ]
                        : [...c.joined, id],
                  ),
        ],
      ),
    );
  }

  /// Rates a person, a class type or the club. A second review of the same
  /// thing replaces the first.
  void review(String about, int stars, {String text = ''}) {
    final id = me.id;
    final old = state.reviews
        .where((r) => r.by == id && r.about == about)
        .firstOrNull;
    final entry = Review(
      id: newId('q'),
      by: id,
      about: about,
      stars: stars.clamp(1, 5),
      text: text.trim(),
      at: now(),
    );
    set(
      state.copyWith(
        reviews: [
          entry,
          for (final r in state.reviews)
            if (r.id != old?.id) r,
        ],
      ),
    );
    final work = state.staff[about];
    if (work == null) return;
    final before = work.rating * work.ratings - (old?.stars ?? 0);
    final count = old == null ? work.ratings + 1 : work.ratings;
    set(
      state.copyWith(
        staff: {
          ...state.staff,
          about: work.copyWith(
            rating: (before + entry.stars) / (count == 0 ? 1 : count),
            ratings: count,
          ),
        },
      ),
    );
    tell(
      about,
      '${Fmt.count(entry.stars, 'star')} from ${me.firstName}',
      body: entry.text,
      kind: NoticeKind.win,
    );
  }
}
