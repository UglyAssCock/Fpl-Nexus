import 'dart:convert';
import 'dart:io';

import 'package:nexus_xi/data/models/bootstrap.dart';
import 'package:nexus_xi/data/models/fixture.dart';
import 'package:nexus_xi/data/models/live.dart';
import 'package:nexus_xi/data/models/picks.dart';

/// Real (trimmed, anonymised) responses captured from the public FPL API.
String fixtureText(String name) => File('test/fixtures/$name').readAsStringSync();
Object? fixtureJson(String name) => jsonDecode(fixtureText(name));

Bootstrap loadBootstrap() =>
    Bootstrap.fromJson(fixtureJson('bootstrap.json')! as Map<String, dynamic>);
List<Fixture> loadFixtures() => (fixtureJson('fixtures.json')! as List)
    .map((e) => Fixture.fromJson(e as Map<String, dynamic>))
    .toList();
LiveEvent loadLive() =>
    LiveEvent.fromJson(fixtureJson('live_gw15.json')! as Map<String, dynamic>, 15);
GwPicks loadPicks() =>
    GwPicks.fromJson(fixtureJson('picks_gw15.json')! as Map<String, dynamic>, 15);
