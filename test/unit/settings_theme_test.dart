import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexus_xi/core/storage/settings_store.dart';
import 'package:nexus_xi/core/utils/format.dart';
import 'package:nexus_xi/state/core_providers.dart';
import 'package:nexus_xi/state/settings.dart';
import 'package:nexus_xi/ui/theme/app_theme.dart';

void main() {
  group('Settings persistence', () {
    test('defaults: system theme, electric blue, exit confirmation on', () {
      final s = AppSettings.load(MemoryKeyValueStore());
      expect(s.themeMode, ThemeMode.system);
      expect(s.accent, AccentColor.blue);
      expect(s.exitConfirmation, isTrue);
      expect(s.onboardingDone, isFalse);
    });

    test('changes are saved and restored', () async {
      final store = MemoryKeyValueStore();
      final c = ProviderContainer(overrides: [keyValueStoreProvider.overrideWithValue(store)]);
      addTearDown(c.dispose);
      final n = c.read(settingsProvider.notifier);
      await n.setThemeMode(ThemeMode.dark);
      await n.setAccent(AccentColor.purple);
      await n.update((s) => s.copyWith(exitConfirmation: false, notifyDeadline: true, deadlineLeads: [1440, 60]));
      await n.completeOnboarding();

      final restored = AppSettings.load(store);
      expect(restored.themeMode, ThemeMode.dark);
      expect(restored.accent, AccentColor.purple);
      expect(restored.exitConfirmation, isFalse);
      expect(restored.notifyDeadline, isTrue);
      expect(restored.deadlineLeads, [60, 1440]);
      expect(restored.customDeadlineLeads, [60]);
      expect(restored.onboardingDone, isTrue);

      await n.restartOnboarding();
      expect(AppSettings.load(store).onboardingDone, isFalse);
    });

    test('corrupt stored indices fall back safely', () async {
      final store = MemoryKeyValueStore();
      await store.set('theme_mode', 99);
      await store.set('accent', -5);
      final s = AppSettings.load(store);
      expect(ThemeMode.values, contains(s.themeMode));
      expect(AccentColor.values, contains(s.accent));
    });
  });

  group('Theme', () {
    test('all seven accents build light and dark themes', () {
      expect(AccentColor.values.map((a) => a.label),
          containsAll(['FPL Green', 'Emerald', 'Blue', 'Purple', 'Orange', 'Red', 'Teal']));
      for (final a in AccentColor.values) {
        for (final br in Brightness.values) {
          final t = AppTheme.build(br, a);
          expect(t.brightness, br);
          expect(t.extension<AppColors>(), isNotNull);
        }
      }
    });

    test('text on accent keeps readable contrast', () {
      for (final a in AccentColor.values) {
        final on = AppTheme.onColor(a.color);
        final l1 = a.color.computeLuminance(), l2 = on.computeLuminance();
        final ratio = (l1 > l2 ? l1 + 0.05 : l2 + 0.05) / (l1 > l2 ? l2 + 0.05 : l1 + 0.05);
        expect(ratio, greaterThan(3.0), reason: a.label);
      }
    });
  });

  group('Formatting', () {
    test('prices are tenths of a million', () {
      expect(Fmt.price(62), '£6.2m');
      expect(Fmt.price(145), '£14.5m');
    });
    test('ranks and signs', () {
      expect(Fmt.rank(1234567), '1,234,567');
      expect(Fmt.rank(null), '—');
      expect(Fmt.signed(4), '+4');
      expect(Fmt.signed(-4), '-4');
    });
    test('countdown', () {
      expect(Fmt.countdown(const Duration(days: 2, hours: 3, minutes: 4)), contains('2d'));
    });
  });
}
