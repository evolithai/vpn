import 'dart:async';

import 'package:flutter/material.dart';

import '../core/account_subscription.dart';
import '../core/core_controller.dart';
import '../l10n/app_localizations.dart';
import 'account_card.dart';
import 'widgets.dart';

/// A small line chart of the last values, smooth, with a soft fill under
/// the line and a dot at its end (the computer home's speed cards).
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.values,
    required this.color,
    this.height = 44,
  });

  final List<double> values;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(painter: _SparkPainter(List.of(values), color)),
  );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final base = Paint()
      ..color = color.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      base,
    );
    if (values.length < 2) return;
    var top = 0.0;
    for (final v in values) {
      if (v > top) top = v;
    }
    if (top <= 0) top = 1;
    const pad = 4.0;
    final h = size.height - pad * 2;
    final step = size.width / (values.length - 1);
    final points = [
      for (var i = 0; i < values.length; i++)
        Offset(i * step, pad + h - h * (values[i] / top)),
    ];
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      final mid = (a.dx + b.dx) / 2;
      line.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    final fill = Path.from(line)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(points.last, 3.5, Paint()..color = color);
    canvas.drawCircle(
      points.last,
      3.5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.color != color || old.values != values;
}

/// The time since the connection began, "00:45:29", ticking each second;
/// zeros while there is no [since].
class ConnectedTimer extends StatefulWidget {
  const ConnectedTimer({super.key, required this.since, this.style});

  final DateTime? since;
  final TextStyle? style;

  @override
  State<ConnectedTimer> createState() => _ConnectedTimerState();
}

class _ConnectedTimerState extends State<ConnectedTimer> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.since != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final since = widget.since;
    final d = since == null
        ? Duration.zero
        : DateTime.now().difference(since).isNegative
        ? Duration.zero
        : DateTime.now().difference(since);
    String two(int n) => n.toString().padLeft(2, '0');
    final text =
        '${two(d.inHours)}:${two(d.inMinutes.remainder(60))}:'
        '${two(d.inSeconds.remainder(60))}';
    return Text(
      text,
      textDirection: TextDirection.ltr,
      style: widget.style?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// The last minute of the download and upload speeds and of the connection
/// test's delay, taken from the core's status each time it changes, for the
/// speed cards' charts.
class RateHistory extends StatefulWidget {
  const RateHistory({super.key, required this.core, required this.builder});

  final CoreController core;
  final Widget Function(
    BuildContext context,
    List<double> down,
    List<double> up,
    List<double> delay,
  )
  builder;

  @override
  State<RateHistory> createState() => _RateHistoryState();
}

class _RateHistoryState extends State<RateHistory> {
  static const _keep = 60;
  final _down = <double>[];
  final _up = <double>[];
  final _delay = <double>[];
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    widget.core.addListener(_sample);
    _sample();
  }

  @override
  void dispose() {
    widget.core.removeListener(_sample);
    super.dispose();
  }

  void _sample() {
    // At most once a second.
    final now = DateTime.now();
    if (now.difference(_last) < const Duration(milliseconds: 900)) return;
    _last = now;
    final t = widget.core.status?.traffic;
    final test = widget.core.lastTest;
    void add(List<double> list, double v) {
      list.add(v);
      if (list.length > _keep) list.removeAt(0);
    }

    add(_down, (t?.downRate ?? 0).toDouble());
    add(_up, (t?.upRate ?? 0).toDouble());
    add(_delay, test != null && test.ok ? test.responseMs.toDouble() : 0);
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _down, _up, _delay);
}

/// The world, faint, behind the home page: its land in [color].
class WorldMap extends StatelessWidget {
  const WorldMap({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: Image.asset(
        'assets/world_map.png',
        color: color,
        colorBlendMode: BlendMode.srcIn,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      ),
    ),
  );
}

/// A flag in a circle, [size] across.
class RoundFlag extends StatelessWidget {
  const RoundFlag({super.key, required this.code, required this.size});

  final String code;
  final double size;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: SizedBox(
      width: size,
      height: size,
      child: OverflowBox(
        maxWidth: size * 4 / 3,
        child: CountryFlag(code: code, width: size * 4 / 3),
      ),
    ),
  );
}

/// The channel the Telegram button opens.
const telegramUrl = 'https://t.me/SPiDER_VPN1';

/// A round Telegram button, its paper plane in white on Telegram's blue; it
/// opens [telegramUrl]. Put at the end of a row, it sits at the left of a
/// right-to-left language (Persian) and at the right of the others.
class TelegramButton extends StatelessWidget {
  const TelegramButton({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Telegram',
    child: Material(
      color: const Color(0xFF27A7E7),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openLink(context, telegramUrl),
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(painter: _PlanePainter()),
        ),
      ),
    ),
  );
}

class _PlanePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    Offset at(double x, double y) => Offset(x * size.width, y * size.height);
    final plane = Path()
      ..moveTo(at(0.20, 0.50).dx, at(0.20, 0.50).dy)
      ..lineTo(at(0.78, 0.27).dx, at(0.78, 0.27).dy)
      ..lineTo(at(0.66, 0.75).dx, at(0.66, 0.75).dy)
      ..lineTo(at(0.50, 0.62).dx, at(0.50, 0.62).dy)
      ..lineTo(at(0.41, 0.72).dx, at(0.41, 0.72).dy)
      ..lineTo(at(0.40, 0.58).dx, at(0.40, 0.58).dy)
      ..close();
    canvas.drawPath(plane, Paint()..color = Colors.white);
    // The fold of the plane, a thin line in the button's blue.
    canvas.drawLine(
      at(0.40, 0.58),
      at(0.70, 0.38),
      Paint()
        ..color = const Color(0xFF27A7E7)
        ..strokeWidth = size.width * 0.035
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_PlanePainter old) => false;
}

/// The location as a row of flags: the chosen one large in the middle, in a
/// ring, with its name below, and the fastest other countries small on both
/// sides. A tap on a small flag chooses that country and connects to it;
/// a swipe to the right takes the country at the right of the large flag, a
/// swipe to the left the one at its left. The large flag and the name open
/// the server list.
class FlagStrip extends StatefulWidget {
  const FlagStrip({
    super.key,
    required this.core,
    required this.place,
    required this.accent,
    required this.textColor,
    this.onTap,
    this.onPick,
    this.onSelect,
    this.account,
    this.onOpenSettings,
    this.small = 3,
    this.big = 66,
  });

  final CoreController core;
  final HomePlace place;
  final Color accent;
  final Color textColor;
  final AccountSubscriptionController? account;
  final VoidCallback? onOpenSettings;

  /// Opens the server list.
  final VoidCallback? onTap;

  /// Chooses [code] and connects to it (the home page knows how).
  final Future<void> Function(BuildContext context, String code)? onPick;

  /// Smoothly selects [code] without auto-connecting (user taps Connect next).
  final Future<void> Function(BuildContext context, String code)? onSelect;

  /// How many small flags at most on each side.
  final int small;

  /// The large flag's diameter.
  final double big;

  @override
  State<FlagStrip> createState() => _FlagStripState();
}

class _FlagStripState extends State<FlagStrip> {
  static const int _virtualCount = 100000;
  List<({String code, String name, String targetCode})> _items = const [];
  Set<String>? _freeAllowed;
  late final PageController _pageController;
  int _virtualPage = 50000;
  int _currentReal = 0;
  Timer? _debounce;
  bool _syncingFromParent = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      viewportFraction: 0.24,
      initialPage: _virtualPage,
    );
    unawaited(_load());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant FlagStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.place.flag != widget.place.flag && _items.isNotEmpty) {
      final wasFastest = oldWidget.place.flag.trim().toLowerCase() == 'fastest';
      final nowFastest = widget.place.flag.trim().toLowerCase() == 'fastest';
      if (wasFastest != nowFastest) {
        unawaited(_load());
        return;
      }
      final idx = _indexForCode(widget.place.flag);
      if (idx != _currentReal && _pageController.hasClients) {
        _syncingFromParent = true;
        _currentReal = idx;
        final targetVirtual = _nearestVirtualPage(idx);
        _virtualPage = targetVirtual;
        _pageController.jumpToPage(targetVirtual);
        _syncingFromParent = false;
      }
    }
  }

  int _nearestVirtualPage(int realIdx) {
    if (_items.isEmpty) return 50000;
    final len = _items.length;
    final currentMod = _virtualPage % len;
    var diff = realIdx - currentMod;
    if (diff > len / 2) diff -= len;
    if (diff < -len / 2) diff += len;
    return _virtualPage + diff;
  }

  int _indexForCode(String code) {
    final upper = code.trim().toUpperCase();
    if (upper.isEmpty || isRecommendedPlace(upper)) return 0;
    final found = _items.indexWhere((e) => e.code.toUpperCase() == upper);
    return found >= 0 ? found : 0;
  }

  Future<void> _load() async {
    try {
      final list = await widget.core.call((api) => api.locations());
      final found = [
        for (final loc in list.locations)
          if (!isRecommendedPlace(loc.code) && loc.code.length == 2) loc,
      ];
      final freeSet = (widget.account != null && !widget.account!.isPro)
          ? widget.account!.freeAllowedCountryCodes(found)
          : null;
      found.sort((a, b) {
        if (freeSet != null && freeSet.isNotEmpty) {
          final aFree = freeSet.contains(a.code.trim().toUpperCase());
          final bFree = freeSet.contains(b.code.trim().toUpperCase());
          if (aFree != bFree) return aFree ? -1 : 1;
        }
        final da = a.answered ? a.pingMs : 1 << 30;
        final db = b.answered ? b.pingMs : 1 << 30;
        return da.compareTo(db);
      });
      if (!mounted) return;
      final l = AppLocalizations.of(context);
      final isFastestSelected = widget.place.flag.trim().toLowerCase() == 'fastest';
      final items = <({String code, String name, String targetCode})>[
        if (isFastestSelected)
          (code: 'FASTEST', name: l.modeFastest, targetCode: 'fastest')
        else
          (code: '', name: l.recommendedLocation, targetCode: ''),
        for (final c in found)
          (code: c.code, name: c.name, targetCode: c.code),
      ];
      var initial = () {
        final upper = widget.place.flag.trim().toUpperCase();
        if (upper.isEmpty || isRecommendedPlace(upper) || upper == 'FASTEST') {
          return 0;
        }
        final idx = items.indexWhere((e) => e.code.toUpperCase() == upper);
        return idx >= 0 ? idx : 0;
      }();
      if (freeSet != null &&
          freeSet.isNotEmpty &&
          !freeSet.contains(widget.place.flag.trim().toUpperCase())) {
        final target = freeSet.first;
        final idx = items.indexWhere((e) => e.code.toUpperCase() == target);
        if (idx >= 0) {
          initial = idx;
          unawaited(widget.core.setLocation(items[idx].targetCode));
        }
      }
      final base = 50000 - (50000 % items.length) + initial;
      setState(() {
        _items = items;
        _freeAllowed = freeSet;
        _currentReal = initial;
        _virtualPage = base;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pageController.hasClients) {
          _syncingFromParent = true;
          _pageController.jumpToPage(base);
          _syncingFromParent = false;
        }
      });
    } catch (_) {
      // No list yet: the large flag alone.
    }
  }

  void _onPageChanged(int index) {
    if (_syncingFromParent || _items.isEmpty) return;
    final real = index % _items.length;
    setState(() {
      _virtualPage = index;
      _currentReal = real;
    });
    final targetCode = _items[real].targetCode;
    final isLocked = _isItemLocked(_items[real].code);
    if (isLocked) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      final select = widget.onSelect;
      if (select != null) {
        unawaited(select(context, targetCode));
      } else {
        final pick = widget.onPick;
        if (pick != null) {
          unawaited(pick(context, targetCode));
        }
      }
    });
  }

  bool _isItemLocked(String code) {
    final acc = widget.account;
    if (acc == null || acc.isPro) return false;
    final upper = code.trim().toUpperCase();
    if (upper.isEmpty || upper == 'FASTEST') return true;
    final allowed = _freeAllowed;
    if (allowed == null) return false;
    return !allowed.contains(upper);
  }

  Widget _buildBadge(String code, double size, ThemeData theme, bool locked) {
    Widget inner;
    if (code.isEmpty || code == 'FASTEST') {
      final isFastest = code == 'FASTEST';
      final color = isFastest ? const Color(0xFF10B981) : widget.accent;
      inner = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color.withValues(alpha: 0.22),
              color.withValues(alpha: 0.08),
            ],
          ),
        ),
        child: Icon(
          isFastest ? Icons.bolt_rounded : Icons.auto_awesome_rounded,
          size: size * 0.52,
          color: color,
        ),
      );
    } else {
      inner = RoundFlag(code: code, size: size);
    }
    if (!locked) return inner;
    return Stack(
      alignment: Alignment.center,
      children: [
        ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0, 0, 0, 1, 0,
          ]),
          child: Opacity(opacity: 0.55, child: inner),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface.withValues(alpha: 0.92),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.lock_rounded,
              size: 11,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeItem = _items.isNotEmpty && _currentReal < _items.length
        ? _items[_currentReal]
        : null;
    final displayName = activeItem != null ? activeItem.name : widget.place.name;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_items.isEmpty)
          GestureDetector(
            onTap: widget.onTap,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: widget.accent.withValues(alpha: 0.75),
                  width: 2.5,
                ),
              ),
              child: _buildBadge(
                widget.place.flag,
                widget.big,
                theme,
                _isItemLocked(widget.place.flag),
              ),
            ),
          )
        else
          Directionality(
            textDirection: TextDirection.ltr,
            child: ShaderMask(
              shaderCallback: (rect) => const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.transparent,
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                ],
                stops: [0.0, 0.16, 0.84, 1.0],
              ).createShader(rect),
              blendMode: BlendMode.dstIn,
              child: SizedBox(
                height: widget.big + 16,
                width: 310,
                child: PageView.builder(
                  controller: _pageController,
                  physics: const BouncingScrollPhysics(),
                  itemCount: _virtualCount,
                  onPageChanged: _onPageChanged,
                  itemBuilder: (context, index) {
                    final item = _items[index % _items.length];
                    return AnimatedBuilder(
                      animation: _pageController,
                      builder: (context, child) {
                        double page = _virtualPage.toDouble();
                        if (_pageController.hasClients &&
                            _pageController.position.haveDimensions) {
                          page =
                              _pageController.page ?? _virtualPage.toDouble();
                        }
                        final dist = (index - page).abs().clamp(0.0, 2.0);
                        final scale = 1.0 - (dist * 0.24);
                        final opacity = (1.0 - dist * 0.28).clamp(0.45, 1.0);
                        final isCenter = dist < 0.35;

                        return Center(
                          child: GestureDetector(
                            onTap: () {
                              if (_isItemLocked(item.code)) {
                                showProUpgradeDialog(
                                  context,
                                  onGoToSettings: widget.onOpenSettings ?? () {},
                                );
                                return;
                              }
                              if (isCenter) {
                                widget.onTap?.call();
                              } else {
                                unawaited(
                                  _pageController.animateToPage(
                                    index,
                                    duration: const Duration(milliseconds: 240),
                                    curve: Curves.easeOutCubic,
                                  ),
                                );
                              }
                            },
                            child: Transform.scale(
                              scale: scale,
                              child: Opacity(
                                opacity: opacity,
                                child: Container(
                                  padding: EdgeInsets.all(isCenter ? 3.5 : 1),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: isCenter
                                        ? Border.all(
                                            color: widget.accent.withValues(
                                              alpha: 0.8,
                                            ),
                                            width: 2.5,
                                          )
                                        : null,
                                  ),
                                  child: _buildBadge(
                                    item.code,
                                    widget.big,
                                    theme,
                                    _isItemLocked(item.code),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: widget.onTap,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            child: Text(
              displayName,
              key: ValueKey<String>(displayName),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: widget.textColor,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
