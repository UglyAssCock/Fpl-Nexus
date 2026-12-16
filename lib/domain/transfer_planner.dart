import '../data/models/bootstrap.dart';

/// One planned swap.
class PlannedTransfer {
  const PlannedTransfer({
    required this.outId,
    required this.inId,
    required this.sellingPrice,
    required this.purchasePrice,
  });

  final int outId;
  final int inId;

  /// Price received for the outgoing player (tenths of a million).
  final int sellingPrice;

  /// Current price of the incoming player.
  final int purchasePrice;
}

enum TransferIssueKind {
  squadSize,
  positionCount,
  teamLimit,
  budget,
  duplicate,
  unavailable,
  samePosition,
  noTransfers,
}

class TransferIssue {
  const TransferIssue(this.kind, this.message);
  final TransferIssueKind kind;
  final String message;

  @override
  String toString() => message;
}

/// Summary of a proposed set of transfers.
class TransferPreview {
  const TransferPreview({
    required this.transfers,
    required this.bankBefore,
    required this.bankAfter,
    required this.freeTransfers,
    required this.unlimited,
    required this.pointsCost,
    required this.issues,
    required this.resultingSquad,
  });

  final List<PlannedTransfer> transfers;
  final int bankBefore;
  final int bankAfter;
  final int freeTransfers;
  final bool unlimited;

  /// Points that will be deducted (always 0 during Wildcard/Free Hit).
  final int pointsCost;
  final List<TransferIssue> issues;
  final List<int> resultingSquad;

  bool get isValid => issues.isEmpty && transfers.isNotEmpty;
  int get extraTransfers =>
      unlimited ? 0 : (transfers.length - freeTransfers).clamp(0, 99);
}

/// Pure, side-effect free transfer validation following the FPL squad
/// rules published in `bootstrap-static` (`game_settings` / element types).
class TransferPlanner {
  TransferPlanner({
    required this.bootstrap,
    required this.squad,
    required this.sellingPrices,
    required this.bank,
    required this.freeTransfers,
    required this.unlimited,
    this.costPerTransfer = 4,
  });

  final Bootstrap bootstrap;

  /// The 15 element ids currently owned.
  final List<int> squad;

  /// Selling price for each owned player (tenths). Falls back to the current
  /// price when unknown (public mode, which cannot see purchase prices).
  final Map<int, int> sellingPrices;
  final int bank;
  final int freeTransfers;
  final bool unlimited;
  final int costPerTransfer;

  int sellingPriceOf(int id) =>
      sellingPrices[id] ?? bootstrap.player(id)?.nowCost ?? 0;

  TransferPreview preview(List<PlannedTransfer> transfers) {
    final issues = <TransferIssue>[];
    final rules = bootstrap.rules;

    if (transfers.isEmpty) {
      issues.add(const TransferIssue(
          TransferIssueKind.noTransfers, 'No transfers selected.'));
    }

    // Resulting squad
    final result = [...squad];
    final outs = <int>{};
    final ins = <int>{};
    var bankAfter = bank;
    for (final t in transfers) {
      if (!outs.add(t.outId) || !ins.add(t.inId)) {
        issues.add(const TransferIssue(TransferIssueKind.duplicate,
            'The same player appears in more than one transfer.'));
        continue;
      }
      final idx = result.indexOf(t.outId);
      if (idx < 0) {
        issues.add(TransferIssue(TransferIssueKind.duplicate,
            '${_name(t.outId)} is not in your squad.'));
        continue;
      }
      if (squad.contains(t.inId) && !outs.contains(t.inId)) {
        issues.add(TransferIssue(TransferIssueKind.duplicate,
            '${_name(t.inId)} is already in your squad.'));
      }
      final pIn = bootstrap.player(t.inId);
      final pOut = bootstrap.player(t.outId);
      if (pIn == null || pOut == null) {
        issues.add(const TransferIssue(
            TransferIssueKind.unavailable, 'Unknown player in transfer.'));
        continue;
      }
      if (pIn.positionId != pOut.positionId) {
        issues.add(TransferIssue(TransferIssueKind.samePosition,
            '${pIn.webName} must replace a player in the same position.'));
      }
      if (!pIn.canSelect || pIn.removed) {
        issues.add(TransferIssue(TransferIssueKind.unavailable,
            '${pIn.webName} cannot currently be selected.'));
      }
      result[idx] = t.inId;
      bankAfter += t.sellingPrice - t.purchasePrice;
    }

    if (result.length != rules.squadSize || result.toSet().length != result.length) {
      issues.add(TransferIssue(TransferIssueKind.squadSize,
          'Your squad must contain ${rules.squadSize} different players.'));
    }

    // Position counts
    for (final pos in bootstrap.positions) {
      final count = result
          .where((id) => bootstrap.player(id)?.positionId == pos.id)
          .length;
      if (pos.squadSelect > 0 && count != pos.squadSelect) {
        issues.add(TransferIssue(TransferIssueKind.positionCount,
            'You need exactly ${pos.squadSelect} ${pos.plural.toLowerCase()} (you have $count).'));
      }
    }

    // Max players per club
    final perTeam = <int, int>{};
    for (final id in result) {
      final team = bootstrap.player(id)?.teamId;
      if (team != null) perTeam[team] = (perTeam[team] ?? 0) + 1;
    }
    perTeam.forEach((team, n) {
      if (n > rules.teamLimit) {
        issues.add(TransferIssue(TransferIssueKind.teamLimit,
            'Too many players from ${bootstrap.team(team)?.name ?? 'one club'} ($n, max ${rules.teamLimit}).'));
      }
    });

    if (bankAfter < 0) {
      issues.add(TransferIssue(TransferIssueKind.budget,
          'Over budget by £${(-bankAfter / 10).toStringAsFixed(1)}m.'));
    }

    final extra = unlimited ? 0 : (transfers.length - freeTransfers).clamp(0, 99);
    return TransferPreview(
      transfers: transfers,
      bankBefore: bank,
      bankAfter: bankAfter,
      freeTransfers: freeTransfers,
      unlimited: unlimited,
      pointsCost: extra * costPerTransfer,
      issues: issues,
      resultingSquad: result,
    );
  }

  /// Players that could legally replace [outId] given the current plan,
  /// ignoring budget (budget is shown, not hidden).
  bool canReplace(int outId, Player candidate, List<int> currentSquad) {
    final out = bootstrap.player(outId);
    if (out == null) return false;
    if (candidate.positionId != out.positionId) return false;
    if (currentSquad.contains(candidate.id)) return false;
    final sameTeam = currentSquad
        .where((id) => id != outId && bootstrap.player(id)?.teamId == candidate.teamId)
        .length;
    return sameTeam < bootstrap.rules.teamLimit;
  }

  String _name(int id) => bootstrap.player(id)?.webName ?? '#$id';
}
