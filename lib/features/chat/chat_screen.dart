import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/widgets/placeholder_view.dart';

class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(S.tabChat)),
      body: const PlaceholderView(
        icon: Icons.chat_bubble_outline,
        message: S.chatComingSoon,
      ),
    );
  }
}
