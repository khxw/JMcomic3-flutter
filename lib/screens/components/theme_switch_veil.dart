import 'package:flutter/material.dart';

/// Covers the immediate theme swap with the previous background color, then
/// fades that color away. Unlike MaterialApp's default AnimatedTheme, this only
/// updates one composited layer instead of rebuilding the whole route every
/// frame with interpolated ThemeData.
class ThemeSwitchVeil extends StatefulWidget {
  final Widget child;
  final Color backgroundColor;

  const ThemeSwitchVeil({
    required this.child,
    required this.backgroundColor,
    Key? key,
  }) : super(key: key);

  @override
  State<ThemeSwitchVeil> createState() => _ThemeSwitchVeilState();
}

class _ThemeSwitchVeilState extends State<ThemeSwitchVeil>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 150);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _duration,
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );

  late Color _veilColor = widget.backgroundColor;

  @override
  void didUpdateWidget(covariant ThemeSwitchVeil oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.backgroundColor == widget.backgroundColor) return;

    _veilColor = oldWidget.backgroundColor;
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      _controller.stop();
      _controller.value = 0;
      return;
    }
    _controller.reverse(from: 1);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: FadeTransition(
              key: const ValueKey('theme-switch-veil'),
              opacity: _opacity,
              child: ColoredBox(color: _veilColor),
            ),
          ),
        ),
      ],
    );
  }
}
