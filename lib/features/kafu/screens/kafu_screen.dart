import 'package:kafu/features/kafu/screens/kafu_tab_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Route entrypoint for `/kafu` delegating directly to [KafuTabScreen].
class KafuScreen extends StatelessWidget {
  const KafuScreen({super.key});

  @override
  Widget build(BuildContext context) => const KafuTabScreen();
}
