import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_assets.dart';

/// Match-3 puzzle: swap two adjacent building tiles to line up 3+ of a kind.
/// Matches clear, tiles fall and refill, cascades chain. Limited moves.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

const int _kCols = 7;
const int _kRows = 8;
const int _kStartMoves = 25;

class _Tile {
  _Tile(this.type, this.tr, this.tc, double startY)
      : px = tc.toDouble(),
        py = startY,
        scale = 1.0,
        clearing = false;

  int type;
  int tr; // target row
  int tc; // target column
  double px; // visual column (animated)
  double py; // visual row (animated)
  double scale;
  bool clearing;
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  final List<ui.Image> _images = <ui.Image>[];
  final List<List<_Tile?>> _grid = List<List<_Tile?>>.generate(
    _kRows,
    (_) => List<_Tile?>.filled(_kCols, null),
  );
  final math.Random _rng = math.Random();

  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  Duration _lastTick = Duration.zero;

  bool _loaded = false;
  bool _busy = false; // input locked while resolving
  bool _gameOver = false;

  int _score = 0;
  int _best = 0;
  int _moves = _kStartMoves;

  int? _selR;
  int? _selC;

  // Layout.
  double _tile = 0;
  double _originX = 0;
  double _originY = 0;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]);
    _ticker = createTicker(_onTick);
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    _best = prefs.getInt('best_puzzle_score') ?? 0;
    for (final String path in AppAssets.blocks) {
      _images.add(await _loadImage(path));
    }
    _fillInitialBoard();
    if (!mounted) return;
    setState(() => _loaded = true);
    _ticker.start();
  }

  Future<ui.Image> _loadImage(String asset) async {
    final ByteData data = await rootBundle.load(asset);
    final ui.Codec codec =
        await ui.instantiateImageCodec(data.buffer.asUint8List());
    final ui.FrameInfo frame = await codec.getNextFrame();
    return frame.image;
  }

  // --- Board setup -----------------------------------------------------------
  void _fillInitialBoard() {
    for (int r = 0; r < _kRows; r++) {
      for (int c = 0; c < _kCols; c++) {
        int type;
        do {
          type = _rng.nextInt(_images.length);
        } while (_createsInitialMatch(r, c, type));
        _grid[r][c] = _Tile(type, r, c, r.toDouble());
      }
    }
    if (!_hasValidMove()) _reshuffleBoard();
  }

  bool _createsInitialMatch(int r, int c, int type) {
    if (c >= 2 &&
        _grid[r][c - 1]?.type == type &&
        _grid[r][c - 2]?.type == type) {
      return true;
    }
    if (r >= 2 &&
        _grid[r - 1][c]?.type == type &&
        _grid[r - 2][c]?.type == type) {
      return true;
    }
    return false;
  }

  void _reshuffleBoard() {
    for (int r = 0; r < _kRows; r++) {
      for (int c = 0; c < _kCols; c++) {
        int type;
        do {
          type = _rng.nextInt(_images.length);
        } while (_createsInitialMatch(r, c, type));
        final _Tile? t = _grid[r][c];
        if (t != null) {
          t.type = type;
        } else {
          _grid[r][c] = _Tile(type, r, c, r.toDouble());
        }
      }
    }
  }

  // --- Game loop -------------------------------------------------------------
  void _onTick(Duration elapsed) {
    final double dt = _lastTick == Duration.zero
        ? 0
        : (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (dt > 0) {
      final double f = 1 - math.exp(-dt.clamp(0.0, 0.05) * 16);
      for (int r = 0; r < _kRows; r++) {
        for (int c = 0; c < _kCols; c++) {
          final _Tile? t = _grid[r][c];
          if (t == null) continue;
          t.px += (t.tc - t.px) * f;
          t.py += (t.tr - t.py) * f;
          final double targetScale = t.clearing ? 0.0 : 1.0;
          t.scale += (targetScale - t.scale) * f;
        }
      }
    }
    _frame.value++;
  }

  Future<void> _settle(int ms) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  // --- Input -----------------------------------------------------------------
  void _onTapDown(TapDownDetails d) {
    if (_busy || _gameOver || !_loaded) return;
    final Offset p = d.localPosition;
    final int c = ((p.dx - _originX) / _tile).floor();
    final int r = ((p.dy - _originY) / _tile).floor();
    if (r < 0 || r >= _kRows || c < 0 || c >= _kCols) return;

    if (_selR == null) {
      setState(() {
        _selR = r;
        _selC = c;
      });
      return;
    }

    final int sr = _selR!;
    final int sc = _selC!;
    if (sr == r && sc == c) {
      setState(() {
        _selR = null;
        _selC = null;
      });
      return;
    }

    if ((sr - r).abs() + (sc - c).abs() == 1) {
      _selR = null;
      _selC = null;
      _trySwap(sr, sc, r, c);
    } else {
      setState(() {
        _selR = r;
        _selC = c;
      });
    }
  }

  void _swapCells(int r1, int c1, int r2, int c2) {
    final _Tile? a = _grid[r1][c1];
    final _Tile? b = _grid[r2][c2];
    _grid[r1][c1] = b;
    _grid[r2][c2] = a;
    a?..tr = r2..tc = c2;
    b?..tr = r1..tc = c1;
  }

  Future<void> _trySwap(int r1, int c1, int r2, int c2) async {
    setState(() => _busy = true);
    _swapCells(r1, c1, r2, c2);
    await _settle(170);

    if (_findMatches().isEmpty) {
      _swapCells(r1, c1, r2, c2); // revert
      await _settle(170);
    } else {
      _moves--;
      await _resolve();
    }

    if (!mounted) return;
    setState(() => _busy = false);

    if (_moves <= 0) {
      await _settle(150);
      _endGame();
    } else if (!_hasValidMove()) {
      _reshuffleBoard();
      setState(() {});
    }
  }

  // --- Match resolution ------------------------------------------------------
  Set<int> _findMatches() {
    final Set<int> matched = <int>{};
    // Horizontal runs.
    for (int r = 0; r < _kRows; r++) {
      int runStart = 0;
      for (int c = 1; c <= _kCols; c++) {
        final bool same = c < _kCols &&
            _grid[r][c] != null &&
            _grid[r][runStart] != null &&
            _grid[r][c]!.type == _grid[r][runStart]!.type;
        if (!same) {
          if (c - runStart >= 3) {
            for (int k = runStart; k < c; k++) {
              matched.add(r * _kCols + k);
            }
          }
          runStart = c;
        }
      }
    }
    // Vertical runs.
    for (int c = 0; c < _kCols; c++) {
      int runStart = 0;
      for (int r = 1; r <= _kRows; r++) {
        final bool same = r < _kRows &&
            _grid[r][c] != null &&
            _grid[runStart][c] != null &&
            _grid[r][c]!.type == _grid[runStart][c]!.type;
        if (!same) {
          if (r - runStart >= 3) {
            for (int k = runStart; k < r; k++) {
              matched.add(k * _kCols + c);
            }
          }
          runStart = r;
        }
      }
    }
    return matched;
  }

  Future<void> _resolve() async {
    int combo = 0;
    while (true) {
      final Set<int> matched = _findMatches();
      if (matched.isEmpty) break;
      combo++;
      for (final int idx in matched) {
        final int r = idx ~/ _kCols;
        final int c = idx % _kCols;
        _grid[r][c]?.clearing = true;
        _score += 10 * combo;
      }
      setState(() {});
      await _settle(210);
      for (final int idx in matched) {
        _grid[idx ~/ _kCols][idx % _kCols] = null;
      }
      _collapseColumns();
      await _settle(260);
    }
  }

  void _collapseColumns() {
    for (int c = 0; c < _kCols; c++) {
      final List<_Tile> survivors = <_Tile>[];
      for (int r = 0; r < _kRows; r++) {
        final _Tile? t = _grid[r][c];
        if (t != null) survivors.add(t);
        _grid[r][c] = null;
      }
      final int empty = _kRows - survivors.length;
      // Survivors drop to the bottom, keeping order.
      for (int i = 0; i < survivors.length; i++) {
        final int r = empty + i;
        final _Tile t = survivors[i];
        t
          ..tr = r
          ..tc = c;
        _grid[r][c] = t;
      }
      // New tiles spawn above the board and fall in.
      for (int r = 0; r < empty; r++) {
        final int type = _rng.nextInt(_images.length);
        _grid[r][c] = _Tile(type, r, c, (r - empty).toDouble());
      }
    }
  }

  // --- Solvability -----------------------------------------------------------
  bool _hasValidMove() {
    for (int r = 0; r < _kRows; r++) {
      for (int c = 0; c < _kCols; c++) {
        if (c + 1 < _kCols && _wouldMatch(r, c, r, c + 1)) return true;
        if (r + 1 < _kRows && _wouldMatch(r, c, r + 1, c)) return true;
      }
    }
    return false;
  }

  bool _wouldMatch(int r1, int c1, int r2, int c2) {
    _swapCells(r1, c1, r2, c2);
    final bool ok = _findMatches().isNotEmpty;
    _swapCells(r1, c1, r2, c2);
    return ok;
  }

  // --- End game --------------------------------------------------------------
  Future<void> _endGame() async {
    final bool record = _score > _best;
    if (record) {
      _best = _score;
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt('best_puzzle_score', _best);
    }
    if (!mounted) return;
    setState(() => _gameOver = true);
  }

  void _restart() {
    for (int r = 0; r < _kRows; r++) {
      for (int c = 0; c < _kCols; c++) {
        _grid[r][c] = null;
      }
    }
    _fillInitialBoard();
    setState(() {
      _score = 0;
      _moves = _kStartMoves;
      _gameOver = false;
      _busy = false;
      _selR = null;
      _selC = null;
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    for (final ui.Image img in _images) {
      img.dispose();
    }
    super.dispose();
  }

  // --- UI --------------------------------------------------------------------
  void _computeLayout(Size size) {
    final double maxBoardW = size.width * 0.94;
    final double topReserved = MediaQuery.paddingOf(context).top + 110;
    final double maxBoardH = size.height - topReserved - 30;
    _tile = math.min(maxBoardW / _kCols, maxBoardH / _kRows);
    final double boardW = _tile * _kCols;
    final double boardH = _tile * _kRows;
    _originX = (size.width - boardW) / 2;
    _originY = topReserved + (maxBoardH - boardH) / 2;
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(
        backgroundColor: Color(0xFF3FB0E0),
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }
    return Scaffold(
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          _computeLayout(constraints.biggest);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: _onTapDown,
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _BoardPainter(state: this, repaint: _frame),
                    ),
                  ),
                ),
                _buildHud(),
                if (_gameOver) _buildGameOver(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHud() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              _RoundIconButton(
                icon: Icons.arrow_back_rounded,
                onTap: () => Navigator.of(context).maybePop(),
              ),
              _StatCard(label: 'SCORE', value: '$_score'),
              _StatCard(label: 'MOVES', value: '$_moves'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGameOver() {
    final bool record = _score >= _best && _score > 0;
    return Positioned.fill(
      child: Container(
        color: const Color(0xCC04121F),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  'TIME\'S UP!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 18),
                Text('Score: $_score',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(
                  record ? 'NEW BEST!' : 'Best: $_best',
                  style: TextStyle(
                    color: record
                        ? const Color(0xFFFFC107)
                        : Colors.white70,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 30),
                _WideButton(
                  label: 'PLAY AGAIN',
                  colors: const <Color>[Color(0xFFFFC107), Color(0xFFFF7A18)],
                  onTap: _restart,
                ),
                const SizedBox(height: 14),
                _WideButton(
                  label: 'MENU',
                  colors: const <Color>[Color(0xFF34C6F4), Color(0xFF1E88E5)],
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Accessors for the painter.
  List<List<_Tile?>> get grid => _grid;
  List<ui.Image> get images => _images;
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({required this.state, required Listenable repaint})
      : super(repaint: repaint);

  final _GameScreenState state;

  @override
  void paint(Canvas canvas, Size size) {
    // Sky background.
    final Paint sky = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, size.height),
        const <Color>[Color(0xFF3FB0E0), Color(0xFF7FD0F2), Color(0xFFCDEEFB)],
        const <double>[0.0, 0.5, 1.0],
      );
    canvas.drawRect(Offset.zero & size, sky);

    if (state._tile <= 0 || state.images.isEmpty) return;

    final double tile = state._tile;
    final double ox = state._originX;
    final double oy = state._originY;
    final double boardW = tile * _kCols;
    final double boardH = tile * _kRows;

    // Board panel.
    final RRect panel = RRect.fromRectAndRadius(
      Rect.fromLTWH(ox - 8, oy - 8, boardW + 16, boardH + 16),
      const Radius.circular(18),
    );
    canvas.drawRRect(panel, Paint()..color = const Color(0x550B2740));
    canvas.drawRRect(
      panel,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0x88FFFFFF),
    );

    // Cell checkerboard for readability.
    final Paint cellA = Paint()..color = const Color(0x22FFFFFF);
    final Paint cellB = Paint()..color = const Color(0x11FFFFFF);
    for (int r = 0; r < _kRows; r++) {
      for (int c = 0; c < _kCols; c++) {
        final Rect cell = Rect.fromLTWH(ox + c * tile, oy + r * tile, tile, tile);
        canvas.drawRect(cell.deflate(1), (r + c).isEven ? cellA : cellB);
      }
    }

    // Tiles (clipped to the board so falling tiles stay hidden above).
    canvas.save();
    canvas.clipRRect(panel);
    for (int r = 0; r < _kRows; r++) {
      for (int c = 0; c < _kCols; c++) {
        final _Tile? t = state.grid[r][c];
        if (t == null) continue;
        final double cx = ox + t.px * tile + tile / 2;
        final double cy = oy + t.py * tile + tile / 2;
        _drawTile(canvas, state.images[t.type], cx, cy, tile * 0.94 * t.scale);
      }
    }
    canvas.restore();

    // Selection highlight.
    if (state._selR != null && state._selC != null) {
      final Rect sel = Rect.fromLTWH(
        ox + state._selC! * tile,
        oy + state._selR! * tile,
        tile,
        tile,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(sel.deflate(2), const Radius.circular(10)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = const Color(0xFFFFC107),
      );
    }
  }

  void _drawTile(Canvas canvas, ui.Image image, double cx, double cy, double s) {
    if (s <= 0) return;
    final Rect src =
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    final Rect dst = Rect.fromCenter(center: Offset(cx, cy), width: s, height: s);
    canvas.drawImageRect(image, src, dst, Paint());
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) => true;
}

// --- UI helpers --------------------------------------------------------------

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0x990B2740),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: Colors.white, size: 24),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return IntrinsicWidth(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0x990B2740),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WideButton extends StatelessWidget {
  const _WideButton({
    required this.label,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x44000000),
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Ink(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: colors),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.85), width: 2),
            ),
            child: Center(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
