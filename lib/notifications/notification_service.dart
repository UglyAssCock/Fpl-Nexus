import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/utils/format.dart';
import '../data/models/bootstrap.dart';
import '../data/models/fixture.dart';

/// User-selected reminder categories.
class ReminderPrefs {
  const ReminderPrefs({
    required this.deadline,
    required this.deadlineLeadMinutes,
    required this.kickoff,
    required this.favouriteOnly,
    required this.wrapUp,
    this.favouriteTeamId,
  });

  final bool deadline;
  final int deadlineLeadMinutes;
  final bool kickoff;
  final bool favouriteOnly;
  final bool wrapUp;
  final int? favouriteTeamId;

  bool get any => deadline || kickoff || wrapUp;
}

/// A reminder to schedule. Pure data so the planning logic is testable.
class PlannedReminder {
  const PlannedReminder(this.id, this.at, this.title, this.body, this.channel);
  final int id;
  final DateTime at;
  final String title;
  final String body;
  final String channel;
}

/// Local (on-device) reminders — no backend required. Scheduled with
/// inexact alarms so no special "exact alarm" permission is needed; Android
/// may deliver them a few minutes late to save battery.
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _chDeadline = AndroidNotificationChannel(
    'deadline', 'Deadline reminders',
    description: 'Reminders before each gameweek deadline',
    importance: Importance.high,
  );
  static const _chKickoff = AndroidNotificationChannel(
    'kickoff', 'Kickoff reminders',
    description: 'Reminders shortly before matches kick off',
    importance: Importance.defaultImportance,
  );
  static const _chEvents = AndroidNotificationChannel(
    'events', 'Gameweek updates',
    description: 'Gameweek wrap-up reminders',
    importance: Importance.defaultImportance,
  );

  Future<void> initialise() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@drawable/ic_stat_notify'),
        ),
      );
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      for (final ch in [_chDeadline, _chKickoff, _chEvents]) {
        await android?.createNotificationChannel(ch);
      }
      _ready = true;
    } catch (e) {
      debugPrint('Notifications unavailable: $e');
    }
  }

  /// Asks for POST_NOTIFICATIONS on Android 13+. Returns whether granted.
  Future<bool> requestPermission() async {
    await initialise();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final granted = await android?.requestNotificationsPermission();
    return granted ?? true;
  }

  /// Builds the reminder list from official deadlines and kickoff times.
  @visibleForTesting
  static List<PlannedReminder> plan({
    required Bootstrap bootstrap,
    required List<Fixture> fixtures,
    required ReminderPrefs prefs,
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    final out = <PlannedReminder>[];

    if (prefs.deadline) {
      final upcoming = bootstrap.events
          .where((e) => e.deadline != null && e.deadline!.isAfter(t))
          .take(3);
      for (final e in upcoming) {
        final at = e.deadline!.subtract(Duration(minutes: prefs.deadlineLeadMinutes));
        if (at.isBefore(t)) continue;
        final lead = prefs.deadlineLeadMinutes >= 60
            ? '${prefs.deadlineLeadMinutes ~/ 60} h'
            : '${prefs.deadlineLeadMinutes} min';
        out.add(PlannedReminder(
          1000 + e.id,
          at,
          '${e.name} deadline in $lead',
          'Deadline ${Fmt.dateTime(e.deadline)}. Check your transfers, captain and bench.',
          _chDeadline.id,
        ));
      }
    }

    if (prefs.kickoff) {
      final soon = fixtures.where((f) {
        final k = f.kickoff;
        if (k == null || f.started || k.isBefore(t)) return false;
        if (k.difference(t) > const Duration(days: 8)) return false;
        if (prefs.favouriteOnly && prefs.favouriteTeamId != null) {
          return f.involves(prefs.favouriteTeamId!);
        }
        return true;
      }).toList()
        ..sort((a, b) => a.kickoff!.compareTo(b.kickoff!));
      for (final f in soon.take(24)) {
        final at = f.kickoff!.subtract(const Duration(minutes: 30));
        if (at.isBefore(t)) continue;
        out.add(PlannedReminder(
          2000000 + f.id,
          at,
          '${bootstrap.team(f.teamH)?.name ?? 'Home'} v ${bootstrap.team(f.teamA)?.name ?? 'Away'}',
          'Kicks off at ${Fmt.time(f.kickoff)}.',
          _chKickoff.id,
        ));
      }
    }

    if (prefs.wrapUp) {
      final next = bootstrap.nextEvent ?? bootstrap.currentEvent;
      if (next != null) {
        final gwFixtures = fixtures.where((f) => f.event == next.id && f.kickoff != null);
        if (gwFixtures.isNotEmpty) {
          final last = gwFixtures
              .map((f) => f.kickoff!)
              .reduce((a, b) => a.isAfter(b) ? a : b);
          final at = last.add(const Duration(hours: 3));
          if (at.isAfter(t)) {
            out.add(PlannedReminder(
              3000 + next.id,
              at,
              '${next.name} is wrapping up',
              'All matches have kicked off and finished. Check your provisional score and bonus points.',
              _chEvents.id,
            ));
          }
        }
      }
    }
    return out;
  }

  /// Cancels and re-schedules every reminder.
  Future<int> reschedule({
    required Bootstrap bootstrap,
    required List<Fixture> fixtures,
    required ReminderPrefs prefs,
  }) async {
    await initialise();
    if (!_ready) return 0;
    await _plugin.cancelAll();
    if (!prefs.any) return 0;
    final plan = NotificationService.plan(
        bootstrap: bootstrap, fixtures: fixtures, prefs: prefs);
    var n = 0;
    for (final r in plan) {
      final channel = switch (r.channel) {
        'deadline' => _chDeadline,
        'kickoff' => _chKickoff,
        _ => _chEvents,
      };
      try {
        await _plugin.zonedSchedule(
          id: r.id,
          title: r.title,
          body: r.body,
          scheduledDate: tz.TZDateTime.from(r.at.toUtc(), tz.UTC),
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              channel.id,
              channel.name,
              channelDescription: channel.description,
              importance: channel.importance,
              priority: Priority.high,
              icon: '@drawable/ic_stat_notify',
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
        n++;
      } catch (e) {
        debugPrint('Failed to schedule ${r.id}: $e');
      }
    }
    return n;
  }

  Future<void> cancelAll() async {
    await initialise();
    if (_ready) await _plugin.cancelAll();
  }
}
