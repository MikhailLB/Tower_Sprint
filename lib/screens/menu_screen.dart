import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_assets.dart';
import '../game/game_screen.dart';
import 'webview_screen.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  static const String privacyPolicyUrl =
      'https://skywardtowerrs.com/privacy-policy.html';
  static const String supportUrl = 'https://skywardtowerrs.com/support.html';

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  int _bestScore = 0;

  @override
  void initState() {
    super.initState();
    _lockPortrait();
    _loadBest();
  }

  Future<void> _lockPortrait() async {
    await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]);
  }

  Future<void> _loadBest() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _bestScore = prefs.getInt('best_score') ?? 0);
  }

  Future<void> _play() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const GameScreen()),
    );
    // Refresh best score when returning from a game.
    _loadBest();
  }

  void _openWeb(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WebViewScreen(title: title, url: url),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color(0xFF3FB0E0),
                  Color(0xFF7FD0F2),
                  Color(0xFFCDEEFB),
                ],
              ),
            ),
          ),
          const Positioned(
            top: 90,
            left: -30,
            child: Icon(Icons.cloud, size: 150, color: Color(0x55FFFFFF)),
          ),
          const Positioned(
            top: 220,
            right: -20,
            child: Icon(Icons.cloud, size: 110, color: Color(0x44FFFFFF)),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: <Widget>[
                  const Spacer(flex: 3),
                  Image.asset(AppAssets.gameName, fit: BoxFit.contain),
                  const SizedBox(height: 10),
                  _BestScorePill(score: _bestScore),
                  const Spacer(flex: 3),
                  _MenuButton(
                    label: 'PLAY',
                    icon: Icons.play_arrow_rounded,
                    primary: true,
                    onTap: _play,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _MenuButton(
                          label: 'Privacy',
                          icon: Icons.privacy_tip_outlined,
                          onTap: () => _openWeb(
                            'Privacy Policy',
                            MenuScreen.privacyPolicyUrl,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _MenuButton(
                          label: 'Support',
                          icon: Icons.support_agent_rounded,
                          onTap: () => _openWeb(
                            'Support',
                            MenuScreen.supportUrl,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(flex: 1),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BestScorePill extends StatelessWidget {
  const _BestScorePill({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xCC0B2740),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.emoji_events_rounded,
              color: Color(0xFFFFC107), size: 20),
          const SizedBox(width: 8),
          Text(
            'Best: $score',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final List<Color> colors = primary
        ? const <Color>[Color(0xFFFFC107), Color(0xFFFF7A18)]
        : const <Color>[Color(0xFF34C6F4), Color(0xFF1E88E5)];
    return Container(
      height: primary ? 66 : 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x44000000),
            blurRadius: 10,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: colors),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.85), width: 2),
            ),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(icon, color: Colors.white, size: primary ? 30 : 22),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: primary ? 24 : 17,
                      letterSpacing: 1,
                      shadows: const <Shadow>[
                        Shadow(
                            color: Color(0x88000000),
                            blurRadius: 4,
                            offset: Offset(0, 2)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
