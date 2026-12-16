import 'package:flutter/cupertino.dart';

import '../../core/theme/app_colors.dart';

/// Lightweight Flutter-drawn iOS-style switch (no native `UiKitView`), so pushed
/// screens with many toggles transition at a steady 60-120fps.
class ZetraxSwitch extends StatelessWidget {
  const ZetraxSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CupertinoSwitch(
      value: value,
      onChanged: onChanged,
      activeTrackColor: c.brand,
    );
  }
}
