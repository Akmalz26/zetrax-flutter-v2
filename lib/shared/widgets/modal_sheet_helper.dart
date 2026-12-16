import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../providers/app_providers.dart';

/// Presents a modal bottom sheet while hiding native iOS 26 `UiKitView` tab bars
/// so platform views never bleed over the sheet backdrop.
Future<T?> showZetraxModalSheet<T>({
  required BuildContext context,
  required WidgetRef ref,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool useSafeArea = false,
  bool isDismissible = true,
}) async {
  ref.read(modalSheetCountProvider.notifier).pushSheet();
  try {
    return await showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      useSafeArea: useSafeArea,
      isDismissible: isDismissible,
      enableDrag: isDismissible,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      barrierColor: context.colors.scrim,
      shape: const RoundedRectangleBorder(borderRadius: AppSpacing.brSheet),
      builder: builder,
    );
  } finally {
    ref.read(modalSheetCountProvider.notifier).popSheet();
  }
}
