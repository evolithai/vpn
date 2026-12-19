import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../app_settings.dart';
import '../core/android_core.dart';
import '../core/core_controller.dart';
import '../electron/models/app_models.dart';
import '../electron/state/app_controller.dart';
import '../l10n/app_localizations.dart';
import 'uicons.dart';
import 'widgets.dart';

/// Unified Split Tunneling page for both Evolith and Electron modes.
/// Allows bypassing selected installed apps (Android) and website domains
/// from the VPN tunnel across both engines.
class SplitTunnelingPage extends StatefulWidget {
  const SplitTunnelingPage({
    super.key,
    required this.core,
    required this.electron,
    required this.settings,
  });

  final CoreController core;
  final AppController electron;
  final AppSettings settings;

  @override
  State<SplitTunnelingPage> createState() => _SplitTunnelingPageState();
}

class _SplitTunnelingPageState extends State<SplitTunnelingPage> {
  int _tab = Platform.isAndroid ? 0 : 1;
  bool _loadingApps = Platform.isAndroid;
  List<InstalledApp> _apps = const [];
  Set<String> _bypassedApps = <String>{};
  AppRouting? _androidRouting;
  String _search = '';

  final _domainController = TextEditingController();
  final Map<String, Future<Uint8List?>> _iconFutures =
      <String, Future<Uint8List?>>{};
  List<String> _domains = <String>[];
  String? _bannerMessage;
  NoticeTone _bannerTone = NoticeTone.info;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadDomains());
    if (Platform.isAndroid) {
      unawaited(_loadApps());
    }
  }

  @override
  void dispose() {
    _domainController.dispose();
    super.dispose();
  }

  Future<void> _loadDomains() async {
    final set = <String>{};
    try {
      if (widget.core.status != null) {
        final cfg = await widget.core.call((api) => api.settings());
        final routing = cfg['routing'];
        if (routing is Map) {
          final direct = routing['direct'];
          if (direct is List) {
            for (final item in direct) {
              final s = '$item'.trim();
              if (s.isNotEmpty) set.add(s);
            }
          }
        }
      }
    } on Object {
      // Core may be stopped when in Electron mode.
    }
    if (widget.electron.initialized) {
      for (final d in widget.electron.activeProfile.bypassDomains) {
        final s = d.trim();
        if (s.isNotEmpty) set.add(s);
      }
    }
    if (mounted) {
      setState(() => _domains = set.toList()..sort());
    }
  }

  Future<void> _loadApps() async {
    try {
      final apps = await AndroidCore.installedApps();
      final routing = await AndroidCore.appRouting();
      final combined = <String>{...routing.bypass};
      if (widget.electron.initialized && widget.electron.perAppProxy.enabled) {
        combined.addAll(widget.electron.perAppProxy.packageNames);
      }
      if (!mounted) return;
      setState(() {
        _apps = apps;
        _androidRouting = routing;
        _bypassedApps = combined;
        _loadingApps = false;
      });
    } on Object {
      if (mounted) setState(() => _loadingApps = false);
    }
  }

  Future<void> _toggleApp(String packageName, bool bypass) async {
    final next = Set<String>.from(_bypassedApps);
    if (bypass) {
      next.add(packageName);
    } else {
      next.remove(packageName);
    }
    setState(() {
      _bypassedApps = next;
      _saving = true;
    });
    try {
      if (_androidRouting != null) {
        final updated = AppRouting(
          onlyChosen: false,
          bypass: next,
          only: _androidRouting!.only,
          suggested: _androidRouting!.suggested,
          declined: _androidRouting!.declined,
        );
        await AndroidCore.setAppRouting(updated, apply: true);
        _androidRouting = updated;
      }
      if (widget.electron.initialized) {
        await widget.electron.setPerAppProxy(
          PerAppProxySettings(
            enabled: next.isNotEmpty,
            packageNames: next.toList(growable: false),
          ),
        );
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _bannerMessage = '$e';
          _bannerTone = NoticeTone.error;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveDomains(List<String> nextDomains) async {
    setState(() {
      _domains = nextDomains;
      _saving = true;
    });
    try {
      if (widget.core.status != null) {
        await widget.core.call(
          (api) => api.saveSettings({
            'routing': {'direct': nextDomains},
          }),
        );
      }
      if (widget.electron.initialized) {
        final profile = widget.electron.activeProfile;
        await widget.electron.saveNetwork(
          profile.copyWith(bypassDomains: nextDomains),
          changedFields: const ['bypass_domains'],
        );
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _bannerMessage = '$e';
          _bannerTone = NoticeTone.error;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _addDomain() {
    var raw = _domainController.text.trim().toLowerCase();
    raw = raw.replaceFirst(RegExp(r'^https?://'), '').split('/').first.trim();
    if (raw.isEmpty || !raw.contains('.')) return;
    if (_domains.contains(raw)) {
      _domainController.clear();
      return;
    }
    _domainController.clear();
    final next = [..._domains, raw]..sort();
    unawaited(_saveDomains(next));
  }

  void _removeDomain(String domain) {
    final next = _domains.where((d) => d != domain).toList(growable: false);
    unawaited(_saveDomains(next));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final cardBg = dark ? const Color(0xFF161923) : Colors.white;
    final border = dark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);

    return SafeArea(
      top: false,
      bottom: false,
      child: Column(
        children: [
          if (_bannerMessage != null)
            SwipeableNoticeBanner(
              margin: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              message: _bannerMessage!,
              tone: _bannerTone,
              onDismissed: () => setState(() => _bannerMessage = null),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l.splitTunnelingHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (Platform.isAndroid) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: dark
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.black.withValues(alpha: 0.045),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: border),
                    ),
                    child: Row(
                      children: [
                        for (final (idx, label, icon) in [
                          (0, l.splitAppsTab, UIcons.layers),
                          (1, l.splitWebsitesTab, UIcons.globe),
                        ])
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _tab = idx),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOutCubic,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  color: _tab == idx
                                      ? scheme.primary
                                      : Colors.transparent,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    UIcon(
                                      icon,
                                      size: 14,
                                      color: _tab == idx
                                          ? Colors.white
                                          : scheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      label,
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: _tab == idx
                                                ? Colors.white
                                                : scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: _tab == 0 && Platform.isAndroid
                ? _buildAppsTab(l, theme, scheme, cardBg, border)
                : _buildWebsitesTab(l, theme, scheme, cardBg, border),
          ),
        ],
      ),
    );
  }

  Widget _buildAppsTab(
    AppLocalizations l,
    ThemeData theme,
    ColorScheme scheme,
    Color cardBg,
    Color border,
  ) {
    if (_loadingApps) {
      return const Center(child: CircularProgressIndicator());
    }
    final q = _search.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _apps
        : _apps
              .where(
                (a) =>
                    a.label.toLowerCase().contains(q) ||
                    a.package.toLowerCase().contains(q),
              )
              .toList(growable: false);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: TextField(
            onChanged: (v) => setState(() => _search = v),
            decoration: InputDecoration(
              hintText: l.search,
              prefixIcon: Padding(
                padding: const EdgeInsets.all(12),
                child: UIcon(
                  UIcons.search,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: border),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              28 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: filtered.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final app = filtered[index];
              final checked = _bypassedApps.contains(app.package);
              final iconFuture = _iconFutures.putIfAbsent(
                app.package,
                () => AndroidCore.appIcon(app.package),
              );
              return Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: checked
                        ? scheme.primary.withValues(alpha: 0.45)
                        : border,
                  ),
                ),
                child: SwitchListTile.adaptive(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  secondary: _AppIconBadge(
                    future: iconFuture,
                    borderColor: border,
                    fallbackColor: scheme.primary,
                  ),
                  title: Text(
                    app.label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    app.package,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  value: checked,
                  onChanged: _saving
                      ? null
                      : (v) => unawaited(_toggleApp(app.package, v)),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildWebsitesTab(
    AppLocalizations l,
    ThemeData theme,
    ColorScheme scheme,
    Color cardBg,
    Color border,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _domainController,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addDomain(),
                decoration: InputDecoration(
                  hintText: l.addWebsiteHint,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: border),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: _saving ? null : _addDomain,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l.addWebsite),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_domains.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
            child: Text(
              l.noWebsitesBypassed,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < _domains.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: border),
                  ListTile(
                    dense: true,
                    leading: UIcon(
                      UIcons.globe,
                      size: 16,
                      color: scheme.primary,
                    ),
                    title: Text(
                      _domains[i],
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: IconButton(
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      onPressed: _saving
                          ? null
                          : () => _removeDomain(_domains[i]),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _AppIconBadge extends StatelessWidget {
  const _AppIconBadge({
    required this.future,
    required this.borderColor,
    required this.fallbackColor,
  });

  final Future<Uint8List?> future;
  final Color borderColor;
  final Color fallbackColor;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: future,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes != null && bytes.isNotEmpty) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(
              bytes,
              width: 36,
              height: 36,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          );
        }
        return Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: fallbackColor.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor),
          ),
          alignment: Alignment.center,
          child: UIcon(UIcons.layers, size: 16, color: fallbackColor),
        );
      },
    );
  }
}
