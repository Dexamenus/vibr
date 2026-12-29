import 'package:flutter/material.dart';

const String kChatbotAvatarAsset = 'assets/img/chatbot_avatar.png';

class ChatbotAvatar extends StatelessWidget {
  const ChatbotAvatar({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        kChatbotAvatarAsset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}
