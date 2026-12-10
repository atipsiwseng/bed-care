import 'package:flutter/widgets.dart';

const laptopCameraAvailable = false;

class LaptopCameraView extends StatelessWidget {
  const LaptopCameraView({super.key, required this.onLive});

  final ValueChanged<bool> onLive;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
