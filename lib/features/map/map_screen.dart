import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/widgets/placeholder_view.dart';

class MapScreen extends StatelessWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(S.tabMap)),
      body: const PlaceholderView(
        icon: Icons.map_outlined,
        message: S.mapComingSoon,
      ),
    );
  }
}
