import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';

/// Custom 4×3 numeric keypad matching Figma `11 · Tambah pemasukan` / `12 · Tambah pengeluaran`
/// (`1–9`, `00`, `0`, `⌫`, 43pt row height, 14pt corner radius, tabular figures).
class CustomNumericKeypad extends StatelessWidget {
  const CustomNumericKeypad({
    super.key,
    required this.onDigitPressed,
    required this.onBackspace,
    this.onLongClear,
  });

  final ValueChanged<String> onDigitPressed;
  final VoidCallback onBackspace;
  final VoidCallback? onLongClear;

  static const List<List<String>> _rows = <List<String>>[
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['00', '0', '⌫'],
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < _rows.length; r++) ...[
          if (r > 0) const SizedBox(height: 6),
          Row(
            children: [
              for (var col = 0; col < _rows[r].length; col++) ...[
                if (col > 0) const SizedBox(width: 10),
                Expanded(
                  child: _KeypadKey(
                    label: _rows[r][col],
                    backgroundColor: c.surface,
                    foregroundColor: c.ink,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      final key = _rows[r][col];
                      if (key == '⌫') {
                        onBackspace();
                      } else {
                        onDigitPressed(key);
                      }
                    },
                    onLongPress: _rows[r][col] == '⌫' ? onLongClear : null,
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _KeypadKey extends StatefulWidget {
  const _KeypadKey({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
    this.onLongPress,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  State<_KeypadKey> createState() => _KeypadKeyState();
}

class _KeypadKeyState extends State<_KeypadKey> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isBackspace = widget.label == '⌫';
    return Semantics(
      button: true,
      label: isBackspace ? 'Hapus satu digit' : 'Angka ${widget.label}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _pressed && !context.reduceMotion ? 0.96 : 1.0,
          duration: const Duration(milliseconds: 90),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _pressed
                  ? widget.foregroundColor.withValues(alpha: 0.08)
                  : widget.backgroundColor,
              borderRadius: AppSpacing.brKeypad,
            ),
            child: isBackspace
                ? Icon(
                    Icons.backspace_outlined,
                    size: 21,
                    color: widget.foregroundColor,
                  )
                : Text(
                    widget.label,
                    style: AppTypography.title2.tabular.copyWith(
                      color: widget.foregroundColor,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
