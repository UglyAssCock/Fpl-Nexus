import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/cache/cache_store.dart';
import 'core/storage/settings_store.dart';
import 'notifications/notification_service.dart';
import 'state/core_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final f in ['Archivo', 'ArchivoBlack']) {
      yield LicenseEntryWithLineBreaks(
          [f], await rootBundle.loadString('assets/fonts/OFL-$f.txt'));
    }
  });
  await SystemChrome.setPreferredOrientations(
      [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  await Hive.initFlutter('nexus_xi');
  final results = await Future.wait([
    HiveKeyValueStore.open(),
    HiveCacheStore.open(),
  ]);
  final settings = results[0] as HiveKeyValueStore;
  final cache = results[1] as HiveCacheStore;

  unawaited(NotificationService.instance.initialise());

  runApp(ProviderScope(
    // Riverpod 3 retries failed providers by default; the data layer already
    // retries with back-off, so disable the second layer of retries.
    retry: (retryCount, error) => null,
    overrides: [
      keyValueStoreProvider.overrideWithValue(settings),
      cacheStoreProvider.overrideWithValue(cache),
    ],
    child: const NexusApp(),
  ));
}
