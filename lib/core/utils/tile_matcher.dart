import 'dart:math';
import 'dart:typed_data';

/// Finds a subset of unmarked tiles whose sum equals [targetAmount]
/// (or is the closest possible sum below [targetAmount]), using as few tiles as possible.
class TileMatcher {
  TileMatcher._();

  static const int _dpCapLimit = 70000;
  static const int _inf = 0x3fffffff;

  /// Returns a sorted list of unique tile amounts from [pendingAmounts].
  static List<int> suggestTiles({
    required List<int> pendingAmounts,
    required int targetAmount,
  }) {
    if (targetAmount <= 0 || pendingAmounts.isEmpty) return const [];

    // Deduplicate and keep only tiles that can fit inside targetAmount.
    final candidates = pendingAmounts
        .where((a) => a > 0 && a <= targetAmount)
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a)); // Largest first breaks ties toward fewer/larger tiles.

    if (candidates.isEmpty) return const [];

    final totalAvailable = candidates.fold<int>(0, (s, a) => s + a);
    if (totalAvailable <= targetAmount) {
      return candidates..sort();
    }

    // If target is within safe memory/CPU bounds, run exact 0/1 knapsack DP
    // minimizing tile count for every reachable sum <= targetAmount.
    final cap = min(targetAmount, totalAvailable);
    if (cap <= _dpCapLimit) {
      return _exactMinCountDp(candidates, cap);
    }

    // Fallback for extreme custom maxAmount targets: greedy largest-first.
    return _greedyFallback(candidates, targetAmount);
  }

  static List<int> _exactMinCountDp(List<int> candidates, int cap) {
    final minCount = Int32List(cap + 1)..fillRange(0, cap + 1, _inf);
    final nodeAt = Int32List(cap + 1)..fillRange(0, cap + 1, -1);
    minCount[0] = 0;

    // Flat linked-list nodes avoid allocating per-sum lists and prevent tile reuse.
    final nodeTile = <int>[];
    final nodePrev = <int>[];

    for (final tile in candidates) {
      for (int s = cap; s >= tile; s--) {
        final prevCount = minCount[s - tile];
        if (prevCount == _inf) continue;
        final nextCount = prevCount + 1;
        if (nextCount < minCount[s]) {
          minCount[s] = nextCount;
          nodeTile.add(tile);
          nodePrev.add(nodeAt[s - tile]);
          nodeAt[s] = nodeTile.length - 1;
        }
      }
    }

    int bestSum = cap;
    while (bestSum > 0 && minCount[bestSum] == _inf) {
      bestSum--;
    }
    if (bestSum <= 0) return const [];

    final result = <int>[];
    int cursor = nodeAt[bestSum];
    while (cursor != -1) {
      result.add(nodeTile[cursor]);
      cursor = nodePrev[cursor];
    }
    result.sort();
    return result;
  }

  static List<int> _greedyFallback(List<int> descCandidates, int target) {
    int remaining = target;
    final picked = <int>[];
    for (final tile in descCandidates) {
      if (tile <= remaining) {
        picked.add(tile);
        remaining -= tile;
        if (remaining == 0) break;
      }
    }
    picked.sort();
    return picked;
  }
}
