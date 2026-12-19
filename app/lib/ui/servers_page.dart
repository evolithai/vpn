import 'dart:async';

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../app_settings.dart';
import '../core/account_subscription.dart';
import '../core/core_api.dart';
import '../core/core_controller.dart';
import '../core/models.dart';
import '../l10n/app_localizations.dart';
import 'account_card.dart';
import 'glass.dart';
import 'uicons.dart';
import 'widgets.dart';

/// Compact, Liquid Glass server selector with instant search, auto-mode tiles,
/// and latency-sorted country cards.
class ServersPage extends StatefulWidget {
  const ServersPage({
    super.key,
    required this.core,
    required this.settings,
    this.account,
    this.onOpenSettings,
  });

  final CoreController core;
  final AppSettings settings;
  final AccountSubscriptionController? account;
  final VoidCallback? onOpenSettings;

  @override
  State<ServersPage> createState() => _ServersPageState();
}

const _pingStale = Duration(minutes: 10);

/// Luminance-only matrix: a locked card is shown in black and white.
const _lockedGrey = ColorFilter.matrix(<double>[
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
]);

Widget _lockedLook({required bool locked, required Widget child}) => locked
    ? Opacity(
        opacity: 0.58,
        child: ColorFiltered(colorFilter: _lockedGrey, child: child),
      )
    : child;

class _ServersPageState extends State<ServersPage> {
  List<Location>? _locations;
  DateTime? _pingedAt;
  String _country = '';
  bool _testing = false;
  String? _busy;
  String? _summary;

  CoreController get _core => widget.core;
  bool get _noAccounts => _core.status?.totalAccounts == 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await _core.call((api) => api.locations());
      final config = await _core.settings();
      if (!mounted) return;
      setState(() {
        _locations = list.locations;
        _pingedAt = list.pingedAt;
        if (config['proxy'] case {'country': final String country}) {
          _country = country;
        }
      });
      final at = _pingedAt;
      if (!_noAccounts &&
          (at == null || DateTime.now().difference(at) > _pingStale)) {
        unawaited(_test());
      }
    } on CoreApiException catch (e) {
      if (mounted) showError(context, e.message);
    } on CoreUnavailable {
      // Handled by shell banner.
    }
  }

  Future<void> _choose(String country) async {
    if (_busy != null || _country.toLowerCase() == country.toLowerCase()) {
      return;
    }
    setState(() => _busy = country);
    final ok = await runShowingErrors(
      context,
      () => _core.setLocation(country),
    );
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (ok) _country = country;
    });
  }

  Future<void> _test() async {
    final l = AppLocalizations.of(context);
    final codes = [
      for (final loc in _locations ?? const <Location>[]) loc.code,
    ];
    setState(() {
      _testing = true;
      _summary = null;
    });
    try {
      final result = await _core.call((api) => api.pingLocations(codes));
      final tested = {for (final loc in result.locations) loc.code: loc};
      if (!mounted) return;
      setState(() {
        _locations = [
          for (final loc in _locations ?? const <Location>[])
            tested[loc.code] ?? loc,
        ];
        _pingedAt = result.pingedAt ?? DateTime.now();
        final answered = result.locations.where((loc) => loc.answered).length;
        _summary = l.delaySummary(answered, result.locations.length);
      });
    } on CoreApiException {
      if (mounted) showError(context, l.delayTestFailed);
    } on CoreUnavailable catch (e) {
      if (mounted) showError(context, describeProblem(l, e));
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  List<Location> _countries(AppLocalizations l, {Set<String>? freeAllowed}) {
    final lang = l.localeName;
    final list = [
      for (final loc in _locations ?? const <Location>[])
        if (!isRecommendedPlace(loc.code)) loc,
    ];
    list.sort((a, b) {
      if (freeAllowed != null && freeAllowed.isNotEmpty) {
        final aFree = freeAllowed.contains(a.code.trim().toUpperCase());
        final bFree = freeAllowed.contains(b.code.trim().toUpperCase());
        if (aFree != bFree) return aFree ? -1 : 1;
      }
      final ap = a.answered ? a.pingMs : 1 << 30;
      final bp = b.answered ? b.pingMs : 1 << 30;
      if (ap != bp) return ap.compareTo(bp);
      return nameSortKey(
        lang,
        locationName(l, a.code, a.name),
      ).compareTo(nameSortKey(lang, locationName(l, b.code, b.name)));
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final freeAllowed = (widget.account != null && !widget.account!.isPro)
        ? widget.account!.freeAllowedCountryCodes(_locations ?? const [])
        : null;
    final freeLocked = freeAllowed != null;
    final countries = _countries(l, freeAllowed: freeAllowed);

    return ListView(
      padding: pagePadding(context),
      children: [
        Row(
          children: [
            Expanded(child: PageTitle(l.navServers)),
            if (!_noAccounts)
              GlassButton.custom(
                useOwnLayer: true,
                height: 32,
                shape: const LiquidRoundedSuperellipse(borderRadius: 999),
                settings: EvolithGlass.pillSettings(dark: dark),
                enabled: !_testing && _locations != null,
                onTap: _test,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_testing)
                        const SizedBox.square(
                          dimension: 13,
                          child: CircularProgressIndicator(strokeWidth: 1.8),
                        )
                      else
                        UIcon(UIcons.refresh, size: 14, color: scheme.primary),
                      const SizedBox(width: 6),
                      Text(
                        _testing ? l.testingDelay : l.testDelay,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (_summary != null) ...[
          const SizedBox(height: 6),
          Text(
            _summary!,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 12),
        // Auto-selection cards side by side with equal height.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _AutoModeCard(
                  title: l.modeRecommended,
                  subtitle: l.modeRecommendedHint,
                  svg: UIcons.sparkles,
                  selected:
                      !freeLocked &&
                      (_country.isEmpty || isRecommendedPlace(_country)),
                  busy: _busy == '',
                  locked: freeLocked,
                  accent: const Color(0xFF8D23DF),
                  dark: dark,
                  onTap: freeLocked
                      ? () => showProUpgradeDialog(
                          context,
                          onGoToSettings: widget.onOpenSettings ?? () {},
                        )
                      : () => _choose(''),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _AutoModeCard(
                  title: l.modeFastest,
                  subtitle: l.modeFastestHint,
                  svg: UIcons.zap,
                  selected: !freeLocked && _country.toLowerCase() == 'fastest',
                  busy: _busy == 'fastest',
                  locked: freeLocked,
                  accent: const Color(0xFF10B981),
                  dark: dark,
                  onTap: freeLocked
                      ? () => showProUpgradeDialog(
                          context,
                          onGoToSettings: widget.onOpenSettings ?? () {},
                        )
                      : () => _choose('fastest'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_locations == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (countries.isEmpty)
          Panel(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: Text(
                l.noServers,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, box) {
              final twoCols = box.maxWidth >= 460;
              if (!twoCols) {
                return Column(
                  children: [
                    for (var i = 0; i < countries.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _CountryCard(
                        loc: countries[i],
                        name: locationName(
                          l,
                          countries[i].code,
                          countries[i].name,
                        ),
                        selected:
                            _country.toLowerCase() ==
                            countries[i].code.toLowerCase(),
                        busy:
                            _busy?.toLowerCase() ==
                            countries[i].code.toLowerCase(),
                        locked:
                            freeAllowed != null &&
                            !freeAllowed.contains(
                              countries[i].code.toUpperCase(),
                            ),
                        dark: dark,
                        onTap:
                            (freeAllowed != null &&
                                !freeAllowed.contains(
                                  countries[i].code.toUpperCase(),
                                ))
                            ? () => showProUpgradeDialog(
                                context,
                                onGoToSettings: widget.onOpenSettings ?? () {},
                              )
                            : () => _choose(countries[i].code),
                      ),
                    ],
                  ],
                );
              }
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final loc in countries)
                    SizedBox(
                      width: (box.maxWidth - 8) / 2,
                      child: _CountryCard(
                        loc: loc,
                        name: locationName(l, loc.code, loc.name),
                        selected:
                            _country.toLowerCase() == loc.code.toLowerCase(),
                        busy: _busy?.toLowerCase() == loc.code.toLowerCase(),
                        locked:
                            freeAllowed != null &&
                            !freeAllowed.contains(loc.code.toUpperCase()),
                        dark: dark,
                        onTap:
                            (freeAllowed != null &&
                                !freeAllowed.contains(loc.code.toUpperCase()))
                            ? () => showProUpgradeDialog(
                                context,
                                onGoToSettings: widget.onOpenSettings ?? () {},
                              )
                            : () => _choose(loc.code),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _AutoModeCard extends StatelessWidget {
  const _AutoModeCard({
    required this.title,
    required this.subtitle,
    required this.svg,
    required this.selected,
    required this.busy,
    this.locked = false,
    required this.accent,
    required this.dark,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String svg;
  final bool selected;
  final bool busy;
  final bool locked;
  final Color accent;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return _lockedLook(
      locked: locked,
      child: GlassContainer.card(
        useOwnLayer: true,
        margin: EdgeInsets.zero,
        padding: EdgeInsets.zero,
        shape: const LiquidRoundedSuperellipse(borderRadius: 16),
        settings: EvolithGlass.cardSettings(dark: dark),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected
                      ? accent.withValues(alpha: 0.78)
                      : (dark
                            ? const Color(0xFF232836)
                            : Colors.black.withValues(alpha: 0.05)),
                  width: selected ? 1.5 : 1.0,
                ),
                color: selected ? accent.withValues(alpha: 0.10) : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: UIcon(svg, size: 15, color: accent),
                      ),
                      const Spacer(),
                      if (locked)
                        Icon(
                          Icons.lock_rounded,
                          size: 13,
                          color: scheme.onSurfaceVariant,
                        )
                      else if (busy)
                        const SizedBox.square(
                          dimension: 14,
                          child: CircularProgressIndicator(strokeWidth: 1.8),
                        )
                      else if (selected)
                        UIcon(UIcons.check, size: 16, color: accent),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11,
                      height: 1.25,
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

class _CountryCard extends StatelessWidget {
  const _CountryCard({
    required this.loc,
    required this.name,
    required this.selected,
    required this.busy,
    this.locked = false,
    required this.dark,
    required this.onTap,
  });

  final Location loc;
  final String name;
  final bool selected;
  final bool busy;
  final bool locked;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    const emerald = Color(0xFF10B981);

    return _lockedLook(
      locked: locked,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          color: selected
              ? emerald.withValues(alpha: dark ? 0.14 : 0.09)
              : (dark
                    ? const Color(0xFF151822)
                    : Colors.white.withValues(alpha: 0.86)),
          border: Border.all(
            color: selected
                ? emerald.withValues(alpha: 0.78)
                : (dark
                      ? const Color(0xFF232836)
                      : Colors.black.withValues(alpha: 0.05)),
            width: selected ? 1.5 : 1.0,
          ),
          boxShadow: dark
              ? null
              : [
                  BoxShadow(
                    color: const Color(0xFF1F2430).withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(15),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  CountryFlag(code: loc.code, width: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (loc.answered)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: delayColor(loc.pingMs).withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l.milliseconds(loc.pingMs),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: delayColor(loc.pingMs),
                          fontWeight: FontWeight.w700,
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                  if (locked) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.lock_rounded,
                      size: 14,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ] else if (busy) ...[
                    const SizedBox(width: 6),
                    const SizedBox.square(
                      dimension: 14,
                      child: CircularProgressIndicator(strokeWidth: 1.8),
                    ),
                  ] else if (selected) ...[
                    const SizedBox(width: 6),
                    UIcon(UIcons.check, size: 15, color: emerald),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
