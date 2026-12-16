import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_xi/notifications/notification_service.dart';

import '../helpers/fixtures.dart';

void main() {
  final b = loadBootstrap();
  final fixtures = loadFixtures();
  final now = b.currentEvent!.deadline!.add(const Duration(days: 1));

  test('deadline reminders are scheduled before upcoming deadlines', () {
    final plan = NotificationService.plan(
      bootstrap: b,
      fixtures: fixtures,
      prefs: const ReminderPrefs(deadline: true, deadlineLeads: [120], kickoff: false, favouriteOnly: false, wrapUp: false),
      now: now,
    );
    expect(plan, isNotEmpty);
    expect(plan.length, lessThanOrEqualTo(3));
    final first = plan.first;
    expect(first.id, 1000 + b.nextGw!);
    expect(first.at, b.nextEvent!.deadline!.subtract(const Duration(minutes: 120)));
    expect(plan.every((r) => r.at.isAfter(now)), isTrue);
  });

  test('24 h, 2 h and custom deadline reminders are all planned', () {
    final plan = NotificationService.plan(
      bootstrap: b,
      fixtures: fixtures,
      prefs: const ReminderPrefs(deadline: true, deadlineLeads: [120, 1440, 300, 120], kickoff: false, favouriteOnly: false, wrapUp: false),
      now: now,
    );
    final next = b.nextEvent!;
    final forNext = plan.where((r) => r.title.startsWith(next.name)).toList();
    expect(forNext.map((r) => next.deadline!.difference(r.at).inMinutes).toSet(), {120, 300, 1440});
    expect(plan.map((r) => r.id).toSet().length, plan.length, reason: 'ids are unique');
    expect(NotificationService.leadLabel(1440), '24 h');
    expect(NotificationService.leadLabel(90), '1 h 30 min');
  });

  test('kickoff reminders 30 minutes before, filtered to favourite club', () {
    final next = fixtures.where((f) => f.event == b.nextGw).toList();
    final team = next.first.teamH;
    final all = NotificationService.plan(
      bootstrap: b, fixtures: fixtures, now: now,
      prefs: const ReminderPrefs(deadline: false, deadlineLeads: [60], kickoff: true, favouriteOnly: false, wrapUp: false),
    );
    final fav = NotificationService.plan(
      bootstrap: b, fixtures: fixtures, now: now,
      prefs: ReminderPrefs(deadline: false, deadlineLeads: [60], kickoff: true, favouriteOnly: true, wrapUp: false, favouriteTeamId: team),
    );
    expect(all.length, greaterThan(fav.length));
    expect(fav, isNotEmpty);
    final f = next.first;
    final r = fav.firstWhere((r) => r.id == 2000000 + f.id);
    expect(r.at, f.kickoff!.subtract(const Duration(minutes: 30)));
  });

  test('nothing scheduled when every category is off', () {
    expect(
      NotificationService.plan(
        bootstrap: b, fixtures: fixtures, now: now,
        prefs: const ReminderPrefs(deadline: false, deadlineLeads: [60], kickoff: false, favouriteOnly: false, wrapUp: false),
      ),
      isEmpty,
    );
  });

  test('reminder ids are unique', () {
    final plan = NotificationService.plan(
      bootstrap: b, fixtures: fixtures, now: now,
      prefs: const ReminderPrefs(deadline: true, deadlineLeads: [60], kickoff: true, favouriteOnly: false, wrapUp: true),
    );
    expect(plan.map((r) => r.id).toSet(), hasLength(plan.length));
  });
}
