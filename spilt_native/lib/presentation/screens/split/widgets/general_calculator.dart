import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';

class GeneralCalculator extends StatefulWidget {
  final ValueChanged<bool>? onToggle;
  const GeneralCalculator({super.key, this.onToggle});

  @override
  State<GeneralCalculator> createState() => _GeneralCalculatorState();
}

class _GeneralCalculatorState extends State<GeneralCalculator> {
  bool _open = false;
  String _display = '0';
  String _expr = '';
  bool _justEvaled = false;

  void _press(String key) {
    if (key == '=' || key == 'C') {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
    setState(() {
      if (key == 'C') {
        _display = '0';
        _expr = '';
        _justEvaled = false;
        return;
      }
      if (key == '⌫') {
        _display = _display.length > 1 ? _display.substring(0, _display.length - 1) : '0';
        _justEvaled = false;
        return;
      }
      if (key == '%') {
        final v = double.tryParse(_display);
        if (v != null) {
          _display = (v / 100).toString();
        }
        return;
      }
      if (key == '+/-') {
        if (_display.startsWith('-')) {
          _display = _display.substring(1);
        } else if (_display != '0') {
          _display = '-$_display';
        }
        return;
      }

      final isOp = ['+', '−', '×', '÷'].contains(key);
      if (isOp) {
        _expr = _justEvaled ? '$_display $key ' : '$_expr$_display $key ';
        _justEvaled = false;
        _display = '0';
        return;
      }

      if (key == '=') {
        if (_expr.isEmpty) return;
        try {
          final full = '$_expr$_display'
              .replaceAll('÷', '/')
              .replaceAll('×', '*')
              .replaceAll('−', '-');
          final result = _evalMath(full);
          _expr = '$_expr$_display =';
          _display = result.toStringAsFixed(result.truncateToDouble() == result ? 0 : 2);
          _justEvaled = true;
        } catch (_) {
          _display = 'Error';
          _expr = '';
        }
        return;
      }

      if (key == '.') {
        if (_justEvaled) {
          _display = '0.';
          _expr = '';
          _justEvaled = false;
          return;
        }
        if (!_display.contains('.')) _display = '$_display.';
        return;
      }

      if (_justEvaled) {
        _display = key;
        _expr = '';
        _justEvaled = false;
        return;
      }

      _display = _display == '0' ? key : '$_display$key';
    });
  }

  double _evalMath(String expression) {
    // Basic arithmetic parser
    final tokens = expression.trim().split(' ');
    if (tokens.isEmpty) return 0.0;

    double current = double.tryParse(tokens[0]) ?? 0.0;
    for (int i = 1; i < tokens.length - 1; i += 2) {
      final op = tokens[i];
      final next = double.tryParse(tokens[i + 1]) ?? 0.0;
      switch (op) {
        case '+':
          current += next;
          break;
        case '-':
          current -= next;
          break;
        case '*':
          current *= next;
          break;
        case '/':
          current = next != 0 ? current / next : 0.0;
          break;
      }
    }
    return current;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final rows = [
      ['C', '+/-', '%', '÷'],
      ['7', '8', '9', '×'],
      ['4', '5', '6', '−'],
      ['1', '2', '3', '+'],
      ['⌫', '0', '.', '='],
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.mutedDark : const Color(0xFFF7F8FC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? AppColors.borderDark : const Color(0xFFE0E0E0)),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _open = !_open);
              widget.onToggle?.call(_open);
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.calculate_outlined,
                      size: 17,
                      color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Calculator',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.textDark : const Color(0xFF444444),
                    ),
                  ),
                  const Spacer(),
                  Icon(_open ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, size: 20),
                ],
              ),
            ),
          ),
          if (_open) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _expr.isEmpty ? ' ' : _expr,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF888888)),
                  ),
                  Text(
                    _display,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  for (final row in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final key in row)
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                height: 42,
                                child: ElevatedButton(
                                  onPressed: () => _press(key),
                                  style: ElevatedButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    backgroundColor: ['+', '−', '×', '÷'].contains(key)
                                        ? AppColors.gradientStart
                                        : key == '='
                                            ? AppColors.gradientMiddle
                                            : isDark
                                                ? AppColors.cardDark
                                                : Colors.white,
                                    foregroundColor: ['+', '−', '×', '÷', '='].contains(key)
                                        ? Colors.white
                                        : (isDark ? Colors.white : const Color(0xFF222222)),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    elevation: 1,
                                  ),
                                  child: Text(
                                    key,
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
