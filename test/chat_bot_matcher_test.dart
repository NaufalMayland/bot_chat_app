import 'dart:convert';
import 'dart:io';

import 'package:abot_chat_client/services/chat_bot_matcher.dart';
import 'package:flutter_test/flutter_test.dart';

ChatBotMatcher _loadMatcherFromJson() {
  final rawJson = File('lib/api/chat_bot.json').readAsStringSync();
  final decoded = jsonDecode(rawJson) as List<dynamic>;
  final responses = <String, List<String>>{};

  for (final item in decoded) {
    final map = item as Map<String, dynamic>;
    final key = ChatBotMatcher.normalize(map['input'] as String);
    responses[key] = List<String>.from(map['response'] as List<dynamic>);
  }
  return ChatBotMatcher(responses);
}

void main() {
  final matcher = _loadMatcherFromJson();

  group('ChatBotMatcher', () {
    test('matches exact, single-char, and partial prefix commands', () {
      expect(matcher.findBestMatch('halo')?.matchedKey, 'halo');
      expect(matcher.findBestMatch('emang iya?')?.matchedKey, 'emang iya');
      expect(matcher.findBestMatch('ha')?.matchedKey, 'hai');
      expect(matcher.findBestMatch('selamat p')?.matchedKey, 'selamat pagi');
      expect(matcher.findBestMatch('ok')?.matchedKey, 'oke');
      expect(matcher.findBestMatch('o')?.matchedKey, 'oke');
      expect(matcher.findBestMatch('k')?.matchedKey, startsWith('kamu '));
      expect(matcher.findBestMatch('h')?.matchedKey, 'hai');
    });

    test('matches incomplete multi-word inputs with matching word count', () {
      expect(matcher.findBestMatch('ap k')?.matchedKey, 'apa kabar');
      expect(matcher.findBestMatch('h a k')?.matchedKey, 'halo apa kabar');
      expect(matcher.findBestMatch('s p')?.matchedKey, 'selamat pagi');
      expect(matcher.findBestMatch('t k')?.matchedKey, 'terima kasih');
      expect(matcher.findBestMatch('k b a')?.matchedKey, 'kamu bisa apa');
      expect(matcher.findBestMatch('a i c')?.matchedKey, 'apa itu cursor');
      expect(matcher.findBestMatch('halo apa')?.matchedKey, 'halo apa kabar');
      expect(
        matcher.findBestMatch('github c')?.matchedKey,
        'apa itu github copilot',
      );
      expect(
        matcher.findBestMatch('claude c')?.matchedKey,
        'apa itu claude code',
      );
      expect(matcher.findBestMatch('vibe c')?.matchedKey, 'apa itu vibe coding');
      expect(
        matcher.findBestMatch('pr')?.matchedKey,
        'cara bikin prompt coding yang bagus',
      );
    });

    test('matches typos, transpositions, abbreviations, and merged words', () {
      expect(matcher.findBestMatch('terimakasih')?.matchedKey, 'terima kasih');
      expect(matcher.findBestMatch('trmksh')?.matchedKey, 'terima kasih');
      expect(matcher.findBestMatch('apakabar')?.matchedKey, 'apa kabar');
      expect(matcher.findBestMatch('slamat pagi')?.matchedKey, 'selamat pagi');
      expect(matcher.findBestMatch('slmt pagi')?.matchedKey, 'selamat pagi');
      expect(matcher.findBestMatch('makasi')?.matchedKey, 'makasih');
      expect(matcher.findBestMatch('mksh')?.matchedKey, 'makasih');
      expect(matcher.findBestMatch('gmn cara')?.matchedKey, 'gimana cara vibe coding');
      expect(matcher.findBestMatch('okkk')?.matchedKey, 'oke');
      expect(matcher.findBestMatch('haaloo')?.matchedKey, 'halo');
      expect(matcher.findBestMatch('curser')?.matchedKey, 'apa itu cursor');
      expect(
        matcher.findBestMatch('copilto')?.matchedKey,
        'apa itu github copilot',
      );
      expect(
        matcher.findBestMatch('gitub copilot')?.matchedKey,
        'apa itu github copilot',
      );
    });

    test('matches reordered words, paraphrases, and keyword queries', () {
      expect(
        matcher.findBestMatch('vibe coding itu apa?')?.matchedKey,
        'apa itu vibe coding',
      );
      expect(matcher.findBestMatch('siapa kamu')?.matchedKey, 'kamu siapa');
      expect(
        matcher.findBestMatch('siapa nama kamu')?.matchedKey,
        'siapa namamu',
      );
      expect(matcher.findBestMatch('cursor')?.matchedKey, 'apa itu cursor');
      expect(
        matcher.findBestMatch('tolong jelaskan soal windsurf dong')?.matchedKey,
        'apa itu windsurf',
      );
      expect(
        matcher.findBestMatch('cara bikin prompt yang bagus')?.matchedKey,
        'cara bikin prompt coding yang bagus',
      );
      expect(
        matcher.findBestMatch('ada tools gratis buat vibe coding?')?.matchedKey,
        'tool vibe coding gratis apa',
      );
      expect(
        matcher.findBestMatch('iya sih tapi aku stuck pas ngoding')?.matchedKey,
        'aku stuck pas ngoding',
      );
    });

    test('returns null for unrelated or empty inputs', () {
      expect(matcher.findBestMatch(''), isNull);
      expect(matcher.findBestMatch('   '), isNull);
      expect(matcher.findBestMatch('x'), isNull);
      expect(matcher.findBestMatch('jjjjjjjjjj'), isNull);
      expect(matcher.findBestMatch('berapa harga nasi goreng'), isNull);
      expect(matcher.findBestMatch('apa itu nasi goreng'), isNull);
      expect(matcher.findBestMatch('aku mau makan bakso'), isNull);
      expect(matcher.findBestMatch('cara makan nasi goreng yang enak'), isNull);
    });
  });
}
