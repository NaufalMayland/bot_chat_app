import 'dart:math';

class ChatBotMatch {
  const ChatBotMatch({
    required this.matchedKey,
    required this.responses,
    required this.score,
  });

  final String matchedKey;
  final List<String> responses;
  final double score;
}

/// Matches user input against chatbot keys using exact, prefix, token, and edit similarity.
class ChatBotMatcher {
  ChatBotMatcher(Map<String, List<String>> responses)
    : _entries = responses.entries
          .map(
            (entry) => _IndexedEntry(
              key: entry.key,
              noSpaceKey: entry.key.replaceAll(' ', ''),
              tokens: _tokenize(entry.key),
              responses: List<String>.unmodifiable(entry.value),
            ),
          )
          .toList(growable: false),
      _exactMap = Map<String, List<String>>.unmodifiable(responses) {
    final docFreq = <String, int>{};
    for (final entry in _entries) {
      for (final token in entry.tokens.toSet()) {
        docFreq[token] = (docFreq[token] ?? 0) + 1;
      }
    }

    final totalDocs = _entries.length;
    final maxIdf = totalDocs == 0 ? 1.0 : pow(log(totalDocs + 1), 2).toDouble();
    _defaultUnknownTokenWeight = maxIdf * 0.5;

    final idfMap = <String, double>{};
    for (final item in docFreq.entries) {
      final rawIdf = log((totalDocs + 1) / item.value);
      idfMap[item.key] = rawIdf * rawIdf;
    }
    _idf = Map<String, double>.unmodifiable(idfMap);

    for (final entry in _entries) {
      var weightSum = 0.0;
      for (final token in entry.tokens) {
        weightSum += _idf[token] ?? _defaultUnknownTokenWeight;
      }
      entry.totalWeight = weightSum;
    }
  }

  static const double _minMatchScore = 0.45;
  static const double _minStringSimScore = 0.72;
  static const double _minPartialQueryCoverage = 0.72;
  static const double _maxWordCountBonus = 0.04;

  final List<_IndexedEntry> _entries;
  final Map<String, List<String>> _exactMap;
  late final Map<String, double> _idf;
  late final double _defaultUnknownTokenWeight;

  static String normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]+', unicode: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static List<String> _tokenize(String normalized) {
    if (normalized.isEmpty) return const [];
    return normalized.split(' ');
  }

  /// Returns the closest matching entry for [rawInput], or `null` below threshold.
  ChatBotMatch? findBestMatch(String rawInput) {
    final query = normalize(rawInput);
    if (query.isEmpty || _entries.isEmpty) return null;

    final exact = _exactMap[query];
    if (exact != null) {
      return ChatBotMatch(matchedKey: query, responses: exact, score: 1.0);
    }

    final queryTokens = _tokenize(query);
    final noSpaceQuery = query.replaceAll(' ', '');

    _IndexedEntry? bestEntry;
    var bestScore = 0.0;
    var bestRawSim = 0.0;

    for (final entry in _entries) {
      final rawSim = _stringSimilarity(query, entry.key);
      final score = _scoreCandidate(
        query: query,
        noSpaceQuery: noSpaceQuery,
        queryTokens: queryTokens,
        entry: entry,
        rawSim: rawSim,
      );

      if (score < _minMatchScore) continue;

      if (_isBetterCandidate(
        score: score,
        rawSim: rawSim,
        keyLength: entry.key.length,
        bestEntry: bestEntry,
        bestScore: bestScore,
        bestRawSim: bestRawSim,
      )) {
        bestEntry = entry;
        bestScore = score;
        bestRawSim = rawSim;
      }
    }

    if (bestEntry == null) return null;
    return ChatBotMatch(
      matchedKey: bestEntry.key,
      responses: bestEntry.responses,
      score: bestScore,
    );
  }

  bool _isBetterCandidate({
    required double score,
    required double rawSim,
    required int keyLength,
    required _IndexedEntry? bestEntry,
    required double bestScore,
    required double bestRawSim,
  }) {
    if (bestEntry == null) return true;
    const epsilon = 1e-6;
    if (score > bestScore + epsilon) return true;
    if ((score - bestScore).abs() <= epsilon) {
      if (rawSim > bestRawSim + epsilon) return true;
      if ((rawSim - bestRawSim).abs() <= epsilon &&
          keyLength < bestEntry.key.length) {
        return true;
      }
    }
    return false;
  }

  double _scoreCandidate({
    required String query,
    required String noSpaceQuery,
    required List<String> queryTokens,
    required _IndexedEntry entry,
    required double rawSim,
  }) {
    final tokenScore = _tokenScore(queryTokens, entry);

    var prefixScore = 0.0;
    if (entry.key.startsWith(query)) {
      final isMultiWordPrefix = queryTokens.length >= 2;
      prefixScore = isMultiWordPrefix
          ? 0.86 + 0.12 * (query.length / entry.key.length)
          : 0.55 + 0.45 * (query.length / entry.key.length);
    }

    var startsWithKeyScore = 0.0;
    if (query.startsWith('${entry.key} ')) {
      startsWithKeyScore = 0.48 + 0.47 * (entry.key.length / query.length);
    }

    var noSpaceSim = _stringSimilarity(noSpaceQuery, entry.noSpaceKey);
    if (noSpaceQuery.length >= 3 &&
        _isVowelSkippedSubsequence(noSpaceQuery, entry.noSpaceKey)) {
      noSpaceSim = max(
        noSpaceSim,
        0.74 + 0.14 * (noSpaceQuery.length / entry.noSpaceKey.length),
      );
    }
    final combinedStringSim = max(rawSim, noSpaceSim);
    final stringScore = combinedStringSim >= _minStringSimScore
        ? combinedStringSim
        : 0.0;

    final baseScore = max(
      tokenScore,
      max(prefixScore, max(startsWithKeyScore, stringScore)),
    );
    if (baseScore < _minMatchScore) return baseScore;

    final maxTokens = max(queryTokens.length, entry.tokens.length);
    final minTokens = min(queryTokens.length, entry.tokens.length);
    final wordCountBonus = _maxWordCountBonus * (minTokens / maxTokens);
    return baseScore + wordCountBonus;
  }

  double _tokenScore(List<String> queryTokens, _IndexedEntry entry) {
    if (queryTokens.isEmpty || entry.tokens.isEmpty || entry.totalWeight == 0) {
      return 0.0;
    }

    final candidates = _collectSortedTokenMatches(queryTokens, entry);
    final usedQuery = List<bool>.filled(queryTokens.length, false);
    final usedKey = List<bool>.filled(entry.tokens.length, false);
    final matchedPairs = <_TokenMatchCandidate>[];
    var matchedQueryWeight = 0.0;
    var totalQueryWeight = 0.0;
    var matchedKeyWeight = 0.0;
    var maxMatchedKeyWeight = 0.0;

    for (final match in candidates) {
      if (usedQuery[match.queryIndex] || usedKey[match.keyIndex]) continue;
      usedQuery[match.queryIndex] = true;
      usedKey[match.keyIndex] = true;
      matchedPairs.add(match);

      matchedQueryWeight += match.similarity * match.keyWeight;
      totalQueryWeight += match.keyWeight;
      matchedKeyWeight += match.similarity * match.keyWeight;
      if (match.similarity >= 0.9 && match.keyWeight > maxMatchedKeyWeight) {
        maxMatchedKeyWeight = match.keyWeight;
      }
    }

    for (var i = 0; i < queryTokens.length; i++) {
      if (!usedQuery[i]) {
        totalQueryWeight += _idf[queryTokens[i]] ?? _defaultUnknownTokenWeight;
      }
    }

    if (totalQueryWeight == 0 ||
        matchedKeyWeight == 0 ||
        matchedQueryWeight == 0) {
      return 0.0;
    }

    final queryCoverage = matchedQueryWeight / totalQueryWeight;
    final keyCoverage = matchedKeyWeight / entry.totalWeight;
    final f1 =
        (2 * queryCoverage * keyCoverage) / (queryCoverage + keyCoverage);
    final hasDistinctiveKeywordHit =
        keyCoverage >= 0.65 &&
        maxMatchedKeyWeight >= _defaultUnknownTokenWeight * 1.5;
    final mean = hasDistinctiveKeywordHit
        ? 0.42 * queryCoverage + 0.58 * keyCoverage
        : 0.5 * (queryCoverage + keyCoverage);
    final balancedScore = 0.4 * f1 + 0.6 * mean;

    var score = balancedScore;
    if (queryCoverage >= _minPartialQueryCoverage) {
      final partialScore = queryCoverage * (0.62 + 0.38 * keyCoverage);
      score = max(balancedScore, partialScore);
    }
    if (score < _minMatchScore) return score;

    return score + 0.03 * _orderAlignmentRatio(matchedPairs);
  }

  double _orderAlignmentRatio(List<_TokenMatchCandidate> matchedPairs) {
    if (matchedPairs.length < 2) return 0.0;
    final ordered = List<_TokenMatchCandidate>.of(matchedPairs)
      ..sort((a, b) => a.queryIndex.compareTo(b.queryIndex));
    var inOrderCount = 0;
    for (var i = 1; i < ordered.length; i++) {
      if (ordered[i - 1].keyIndex < ordered[i].keyIndex) {
        inOrderCount++;
      }
    }
    return inOrderCount / (ordered.length - 1);
  }

  List<_TokenMatchCandidate> _collectSortedTokenMatches(
    List<String> queryTokens,
    _IndexedEntry entry,
  ) {
    final candidates = <_TokenMatchCandidate>[];
    for (var i = 0; i < queryTokens.length; i++) {
      final qt = queryTokens[i];
      for (var j = 0; j < entry.tokens.length; j++) {
        final kt = entry.tokens[j];
        final sim = _tokenSimilarity(qt, kt);
        if (sim > 0) {
          candidates.add(
            _TokenMatchCandidate(
              queryIndex: i,
              keyIndex: j,
              similarity: sim,
              keyWeight: _idf[kt] ?? _defaultUnknownTokenWeight,
              positionDistance: (i - j).abs(),
            ),
          );
        }
      }
    }

    // 1-to-1 assignment prevents one short token from matching multiple words.
    candidates.sort((a, b) {
      final simCmp = b.similarity.compareTo(a.similarity);
      if (simCmp != 0) return simCmp;
      final weightCmp = b.keyWeight.compareTo(a.keyWeight);
      if (weightCmp != 0) return weightCmp;
      return a.positionDistance.compareTo(b.positionDistance);
    });
    return candidates;
  }

  double _tokenSimilarity(String qt, String kt) {
    if (qt == kt) return 1.0;

    if (qt.length >= 2 && kt.startsWith(qt)) {
      return 0.78 + 0.17 * (qt.length / kt.length);
    }
    if (qt.length == 1 && kt.startsWith(qt)) {
      return 0.55 + 0.10 * (1 / kt.length);
    }
    if (kt.length >= 3 && qt.startsWith(kt)) {
      return 0.78 + 0.17 * (kt.length / qt.length);
    }
    final squeezedQt = _squeezeRepeats(qt);
    final squeezedKt = _squeezeRepeats(kt);
    if (squeezedQt.length >= 2 && squeezedKt == squeezedQt) {
      return 0.85;
    }
    if (squeezedQt.length >= 2 && squeezedKt.startsWith(squeezedQt)) {
      return 0.78 + 0.15 * (squeezedQt.length / squeezedKt.length);
    }
    if (_isVowelSkippedSubsequence(qt, kt)) {
      return 0.74 + 0.14 * (qt.length / kt.length);
    }

    final maxLen = max(qt.length, kt.length);
    if (maxLen < 4) return 0.0;

    final distance = _damerauLevenshtein(qt, kt);
    final sim = 1.0 - (distance / maxLen);

    // Prevent 4-char words like 'pagi' and 'lagi' from matching as typos.
    if (maxLen == 4) {
      return (distance == 1 && qt[0] == kt[0]) ? 0.90 * sim : 0.0;
    }
    return sim >= 0.72 ? 0.90 * sim : 0.0;
  }

  static String _squeezeRepeats(String value) {
    if (value.length < 2) return value;
    final buffer = StringBuffer()..write(value[0]);
    for (var i = 1; i < value.length; i++) {
      if (value[i] != value[i - 1]) {
        buffer.write(value[i]);
      }
    }
    return buffer.toString();
  }

  static bool _isVowelSkippedSubsequence(String shortText, String fullText) {
    if (shortText.length < 2 || shortText.length >= fullText.length) {
      return false;
    }
    if (shortText[0] != fullText[0]) return false;

    var i = 0;
    for (var j = 0; j < fullText.length; j++) {
      if (i < shortText.length && shortText[i] == fullText[j]) {
        i++;
      } else if (!_isAsciiVowel(fullText.codeUnitAt(j))) {
        return false;
      }
    }
    return i == shortText.length;
  }

  static bool _isAsciiVowel(int codeUnit) {
    return codeUnit == 0x61 ||
        codeUnit == 0x65 ||
        codeUnit == 0x69 ||
        codeUnit == 0x6F ||
        codeUnit == 0x75;
  }

  double _stringSimilarity(String a, String b) {
    if (a.isEmpty || b.isEmpty) return 0.0;
    if (a == b) return 1.0;
    final maxLen = max(a.length, b.length);
    return 1.0 - (_damerauLevenshtein(a, b) / maxLen);
  }

  int _damerauLevenshtein(String a, String b) {
    final m = a.length;
    final n = b.length;
    if (m == 0) return n;
    if (n == 0) return m;

    final dp = List.generate(m + 1, (_) => List<int>.filled(n + 1, 0));
    for (var i = 0; i <= m; i++) {
      dp[i][0] = i;
    }
    for (var j = 0; j <= n; j++) {
      dp[0][j] = j;
    }

    for (var i = 1; i <= m; i++) {
      final aChar = a.codeUnitAt(i - 1);
      for (var j = 1; j <= n; j++) {
        final bChar = b.codeUnitAt(j - 1);
        final cost = aChar == bChar ? 0 : 1;

        var best = min(
          min(dp[i - 1][j] + 1, dp[i][j - 1] + 1),
          dp[i - 1][j - 1] + cost,
        );

        if (i > 1 &&
            j > 1 &&
            aChar == b.codeUnitAt(j - 2) &&
            a.codeUnitAt(i - 2) == bChar) {
          best = min(best, dp[i - 2][j - 2] + 1);
        }
        dp[i][j] = best;
      }
    }
    return dp[m][n];
  }
}

class _IndexedEntry {
  _IndexedEntry({
    required this.key,
    required this.noSpaceKey,
    required this.tokens,
    required this.responses,
  });

  final String key;
  final String noSpaceKey;
  final List<String> tokens;
  final List<String> responses;
  double totalWeight = 0.0;
}

class _TokenMatchCandidate {
  const _TokenMatchCandidate({
    required this.queryIndex,
    required this.keyIndex,
    required this.similarity,
    required this.keyWeight,
    required this.positionDistance,
  });

  final int queryIndex;
  final int keyIndex;
  final double similarity;
  final double keyWeight;
  final int positionDistance;
}
