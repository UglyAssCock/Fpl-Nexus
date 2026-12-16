import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/utils/json.dart';
import 'core_providers.dart';

enum FavouriteKind { classic, h2h, cup }

/// A league or cup pinned by the user. Kept on this device only.
@immutable
class Favourite {
  const Favourite(this.kind, this.id, this.name);
  final FavouriteKind kind;
  final int id;
  final String name;

  String get key => '${kind.name}:$id';

  /// Where tapping the favourite goes.
  String get route => switch (kind) {
        FavouriteKind.classic => '/league/$id',
        FavouriteKind.h2h => '/league/$id?type=h2h',
        FavouriteKind.cup => '/cup/$id?name=${Uri.encodeComponent(name)}',
      };

  Json toJson() => {'k': kind.name, 'id': id, 'n': name};

  static Favourite? fromJson(Json j) {
    final k = FavouriteKind.values.where((e) => e.name == j['k']).firstOrNull;
    final id = asInt(j['id']);
    if (k == null || id <= 0) return null;
    return Favourite(k, id, asString(j['n']));
  }
}

class FavouritesNotifier extends Notifier<List<Favourite>> {
  static const _key = 'favourites_v1';

  @override
  List<Favourite> build() {
    final raw = ref.read(keyValueStoreProvider).get<String>(_key);
    if (raw == null) return const [];
    try {
      return [
        for (final j in asMapList(jsonDecode(raw))) ?Favourite.fromJson(j)
      ];
    } catch (_) {
      return const [];
    }
  }

  bool contains(FavouriteKind k, int id) => state.any((f) => f.kind == k && f.id == id);

  Future<void> toggle(Favourite f) async {
    state = contains(f.kind, f.id)
        ? state.where((x) => x.key != f.key).toList()
        : [...state, f];
    await ref
        .read(keyValueStoreProvider)
        .set(_key, jsonEncode([for (final x in state) x.toJson()]));
  }
}

final favouritesProvider =
    NotifierProvider<FavouritesNotifier, List<Favourite>>(FavouritesNotifier.new);

/// A star button that pins / unpins a league or cup.
class FavouriteButton extends ConsumerWidget {
  const FavouriteButton(this.favourite, {super.key, this.size = 24});
  final Favourite favourite;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(favouritesProvider).any((f) => f.key == favourite.key);
    return IconButton(
      key: Key('fav_${favourite.key}'),
      tooltip: on ? 'Remove from favourites' : 'Add to favourites',
      iconSize: size,
      onPressed: () => ref.read(favouritesProvider.notifier).toggle(favourite),
      icon: Icon(on ? Icons.star_rounded : Icons.star_outline_rounded,
          color: on ? const Color(0xFFFFB400) : null),
    );
  }
}
