import 'package:flutter/material.dart';
import 'package:animated_text_kit/animated_text_kit.dart';
import 'package:flutter_tts/flutter_tts.dart';

class MessageView extends StatefulWidget {
  final List<Map<String, dynamic>> messages;

  const MessageView({super.key, required this.messages});

  @override
  _MessageViewState createState() => _MessageViewState();
}

class _MessageViewState extends State<MessageView> {
  late final ScrollController _scrollController;
  final FlutterTts flutterTts = FlutterTts();

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    flutterTts.stop();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    }
  }

  void _speak(String text) async {
    await flutterTts.setLanguage("en-US");
    await flutterTts.setPitch(1.0);
    await flutterTts.speak(text);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;

    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/images/BACK.png',
            fit: BoxFit.cover,
          ),
        ),
        ListView.separated(
          controller: _scrollController,
          padding: const EdgeInsets.all(10),
          itemCount: widget.messages.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final msg = widget.messages[index];
            final isUser = msg['isUser'] ?? false;
            final text = msg['message'] ?? '';

            return Row(
              mainAxisAlignment:
                  isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
              children: [
                if (!isUser)
                  const CircleAvatar(
                    backgroundColor: Colors.black,
                    child: Icon(Icons.smart_toy, color: Colors.blue),
                  ),
                if (!isUser) const SizedBox(width: 8),
                if (isUser)
                  const CircleAvatar(
                    backgroundColor: Colors.black,
                    child: Icon(Icons.person, color: Colors.blue),
                  ),
                if (isUser) const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(20),
                        topRight: const Radius.circular(20),
                        bottomLeft: Radius.circular(isUser ? 20 : 0),
                        bottomRight: Radius.circular(isUser ? 0 : 20),
                      ),
                    ),
                    constraints: BoxConstraints(maxWidth: width * 0.7),
                    child: isUser
                        ? Text(
                            text,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                              fontSize: 18,
                            ),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: AnimatedTextKit(
                                  animatedTexts: [
                                    TypewriterAnimatedText(
                                      text,
                                      textStyle: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w500,
                                        fontSize: 18,
                                      ),
                                      speed: const Duration(milliseconds: 40),
                                    ),
                                  ],
                                  isRepeatingAnimation: false,
                                  totalRepeatCount: 1,
                                  displayFullTextOnTap: true,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.volume_up, color: Colors.white),
                                onPressed: () => _speak(text),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
