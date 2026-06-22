import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_assets.dart';
import 'menu_screen.dart';

/// Splash / loading screen.
///
/// It may be shown in portrait OR landscape (the background swaps to match),
/// shows a left-to-right progress bar and a centred animated "Loading..." text.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _progressController;
  late final AnimationController _dotsController;
  bool _assetsPrecached = false;

  @override
  void initState() {
    super.initState();
    // The loading screen is allowed in any orientation.
    SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..addStatusListener((AnimationStatus status) {
        if (status == AnimationStatus.completed) {
          _goToMenu();
        }
      });

    _dotsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    _progressController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_assetsPrecached) return;
    _assetsPrecached = true;
    // Warm up the heavy gameplay images so the first run is smooth.
    for (final String path in AppAssets.blocks) {
      precacheImage(AssetImage(path), context);
    }
    precacheImage(const AssetImage(AppAssets.gameName), context);
  }

  void _goToMenu() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (BuildContext context, Animation<double> a,
                Animation<double> b) =>
            const MenuScreen(),
        transitionsBuilder: (BuildContext context, Animation<double> anim,
                Animation<double> sec, Widget child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _progressController.dispose();
    _dotsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: OrientationBuilder(
        builder: (BuildContext context, Orientation orientation) {
          final bool isPortrait = orientation == Orientation.portrait;
          final String background = isPortrait
              ? AppAssets.verticalLoading
              : AppAssets.horizontalLoading;
          final double maxWidth = MediaQuery.sizeOf(context).width;
          final double barWidth =
              (isPortrait ? maxWidth * 0.72 : maxWidth * 0.45)
                  .clamp(220.0, 560.0);

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(
                background,
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),
              // Subtle gradient to make the bottom UI readable.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.transparent,
                      Color(0x55000000),
                    ],
                  ),
                ),
              ),
              Align(
                alignment: const Alignment(0, 0.78),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _LoadingLabel(controller: _dotsController),
                    const SizedBox(height: 18),
                    _ProgressBar(
                      controller: _progressController,
                      width: barWidth,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Centred "Loading" text with up-to-three animated dots.
class _LoadingLabel extends StatelessWidget {
  const _LoadingLabel({required this.controller});

  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, _) {
        final int dotCount = (controller.value * 4).floor() % 4;
        final String dots = '.' * dotCount;
        return Text(
          'Loading$dots',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
            shadows: <Shadow>[
              Shadow(
                color: Color(0xCC0B2740),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Left-to-right filling progress bar.
class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.controller, required this.width});

  final AnimationController controller;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 22,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0x66061826),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Align(
          alignment: Alignment.centerLeft,
          child: AnimatedBuilder(
            animation: controller,
            builder: (BuildContext context, _) {
              return FractionallySizedBox(
                widthFactor: controller.value.clamp(0.02, 1.0),
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: <Color>[
                        Color(0xFFFFC107),
                        Color(0xFFFF7A18),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
