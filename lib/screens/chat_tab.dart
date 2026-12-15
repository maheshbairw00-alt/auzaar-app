import 'package:flutter/material.dart';

import '../models/models.dart';
import '../widgets/common.dart';
import 'chat_screen.dart';

/// नीचे बीच वाला "चैट" बटन: जिससे भी बात हुई, सब यहाँ दिखते हैं
class ChatTab extends StatelessWidget {
  final AppUser me;
  const ChatTab({super.key, required this.me});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('चैट')),
        body: SingleChildScrollView(child: ChatList(me: me)),
      );
}
