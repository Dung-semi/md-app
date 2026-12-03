import 'package:material_ui/material_ui.dart';

/// The MD app logo (SPEC section 18).
class MdLogo extends StatelessWidget {
  const MdLogo({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/logo/md_logo_1024.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'MD',
    );
  }
}
