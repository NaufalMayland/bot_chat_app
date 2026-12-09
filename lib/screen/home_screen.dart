import 'dart:convert';
import 'dart:math';

import 'package:abot_chat_client/services/chat_bot_matcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _lightChatBackground = Color(0xFFECE5DD);
  static const _darkChatBackground = Color(0xFF121B22);
  static const _headerBackground = Color(0xFF075E54);

  final _messageController = TextEditingController();
  final _messageFocusNode = FocusNode();
  final _scrollController = ScrollController();
  final _random = Random();
  late final Future<ChatBotMatcher> _botMatcherFuture;
  bool _isDarkMode = false;

  final List<_ChatMessage> _messages = [
    const _ChatMessage(
      text: 'Halo! 👋 Saya asisten virtual. Ada yang bisa saya bantu?',
      isMine: false,
      time: '09.40',
    ),
    const _ChatMessage(
      text: 'Hai, apa saja yang bisa kamu bantu?',
      isMine: true,
      time: '09.41',
    ),
    const _ChatMessage(
      text:
          'Saya bisa menjawab pertanyaan dan membantu menemukan informasi. '
          'Coba kirim pesan untuk mulai 😊',
      isMine: false,
      time: '09.41',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _botMatcherFuture = _loadBotMatcher();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _messageFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add(
        _ChatMessage(text: text, isMine: true, time: _currentTime()),
      );
      _messageController.clear();
    });
    _scrollToBottom();
    _focusMessageInput();

    try {
      final matcher = await _botMatcherFuture;
      if (!mounted) return;

      final options = matcher.findBestMatch(text)?.responses;
      final response = options == null
          ? 'Maaf, aku belum menemukan jawaban untuk perintah itu.'
          : options[_random.nextInt(options.length)];

      setState(() {
        _messages.add(
          _ChatMessage(text: response, isMine: false, time: _currentTime()),
        );
      });
      _scrollToBottom();
      _focusMessageInput();
    } on FlutterError catch (error) {
      _showBotDataError(error);
    } on FormatException catch (error) {
      _showBotDataError(error);
    } on Exception catch (error) {
      _showBotDataError(error);
    }
  }

  Future<ChatBotMatcher> _loadBotMatcher() async {
    final jsonText = await rootBundle.loadString('lib/api/chat_bot.json');
    final decoded = jsonDecode(jsonText);
    if (decoded is! List) {
      throw const FormatException('Data chatbot harus berupa array JSON.');
    }

    final responses = <String, List<String>>{};
    for (final item in decoded) {
      if (item is! Map) {
        throw const FormatException('Format item chatbot tidak valid.');
      }

      final input = item['input'];
      final options = item['response'];
      if (input is! String ||
          input.trim().isEmpty ||
          options is! List ||
          options.isEmpty ||
          options.any((option) => option is! String || option.trim().isEmpty)) {
        throw const FormatException('Input atau response chatbot tidak valid.');
      }

      final key = ChatBotMatcher.normalize(input);
      if (responses.containsKey(key)) {
        throw FormatException('Input chatbot duplikat: "$input".');
      }
      responses[key] = List<String>.from(options);
    }
    return ChatBotMatcher(responses);
  }

  String _currentTime() {
    final now = TimeOfDay.now();
    return '${now.hour.toString().padLeft(2, '0')}.'
        '${now.minute.toString().padLeft(2, '0')}';
  }

  void _showBotDataError(Object error) {
    debugPrint('Gagal memuat data chatbot: $error');
    if (!mounted) return;
    setState(() {
      _messages.add(
        _ChatMessage(
          text: 'Data chatbot tidak dapat dimuat. Periksa file chat_bot.json.',
          isMine: false,
          time: _currentTime(),
        ),
      );
    });
    _scrollToBottom();
    _focusMessageInput();
  }

  void _focusMessageInput() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _messageFocusNode.requestFocus();
      }
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _toggleThemeMode() {
    setState(() {
      _isDarkMode = !_isDarkMode;
    });
  }

  @override
  Widget build(BuildContext context) {
    final chatBackground = _isDarkMode
        ? _darkChatBackground
        : _lightChatBackground;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F0F0),
      appBar: AppBar(
        backgroundColor: _headerBackground,
        foregroundColor: Colors.white,
        elevation: 1,
        leadingWidth: 42,
        titleSpacing: 4,
        title: Row(
          children: [
            const CircleAvatar(
              radius: 19,
              backgroundColor: Color(0xFF25D366),
              child: Icon(
                Icons.smart_toy_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Asisten Bot',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'online',
                    style: TextStyle(fontSize: 12, color: Color(0xFFD4EEE8)),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _toggleThemeMode,
            tooltip: _isDarkMode ? 'Light mode' : 'Dark mode',
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: Icon(
                _isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                key: ValueKey(_isDarkMode),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              color: chatBackground,
              child: Column(
                children: [
                  Expanded(
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
                      itemCount: _messages.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.only(bottom: 18),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Color(0xFFE1F3FB),
                                  borderRadius: BorderRadius.all(
                                    Radius.circular(8),
                                  ),
                                ),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  child: Text(
                                    'Hari ini',
                                    style: TextStyle(
                                      color: Color(0xFF53666D),
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }
                        final message = _messages[index - 1];
                        return _MessageBubble(message: message);
                      },
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Chip(
                        avatar: Icon(
                          Icons.lightbulb_outline,
                          size: 17,
                          color: Color(0xFF075E54),
                        ),
                        label: Text('Apa yang bisa kamu bantu?'),
                        backgroundColor: Colors.white,
                        side: BorderSide.none,
                        labelStyle: TextStyle(
                          color: Color(0xFF075E54),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              color: const Color(0xFFF0F0F0),
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () {},
                            icon: const Icon(
                              Icons.sentiment_satisfied_alt_outlined,
                              color: Color(0xFF68777A),
                            ),
                            tooltip: 'Emoji',
                          ),
                          Expanded(
                            child: TextField(
                              controller: _messageController,
                              focusNode: _messageFocusNode,
                              autofocus: true,
                              minLines: 1,
                              maxLines: 5,
                              textCapitalization: TextCapitalization.sentences,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _sendMessage(),
                              decoration: const InputDecoration(
                                hintText: 'Ketik pesan',
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () {},
                            icon: const Icon(
                              Icons.attach_file_rounded,
                              color: Color(0xFF68777A),
                            ),
                            tooltip: 'Lampirkan',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Material(
                    color: const Color(0xFF075E54),
                    shape: const CircleBorder(),
                    child: IconButton(
                      onPressed: _sendMessage,
                      icon: const Icon(Icons.send_rounded, color: Colors.white),
                      tooltip: 'Kirim pesan',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatMessage {
  const _ChatMessage({
    required this.text,
    required this.isMine,
    required this.time,
  });

  final String text;
  final bool isMine;
  final String time;
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final _ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final bubbleColor = message.isMine ? const Color(0xFFD9FDD3) : Colors.white;
    return Align(
      alignment: message.isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(11, 8, 8, 5),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(10),
            topRight: const Radius.circular(10),
            bottomLeft: Radius.circular(message.isMine ? 10 : 2),
            bottomRight: Radius.circular(message.isMine ? 2 : 10),
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x12000000),
              blurRadius: 1,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              message.text,
              style: const TextStyle(
                color: Color(0xFF202C33),
                fontSize: 14.5,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.time,
                  style: const TextStyle(
                    color: Color(0xFF667781),
                    fontSize: 10.5,
                  ),
                ),
                if (message.isMine) ...[
                  const SizedBox(width: 3),
                  const Icon(
                    Icons.done_all_rounded,
                    size: 15,
                    color: Color(0xFF53BDEB),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
