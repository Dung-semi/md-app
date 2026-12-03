import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/widgets/md_logo.dart';
import '../../core/widgets/placeholder_view.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            MdLogo(size: 32),
            SizedBox(width: 10),
            Text(S.appName, style: TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
      body: const PlaceholderView(
        icon: Icons.photo_camera_outlined,
        message: S.homeComingSoon,
      ),
    );
  }
}
