import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/account_subscription.dart';
import '../core/connection_tools_controller.dart';
import '../l10n/app_localizations.dart';
import 'account_card.dart';
import 'format.dart';
import 'uicons.dart';
import 'widgets.dart';

/// Luminance-only matrix: a Pro-locked card is shown in black and white.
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

/// Connection Tools tab: manages Hotspot Sharing and Multi-Link through two
/// compact, luxury Liquid Glass cards matching Evolith's visual identity.
class ConnectionToolsPage extends StatefulWidget {
  const ConnectionToolsPage({
    super.key,
    required this.controller,
    required this.onGoHome,
    this.account,
    this.onOpenSettings,
  });

  final ConnectionToolsController controller;
  final VoidCallback onGoHome;
  final AccountSubscriptionController? account;
  final VoidCallback? onOpenSettings;

  @override
  State<ConnectionToolsPage> createState() => _ConnectionToolsPageState();
}

class _ConnectionToolsPageState extends State<ConnectionToolsPage> {
  String? _bannerText;
  NoticeTone _bannerTone = NoticeTone.info;

  @override
  void initState() {
    super.initState();
    widget.controller.startPolling();
  }

  @override
  void dispose() {
    widget.controller.stopPolling();
    super.dispose();
  }

  Future<void> _onToggleHotspot(bool value) async {
    final l = AppLocalizations.of(context);
    final res = await widget.controller.toggleHotspot(value);
    if (!mounted) return;
    switch (res.failure) {
      case HotspotToggleFailure.none:
        return;
      case HotspotToggleFailure.hotspotOff:
        await _showPrerequisiteDialog(
          icon: UIcons.hotspot,
          title: l.hotspotOffTitle,
          body: l.hotspotOffBody,
          primaryLabel: l.hotspotOffGuide,
          secondaryLabel: l.understood,
          onPrimary: () => unawaited(widget.controller.openHotspotSettings()),
        );
      case HotspotToggleFailure.vpnNotConnected:
        await _showPrerequisiteDialog(
          icon: UIcons.shield,
          title: l.vpnRequiredTitle,
          body: l.vpnRequiredBody,
          primaryLabel: l.goToHome,
          onPrimary: widget.onGoHome,
        );
      case HotspotToggleFailure.unsupportedPlatform:
      case HotspotToggleFailure.otherError:
        setState(() {
          _bannerText = res.error ?? l.toolsStatusError;
          _bannerTone = NoticeTone.error;
        });
    }
  }

  Future<void> _onToggleMultiLink(bool value) async {
    final l = AppLocalizations.of(context);
    final res = await widget.controller.toggleMultiLink(value);
    if (!mounted) return;
    switch (res.failure) {
      case MultiLinkToggleFailure.none:
        return;
      case MultiLinkToggleFailure.incompatibleElectron:
        await _showPrerequisiteDialog(
          icon: UIcons.gitMerge,
          title: l.multiLinkEvolithOnlyTitle,
          body: l.multiLinkEvolithOnlyBody,
          primaryLabel: l.goToHome,
          onPrimary: widget.onGoHome,
        );
      case MultiLinkToggleFailure.noSecondNetwork:
        await _showPrerequisiteDialog(
          icon: UIcons.network,
          title: l.multiLinkSecondNetTitle,
          body: l.multiLinkSecondNetBody,
          primaryLabel: l.understood,
          onPrimary: () {},
        );
      case MultiLinkToggleFailure.coreUnavailable:
      case MultiLinkToggleFailure.otherError:
        setState(() {
          _bannerText = res.error ?? l.toolsStatusError;
          _bannerTone = NoticeTone.error;
        });
    }
  }

  Future<void> _showPrerequisiteDialog({
    required String icon,
    required String title,
    required String body,
    required String primaryLabel,
    required VoidCallback onPrimary,
    String? secondaryLabel,
  }) {
    return showDialog<void>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final scheme = theme.colorScheme;
        final dark = theme.brightness == Brightness.dark;
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 340),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF171B26) : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: dark
                    ? Colors.white.withValues(alpha: 0.10)
                    : Colors.black.withValues(alpha: 0.08),
              ),
              boxShadow: [
                BoxShadow(
                  color: scheme.primary.withValues(alpha: dark ? 0.25 : 0.14),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: UIcon(icon, size: 17, color: scheme.primary),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  body,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    height: 1.45,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (secondaryLabel != null) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            secondaryLabel,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          onPrimary();
                        },
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          primaryLabel,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openHotspotSettings() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _HotspotSettingsPage(controller: widget.controller),
      ),
    );
  }

  void _openMultiLinkSettings() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _MultiLinkSettingsPage(controller: widget.controller),
      ),
    );
  }

  String _statusLabel(AppLocalizations l, ToolRuntimeStatus status) =>
      switch (status) {
        ToolRuntimeStatus.inactive => l.toolsStatusInactive,
        ToolRuntimeStatus.checking => l.toolsStatusChecking,
        ToolRuntimeStatus.preparing => l.toolsStatusPreparing,
        ToolRuntimeStatus.active => l.toolsStatusActive,
        ToolRuntimeStatus.running => l.toolsStatusRunning,
        ToolRuntimeStatus.error => l.toolsStatusError,
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final hs = widget.controller.hotspot;
        final ml = widget.controller.multiLink;
        return ListView(
          padding: pagePadding(context),
          children: [
            PageTitle(l.connectionToolsTitle),
            const SizedBox(height: 4),
            Text(
              l.connectionToolsSubtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (_bannerText != null) ...[
              const SizedBox(height: 12),
              SwipeableNoticeBanner(
                message: _bannerText!,
                tone: _bannerTone,
                onDismissed: () => setState(() => _bannerText = null),
              ),
            ],
            const SizedBox(height: 16),
            if (widget.controller.hotspotSupported) ...[
              _ToolFeatureCard(
                icon: UIcons.hotspot,
                title: l.hotspotSharingTitle,
                description: l.hotspotSharingDesc,
                statusLabel: _statusLabel(l, hs.status),
                status: hs.status,
                enabled: hs.running,
                busy: widget.controller.hotspotBusy,
                accentColor: const Color(0xFF10B981),
                moreLabel: l.moreSettings,
                summary: hs.running && hs.hotspotIp.isNotEmpty
                    ? _hotspotSummary(hs)
                    : null,
                onToggle: (v) => unawaited(_onToggleHotspot(v)),
                onMoreSettings: _openHotspotSettings,
              ),
              const SizedBox(height: 14),
            ],
            if (widget.account == null ||
                widget.account!.accessFor('nexanet') != ModeAccess.hidden) ...[
              () {
                final nexaAccess =
                    widget.account?.accessFor('nexanet') ?? ModeAccess.full;
                final locked =
                    (widget.account != null && !widget.account!.isPro) ||
                    nexaAccess == ModeAccess.view;
                void showLock() => showProUpgradeDialog(
                  context,
                  onGoToSettings: widget.onOpenSettings ?? () {},
                  customBody: nexaAccess == ModeAccess.view
                      ? l.modeViewOnlyNotice
                      : null,
                );
                return _ToolFeatureCard(
                  icon: UIcons.gitMerge,
                  title: l.multiLinkTitle,
                  description: l.multiLinkDesc,
                  statusLabel: _statusLabel(l, ml.status),
                  status: ml.status,
                  enabled: ml.enabled,
                  busy: widget.controller.multiLinkBusy,
                  locked: locked,
                  accentColor: scheme.primary,
                  moreLabel: l.moreSettings,
                  summary: ml.enabled && ml.links.isNotEmpty
                      ? _multiLinkSummary(ml)
                      : null,
                  extraWidget: ml.enabled && ml.links.isNotEmpty
                      ? _NexaNetFlowVisualizer(links: ml.links, compact: true)
                      : null,
                  onToggle: locked
                      ? (_) => showLock()
                      : (v) => unawaited(_onToggleMultiLink(v)),
                  onMoreSettings: locked ? showLock : _openMultiLinkSettings,
                );
              }(),
            ],
          ],
        );
      },
    );
  }

  String _hotspotSummary(HotspotRuntimeState hs) {
    final ports = [
      if (hs.socksPort > 0) 'SOCKS5:${hs.socksPort}',
      if (hs.httpPort > 0) 'HTTP:${hs.httpPort}',
    ].join(' • ');
    final rate = '↓ ${formatRate(hs.rxBps)}  ↑ ${formatRate(hs.txBps)}';
    final clients = hs.clients.isNotEmpty ? ' • ${hs.clients.length}' : '';
    return '${hs.hotspotIp} ($ports)$clients\n$rate';
  }

  String _multiLinkSummary(MultiLinkRuntimeState ml) {
    final rx = ml.links.fold<int>(0, (s, l) => s + l.speedRxBps);
    final tx = ml.links.fold<int>(0, (s, l) => s + l.speedTxBps);
    return '${ml.usableCount} links • ${ml.mode.toUpperCase()} • ↓ ${formatRate(rx)}  ↑ ${formatRate(tx)}';
  }
}

class _ToolFeatureCard extends StatelessWidget {
  const _ToolFeatureCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.statusLabel,
    required this.status,
    required this.enabled,
    required this.busy,
    required this.accentColor,
    required this.moreLabel,
    required this.onToggle,
    required this.onMoreSettings,
    this.summary,
    this.extraWidget,
    this.locked = false,
  });

  final String icon;
  final String title;
  final String description;
  final String statusLabel;
  final ToolRuntimeStatus status;
  final bool enabled;
  final bool busy;
  final bool locked;
  final Color accentColor;
  final String moreLabel;
  final ValueChanged<bool> onToggle;
  final VoidCallback onMoreSettings;
  final String? summary;
  final Widget? extraWidget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final cardBg = dark ? const Color(0xFF161923) : Colors.white;
    final border = dark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);
    final statusColor = switch (status) {
      ToolRuntimeStatus.running ||
      ToolRuntimeStatus.active => const Color(0xFF10B981),
      ToolRuntimeStatus.checking ||
      ToolRuntimeStatus.preparing => const Color(0xFFF59E0B),
      ToolRuntimeStatus.error => const Color(0xFFEF4444),
      ToolRuntimeStatus.inactive => scheme.onSurfaceVariant,
    };

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          width: enabled ? 1.3 : 1,
          color: enabled ? accentColor.withValues(alpha: 0.55) : border,
        ),
        boxShadow: [
          BoxShadow(
            color: enabled
                ? accentColor.withValues(alpha: dark ? 0.18 : 0.10)
                : Colors.black.withValues(alpha: dark ? 0.25 : 0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: dark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: UIcon(icon, size: 17, color: accentColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (locked) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.lock_rounded,
                            size: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          statusLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (busy)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                )
              else
                Switch.adaptive(
                  value: enabled,
                  activeTrackColor: accentColor,
                  onChanged: onToggle,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 12.5,
              height: 1.4,
              color: scheme.onSurfaceVariant,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (summary != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: dark ? 0.12 : 0.07),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                summary!,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 11.5,
                  color: scheme.onSurface,
                  height: 1.35,
                ),
              ),
            ),
          ],
          if (extraWidget != null) ...[
            const SizedBox(height: 10),
            extraWidget!,
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: onMoreSettings,
            style: FilledButton.styleFrom(
              backgroundColor: dark
                  ? scheme.primary.withValues(alpha: 0.85)
                  : const Color(0xFF3A5A8C),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              moreLabel,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    return locked
        ? Opacity(
            opacity: 0.6,
            child: ColorFiltered(colorFilter: _lockedGrey, child: card),
          )
        : card;
  }
}

class _HotspotSettingsPage extends StatefulWidget {
  const _HotspotSettingsPage({required this.controller});

  final ConnectionToolsController controller;

  @override
  State<_HotspotSettingsPage> createState() => _HotspotSettingsPageState();
}

class _HotspotSettingsPageState extends State<_HotspotSettingsPage> {
  late final TextEditingController _socksPort;
  late final TextEditingController _httpPort;
  late final TextEditingController _user;
  late final TextEditingController _pass;
  bool _showPassword = false;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _socksPort = TextEditingController(text: '${s.hotspotSocksPort}');
    _httpPort = TextEditingController(text: '${s.hotspotHttpPort}');
    _user = TextEditingController(text: s.hotspotUsername);
    _pass = TextEditingController(text: s.hotspotPassword);
  }

  @override
  void dispose() {
    _socksPort.dispose();
    _httpPort.dispose();
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  void _savePorts() {
    final sp = int.tryParse(_socksPort.text.trim());
    final hp = int.tryParse(_httpPort.text.trim());
    widget.controller.settings.update(
      hotspotSocksPort: sp != null && sp > 0 && sp <= 65535 ? sp : null,
      hotspotHttpPort: hp != null && hp > 0 && hp <= 65535 ? hp : null,
      hotspotUsername: _user.text.trim(),
      hotspotPassword: _pass.text,
    );
  }

  void _copyInfo(HotspotRuntimeState hs) {
    final l = AppLocalizations.of(context);
    final s = widget.controller.settings;
    final ip = hs.hotspotIp.isNotEmpty ? hs.hotspotIp : '192.168.43.1';
    final buf = StringBuffer('IP: $ip\n');
    if (s.hotspotSocksEnabled) buf.writeln('SOCKS5: ${s.hotspotSocksPort}');
    if (s.hotspotHttpEnabled) buf.writeln('HTTP: ${s.hotspotHttpPort}');
    if (s.hotspotAuthEnabled && s.hotspotUsername.isNotEmpty) {
      buf.writeln('User: ${s.hotspotUsername}');
    }
    Clipboard.setData(ClipboardData(text: buf.toString().trim()));
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l.hotspotCopied)));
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

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xFF141726), Color(0xFF0A0C12)]
              : const [Color(0xFFF1F4FA), Color(0xFFFFFFFF)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(l.hotspotSharingTitle)),
        body: ListenableBuilder(
          listenable: Listenable.merge([
            widget.controller,
            widget.controller.settings,
          ]),
          builder: (context, _) {
            final hs = widget.controller.hotspot;
            final s = widget.controller.settings;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                SwipeableNoticeBanner(
                  message: l.hotspotManualProxyNote,
                  tone: NoticeTone.info,
                ),
                const SizedBox(height: 14),
                _SectionCard(
                  title: l.hotspotProxySettings,
                  cardBg: cardBg,
                  border: border,
                  children: [
                    if (hs.hotspotIp.isNotEmpty)
                      ListTile(
                        dense: true,
                        title: Text(l.hotspotIpLabel),
                        trailing: Text(
                          hs.hotspotIp,
                          textDirection: TextDirection.ltr,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    SwitchListTile.adaptive(
                      dense: true,
                      title: Text(l.hotspotSocksPort),
                      value: s.hotspotSocksEnabled,
                      onChanged: (v) => s.update(hotspotSocksEnabled: v),
                    ),
                    if (s.hotspotSocksEnabled)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: TextField(
                          controller: _socksPort,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => _savePorts(),
                          decoration: InputDecoration(
                            labelText: l.hotspotSocksPort,
                            isDense: true,
                          ),
                        ),
                      ),
                    Divider(height: 1, color: border),
                    SwitchListTile.adaptive(
                      dense: true,
                      title: Text(l.hotspotHttpPort),
                      value: s.hotspotHttpEnabled,
                      onChanged: (v) => s.update(hotspotHttpEnabled: v),
                    ),
                    if (s.hotspotHttpEnabled)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: TextField(
                          controller: _httpPort,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => _savePorts(),
                          decoration: InputDecoration(
                            labelText: l.hotspotHttpPort,
                            isDense: true,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                _SectionCard(
                  title: l.hotspotSecuritySettings,
                  cardBg: cardBg,
                  border: border,
                  children: [
                    SwitchListTile.adaptive(
                      dense: true,
                      title: Text(l.hotspotAuthToggle),
                      value: s.hotspotAuthEnabled,
                      onChanged: (v) => s.update(hotspotAuthEnabled: v),
                    ),
                    if (s.hotspotAuthEnabled)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        child: Column(
                          children: [
                            TextField(
                              controller: _user,
                              onChanged: (_) => _savePorts(),
                              decoration: InputDecoration(
                                labelText: l.hotspotUsernameLabel,
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _pass,
                              obscureText: !_showPassword,
                              onChanged: (_) => _savePorts(),
                              decoration: InputDecoration(
                                labelText: l.hotspotPasswordLabel,
                                isDense: true,
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _showPassword
                                        ? Icons.visibility_off_rounded
                                        : Icons.visibility_rounded,
                                    size: 18,
                                  ),
                                  onPressed: () => setState(
                                    () => _showPassword = !_showPassword,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                OutlinedButton(
                                  onPressed: () {
                                    final creds = widget.controller
                                        .generateRandomCredentials();
                                    _user.text = creds.username;
                                    _pass.text = creds.password;
                                    _savePorts();
                                  },
                                  child: Text(l.hotspotRandomCreds),
                                ),
                                const Spacer(),
                                FilledButton.tonalIcon(
                                  onPressed: () => _copyInfo(hs),
                                  icon: UIcon(
                                    UIcons.copy,
                                    size: 15,
                                    color: scheme.primary,
                                  ),
                                  label: Text(l.hotspotCopyInfo),
                                ),
                              ],
                            ),
                          ],
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: FilledButton.tonalIcon(
                            onPressed: () => _copyInfo(hs),
                            icon: UIcon(
                              UIcons.copy,
                              size: 15,
                              color: scheme.primary,
                            ),
                            label: Text(l.hotspotCopyInfo),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                _SectionCard(
                  title: l.hotspotClients,
                  cardBg: cardBg,
                  border: border,
                  children: [
                    if (hs.clients.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          l.hotspotNoClients,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    else
                      for (final c in hs.clients)
                        ListTile(
                          dense: true,
                          title: Text(c.ip),
                          subtitle: Text(
                            '↓ ${formatBytes(c.rxBytes)} • ↑ ${formatBytes(c.txBytes)}',
                          ),
                          trailing: TextButton(
                            onPressed: () => unawaited(
                              widget.controller.blockHotspotClient(
                                c.ip,
                                !c.blocked,
                              ),
                            ),
                            child: Text(
                              c.blocked ? l.unblockLabel : l.blockLabel,
                            ),
                          ),
                        ),
                  ],
                ),
                const SizedBox(height: 14),
                _SectionCard(
                  title: l.hotspotBehavior,
                  cardBg: cardBg,
                  border: border,
                  children: [
                    SwitchListTile.adaptive(
                      dense: true,
                      title: Text(l.hotspotAutoStopVpn),
                      value: s.hotspotAutoStopVpn,
                      onChanged: (v) => s.update(hotspotAutoStopVpn: v),
                    ),
                    Divider(height: 1, color: border),
                    SwitchListTile.adaptive(
                      dense: true,
                      title: Text(l.hotspotAutoStopHotspot),
                      value: s.hotspotAutoStopHotspot,
                      onChanged: (v) => s.update(hotspotAutoStopHotspot: v),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MultiLinkSettingsPage extends StatelessWidget {
  const _MultiLinkSettingsPage({required this.controller});

  final ConnectionToolsController controller;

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

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xFF141726), Color(0xFF0A0C12)]
              : const [Color(0xFFF1F4FA), Color(0xFFFFFFFF)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(l.multiLinkTitle)),
        body: ListenableBuilder(
          listenable: Listenable.merge([controller, controller.settings]),
          builder: (context, _) {
            final ml = controller.multiLink;
            final s = controller.settings;
            final cap = controller.capabilities;
            final orderedLinks = List<MultiLinkInterfaceInfo>.from(ml.links);
            if (s.multiLinkPriorityOrder.isNotEmpty) {
              orderedLinks.sort((a, b) {
                final ia = s.multiLinkPriorityOrder.indexOf(a.id);
                final ib = s.multiLinkPriorityOrder.indexOf(b.id);
                if (ia >= 0 && ib >= 0) return ia.compareTo(ib);
                if (ia >= 0) return -1;
                if (ib >= 0) return 1;
                return 0;
              });
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                if (ml.links.isNotEmpty) ...[
                  _NexaNetFlowVisualizer(links: ml.links, compact: false),
                  const SizedBox(height: 12),
                ],
                _SectionCard(
                  title: l.multiLinkTitle,
                  cardBg: cardBg,
                  border: border,
                  children: [
                    SwitchListTile.adaptive(
                      dense: true,
                      title: Text(l.multiLinkTitle),
                      subtitle: Text(
                        ml.enabled
                            ? '${ml.usableCount} / ${ml.links.length} • ${ml.mode.toUpperCase()}'
                            : l.toolsStatusInactive,
                      ),
                      value: ml.enabled,
                      onChanged: controller.multiLinkBusy
                          ? null
                          : (v) async {
                              final res = await controller.toggleMultiLink(v);
                              if (!context.mounted) return;
                              if (res.failure ==
                                  MultiLinkToggleFailure.noSecondNetwork) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(l.multiLinkSecondNetBody),
                                  ),
                                );
                              } else if (res.failure ==
                                  MultiLinkToggleFailure.incompatibleElectron) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(l.multiLinkEvolithOnlyBody),
                                  ),
                                );
                              }
                            },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (Platform.isAndroid) ...[
                  _CapabilityCard(
                    capabilities: cap,
                    cardBg: cardBg,
                    border: border,
                  ),
                  const SizedBox(height: 14),
                ],
                SwipeableNoticeBanner(
                  message: l.multiLinkPerConnectionNote,
                  tone: NoticeTone.info,
                ),
                const SizedBox(height: 14),
                _SectionCard(
                  title: l.multiLinkNetworks,
                  cardBg: cardBg,
                  border: border,
                  children: [
                    if (orderedLinks.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          l.toolsStatusChecking,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    else
                      for (var i = 0; i < orderedLinks.length; i++) ...[
                        if (i > 0) Divider(height: 1, color: border),
                        _NetworkLinkTile(
                          link: orderedLinks[i],
                          excluded: s.multiLinkExcludedInterfaces.contains(
                            orderedLinks[i].id,
                          ),
                          showPriorityControls: s.multiLinkMode == 'priority',
                          canMoveUp: i > 0,
                          canMoveDown: i < orderedLinks.length - 1,
                          onMoveUp: () {
                            final ids = [for (final x in orderedLinks) x.id];
                            final tmp = ids[i - 1];
                            ids[i - 1] = ids[i];
                            ids[i] = tmp;
                            unawaited(
                              controller.applyMultiLinkSettings(
                                priorityOrder: ids,
                              ),
                            );
                          },
                          onMoveDown: () {
                            final ids = [for (final x in orderedLinks) x.id];
                            final tmp = ids[i + 1];
                            ids[i + 1] = ids[i];
                            ids[i] = tmp;
                            unawaited(
                              controller.applyMultiLinkSettings(
                                priorityOrder: ids,
                              ),
                            );
                          },
                          onToggle: (use) {
                            final next = List<String>.from(
                              s.multiLinkExcludedInterfaces,
                            );
                            if (use) {
                              next.remove(orderedLinks[i].id);
                            } else if (!next.contains(orderedLinks[i].id)) {
                              next.add(orderedLinks[i].id);
                            }
                            unawaited(
                              controller.applyMultiLinkSettings(
                                excludedIds: next,
                              ),
                            );
                          },
                        ),
                      ],
                  ],
                ),
                const SizedBox(height: 14),
                _SectionCard(
                  title: l.multiLinkMode,
                  cardBg: cardBg,
                  border: border,
                  children: [
                    for (final (key, title, hint) in [
                      ('smart', l.multiLinkModeSmart, l.multiLinkModeSmartHint),
                      (
                        'balanced',
                        l.multiLinkModeBalanced,
                        l.multiLinkModeBalancedHint,
                      ),
                      (
                        'priority',
                        l.multiLinkModePriority,
                        l.multiLinkModePriorityHint,
                      ),
                    ])
                      RadioListTile<String>(
                        dense: true,
                        value: key,
                        groupValue: s.multiLinkMode,
                        title: Text(title),
                        subtitle: Text(hint),
                        onChanged: (v) {
                          if (v != null) {
                            unawaited(
                              controller.applyMultiLinkSettings(mode: v),
                            );
                          }
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                _SectionCard(
                  title: l.multiLinkMobileData,
                  cardBg: cardBg,
                  border: border,
                  children: [
                    SwitchListTile.adaptive(
                      dense: true,
                      title: Text(l.multiLinkUseMobileData),
                      subtitle: Text(formatBytes(ml.mobileUsedBytes)),
                      value: s.multiLinkMobileDataEnabled,
                      onChanged: (v) => unawaited(
                        controller.applyMultiLinkSettings(mobileDataEnabled: v),
                      ),
                    ),
                    if (Platform.isAndroid) ...[
                      Divider(height: 1, color: border),
                      SwitchListTile.adaptive(
                        dense: true,
                        title: Text(l.multiLinkDualSimTitle),
                        subtitle: Text(l.multiLinkDualSimDesc),
                        value: s.multiLinkDualSimEnabled,
                        onChanged: (v) => unawaited(
                          controller.applyMultiLinkSettings(dualSimEnabled: v),
                        ),
                      ),
                    ],
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: DropdownButtonFormField<int>(
                        value:
                            const [
                              0,
                              500,
                              1024,
                              2048,
                              5120,
                            ].contains(s.multiLinkMobileLimitMb)
                            ? s.multiLinkMobileLimitMb
                            : 0,
                        decoration: InputDecoration(
                          labelText: l.multiLinkMobileLimit,
                          isDense: true,
                        ),
                        items: [
                          DropdownMenuItem(
                            value: 0,
                            child: Text(l.unlimitedLabel),
                          ),
                          const DropdownMenuItem(
                            value: 500,
                            child: Text('500 MB'),
                          ),
                          const DropdownMenuItem(
                            value: 1024,
                            child: Text('1 GB'),
                          ),
                          const DropdownMenuItem(
                            value: 2048,
                            child: Text('2 GB'),
                          ),
                          const DropdownMenuItem(
                            value: 5120,
                            child: Text('5 GB'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            unawaited(
                              controller.applyMultiLinkSettings(
                                mobileLimitMb: v,
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _SectionCard(
                  title: l.hotspotBehavior,
                  cardBg: cardBg,
                  border: border,
                  children: [
                    SwitchListTile.adaptive(
                      dense: true,
                      title: Text(l.multiLinkAutoFailoverTitle),
                      subtitle: Text(l.multiLinkAutoFailoverDesc),
                      value: s.multiLinkAutoFailover,
                      onChanged: (v) => unawaited(
                        controller.applyMultiLinkSettings(autoFailover: v),
                      ),
                    ),
                    Divider(height: 1, color: border),
                    SwitchListTile.adaptive(
                      dense: true,
                      title: Text(l.multiLinkAutoRecoveryTitle),
                      subtitle: Text(l.multiLinkAutoRecoveryDesc),
                      value: s.multiLinkAutoRecovery,
                      onChanged: (v) => unawaited(
                        controller.applyMultiLinkSettings(autoRecovery: v),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NetworkLinkTile extends StatelessWidget {
  const _NetworkLinkTile({
    required this.link,
    required this.excluded,
    required this.onToggle,
    this.showPriorityControls = false,
    this.canMoveUp = false,
    this.canMoveDown = false,
    this.onMoveUp,
    this.onMoveDown,
  });

  final MultiLinkInterfaceInfo link;
  final bool excluded;
  final ValueChanged<bool> onToggle;
  final bool showPriorityControls;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pct = link.sharePercent.clamp(0, 100);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              UIcon(
                link.type == 'wifi'
                    ? UIcons.hotspot
                    : link.type == 'cellular'
                    ? UIcons.activity
                    : UIcons.network,
                size: 17,
                color: link.healthy ? scheme.primary : const Color(0xFFF59E0B),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      link.name,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '↓ ${formatRate(link.speedRxBps)} • ↑ ${formatRate(link.speedTxBps)} • ${pct.toStringAsFixed(0)}%',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (showPriorityControls) ...[
                IconButton(
                  icon: const Icon(Icons.arrow_upward_rounded, size: 17),
                  visualDensity: VisualDensity.compact,
                  onPressed: canMoveUp ? onMoveUp : null,
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_downward_rounded, size: 17),
                  visualDensity: VisualDensity.compact,
                  onPressed: canMoveDown ? onMoveDown : null,
                ),
              ],
              Switch.adaptive(
                value: !excluded && link.enabled,
                onChanged: onToggle,
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct / 100.0,
              minHeight: 4,
              backgroundColor: scheme.primary.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.cardBg,
    required this.border,
    required this.children,
  });

  final String title;
  final Color cardBg;
  final Color border;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 6),
          child: Text(
            title,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _CapabilityCard extends StatelessWidget {
  const _CapabilityCard({
    required this.capabilities,
    required this.cardBg,
    required this.border,
  });

  final MultiLinkCapabilities capabilities;
  final Color cardBg;
  final Color border;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (
      badgeColor,
      modeTitle,
      modeDetail,
    ) = switch (capabilities.deviceMode) {
      'DUAL_SIM_DSDA' => (
        const Color(0xFF10B981),
        l.dualSimDsdaTitle,
        l.dualSimDsdaDesc,
      ),
      'DUAL_SIM_DSDS' => (
        const Color(0xFFF59E0B),
        l.dualSimDsdsTitle,
        l.dualSimDsdsDesc,
      ),
      _ => (
        scheme.primary,
        l.singleSimMultiPathTitle,
        l.singleSimMultiPathDesc,
      ),
    };

    return Container(
      padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    modeTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${capabilities.modemCount} modem • ${capabilities.simCount} SIM',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              modeDetail,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (capabilities.sims.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final sim in capabilities.sims)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'SIM ${sim.slot}${sim.carrier.isNotEmpty ? ' • ${sim.carrier}' : ''}${sim.isDefaultData ? ' (Data)' : ''}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
    );
  }
}

/// Animated multi-path packet flow visualizer for NexaNet Mergeing.
class _NexaNetFlowVisualizer extends StatefulWidget {
  const _NexaNetFlowVisualizer({required this.links, this.compact = false});

  final List<MultiLinkInterfaceInfo> links;
  final bool compact;

  @override
  State<_NexaNetFlowVisualizer> createState() => _NexaNetFlowVisualizerState();
}

class _NexaNetFlowVisualizerState extends State<_NexaNetFlowVisualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Color _colorForType(String type, ColorScheme scheme) => switch (type) {
    'wifi' => const Color(0xFF3B82F6),
    'cellular' => const Color(0xFF10B981),
    'ethernet' => const Color(0xFF8B5CF6),
    'usb' => const Color(0xFFF59E0B),
    _ => scheme.primary,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final active = widget.links.where((l) => l.connected && l.enabled).toList();
    final shown = active.isEmpty ? widget.links : active;
    final height = widget.compact ? 92.0 : 124.0;

    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: dark
            ? const Color(0xFF111420)
            : scheme.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: scheme.primary.withValues(alpha: dark ? 0.22 : 0.14),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: widget.compact ? 94 : 112,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final link in shown.take(3))
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: _colorForType(link.type, scheme),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          link.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: _anim,
              builder: (context, _) {
                return CustomPaint(
                  painter: _NexaNetFlowPainter(
                    progress: _anim.value,
                    links: shown.take(3).toList(),
                    colors: [
                      for (final l in shown.take(3))
                        _colorForType(l.type, scheme),
                    ],
                    hubColor: scheme.primary,
                  ),
                  child: const SizedBox.expand(),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: dark ? 0.22 : 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                UIcon(UIcons.gitMerge, size: 14, color: scheme.primary),
                const SizedBox(height: 2),
                Text(
                  'NexaNet',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: scheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NexaNetFlowPainter extends CustomPainter {
  _NexaNetFlowPainter({
    required this.progress,
    required this.links,
    required this.colors,
    required this.hubColor,
  });

  final double progress;
  final List<MultiLinkInterfaceInfo> links;
  final List<Color> colors;
  final Color hubColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (links.isEmpty) return;
    final count = links.length;
    final end = Offset(size.width - 4, size.height / 2);

    for (var i = 0; i < count; i++) {
      final y = count == 1
          ? size.height / 2
          : (size.height * (i + 0.5)) / count;
      final start = Offset(4, y);
      final ctrl = Offset(size.width * 0.52, y);
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);

      final link = links[i];
      final color = colors[i];
      final activeBytes = link.speedRxBps + link.speedTxBps;
      final hasTraffic = activeBytes > 0;

      final linePaint = Paint()
        ..color = color.withValues(alpha: hasTraffic ? 0.55 : 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = hasTraffic ? 2.4 : 1.5;
      canvas.drawPath(path, linePaint);

      // Animate 2 glowing packets along each Bezier pipe.
      final packetCount = hasTraffic ? 3 : 1;
      for (var p = 0; p < packetCount; p++) {
        final t = (progress + p / packetCount + i * 0.17) % 1.0;
        final omt = 1.0 - t;
        final px =
            omt * omt * start.dx + 2 * omt * t * ctrl.dx + t * t * end.dx;
        final py =
            omt * omt * start.dy + 2 * omt * t * ctrl.dy + t * t * end.dy;

        final glowPaint = Paint()
          ..color = color.withValues(alpha: hasTraffic ? 0.38 : 0.18);
        canvas.drawCircle(Offset(px, py), hasTraffic ? 5.2 : 3.5, glowPaint);

        final dotPaint = Paint()..color = color;
        canvas.drawCircle(Offset(px, py), hasTraffic ? 2.8 : 2.0, dotPaint);
      }
    }

    final hubPaint = Paint()..color = hubColor;
    canvas.drawCircle(end, 4.0, hubPaint);
  }

  @override
  bool shouldRepaint(covariant _NexaNetFlowPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.links != links;
}
