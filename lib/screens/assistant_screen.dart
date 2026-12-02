import 'package:flutter/material.dart';

import 'voice_live_screen.dart';

class AssistantScreen extends StatelessWidget {
  const AssistantScreen({super.key, this.isRound = false});

  final bool isRound;

  @override
  Widget build(BuildContext context) {
    return VoiceLiveScreen(isRound: isRound);
  }
}
