import 'dart:convert';
import 'dart:io';

import 'package:abot_chat_client/services/chat_bot_matcher.dart';

void main() {
  final rawJson = File('lib/api/chat_bot.json').readAsStringSync();
  final decoded = jsonDecode(rawJson) as List<dynamic>;
  final responses = <String, List<String>>{};
  for (final item in decoded) {
    final map = item as Map<String, dynamic>;
    final key = ChatBotMatcher.normalize(map['input'] as String);
    responses[key] = List<String>.from(map['response'] as List<dynamic>);
  }
  final matcher = ChatBotMatcher(responses);

  stdout.writeln('--- INITIALS OF EACH ENTRY ---');
  for (final key in responses.keys) {
    final words = key.split(' ');
    final initials = words.map((w) => w[0]).join(' ');
    final match = matcher.findBestMatch(initials);
    final sameCount =
        match != null && match.matchedKey.split(' ').length == words.length;
    if (!sameCount) {
      stdout.writeln(
        'INITIALS "$initials" (for "$key", ${words.length}w) -> '
        '${match?.matchedKey} (${match?.matchedKey.split(' ').length}w, '
        'score=${match?.score.toStringAsFixed(3)})',
      );
    }
  }

  stdout.writeln('--- 2-CHAR PREFIX PER WORD ---');
  for (final key in responses.keys) {
    final words = key.split(' ');
    final twoChars = words
        .map((w) => w.length >= 2 ? w.substring(0, 2) : w)
        .join(' ');
    final match = matcher.findBestMatch(twoChars);
    if (match?.matchedKey != key) {
      stdout.writeln(
        '2-CHAR "$twoChars" (for "$key") -> ${match?.matchedKey} '
        '(score=${match?.score.toStringAsFixed(3)})',
      );
    }
  }

  stdout.writeln('--- DROP LAST WORD ---');
  for (final key in responses.keys) {
    final words = key.split(' ');
    if (words.length < 2) continue;
    final partial = words.sublist(0, words.length - 1).join(' ');
    final match = matcher.findBestMatch(partial);
    stdout.writeln(
      'DROP-LAST "$partial" -> "${match?.matchedKey}" '
      '(${match?.score.toStringAsFixed(3)})',
    );
  }

  stdout.writeln('--- SINGLE LAST WORD ---');
  for (final key in responses.keys) {
    final last = key.split(' ').last;
    final match = matcher.findBestMatch(last);
    if (match == null) {
      stdout.writeln('LAST-WORD "$last" (from "$key") -> NULL');
    }
  }
}
