import 'package:flutter/material.dart';

class SplashScreen extends StatefulWidget {
  final VoidCallback onComplete;
  final ValueNotifier<bool> isReady;
  const SplashScreen({super.key, required this.onComplete, required this.isReady});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _introCtrl;
  late final AnimationController _exitCtrl;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;
  late final Animation<double> _exit;

  @override
  void initState() {
    super.initState();
    _introCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _exitCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));

    _opacity = CurvedAnimation(parent: _introCtrl, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(parent: _introCtrl, curve: Curves.easeOutBack),
    );
    _exit = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _exitCtrl, curve: Curves.easeIn),
    );

    _introCtrl.forward().then((_) {
      _checkReady();
    });
    widget.isReady.addListener(_checkReady);
  }

  void _checkReady() {
    if (widget.isReady.value && _introCtrl.isCompleted && !_exitCtrl.isAnimating && !_exitCtrl.isCompleted) {
      _exitCtrl.forward().then((_) => widget.onComplete());
    }
  }

  @override
  void dispose() {
    widget.isReady.removeListener(_checkReady);
    _introCtrl.dispose();
    _exitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_introCtrl, _exitCtrl]),
      builder: (_, __) => Opacity(
        opacity: _exit.value,
        child: Container(
          color: Colors.black,
          alignment: Alignment.center,
          child: Opacity(
            opacity: _opacity.value,
            child: Transform.scale(
              scale: _scale.value,
              child: Image.asset(
                'assets/branding.png',
                width: 260,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
