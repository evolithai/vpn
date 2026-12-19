import 'dart:io';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../app_settings.dart';
import '../core/android_core.dart';
import '../core/account_subscription.dart';
import '../core/connection_tools_controller.dart';
import '../core/core_controller.dart';
import '../core/updates.dart';
import '../core/models.dart';
import '../core/ports.dart';
import '../electron/models/app_models.dart';
import '../electron/state/app_controller.dart';
import '../l10n/app_localizations.dart';
import '../platform.dart';
import 'account_card.dart';
import 'browser_signin.dart';
import 'connection_mode.dart';
import 'format.dart';
import 'glass.dart';
import 'home_extras.dart';
import 'mode_pages.dart';
import 'port_dialog.dart';
import 'uicons.dart';
import 'widgets.dart';

/// The home page: the switch, the state, where the traffic goes, and the
/// data used; the phone's (_PhoneHome) and the computer's (_DesktopHome)
/// share the look, not the logic. Developer mode adds the details.
class OverviewPage extends StatelessWidget {
  const OverviewPage({
    super.key,
    required this.core,
    required this.settings,
    this.electron,
    this.onOpenServers,
    this.onOpenAccounts,
    this.onOpenConnection,
    this.onOpenAbout,
    this.onOpenUpstreamProxy,
    this.tools,
    this.account,
    this.onOpenMultiLinkSettings,
    this.onOpenSettings,
    this.phone = false,
  });

  final CoreController core;
  final AppSettings settings;
  final AppController? electron;
  final ConnectionToolsController? tools;
  final AccountSubscriptionController? account;
  final VoidCallback? onOpenMultiLinkSettings;
  final VoidCallback? onOpenSettings;

  /// The phone layout: a colored hero and the data left (_PhoneHome).
  final bool phone;

  /// Opens the server list and the accounts from the home page's cards (a
  /// page on the phone, a tab on the computer).
  final VoidCallback? onOpenServers;
  final VoidCallback? onOpenAccounts;

  /// Opens the connection settings, when Mozilla's servers are blocked.
  final VoidCallback? onOpenConnection;
  final VoidCallback? onOpenUpstreamProxy;

  /// Opens the About page (the computer's home has a button for it: the side
  /// menu has no entry).
  final VoidCallback? onOpenAbout;

  @override
  Widget build(BuildContext context) {
    // The Electron engine's home does not need the Evolith core; a core that
    // is not running (Android in Electron mode) must not keep the page from
    // building. Its values are only read by the Evolith branch below.
    final status = core.status ?? CoreStatus.empty();
    final showIp = settings.showPublicIp;
    if (phone) {
      return _PhoneHome(
        core: core,
        status: status,
        showIp: showIp,
        settings: settings,
        electron: electron,
        onOpenServers: onOpenServers,
        onOpenAccounts: onOpenAccounts,
        onOpenConnection: onOpenConnection,
        onOpenUpstreamProxy: onOpenUpstreamProxy,
        tools: tools,
        account: account,
        onOpenMultiLinkSettings: onOpenMultiLinkSettings,
        onOpenSettings: onOpenSettings,
      );
    }
    return _DesktopHome(
      core: core,
      status: status,
      showIp: showIp,
      settings: settings,
      onOpenServers: onOpenServers,
      onOpenAccounts: onOpenAccounts,
      onOpenConnection: onOpenConnection,
      onOpenAbout: onOpenAbout,
      onOpenUpstreamProxy: onOpenUpstreamProxy,
    );
  }
}

/// Opens the connection settings under "Mozilla's servers are blocked":
/// HTTP/2, HTTP/3, or HTTP/1.1, one of which a network may let through.
class _ConnectionSettingsButton extends StatelessWidget {
  const _ConnectionSettingsButton({required this.onPressed, this.label});

  final VoidCallback onPressed;

  /// The button's text; "Connection settings" without it.
  final String? label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Center(
      child: TextButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.tune_rounded, size: 18),
        label: Text(label ?? AppLocalizations.of(context).connectionSettings),
      ),
    ),
  );
}

/// Under "This location isn't available for your account": switches to
/// Mozilla's recommended location (an empty `proxy.country`).
class _RecommendedLocationButton extends StatelessWidget {
  const _RecommendedLocationButton({required this.core});

  final CoreController core;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Center(
      child: TextButton.icon(
        onPressed: () => runShowingErrors(context, () => core.setLocation('')),
        icon: const Icon(Icons.public_rounded, size: 18),
        label: Text(AppLocalizations.of(context).useRecommendedLocation),
      ),
    ),
  );
}

/// An amber box when another program (another VPN or proxy) replaced the
/// system proxy the core set, so applications no longer use the VPN; the
/// button takes it back. The core never does that by itself.
class _SystemProxyTakenNote extends StatelessWidget {
  const _SystemProxyTakenNote({required this.core, required this.by});

  final CoreController core;

  /// What the system proxy points at now; empty when it was turned off.
  final String by;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ProblemBox(
            text: by.isEmpty
                ? l.systemProxyTakenOff
                : l.systemProxyTakenBy(ltr(by)),
            color: StatusColors.busy,
            icon: Icons.warning_amber_rounded,
          ),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () =>
                runShowingErrors(context, () => core.setSystemProxy('set')),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(l.setSystemProxyAgain),
          ),
        ],
      ),
    );
  }
}

/// An amber box when the public IP is in another country than the chosen
/// one: a hint, not an error; the connection works.
class _ExitMismatchNote extends StatelessWidget {
  const _ExitMismatchNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: _ProblemBox(
      text: text,
      color: StatusColors.busy,
      icon: Icons.warning_amber_rounded,
    ),
  );
}

/// The widest a [_ProblemBox] grows.
const _problemBoxWidth = 460.0;

/// A home-page problem in a tinted box, so it stands out from the ordinary
/// hints: red for an error, amber for a warning. The text is darkened (or,
/// at night, lightened) toward the page's text for contrast on the tint.
class _ProblemBox extends StatelessWidget {
  const _ProblemBox({
    required this.text,
    required this.color,
    required this.icon,
    this.tooltip = '',
  });

  final String text;
  final Color color;
  final IconData icon;

  /// The core's own words, on hover or a long press.
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = Color.lerp(color, dark ? Colors.white : Colors.black, 0.25)!;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _problemBoxWidth),
        child: Tooltip(
          message: tooltip,
          child: GlassContainer(
            useOwnLayer: true,
            padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 14, 9),
            shape: const LiquidRoundedSuperellipse(borderRadius: 14),
            settings: EvolithGlass.pillSettings(
              dark: dark,
              tint: color.withValues(alpha: dark ? 0.22 : 0.14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    text,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: ink, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The accounts page, from the power button without an account; the
/// sign-in form when no page is given.
void _openAccounts(
  BuildContext context,
  CoreController core,
  AppSettings settings,
  VoidCallback? onOpenAccounts,
) {
  if (onOpenAccounts != null) {
    onOpenAccounts();
  } else {
    startAddAccount(context, core, settings);
  }
}

/// The core handles the initial connection while an explicit attempt is pending.
void _testAfterPowerOn(CoreController core) {
  final status = core.status;
  if (status != null && status.proxyOn && !status.connectPending) {
    unawaited(core.runTest().catchError((_) {}));
  }
}

/// The computer's home: the phone's look with the computer's logic. The
/// button turns the proxy on or off (off closes its port and gives Windows
/// its own proxy setting back); the mode chooses who uses it: Proxy, apps
/// set up by hand, or System proxy, Windows too. Switching modes never
/// disconnects. "Connecting" in orange until a test confirms the
/// connection. Where the traffic goes and the data used are in cards; the
/// email is on the accounts page.
class _DesktopHome extends StatelessWidget {
  const _DesktopHome({
    required this.core,
    required this.status,
    required this.showIp,
    required this.settings,
    this.onOpenServers,
    this.onOpenAccounts,
    this.onOpenConnection,
    this.onOpenAbout,
    this.onOpenUpstreamProxy,
  });

  final CoreController core;
  final CoreStatus status;

  /// Settings, Show the public IP.
  final bool showIp;
  final AppSettings settings;
  final VoidCallback? onOpenServers;
  final VoidCallback? onOpenAccounts;
  final VoidCallback? onOpenConnection;
  final VoidCallback? onOpenAbout;
  final VoidCallback? onOpenUpstreamProxy;

  /// The connection mode shown as chosen; changing it (chooseConnectionMode)
  /// keeps the proxy running and connected.
  String get _mode => connectionModeShown(status);

  /// The button: off, or on with a test that confirms the connection.
  Future<void> _power(bool on) async {
    await core.setOn(on);
    if (on) _testAfterPowerOn(core);
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final p = base.brightness == Brightness.dark
        ? _HomePalette.night
        : _HomePalette.day;
    final page = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.top, p.bottom],
        ),
      ),
      child: Stack(
        children: [
          // The world, faint, in the middle.
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 72, 32, 32),
              child: Center(
                child: WorldMap(
                  color: p.text.withValues(alpha: p.dark ? 0.06 : 0.075),
                ),
              ),
            ),
          ),
          Positioned(
            top: -140,
            left: -120,
            child: _Glow(
              color: _accent(p),
              size: 420,
              alpha: p.dark ? 0.20 : 0.18,
            ),
          ),
          Positioned(
            top: 120,
            right: -160,
            child: _Glow(
              color: p.second,
              size: 360,
              alpha: p.dark ? 0.12 : 0.15,
            ),
          ),
          Positioned(
            bottom: -120,
            left: 40,
            child: _Glow(
              color: p.third,
              size: 320,
              alpha: p.dark ? 0.10 : 0.10,
            ),
          ),
          Positioned.fill(
            // Wide: the connection in the middle and the speeds, the delay
            // and the data used in a column beside it; narrow: one column.
            child: LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= 980;
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _DesktopHeader(palette: p, onAbout: onOpenAbout),
                      const SizedBox(height: 8),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 560,
                                  ),
                                  child: _content(context, p, wide: true),
                                ),
                              ),
                            ),
                            const SizedBox(width: 24),
                            SizedBox(
                              width: 300,
                              child: _DesktopStats(
                                core: core,
                                status: status,
                                settings: settings,
                                palette: p,
                                onOpenAccounts: onOpenAccounts,
                              ),
                            ),
                          ],
                        )
                      else
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 640),
                            child: _content(context, p),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
    return p.dark ? Theme(data: midnightTheme(base), child: page) : page;
  }

  bool get _running => status.state.phase == Phase.running;

  /// The core is connecting, or the proxy still needs a passing test.
  bool get _confirming =>
      status.connectPending ||
      (status.proxyOn && _running && !status.confirmedBy(core.lastTest));

  Color _accent(_HomePalette p) => switch (status.state.phase) {
    _ when status.connectPending => p.busy,
    _ when !status.proxyOn => p.idle,
    Phase.error => p.error,
    Phase.running when _confirming => p.busy,
    Phase.running => p.connected,
    Phase.starting => p.busy,
    _ => p.idle,
  };

  Widget _content(BuildContext context, _HomePalette p, {bool wide = false}) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final look = PhaseLook.of(l, status);
    final proxy = status.proxy;
    final on = status.proxyOn;
    final confirming = _confirming;
    final test = status.isCurrentTest(core.lastTest) ? core.lastTest : null;
    final noNetwork = !status.connectPending && status.noNetwork && on;
    final failing =
        !status.connectPending &&
        confirming &&
        ((proxy?.wakeError.isNotEmpty ?? false) || test?.ok == false);
    // The real reason; a long press or hover shows the core's own text.
    final failure = failing ? failureText(l, proxy, test) : null;
    // The last connect was given up: why, until the next one.
    final gaveUp = !on && status.connectFailure.isNotEmpty;
    final connected = on && _running && !confirming;
    final accent = _accent(p);
    final ip = !showIp
        ? ''
        : status.exit?.ipv4.isNotEmpty == true
        ? status.exit!.ipv4
        : status.exit?.ipv6 ?? '';
    final place = homeLocation(l, status, connected: connected);
    final mismatch = exitMismatchText(l, status);
    final cards = [
      _PlaceCard(
        palette: p,
        compact: true,
        place: place,
        accent: accent,
        onTap: onOpenServers,
      ),
      _HomeData(
        status: status,
        palette: p,
        onTap: onOpenAccounts,
        compact: true,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Wide: the location (its flag opens the server list) and how long
        // the connection has lasted, above the button.
        if (wide) ...[
          Center(
            child: FlagStrip(
              core: core,
              place: place,
              accent: accent,
              textColor: p.text,
              onTap: onOpenServers,
              // A small flag: that country, and connect.
              onPick: (ctx, code) async {
                if (status.totalAccounts == 0) {
                  _openAccounts(ctx, core, settings, onOpenAccounts);
                  return;
                }
                await runShowingErrors(ctx, () async {
                  await core.setLocation(code);
                  if (!on) await _power(true);
                });
              },
            ),
          ),
          const SizedBox(height: 14),
          if (connected) ...[
            Center(
              child: Text(
                l.connectionTime,
                style: theme.textTheme.labelLarge?.copyWith(color: p.muted),
              ),
            ),
            const SizedBox(height: 2),
            Center(
              child: ConnectedTimer(
                since: proxy?.startedAt,
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: p.text,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
        ],
        Center(
          child: _PowerOrb(
            palette: p,
            on: on,
            accent: accent,
            busy: core.switchingProxy,
            tooltip: on ? l.tapToDisconnect : l.tapToConnect,
            // No account yet: the accounts page, which explains them.
            onPressed: () => status.totalAccounts == 0
                ? _openAccounts(context, core, settings, onOpenAccounts)
                : runShowingErrors(context, () => _power(!on)),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          confirming
              ? l.stateConnecting
              : connected
              ? l.stateConnected
              : look.label,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: on ? accent : p.text,
          ),
        ),
        const SizedBox(height: 8),
        if (connected)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _HomeDelay(core: core, palette: p),
              if (ip.isNotEmpty)
                _HomePill(
                  palette: p,
                  child: Text(
                    '${l.publicIp} ${ltr(ip)}',
                    style: theme.textTheme.labelLarge?.copyWith(color: p.muted),
                  ),
                ),
              if (status.upstreamProxy.isNotEmpty)
                _UpstreamProxyPill(
                  address: status.upstreamProxy,
                  palette: p,
                  onPressed: onOpenUpstreamProxy,
                ),
            ],
          )
        else if (failing || noNetwork || gaveUp)
          // Not connecting stands out from the ordinary hints.
          _ProblemBox(
            text: noNetwork
                ? l.noNetwork
                : failure != null
                ? failure.text
                : failureCodeText(l, status.connectFailure),
            color: p.error,
            icon: Icons.error_outline_rounded,
            tooltip: noNetwork ? '' : failure?.detail ?? '',
          )
        else
          // A start failure's hint is general; the core's reason is on
          // hover or a long press.
          Tooltip(
            message: !status.connectPending && status.state.phase == Phase.error
                ? status.state.message
                : '',
            child: Text(
              !on ? l.tapToConnect : look.hint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: p.muted),
            ),
          ),
        if (failure?.code == Failure.unreachable && onOpenConnection != null)
          _ConnectionSettingsButton(onPressed: onOpenConnection!),
        if (failure?.code == Failure.upstreamProxy &&
            onOpenUpstreamProxy != null)
          _ConnectionSettingsButton(
            onPressed: onOpenUpstreamProxy!,
            label: AppLocalizations.of(context).upstreamProxy,
          ),
        if (!connected &&
            status.upstreamProxy.isNotEmpty &&
            failure?.code != Failure.upstreamProxy)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Center(
              child: _UpstreamProxyPill(
                address: status.upstreamProxy,
                palette: p,
                onPressed: onOpenUpstreamProxy,
              ),
            ),
          ),
        if (isLocationRefused(failure?.code ?? '') ||
            (gaveUp && isLocationRefused(status.connectFailure)))
          _RecommendedLocationButton(core: core),
        if (connected && mismatch != null) _ExitMismatchNote(text: mismatch),
        if (status.systemProxySet && status.systemProxyTakenBy != null)
          _SystemProxyTakenNote(core: core, by: status.systemProxyTakenBy!),
        if (status.state.proxyPortBlocked) ...[
          const SizedBox(height: 12),
          Center(
            child: FilledButton.tonalIcon(
              onPressed: () async {
                final port = await showPortDialog(
                  context,
                  taken: status.state.address,
                );
                if (port != null && context.mounted) {
                  await runShowingErrors(
                    context,
                    () => core.setProxyPort(port),
                  );
                }
              },
              icon: const Icon(Icons.settings_ethernet_rounded),
              label: Text(l.changePort),
            ),
          ),
        ],
        const SizedBox(height: 16),
        // The same choice as the button and the tray, by name, where this
        // computer has more than proxy only.
        if (status.systemProxySupported || status.tunSupported)
          Center(
            child: _ModeSwitch(
              palette: p,
              accent: accent,
              selected: _mode,
              onSelected: core.switchingProxy || core.installingTun
                  ? null
                  : (mode) => chooseConnectionMode(context, core, mode),
              modes: [
                (
                  value: 'clear',
                  icon: Icons.settings_ethernet_rounded,
                  label: l.modeProxy,
                  // Where apps set up by hand find the proxy, which always
                  // runs.
                  tooltip: _running && proxy != null
                      ? '${l.proxyServiceActive} · ${proxy.listen}'
                      : '',
                ),
                if (status.systemProxySupported)
                  (
                    value: 'set',
                    icon: Icons.computer_rounded,
                    label: l.systemProxy,
                    tooltip: '',
                  ),
                if (status.tunSupported)
                  (
                    value: 'tun',
                    icon: Icons.vpn_lock_rounded,
                    label: l.modeTun,
                    tooltip: '',
                  ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Text(
          // Windows names itself; Linux and macOS say "the system".
          connectionModeHint(
            l,
            status,
            installing: core.installingTun,
            windows: defaultTargetPlatform == TargetPlatform.windows,
          ),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
        ),
        TunNote(
          core: core,
          box: (text, tooltip) => _ProblemBox(
            text: text,
            color: StatusColors.busy,
            icon: Icons.warning_amber_rounded,
            tooltip: tooltip,
          ),
        ),
        const SizedBox(height: 24),
        _UpdateNotice(core: core, settings: settings, palette: p),
        _UdpNotice(status: status, settings: settings, palette: p),
        _Notices(notices: homeNotices(status.notices)),
        _LowQuotaNotice(
          core: core,
          status: status,
          settings: settings,
          connected: connected,
          palette: p,
        ),
        // Wide: the server list's button; the data used is in the column
        // beside. Narrow: the location and the data used, side by side
        // when there is room.
        if (wide)
          Center(
            child: FilledButton.tonalIcon(
              onPressed: onOpenServers,
              icon: const Icon(Icons.public_rounded),
              label: Text(l.navServers),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, box) => box.maxWidth >= 560
                ? IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: cards[0]),
                        const SizedBox(width: 12),
                        Expanded(child: cards[1]),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [cards[0], const SizedBox(height: 12), cards[1]],
                  ),
          ),
      ],
    );
  }
}

/// What the data used shows: the account's own usage when it says, else,
/// for an account, this app's count of the month against 50 GB; null when
/// there is nothing to count (no account, or unlimited).
(int, int, DateTime?)? _countedUsage(CoreStatus status, AppSettings? settings) {
  final a = status.activeAccount;
  final usage = a?.usage;
  if (usage != null && !usage.unlimited) {
    return (usage.usedBytes, usage.limitBytes, usage.resetAt);
  }
  if (a != null && usage == null && settings != null) {
    return (settings.usageBytes, AppSettings.usageLimitBytes, null);
  }
  return null;
}

/// The computer home's top row: the logo and name, and a button to About.
class _DesktopHeader extends StatelessWidget {
  const _DesktopHeader({required this.palette, this.onAbout});

  final _HomePalette palette;
  final VoidCallback? onAbout;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = palette;
    return Row(
      children: [
        const AppLogo(size: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            l.appTitle,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800, color: p.text),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (onAbout != null)
          IconButton.filledTonal(
            tooltip: l.navAbout,
            onPressed: onAbout,
            icon: const Icon(Icons.info_outline_rounded),
          ),
        const SizedBox(width: 8),
        // At the left in Persian, at the right in the others.
        const TelegramButton(size: 40),
      ],
    );
  }
}

/// The column beside the connection: the download and upload speeds and the
/// connection's delay (each with the last minute as a chart), and the data
/// used of the month's allowance.
class _DesktopStats extends StatelessWidget {
  const _DesktopStats({
    required this.core,
    required this.status,
    required this.settings,
    required this.palette,
    this.onOpenAccounts,
  });

  final CoreController core;
  final CoreStatus status;
  final AppSettings settings;
  final _HomePalette palette;
  final VoidCallback? onOpenAccounts;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = palette;
    final t = status.traffic;
    final test = core.lastTest;
    final delay = test != null && test.ok
        ? l.milliseconds(test.responseMs)
        : '–';
    return RateHistory(
      core: core,
      builder: (context, down, up, delays) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StatCard(
            palette: p,
            icon: Icons.arrow_downward_rounded,
            color: p.connected,
            title: l.download,
            value: formatRate(t?.downRate ?? 0),
            values: down,
          ),
          const SizedBox(height: 12),
          _StatCard(
            palette: p,
            icon: Icons.arrow_upward_rounded,
            color: const Color(0xFF4C8DFF),
            title: l.upload,
            value: formatRate(t?.upRate ?? 0),
            values: up,
          ),
          const SizedBox(height: 12),
          _StatCard(
            palette: p,
            icon: Icons.bolt_rounded,
            color: const Color(0xFFFF8A3D),
            title: l.realDelay,
            value: delay,
            values: delays,
          ),
          const SizedBox(height: 12),
          _UsageStatCard(
            palette: p,
            status: status,
            settings: settings,
            onTap: onOpenAccounts,
          ),
        ],
      ),
    );
  }
}

/// A small card: an icon and a title, the value now, and the last minute as
/// a chart.
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.palette,
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.values,
  });

  final _HomePalette palette;
  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = palette;
    final svg = icon == Icons.arrow_downward_rounded
        ? UIcons.arrowDown
        : UIcons.arrowUp;
    return GlassContainer.card(
      useOwnLayer: true,
      margin: EdgeInsets.zero,
      padding: EdgeInsets.zero,
      shape: const LiquidRoundedSuperellipse(borderRadius: 18),
      settings: EvolithGlass.cardSettings(dark: p.dark),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: p.dark
                ? const Color(0xFF232836)
                : Colors.black.withValues(alpha: 0.05),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: color.withValues(alpha: p.dark ? 0.16 : 0.12),
                border: Border.all(color: color.withValues(alpha: 0.28)),
              ),
              alignment: Alignment.center,
              child: UIcon(svg, size: 15, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: p.muted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: p.text,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 38,
              child: Sparkline(values: values, color: color, height: 22),
            ),
          ],
        ),
      ),
    );
  }
}

/// The data used of the allowance (50 GB): the amount, a bar, and what is
/// left. Without a count (no account) it is the home page's usual card.
class _UsageStatCard extends StatelessWidget {
  const _UsageStatCard({
    required this.palette,
    required this.status,
    required this.settings,
    this.onTap,
  });

  final _HomePalette palette;
  final CoreStatus status;
  final AppSettings settings;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final counted = _countedUsage(status, settings);
    if (counted == null) {
      return _HomeData(
        status: status,
        palette: palette,
        settings: settings,
        onTap: onTap,
        compact: true,
      );
    }
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = palette;
    final used = counted.$1.clamp(0, counted.$2);
    final fraction = counted.$2 == 0 ? 0.0 : used / counted.$2;
    final color = quotaColor(fraction * 100, status.thresholdPercent);
    return _HomeCard(
      palette: p,
      onTap: onTap,
      compact: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.16),
                ),
                child: Icon(Icons.data_usage_rounded, size: 15, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l.dataUsedTitle,
                  style: theme.textTheme.labelMedium?.copyWith(color: p.muted),
                ),
              ),
              Text(
                ltr('${(fraction * 100).round()}%'),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            formatBytes(used),
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: p.text,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              color: color,
              backgroundColor: p.text.withValues(alpha: 0.09),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            [
              l.dataLeftOf(formatBytes(counted.$2)),
              if (counted.$3 != null) l.resets(formatDate(l, counted.$3!)),
            ].join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
          ),
        ],
      ),
    );
  }
}

/// A small frosted pill on the home background.
class _HomePill extends StatelessWidget {
  const _HomePill({required this.palette, required this.child});

  final _HomePalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) => GlassContainer(
    useOwnLayer: true,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
    shape: const LiquidRoundedSuperellipse(borderRadius: 999),
    settings: EvolithGlass.pillSettings(dark: palette.dark),
    child: child,
  );
}

/// While the upstream proxy is on: says so whatever the connection's state, with
/// its address on hover or a long press, and opens its settings.
class _UpstreamProxyPill extends StatelessWidget {
  const _UpstreamProxyPill({
    required this.address,
    required this.palette,
    this.onPressed,
  });

  final String address;
  final _HomePalette palette;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: ltr(address),
    child: GlassContainer(
      useOwnLayer: true,
      padding: EdgeInsets.zero,
      shape: const LiquidRoundedSuperellipse(borderRadius: 999),
      settings: EvolithGlass.pillSettings(dark: palette.dark),
      child: Material(
        type: MaterialType.transparency,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lan_outlined, size: 16, color: palette.connected),
                const SizedBox(width: 6),
                Text(
                  AppLocalizations.of(context).upstreamProxyOn,
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: palette.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// A connection mode in [_ModeSwitch]; an empty tooltip shows none.
typedef _Mode = ({String value, IconData icon, String label, String tooltip});

/// The connection modes as one rounded track with no lines between them:
/// the chosen mode sits on a pill that slides to the one tapped. The modes
/// are equally wide (the widest one's width), and the whole track shrinks
/// to fit a narrow window. A tap on the chosen mode changes nothing.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({
    required this.palette,
    required this.accent,
    required this.modes,
    required this.selected,
    required this.onSelected,
  });

  final _HomePalette palette;
  final Color accent;
  final List<_Mode> modes;
  final String selected;

  /// Null while a change is under way.
  final ValueChanged<String>? onSelected;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final theme = Theme.of(context);
    final n = modes.length;
    final index = modes.indexWhere((m) => m.value == selected);
    final still = MediaQuery.of(context).disableAnimations;
    final onSelected = this.onSelected;
    Widget option(_Mode m) {
      final chosen = m.value == selected;
      final color = chosen ? p.text : p.muted;
      Widget child = InkWell(
        customBorder: const StadiumBorder(),
        onTap: onSelected == null || chosen ? null : () => onSelected(m.value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(m.icon, size: 18, color: color),
              const SizedBox(width: 8),
              Text(
                m.label,
                maxLines: 1,
                softWrap: false,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: color,
                  fontWeight: chosen ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
      if (m.tooltip.isNotEmpty) {
        child = Tooltip(message: m.tooltip, child: child);
      }
      return Semantics(
        button: true,
        selected: chosen,
        enabled: onSelected != null,
        child: child,
      );
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: AnimatedOpacity(
        opacity: onSelected == null ? 0.6 : 1,
        duration: const Duration(milliseconds: 150),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: p.card,
            shape: StadiumBorder(side: BorderSide(color: p.cardBorder)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            // The row is as wide as its widest mode times their number
            // (each mode Expanded under IntrinsicWidth), so the pill is one
            // mode wide wherever it is.
            child: IntrinsicWidth(
              child: Stack(
                children: [
                  if (index >= 0)
                    Positioned.fill(
                      child: AnimatedAlign(
                        alignment: AlignmentDirectional(
                          n == 1 ? 0 : -1 + 2 * index / (n - 1),
                          0,
                        ),
                        duration: still
                            ? Duration.zero
                            : const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        child: FractionallySizedBox(
                          widthFactor: 1 / n,
                          heightFactor: 1,
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              color: accent.withValues(alpha: 0.2),
                              shape: StadiumBorder(
                                side: BorderSide(
                                  color: accent.withValues(alpha: 0.35),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  // A line between two modes, so each reads as a button of
                  // its own; none beside the pill, which marks its mode.
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Row(
                        children: [
                          for (var i = 0; i < n; i++)
                            Expanded(
                              child: Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: i == n - 1
                                    ? null
                                    : AnimatedOpacity(
                                        opacity: i == index || i + 1 == index
                                            ? 0
                                            : 1,
                                        duration: still
                                            ? Duration.zero
                                            : const Duration(milliseconds: 180),
                                        child: Container(
                                          width: 1.2,
                                          height: 22,
                                          decoration: BoxDecoration(
                                            color: p.muted.withValues(
                                              alpha: 0.45,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              1,
                                            ),
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Material(
                    type: MaterialType.transparency,
                    child: Row(
                      children: [
                        for (final m in modes) Expanded(child: option(m)),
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

/// Where the traffic goes: the flag and the country, under how the
/// location is chosen (a sparkle for the app's choice); a tap opens the
/// server list.
class _PlaceCard extends StatelessWidget {
  const _PlaceCard({
    required this.palette,
    required this.place,
    required this.accent,
    this.onTap,
    this.compact = false,
  });

  final _HomePalette palette;
  final HomePlace place;
  final Color accent;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = palette;
    return _HomeCard(
      palette: p,
      onTap: onTap,
      compact: compact,
      // As tall as the data card's ring, so the two cards match.
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: _homeCardContent(compact)),
        child: Row(
          children: [
            CountryFlag(code: place.flag, width: compact ? 34 : 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (place.auto) ...[
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 14,
                          color: accent,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          place.caption,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: place.auto ? accent : p.muted,
                            fontWeight: place.auto ? FontWeight.w600 : null,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    place.name,
                    style:
                        (compact
                                ? theme.textTheme.titleSmall
                                : theme.textTheme.titleMedium)
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: p.text,
                            ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(Icons.chevron_right_rounded, color: p.muted),
          ],
        ),
      ),
    );
  }
}

class _HomePalette {
  const _HomePalette({
    required this.dark,
    required this.top,
    required this.bottom,
    required this.text,
    required this.muted,
    required this.card,
    required this.cardBorder,
    required this.idle,
    required this.connected,
    required this.busy,
    required this.error,
    required this.second,
    required this.third,
    required this.discOff,
    required this.discOffEdge,
  });

  final bool dark;
  final Color top;
  final Color bottom;
  final Color text;
  final Color muted;
  final Color card;
  final Color cardBorder;
  final Color idle;
  final Color connected;
  final Color busy;
  final Color error;

  /// Colors of the background's soft lights, with the state's.
  final Color second;
  final Color third;
  final List<Color> discOff;
  final Color discOffEdge;

  static const night = _HomePalette(
    dark: true,
    top: Midnight.top,
    bottom: Midnight.bottom,
    text: Colors.white,
    muted: Midnight.muted,
    card: Color(0x10FFFFFF),
    cardBorder: Color(0x14FFFFFF),
    idle: Midnight.idle,
    connected: Midnight.connected,
    busy: Midnight.busy,
    error: Midnight.error,
    second: Color(0xFF8A94AD),
    third: Color(0xFF5A6073),
    discOff: [Color(0xFF1B1B20), Color(0xFF0A0A0D)],
    discOffEdge: Color(0x33FFFFFF),
  );

  static const day = _HomePalette(
    dark: false,
    top: Color(0xFFEDEEF2),
    bottom: Color(0xFFFAFAFC),
    text: Color(0xFF14161C),
    muted: Color(0xFF6E7380),
    card: Color(0xD9FFFFFF),
    cardBorder: Color(0x1A282C38),
    idle: Color(0xFF282C38),
    connected: Color(0xFF0DB37C),
    busy: Color(0xFFF08C00),
    error: Color(0xFFE5484D),
    second: Color(0xFF8A94AD),
    third: Color(0xFFB5BBCB),
    discOff: [Colors.white, Color(0xFFF0F1F5)],
    discOffEdge: Color(0x40282C38),
  );
}

/// The phone's home: the switch in the middle over soft lights and wavy
/// contour lines in the state's color, the state under it, then where the
/// traffic goes and the data used. Light or dark with the app's theme; the
/// email is on the accounts page.
class _PhoneHome extends StatefulWidget {
  const _PhoneHome({
    required this.core,
    required this.status,
    required this.showIp,
    required this.settings,
    this.electron,
    this.onOpenServers,
    this.onOpenAccounts,
    this.onOpenConnection,
    this.onOpenUpstreamProxy,
    this.tools,
    this.account,
    this.onOpenMultiLinkSettings,
    this.onOpenSettings,
  });

  final CoreController core;
  final CoreStatus status;

  /// Settings, Show the public IP.
  final bool showIp;
  final AppSettings settings;
  final AppController? electron;
  final VoidCallback? onOpenServers;
  final VoidCallback? onOpenAccounts;
  final VoidCallback? onOpenConnection;
  final VoidCallback? onOpenUpstreamProxy;
  final ConnectionToolsController? tools;
  final AccountSubscriptionController? account;
  final VoidCallback? onOpenMultiLinkSettings;
  final VoidCallback? onOpenSettings;

  @override
  State<_PhoneHome> createState() => _PhoneHomeState();
}

class _PhoneHomeState extends State<_PhoneHome> {
  static const int _electronHistoryMax = 30;
  final List<double> _electronDownHistory = <double>[];
  final List<double> _electronUpHistory = <double>[];
  EngineSnapshot? _lastElectronSnapshot;

  CoreController get core => widget.core;
  CoreStatus get status => widget.status;
  bool get showIp => widget.showIp;
  AppSettings get settings => widget.settings;
  AppController? get electron => widget.electron;
  VoidCallback? get onOpenServers => widget.onOpenServers;
  VoidCallback? get onOpenAccounts => widget.onOpenAccounts;
  VoidCallback? get onOpenConnection => widget.onOpenConnection;
  VoidCallback? get onOpenUpstreamProxy => widget.onOpenUpstreamProxy;

  void _recordElectronRates(EngineSnapshot snap) {
    if (identical(_lastElectronSnapshot, snap)) return;
    _lastElectronSnapshot = snap;
    final down = snap.isConnected
        ? snap.downloadBytesPerSecond.toDouble()
        : 0.0;
    final up = snap.isConnected ? snap.uploadBytesPerSecond.toDouble() : 0.0;
    _electronDownHistory.add(down);
    _electronUpHistory.add(up);
    if (_electronDownHistory.length > _electronHistoryMax) {
      _electronDownHistory.removeAt(0);
    }
    if (_electronUpHistory.length > _electronHistoryMax) {
      _electronUpHistory.removeAt(0);
    }
  }

  bool get _switchSystemProxy =>
      status.systemProxySupported &&
      !status.connectPending &&
      status.connectFailure.isEmpty;

  Future<void> _toggle(bool on) async {
    if (_switchSystemProxy) {
      if (on) {
        if (status.systemProxySet) await core.setSystemProxy('clear');
        if (status.proxyOn) await core.setOn(false);
      } else {
        if (!status.proxyOn) await core.setOn(true);
        if (!status.systemProxySet && !status.tunMode) {
          await core.setSystemProxy('set');
        }
      }
    } else {
      await core.setOn(!on);
    }
    if (!on) _testAfterPowerOn(core);
  }

  @override
  Widget build(BuildContext context) {
    final el = electron;
    if (settings.engineMode == EngineMode.electron && el != null) {
      return ListenableBuilder(
        listenable: el,
        builder: (context, _) => _buildForState(context, el),
      );
    }
    return _buildForState(context, null);
  }

  Widget _buildForState(BuildContext context, AppController? el) {
    final base = Theme.of(context);
    final p = base.brightness == Brightness.dark
        ? _HomePalette.night
        : _HomePalette.day;

    late final bool on;
    late final bool confirming;
    late final bool running;
    late final bool noNetwork;
    late final bool gaveUp;

    if (el != null) {
      final snap = el.snapshot;
      _recordElectronRates(snap);
      running = snap.isConnected;
      confirming = snap.isTransitional;
      on = running || confirming;
      noNetwork = false;
      gaveUp =
          !on && (snap.phase == ConnectionPhase.error || el.lastError != null);
    } else {
      running = status.state.phase == Phase.running;
      final canSwitch = status.systemProxySupported;
      on = _switchSystemProxy
          ? (status.systemProxySet || status.tunMode) && status.proxyOn
          : status.proxyOn;
      confirming =
          status.connectPending ||
          (on && running && !canSwitch && !status.confirmedBy(core.lastTest));
      noNetwork = !status.connectPending && status.noNetwork && on;
      gaveUp = !on && status.connectFailure.isNotEmpty;
    }

    final stateTint =
        noNetwork ||
            gaveUp ||
            (el == null && on && status.state.phase == Phase.error)
        ? p.error
        : !on
        ? const Color(0xFF8D23DF)
        : confirming
        ? p.busy
        : running
        ? p.connected
        : p.busy;
    final tintAlpha = !on ? (p.dark ? 0.05 : 0.04) : (p.dark ? 0.13 : 0.09);

    final page = AnnotatedRegion<SystemUiOverlayStyle>(
      value: (p.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 850),
        curve: Curves.easeInOutCubic,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(p.top, stateTint, tintAlpha)!,
              Color.lerp(p.bottom, stateTint, tintAlpha * 0.45)!,
            ],
          ),
        ),
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(child: _content(context, p, box)),
            ),
          ),
        ),
      ),
    );
    return p.dark ? Theme(data: midnightTheme(base), child: page) : page;
  }

  Widget _content(BuildContext context, _HomePalette p, BoxConstraints box) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final look = PhaseLook.of(l, status);
    final running = status.state.phase == Phase.running;
    final canSwitch = status.systemProxySupported;
    final width = box.maxWidth;
    // A wide, low screen (a TV, 960 x 540): a smaller switch and the two
    // cards side by side, so that all of it shows without scrolling.
    final short = box.maxHeight < 560 && width >= 600;
    // On a tablet the content keeps about a phone's width in the middle (the
    // colors still reach the edges), and the problem boxes their own limit.
    // Both as padding, since IntrinsicHeight measures through padding but
    // not through a width limit.
    final side = math.max(20.0, (width - (short ? 720 : 560)) / 2);
    final boxSide = math.max(0.0, (width - 2 * side - _problemBoxWidth) / 2);
    Widget problem(Widget box) => Padding(
      padding: EdgeInsets.symmetric(horizontal: boxSide),
      child: box,
    );
    // A computer's narrow window: on while the system proxy or TUN mode
    // carries the apps and the proxy is running.
    final on = _switchSystemProxy
        ? (status.systemProxySet || status.tunMode) && status.proxyOn
        : status.proxyOn;
    final proxy = status.proxy;
    // The phone's VPN is "Connecting", in orange, until a test confirms it
    // works (the controller tests again meanwhile): with no internet it
    // does not claim to be connected.
    final confirming =
        status.connectPending ||
        (on && running && !canSwitch && !status.confirmedBy(core.lastTest));
    final test = status.isCurrentTest(core.lastTest) ? core.lastTest : null;
    final noNetwork = !status.connectPending && status.noNetwork && on;
    final failing =
        !status.connectPending &&
        confirming &&
        ((proxy?.wakeError.isNotEmpty ?? false) || test?.ok == false);
    // The real reason; a long press or hover shows the core's own text.
    final failure = failing ? failureText(l, proxy, test) : null;
    // The last connect was given up: why, until the next one.
    final gaveUp = !on && status.connectFailure.isNotEmpty;
    final connected =
        on && running && (status.computerUsesVpn || !canSwitch) && !confirming;
    final ip = !showIp
        ? ''
        : status.exit?.ipv4.isNotEmpty == true
        ? status.exit!.ipv4
        : status.exit?.ipv6 ?? '';
    final proxyOnly = Platform.isAndroid && AndroidCore.mode.value == 'proxy';
    final accent = !on
        ? p.idle
        : confirming
        ? p.busy
        : switch (status.state.phase) {
            Phase.running => p.connected,
            Phase.error => p.error,
            _ => p.busy,
          };
    final label = confirming ? l.stateConnecting : look.label;
    // A TV's remote presses OK; a phone is tapped.
    final tv = Platform.isAndroid && AndroidCore.isTv;
    final press = on
        ? (tv ? l.tapToDisconnectTv : l.tapToDisconnectPhone)
        : (tv ? l.tapToConnectTv : l.tapToConnectPhone);
    final place = homeLocation(l, status, connected: connected);
    final mismatch = exitMismatchText(l, status);
    final top = MediaQuery.paddingOf(context).top;
    final bottomPad = math.max(20.0, MediaQuery.paddingOf(context).bottom + 12);
    return Stack(
      children: [
        // The world, faint, behind the button (cached via RepaintBoundary).
        Positioned.fill(
          child: RepaintBoundary(
            child: Align(
              alignment: const Alignment(0, -0.25),
              child: WorldMap(
                color: p.text.withValues(alpha: p.dark ? 0.06 : 0.07),
              ),
            ),
          ),
        ),
        // Soft ambient lights transitioning smoothly on state changes.
        AnimatedPositioned(
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          top: on ? -100 : -120,
          left: on ? -80 : -100,
          child: _Glow(color: accent, size: 340, alpha: p.dark ? 0.14 : 0.12),
        ),
        AnimatedPositioned(
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          top: on ? 145 : 165,
          right: on ? -125 : -140,
          child: _Glow(color: p.second, size: 300, alpha: p.dark ? 0.08 : 0.10),
        ),
        Positioned(
          bottom: -80,
          left: -60,
          child: _Glow(color: p.third, size: 280, alpha: p.dark ? 0.07 : 0.08),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(side, top + 12, side, bottomPad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SvgPicture.asset(
                    p.dark
                        ? 'assets/evolith_wordmark_dark.svg'
                        : 'assets/evolith_wordmark_light.svg',
                    height: 22,
                    excludeFromSemantics: true,
                  ),
                  const Spacer(),
                  _ThemeToggleButton(settings: settings, palette: p),
                ],
              ),
              const SizedBox(height: 12),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: EngineModeSelector(
                    settings: settings,
                    core: core,
                    electron: electron,
                    tools: widget.tools,
                    account: widget.account,
                    onOpenMultiLinkSettings: widget.onOpenMultiLinkSettings,
                    onOpenSettings: widget.onOpenSettings,
                  ),
                ),
              ),
              const Spacer(),
              if (settings.engineMode == EngineMode.electron &&
                  electron != null) ...[
                ..._electronHomeBody(context, p, theme, l, short, boxSide),
              ] else ...[
                SizedBox(height: short ? 4 : 8),
                // The location as flags, and how long the connection has
                // lasted, above the button (a short screen keeps the time).
                if (!short) ...[
                  Center(
                    child: FlagStrip(
                      core: core,
                      place: place,
                      accent: accent,
                      textColor: p.text,
                      account: widget.account,
                      onOpenSettings: widget.onOpenSettings,
                      onTap: onOpenServers,
                      // Swiping smoothly selects the country; the user then taps
                      // Connect when ready.
                      onSelect: (ctx, code) async {
                        await core.setLocation(code);
                      },
                      small: 2,
                      big: 56,
                    ),
                  ),
                  if (connected) ...[
                    const SizedBox(height: 10),
                    Center(
                      child: Text(
                        l.connectionTime,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: p.muted,
                        ),
                      ),
                    ),
                  ],
                ],
                if (connected)
                  Center(
                    child: ConnectedTimer(
                      since: status.proxy?.startedAt,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: p.text,
                      ),
                    ),
                  ),
                SizedBox(height: short ? 4 : 12),
                Center(
                  child: _PowerOrb(
                    palette: p,
                    scale: short ? 0.68 : 1,
                    // A TV starts on the switch, its ring showing.
                    autofocus: Platform.isAndroid && AndroidCore.isTv,
                    on: on,
                    accent: accent,
                    busy: core.switchingProxy,
                    tooltip: press,
                    // No account yet: the accounts page, which explains
                    // them and links to Mozilla's sign-up.
                    onPressed: () {
                      if (status.totalAccounts == 0) {
                        _openAccounts(context, core, settings, onOpenAccounts);
                        return;
                      }
                      // Disconnecting is always allowed; connecting follows the
                      // plan's Evolith policy from the admin panel.
                      final access =
                          widget.account?.accessFor('evolith') ??
                          ModeAccess.full;
                      if (!on && access != ModeAccess.full) {
                        showProUpgradeDialog(
                          context,
                          onGoToSettings: widget.onOpenSettings ?? () {},
                          customBody: access == ModeAccess.view
                              ? l.modeViewOnlyNotice
                              : null,
                        );
                        return;
                      }
                      runShowingErrors(context, () => _toggle(on));
                    },
                  ),
                ),
                SizedBox(height: short ? 8 : 14),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: on ? accent : p.text,
                  ),
                ),
                const SizedBox(height: 8),
                if (connected)
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _HomeDelay(core: core, palette: p),
                      if (ip.isNotEmpty)
                        _HomePill(
                          palette: p,
                          child: Text(
                            '${l.publicIp} ${ltr(ip)}',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: p.muted,
                            ),
                          ),
                        ),
                      if (status.upstreamProxy.isNotEmpty)
                        _UpstreamProxyPill(
                          address: status.upstreamProxy,
                          palette: p,
                          onPressed: onOpenUpstreamProxy,
                        ),
                    ],
                  )
                else if (failing || noNetwork || gaveUp)
                  // Not connecting stands out from the ordinary hints.
                  problem(
                    _ProblemBox(
                      text: noNetwork
                          ? l.noNetwork
                          : failure != null
                          ? failure.text
                          : failureCodeText(l, status.connectFailure),
                      color: p.error,
                      icon: Icons.error_outline_rounded,
                      tooltip: noNetwork ? '' : failure?.detail ?? '',
                    ),
                  )
                else
                  // A start failure's hint is general; the core's reason is
                  // on a long press.
                  Tooltip(
                    message:
                        !status.connectPending &&
                            status.state.phase == Phase.error
                        ? status.state.message
                        : '',
                    child: Text(
                      look.hint.isNotEmpty ? look.hint : press,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: p.muted,
                      ),
                    ),
                  ),
                // Where to find the proxy, on a line of its own under the delay.
                if (connected && proxyOnly && proxy != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Center(
                      child: _HomePill(
                        palette: p,
                        child: Text(
                          '${l.modeProxyOnly} ${ltr('127.0.0.1:${portOf(proxy.listen) ?? 10810}')}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: p.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (failure?.code == Failure.unreachable &&
                    onOpenConnection != null)
                  _ConnectionSettingsButton(onPressed: onOpenConnection!),
                if (failure?.code == Failure.upstreamProxy &&
                    onOpenUpstreamProxy != null)
                  _ConnectionSettingsButton(
                    onPressed: onOpenUpstreamProxy!,
                    label: AppLocalizations.of(context).upstreamProxy,
                  ),
                if (!connected &&
                    status.upstreamProxy.isNotEmpty &&
                    failure?.code != Failure.upstreamProxy)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Center(
                      child: _UpstreamProxyPill(
                        address: status.upstreamProxy,
                        palette: p,
                        onPressed: onOpenUpstreamProxy,
                      ),
                    ),
                  ),
                if (isLocationRefused(failure?.code ?? '') ||
                    (gaveUp && isLocationRefused(status.connectFailure)))
                  _RecommendedLocationButton(core: core),
                if (connected && mismatch != null)
                  problem(_ExitMismatchNote(text: mismatch)),
                if (canSwitch &&
                    status.systemProxySet &&
                    status.systemProxyTakenBy != null)
                  problem(
                    _SystemProxyTakenNote(
                      core: core,
                      by: status.systemProxyTakenBy!,
                    ),
                  ),
                if (status.state.proxyPortBlocked) ...[
                  const SizedBox(height: 12),
                  Center(
                    child: FilledButton.tonalIcon(
                      onPressed: () async {
                        final port = await showPortDialog(
                          context,
                          taken: status.state.address,
                        );
                        if (port != null && context.mounted) {
                          await runShowingErrors(
                            context,
                            () => core.setProxyPort(port),
                          );
                        }
                      },
                      icon: const Icon(Icons.settings_ethernet_rounded),
                      label: Text(l.changePort),
                    ),
                  ),
                ],
                if (running &&
                    proxy != null &&
                    !canSwitch &&
                    sharedWithLan(proxy.listen)) ...[
                  const SizedBox(height: 10),
                  Center(child: _LanChip(port: portOf(proxy.listen) ?? 10810)),
                ],
                const Spacer(),
                SizedBox(height: short ? 12 : 20),
                _UpdateNotice(core: core, settings: settings, palette: p),
                _UdpNotice(status: status, settings: settings, palette: p),
                _Notices(notices: homeNotices(status.notices)),
                _LowQuotaNotice(
                  core: core,
                  status: status,
                  settings: settings,
                  connected: connected,
                  palette: p,
                ),
                RateHistory(
                  core: core,
                  builder: (context, down, up, delays) => Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          palette: p,
                          icon: Icons.arrow_downward_rounded,
                          color: p.connected,
                          title: l.download,
                          value: formatRate(
                            connected ? status.traffic?.downRate ?? 0 : 0,
                          ),
                          values: down,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatCard(
                          palette: p,
                          icon: Icons.arrow_upward_rounded,
                          color: const Color(0xFF4C8DFF),
                          title: l.upload,
                          value: formatRate(
                            connected ? status.traffic?.upRate ?? 0 : 0,
                          ),
                          values: up,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _electronHomeBody(
    BuildContext context,
    _HomePalette p,
    ThemeData theme,
    AppLocalizations l,
    bool short,
    double boxSide,
  ) {
    final el = electron!;
    final snap = el.snapshot;
    final connected = snap.isConnected;
    final transitional = snap.isTransitional;
    final on = connected || transitional;
    final isError = snap.phase == ConnectionPhase.error;
    final accent = !on
        ? (isError ? p.error : p.idle)
        : transitional
        ? p.busy
        : p.connected;
    final tv = Platform.isAndroid && AndroidCore.isTv;
    final press = on
        ? (tv ? l.tapToDisconnectTv : l.tapToDisconnectPhone)
        : (tv ? l.tapToConnectTv : l.tapToConnectPhone);
    final label = switch (snap.phase) {
      ConnectionPhase.connected => l.stateConnected,
      ConnectionPhase.degraded => l.stateConnected,
      ConnectionPhase.preparing ||
      ConnectionPhase.connectingH3 ||
      ConnectionPhase.connectingH2 ||
      ConnectionPhase.reconnecting => l.stateConnecting,
      ConnectionPhase.disconnecting => l.stateWaiting,
      ConnectionPhase.error => l.stateError,
      ConnectionPhase.disconnected => l.stateOff,
    };
    final regStatus = el.warpRegistrationStatus;
    final regInProgress =
        regStatus != WarpRegistrationStatus.ready &&
        regStatus != WarpRegistrationStatus.notInitialized &&
        regStatus != WarpRegistrationStatus.failed;
    final regFailed = regStatus == WarpRegistrationStatus.failed;
    final regStatusText = switch (regStatus) {
      WarpRegistrationStatus.checkingAccount => el.strings.get(
        'reg_status_checking_account',
      ),
      WarpRegistrationStatus.registering => el.strings.get(
        'reg_status_registering',
      ),
      WarpRegistrationStatus.validatingAccount => el.strings.get(
        'reg_status_validating_account',
      ),
      WarpRegistrationStatus.savingCredentials => el.strings.get(
        'reg_status_saving_credentials',
      ),
      WarpRegistrationStatus.buildingConfiguration => el.strings.get(
        'reg_status_building_configuration',
      ),
      WarpRegistrationStatus.recovering => el.strings.get(
        'reg_status_recovering',
      ),
      _ => null,
    };
    final errText = regFailed
        ? (el.lastRegistrationErrorMessage ??
              el.lastError ??
              el.strings.get('reg_err_unknown'))
        : (el.lastError ?? snap.warning);

    return [
      if (!short && connected) ...[
        Center(
          child: Text(
            l.connectionTime,
            style: theme.textTheme.labelMedium?.copyWith(color: p.muted),
          ),
        ),
      ],
      if (connected)
        Center(
          child: ConnectedTimer(
            since: snap.connectedAt,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: p.text,
            ),
          ),
        ),
      SizedBox(height: short ? 4 : 12),
      Center(
        child: _PowerOrb(
          palette: p,
          scale: short ? 0.68 : 1,
          autofocus: Platform.isAndroid && AndroidCore.isTv,
          on: on,
          accent: accent,
          busy: transitional,
          tooltip: press,
          onPressed: () {
            // A live session can always be disconnected; starting one needs
            // Pro and the Electron policy the admin allows.
            final access =
                widget.account?.accessFor('electron') ?? ModeAccess.full;
            if (!on &&
                widget.account != null &&
                (!widget.account!.isPro || access != ModeAccess.full)) {
              showProUpgradeDialog(
                context,
                onGoToSettings: widget.onOpenSettings ?? () {},
                customBody: access == ModeAccess.view
                    ? l.modeViewOnlyNotice
                    : null,
              );
              return;
            }
            runShowingErrors(context, () => el.connectOrDisconnectAuto());
          },
        ),
      ),
      SizedBox(height: short ? 8 : 14),
      Text(
        label,
        textAlign: TextAlign.center,
        style: theme.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          color: on ? accent : p.text,
        ),
      ),
      const SizedBox(height: 8),
      if (regInProgress && regStatusText != null)
        Text(
          regStatusText,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: p.busy),
        )
      else if (!on &&
          !transitional &&
          !connected &&
          errText != null &&
          errText.isNotEmpty) ...[
        SwipeableNoticeBanner(
          margin: EdgeInsets.symmetric(horizontal: boxSide),
          message: errText,
          tone: NoticeTone.error,
          onDismissed: () {
            el.clearError();
            el.clearNotice();
          },
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton.icon(
            onPressed: regFailed
                ? () => unawaited(el.ensureSilentAutoWarpReady())
                : () => runShowingErrors(
                    context,
                    () => el.connectOrDisconnectAuto(),
                  ),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(l.tryAgain),
          ),
        ),
      ] else
        Text(
          press,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: p.muted),
        ),
      if (el.lastNotice != null && el.lastNotice!.isNotEmpty) ...[
        const SizedBox(height: 10),
        SwipeableNoticeBanner(
          margin: EdgeInsets.symmetric(horizontal: boxSide),
          message: el.lastNotice!,
          tone: NoticeTone.warning,
          onDismissed: el.clearNotice,
        ),
      ],
      const Spacer(),
      SizedBox(height: short ? 12 : 20),
      Row(
        children: [
          Expanded(
            child: _StatCard(
              palette: p,
              icon: Icons.arrow_downward_rounded,
              color: p.connected,
              title: l.download,
              value: formatRate(connected ? snap.downloadBytesPerSecond : 0),
              values: _electronDownHistory,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _StatCard(
              palette: p,
              icon: Icons.arrow_upward_rounded,
              color: const Color(0xFF4C8DFF),
              title: l.upload,
              value: formatRate(connected ? snap.uploadBytesPerSecond : 0),
              values: _electronUpHistory,
            ),
          ),
        ],
      ),
    ];
  }
}

/// A soft round light for the background.
class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size, required this.alpha});

  final Color color;
  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 600),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: alpha),
            color.withValues(alpha: 0),
          ],
        ),
      ),
    ),
  );
}

/// A frosted card on the home background.
/// The height of the home cards' content: the data card's ring; smaller
/// on the computer, whose controls above the cards are small.
double _homeCardContent(bool compact) => compact ? 46 : 62;

class _HomeCard extends StatelessWidget {
  const _HomeCard({
    required this.palette,
    required this.child,
    this.onTap,
    this.compact = false,
  });

  final _HomePalette palette;
  final Widget child;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) => GlassContainer.card(
    useOwnLayer: true,
    margin: EdgeInsets.zero,
    padding: EdgeInsets.zero,
    shape: const LiquidRoundedSuperellipse(borderRadius: 22),
    settings: EvolithGlass.cardSettings(dark: palette.dark),
    child: Material(
      type: MaterialType.transparency,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: compact
              ? const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10)
              : const EdgeInsetsDirectional.fromSTEB(16, 14, 10, 14),
          child: child,
        ),
      ),
    ),
  );
}

/// The real delay under the state; a tap tests again.
class _HomeDelay extends StatelessWidget {
  const _HomeDelay({required this.core, required this.palette});

  final CoreController core;
  final _HomePalette palette;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final test = core.lastTest;
    final (text, color) = switch (test) {
      null => (l.testConnection, palette.muted),
      final t when !t.ok => (l.testFailed, palette.error),
      final t => (l.milliseconds(t.responseMs), delayColor(t.responseMs)),
    };
    return Tooltip(
      message: '${l.realDelay} · ${l.testConnection}',
      child: GlassContainer(
        useOwnLayer: true,
        padding: EdgeInsets.zero,
        shape: const LiquidRoundedSuperellipse(borderRadius: 999),
        settings: EvolithGlass.pillSettings(dark: palette.dark),
        child: Material(
          type: MaterialType.transparency,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: core.testing
                ? null
                : () => runShowingErrors(context, core.runTest),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (core.testing)
                    const SizedBox.square(
                      dimension: 12,
                      child: CircularProgressIndicator(strokeWidth: 1.5),
                    )
                  else
                    Icon(Icons.bolt_rounded, size: 16, color: color),
                  const SizedBox(width: 4),
                  Text(
                    text,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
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

/// Compact Liquid Glass theme toggle button (Dark / Light) in the top bar.
class _ThemeToggleButton extends StatelessWidget {
  const _ThemeToggleButton({required this.settings, required this.palette});

  final AppSettings settings;
  final _HomePalette palette;

  @override
  Widget build(BuildContext context) {
    final dark = palette.dark;
    return GlassButton.custom(
      useOwnLayer: true,
      width: 34,
      height: 34,
      shape: const LiquidOval(),
      settings: EvolithGlass.pillSettings(dark: dark),
      onTap: () =>
          settings.update(themeMode: dark ? ThemeMode.light : ThemeMode.dark),
      child: Center(
        child: UIcon(
          dark ? UIcons.sun : UIcons.moon,
          size: 16,
          color: palette.text,
        ),
      ),
    );
  }
}

/// Hexagonal frosted glass Power button modeled after the user's SVG shield,
/// with adaptive dark/light/state colors and a gentle breathing glow when active.
class _PowerOrb extends StatefulWidget {
  const _PowerOrb({
    required this.palette,
    this.scale = 1,
    this.autofocus = false,
    required this.on,
    required this.accent,
    required this.busy,
    required this.tooltip,
    required this.onPressed,
  });

  final _HomePalette palette;
  final double scale;
  final bool autofocus;
  final bool on;
  final Color accent;
  final bool busy;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  State<_PowerOrb> createState() => _PowerOrbState();
}

class _PowerOrbState extends State<_PowerOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  bool _pressed = false;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    if (widget.on) _glow.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _PowerOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.on != oldWidget.on) {
      if (widget.on) {
        _glow.repeat(reverse: true);
      } else {
        _glow.stop();
        _glow.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final scale = widget.scale;
    final on = widget.on;
    final accent = widget.accent;
    final busy = widget.busy;
    final w = 158.0 * scale;
    final h = 179.0 * scale;
    final tapScale = _pressed
        ? 0.94
        : _hovered
        ? 1.03
        : 1.0;

    final iconColor = p.dark
        ? (on ? Colors.white : const Color(0xFFE2E6F0))
        : (on ? accent : const Color(0xFF1F2533));

    return Tooltip(
      message: widget.tooltip,
      child: Focus(
        autofocus: widget.autofocus,
        child: MouseRegion(
          cursor: busy ? SystemMouseCursors.basic : SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTapDown: busy ? null : (_) => setState(() => _pressed = true),
            onTapUp: busy ? null : (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: busy ? null : widget.onPressed,
            child: AnimatedScale(
              scale: tapScale,
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              child: AnimatedBuilder(
                animation: _glow,
                builder: (context, child) {
                  final breath = on
                      ? (0.55 +
                            0.45 * Curves.easeInOutSine.transform(_glow.value))
                      : 0.22;
                  return SizedBox(
                    width: w,
                    height: h,
                    child: Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        // Soft ambient state glow behind the hex shield.
                        Container(
                          width: w * 0.92,
                          height: h * 0.92,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(
                                  alpha: on
                                      ? (p.dark ? 0.28 : 0.22) * breath
                                      : (p.dark ? 0.14 : 0.08),
                                ),
                                blurRadius: on ? 38 : 22,
                                spreadRadius: on ? 2 : 0,
                              ),
                            ],
                          ),
                        ),
                        // Frosted glass inner hexagon.
                        ClipPath(
                          clipper: _HexShieldClipper(),
                          child: BackdropFilter(
                            filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 450),
                              curve: Curves.easeOutCubic,
                              width: w,
                              height: h,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: p.dark
                                      ? (on
                                            ? [
                                                Color.lerp(
                                                  const Color(0xFF1A2430),
                                                  accent,
                                                  0.34,
                                                )!.withValues(alpha: 0.90),
                                                Color.lerp(
                                                  const Color(0xFF121824),
                                                  accent,
                                                  0.18,
                                                )!.withValues(alpha: 0.92),
                                                const Color(0xFF0D1018)
                                                    .withValues(alpha: 0.96),
                                              ]
                                            : [
                                                const Color(0xFF212636)
                                                    .withValues(alpha: 0.90),
                                                const Color(0xFF151924)
                                                    .withValues(alpha: 0.94),
                                                const Color(0xFF0E1017)
                                                    .withValues(alpha: 0.98),
                                              ])
                                      : (on
                                            ? [
                                                Color.lerp(
                                                  const Color(0xFFE6F9F2),
                                                  accent,
                                                  0.22,
                                                )!.withValues(alpha: 0.92),
                                                Color.lerp(
                                                  const Color(0xFFF3F8FF),
                                                  accent,
                                                  0.10,
                                                )!.withValues(alpha: 0.86),
                                              ]
                                            : [
                                                const Color(0xFFE8EEFA)
                                                    .withValues(alpha: 0.92),
                                                const Color(0xFFF6F8FD)
                                                    .withValues(alpha: 0.84),
                                              ]),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Double-layered specular rim from the SVG.
                        CustomPaint(
                          size: Size(w, h),
                          painter: _HexShieldBorderPainter(
                            accent: accent,
                            on: on,
                            dark: p.dark,
                            breath: breath,
                          ),
                        ),
                        // Crisp Power glyph (or subtle spinner when switching).
                        if (busy)
                          SizedBox.square(
                            dimension: 34 * scale,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: iconColor,
                            ),
                          )
                        else
                          CustomPaint(
                            size: Size(54 * scale, 54 * scale),
                            painter: _PowerGlyphPainter(color: iconColor),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Builds the rounded hexagonal shield path in a 516x585 coordinate space.
Path _hexShieldPath(Size size, {double inset = 0}) {
  final sx = size.width / 516.0;
  final sy = size.height / 585.0;
  // Clean symmetric rounded hexagon matching the SVG proportions.
  final cx = 258.0 * sx;
  final topY = (20.0 + inset) * sy;
  final botY = (565.0 - inset) * sy;
  final leftX = (14.0 + inset) * sx;
  final rightX = (502.0 - inset) * sx;
  final upperY = (158.0 + inset * 0.5) * sy;
  final lowerY = (427.0 - inset * 0.5) * sy;
  final pts = [
    Offset(cx, topY),
    Offset(rightX, upperY),
    Offset(rightX, lowerY),
    Offset(cx, botY),
    Offset(leftX, lowerY),
    Offset(leftX, upperY),
  ];
  final r = 46.0 * math.min(sx, sy);
  final path = Path();
  for (var i = 0; i < pts.length; i++) {
    final prev = pts[(i - 1 + pts.length) % pts.length];
    final curr = pts[i];
    final next = pts[(i + 1) % pts.length];
    final v1 = (prev - curr);
    final v2 = (next - curr);
    final p1 = curr + v1 / v1.distance * r;
    final p2 = curr + v2 / v2.distance * r;
    if (i == 0) {
      path.moveTo(p1.dx, p1.dy);
    } else {
      path.lineTo(p1.dx, p1.dy);
    }
    path.quadraticBezierTo(curr.dx, curr.dy, p2.dx, p2.dy);
  }
  path.close();
  return path;
}

class _HexShieldClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => _hexShieldPath(size, inset: 14);

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _HexShieldBorderPainter extends CustomPainter {
  _HexShieldBorderPainter({
    required this.accent,
    required this.on,
    required this.dark,
    required this.breath,
  });

  final Color accent;
  final bool on;
  final bool dark;
  final double breath;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = _hexShieldPath(size, inset: 2);
    final inner = _hexShieldPath(size, inset: 14);

    final outerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = on ? 2.2 : 1.5
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          on
              ? accent.withValues(alpha: 0.82 * breath)
              : (dark ? const Color(0xFF343B50) : const Color(0xFFB8CCE6)),
          on
              ? Color.lerp(
                  accent,
                  const Color(0xFF6366F1),
                  0.35,
                )!.withValues(alpha: 0.25)
              : (dark
                    ? const Color(0xFF191D29)
                    : Colors.white.withValues(alpha: 0.25)),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(outer, outerPaint);

    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          dark
              ? const Color(0xFF31384D).withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.70),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(inner, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _HexShieldBorderPainter old) =>
      old.accent != accent ||
      old.on != on ||
      old.dark != dark ||
      old.breath != breath;
}

/// Crisp Power glyph matching the SVG's vertical bar + open circular arc.
class _PowerGlyphPainter extends CustomPainter {
  _PowerGlyphPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final stroke = size.width * 0.105;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    // Vertical bar
    canvas.drawLine(
      Offset(cx, cy - size.height * 0.34),
      Offset(cx, cy - size.height * 0.02),
      paint,
    );

    // Open circular arc
    final r = size.width * 0.32;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy + size.height * 0.04), radius: r),
      -math.pi * 0.30,
      math.pi * 1.60,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _PowerGlyphPainter old) => old.color != color;
}

/// Wavy closed lines around the center, like the contours of a map, fading
/// outwards.
class _Contours extends CustomPainter {
  _Contours({required this.color, required this.alpha});

  final Color color;
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    const lines = 7;
    for (var i = 0; i < lines; i++) {
      final base = 112.0 + i * 22;
      final amp = 3.0 + i * 1.6;
      final path = Path();
      for (var k = 0; k <= 120; k++) {
        final a = k / 120 * 2 * math.pi;
        final r =
            base +
            amp * math.sin(3 * a + i * 0.8) +
            amp * 0.5 * math.sin(5 * a - i * 0.5);
        final point = center + Offset(math.cos(a) * r, math.sin(a) * r);
        k == 0
            ? path.moveTo(point.dx, point.dy)
            : path.lineTo(point.dx, point.dy);
      }
      path.close();
      paint.color = color.withValues(alpha: alpha * (1 - i / lines));
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_Contours old) => old.color != color || old.alpha != alpha;
}

/// The data used of the active account: a ring that fills as it is used,
/// in the quota's color, and the amount in large type.
class _HomeData extends StatelessWidget {
  const _HomeData({
    required this.status,
    required this.palette,
    this.settings,
    this.onTap,
    this.compact = false,
  });

  final CoreStatus status;
  final _HomePalette palette;

  /// Its own count of the month's traffic, for an account that does not
  /// say how much it used.
  final AppSettings? settings;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = palette;
    final muted = theme.textTheme.bodySmall?.copyWith(color: p.muted);
    final a = status.activeAccount;
    final usage = a?.usage;
    // What the card counts: the account's own usage when it says; else, for
    // an account, this app's count of the month against 50 GB.
    final counted = _countedUsage(status, settings);
    Widget body;
    if (counted == null) {
      body = Row(
        children: [
          Icon(
            a == null
                ? Icons.person_add_alt_rounded
                : Icons.all_inclusive_rounded,
            color: p.muted,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              a == null
                  ? l.noActiveAccount
                  : usage == null
                  ? l.quotaNotRead
                  : l.unlimited,
              style: theme.textTheme.titleMedium?.copyWith(color: p.text),
            ),
          ),
        ],
      );
    } else {
      final used = counted.$1.clamp(0, counted.$2);
      final fraction = counted.$2 == 0 ? 0.0 : used / counted.$2;
      final color = quotaColor(fraction * 100, status.thresholdPercent);
      body = Row(
        children: [
          SizedBox.square(
            dimension: _homeCardContent(compact),
            child: CustomPaint(
              painter: _QuotaRing(
                value: fraction,
                color: color,
                track: p.text.withValues(alpha: 0.08),
              ),
              child: Center(
                child: Text(
                  ltr('${(fraction * 100).round()}%'),
                  style:
                      (compact
                              ? theme.textTheme.labelMedium
                              : theme.textTheme.titleSmall)
                          ?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: p.text,
                          ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.dataUsedTitle, style: muted),
                Text(
                  formatBytes(used),
                  style:
                      (compact
                              ? theme.textTheme.titleLarge
                              : theme.textTheme.headlineSmall)
                          ?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: p.text,
                          ),
                ),
                Text(
                  [
                    l.dataLeftOf(formatBytes(counted.$2)),
                    if (counted.$3 != null)
                      l.resets(formatDate(l, counted.$3!)),
                  ].join(' · '),
                  style: muted,
                ),
              ],
            ),
          ),
        ],
      );
    }
    return _HomeCard(
      palette: p,
      onTap: onTap,
      compact: compact,
      child: Row(
        children: [
          Expanded(child: body),
          Icon(Icons.chevron_right_rounded, color: p.muted),
        ],
      ),
    );
  }
}

class _QuotaRing extends CustomPainter {
  _QuotaRing({required this.value, required this.color, required this.track});

  final double value;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 6.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, paint..color = track);
    if (value > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * value.clamp(0.0, 1.0),
        false,
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_QuotaRing old) =>
      old.value != value || old.color != color || old.track != track;
}

/// The proxy's address on the local network, for other devices; a tap
/// copies it.
class _LanChip extends StatefulWidget {
  const _LanChip({required this.port});

  final int port;

  @override
  State<_LanChip> createState() => _LanChipState();
}

class _LanChipState extends State<_LanChip> {
  String? _ip;

  @override
  void initState() {
    super.initState();
    lanAddress().then((ip) {
      if (mounted) setState(() => _ip = ip);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final ip = _ip;
    if (ip == null) return const SizedBox.shrink();
    final address = '$ip:${widget.port}';
    return ActionChip(
      avatar: const Icon(Icons.lan_outlined, size: 18),
      label: Text(l.lanAddress(ltr(address))),
      onPressed: () {
        Clipboard.setData(ClipboardData(text: address));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l.copied(address)),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      },
    );
  }
}

/// Refusals dismissed in this session, by [Notice.key]; a newer refusal of
/// the same kind shows again.
final _dismissedNotices = <String>{};

/// Notes on requests the proxy refused in the last minutes: a port
/// Mozilla's proxy does not connect to, or UDP.
class _Notices extends StatefulWidget {
  const _Notices({required this.notices});

  final List<Notice> notices;

  @override
  State<_Notices> createState() => _NoticesState();
}

class _NoticesState extends State<_Notices> {
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final shown = [
      for (final n in widget.notices)
        if (!_dismissedNotices.contains(n.key) &&
            (n.kind == 'port' || n.kind == 'command'))
          n,
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (final n in shown)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Container(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 10),
              decoration: BoxDecoration(
                color: StatusColors.busy.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: StatusColors.busy.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.info_outline_rounded,
                      color: StatusColors.busy,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          n.kind == 'port'
                              ? l.noticePort(n.detail)
                              : l.noticeCommand,
                          style: theme.textTheme.bodySmall,
                        ),
                        if (n.last != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            [
                              l.noticeTimes(n.count, formatAgo(l, n.last!)),
                              if (n.hosts.isNotEmpty) n.hosts.join(', '),
                            ].join(' · '),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l.dismiss,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, size: 16),
                    onPressed: () =>
                        setState(() => _dismissedNotices.add(n.key)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A newer version on GitHub. The desktop apps (Windows, Linux, macOS)
/// install it themselves: Update downloads it (its progress shows here),
/// then the app closes and opens again as the new version; on Android it
/// downloads here and Update opens Android's installer (or, with Update in
/// the app off, Download opens the browser; Updates).
/// After an update, what it did. Closed, a version's notice stays away
/// until a later version.
class _UpdateNotice extends StatelessWidget {
  const _UpdateNotice({
    required this.core,
    required this.settings,
    required this.palette,
  });

  final CoreController core;
  final AppSettings settings;
  final _HomePalette palette;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      Updates.available,
      Updates.failure,
      Updates.resultSeen,
    ]),
    builder: (context, _) {
      final l = AppLocalizations.of(context);
      final update = core.status?.update;
      final release = Updates.available.value;
      final last = update?.last;
      if (last != null &&
          !Updates.resultSeen.value &&
          release?.mandatory != true) {
        return _UpdateBanner(
          palette: palette,
          icon: last.ok ? Icons.check_circle_rounded : Icons.history_rounded,
          text: last.ok ? l.updateDone(last.to) : l.updateRolledBack(last.to),
          tooltip: last.error,
          problem: !last.ok,
          onClose: () => Updates.resultSeen.value = true,
        );
      }
      if (release == null ||
          (!release.mandatory && release.version == settings.dismissedUpdate)) {
        return const SizedBox.shrink();
      }
      final VoidCallback? dismiss = release.mandatory
          ? null
          : () => settings.update(dismissedUpdate: release.version);
      if (update == null) {
        return _UpdateBanner(
          palette: palette,
          icon: Icons.system_update_rounded,
          text: release.mandatory
              ? l.updateRequired(release.version)
              : l.updateAvailable(release.version),
          problem: release.mandatory,
          action: release.url.isEmpty
              ? null
              : (
                  label: l.download,
                  icon: Icons.download_rounded,
                  onPressed: () => openDownload(context, release),
                ),
          onClose: dismiss,
        );
      }
      final mine = update.version == release.version;
      if (mine && (update.downloading || update.installing)) {
        return _UpdateBanner(
          palette: palette,
          icon: Icons.downloading_rounded,
          text: update.downloading
              ? l.updateDownloading(release.version)
              : l.updateInstalling(release.version),
          busy: true,
          progress: update.downloading ? update.progress : null,
        );
      }
      final failure =
          Updates.failure.value ??
          (mine && update.failed ? update.error : null);
      if (failure != null) {
        return _UpdateBanner(
          palette: palette,
          icon: Icons.error_outline_rounded,
          text: l.updateFailed(release.version),
          tooltip: failure,
          problem: true,
          action: (
            label: l.tryAgain,
            icon: Icons.refresh_rounded,
            onPressed: () => Updates.update(release),
          ),
          onClose: dismiss,
        );
      }
      return _UpdateBanner(
        palette: palette,
        icon: Icons.system_update_rounded,
        problem: release.mandatory,
        text: release.mandatory
            ? l.updateRequired(release.version)
            : mine && update.ready
            ? l.updateReady(release.version)
            : l.updateAvailable(release.version),
        action: (
          label: l.updateNow,
          icon: Icons.system_update_alt_rounded,
          onPressed: () => Updates.update(release),
        ),
        onClose: dismiss,
      );
    },
  );
}

/// The update notice's look: a rounded bar in the connected color (amber
/// for a problem, with the core's reason on hover), a button, a close
/// button, and a progress bar under the text while busy.
class _UpdateBanner extends StatelessWidget {
  const _UpdateBanner({
    required this.palette,
    required this.icon,
    required this.text,
    this.tooltip = '',
    this.problem = false,
    this.action,
    this.busy = false,
    this.progress,
    this.onClose,
  });

  final _HomePalette palette;
  final IconData icon;
  final String text;
  final String tooltip;
  final bool problem;
  final ({String label, IconData icon, VoidCallback onPressed})? action;

  /// A bar under the text: the download's [progress], or under way
  /// (null).
  final bool busy;
  final double? progress;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = palette;
    final color = problem ? StatusColors.busy : p.connected;
    final action = this.action;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: color.withValues(alpha: p.dark ? 0.16 : 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: color.withValues(alpha: 0.4)),
        ),
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            14,
            6,
            onClose == null ? 14 : 6,
            6,
          ),
          child: Row(
            children: [
              // The notice with its button is one place to choose: a
              // remote's down arrow from the switch reaches it (the button
              // alone stands aside, out of the arrow's line), and OK runs
              // the button's action; right goes on to close.
              Expanded(
                child: InkWell(
                  onTap: action?.onPressed,
                  borderRadius: BorderRadius.circular(12),
                  child: Row(
                    children: [
                      Icon(icon, color: color),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Tooltip(
                                message: tooltip,
                                child: Text(
                                  text,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: p.text,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (busy) ...[
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: progress,
                                    minHeight: 4,
                                    color: color,
                                    backgroundColor: color.withValues(
                                      alpha: 0.2,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (action != null) ...[
                        const SizedBox(width: 8),
                        // Solid, in the banner's color: the one thing to
                        // press (focus goes to the whole notice).
                        ExcludeFocus(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: color,
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                              // From the theme, for its font (Vazirmatn in
                              // Persian): a bare style would replace it.
                              textStyle: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: action.onPressed,
                            icon: Icon(action.icon, size: 18),
                            label: Text(action.label),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (onClose != null)
                IconButton(
                  tooltip: l.dismiss,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.close_rounded, size: 18, color: p.muted),
                  onPressed: onClose,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// TUN mode refused a program's UDP that looks like a call or a game (on a port
/// Mozilla does not carry): the program by name. Sending its UDP directly is
/// chosen in the TUN settings, on purpose: a button here could be pressed without
/// knowing what it gives away. Once seen, the card goes after a minute, and stays
/// away while the same program is the one refused and the TUN runs.
class _UdpNotice extends StatefulWidget {
  const _UdpNotice({
    required this.status,
    required this.settings,
    required this.palette,
  });

  final CoreStatus status;
  final AppSettings settings;
  final _HomePalette palette;

  @override
  State<_UdpNotice> createState() => _UdpNoticeState();
}

class _UdpNoticeState extends State<_UdpNotice> {
  static const _showFor = Duration(seconds: 60);

  /// The program the card is out for, and whether its minute is over; the
  /// minute starts when the card can first be seen (the window is shown, the
  /// app in front), also when the home page is built again meanwhile.
  static String? _shownFor;
  static bool _over = false;
  static Timer? _minute;
  static final _changed = ValueNotifier(0);

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _changed.addListener(_rebuild);
    // Shown from the tray, or the app brought to the front: seen now.
    _lifecycle = AppLifecycleListener(onStateChange: (_) => _rebuild());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _changed.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  /// Whether the user can see the home page now.
  static bool get _seen {
    final state = WidgetsBinding.instance.lifecycleState;
    return (state == AppLifecycleState.resumed ||
            state == AppLifecycleState.inactive) &&
        !Updates.windowHidden();
  }

  /// Whether to show the card for [program] ("" for none) now.
  bool _visible(String program) {
    if (program.isEmpty) {
      // The TUN stopped, or the program skips the VPN now: a later refusal
      // shows again.
      _shownFor = null;
      _over = false;
      _minute?.cancel();
      _minute = null;
      return false;
    }
    if (program != _shownFor) {
      _shownFor = program;
      _over = false;
      _minute?.cancel();
      _minute = null;
    }
    if (!_over && _minute == null && _seen) {
      _minute = Timer(_showFor, () {
        _over = true;
        _changed.value++;
      });
    }
    return !_over;
  }

  /// A program by the name people know: without ".exe".
  static String _label(String program) => program.toLowerCase().endsWith('.exe')
      ? program.substring(0, program.length - 4)
      : program;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.settings,
    builder: (context, _) {
      final status = widget.status, settings = widget.settings;
      final tun = status.tun;
      final refused = status.tunMode && tun != null && tun.on
          ? tun.refusedUdp
          : '';
      if (!_visible(refused) ||
          !tun!.programsSupported ||
          !settings.udpNotice) {
        return const SizedBox.shrink();
      }
      final program = refused;
      final l = AppLocalizations.of(context);
      final theme = Theme.of(context);
      final p = widget.palette;
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: StatusColors.busy.withValues(alpha: p.dark ? 0.16 : 0.12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: StatusColors.busy.withValues(alpha: 0.4)),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 6, 8),
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: StatusColors.busy,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l.udpNoticeBody(ltr(_label(program))),
                    style: theme.textTheme.bodyMedium?.copyWith(color: p.text),
                  ),
                ),
                const SizedBox(width: 8),
                // The style starts from the theme, for its font.
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: p.muted,
                    visualDensity: VisualDensity.compact,
                    textStyle: theme.textTheme.labelLarge,
                  ),
                  onPressed: () => settings.update(udpNotice: false),
                  icon: const Icon(Icons.visibility_off_outlined, size: 18),
                  label: Text(l.dontShowAgain),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// When the user connects and the active account is nearly used up with
/// no other account to take over: adding an account gives another month's
/// data. Shown once per connection, for a minute; closed, it stays away for
/// a day.
class _LowQuotaNotice extends StatefulWidget {
  const _LowQuotaNotice({
    required this.core,
    required this.status,
    required this.settings,
    required this.connected,
    required this.palette,
  });

  final CoreController core;
  final CoreStatus status;
  final AppSettings settings;
  final bool connected;
  final _HomePalette palette;

  @override
  State<_LowQuotaNotice> createState() => _LowQuotaNoticeState();
}

class _LowQuotaNoticeState extends State<_LowQuotaNotice> {
  /// Below this much left, the account is running out.
  static const _left = 5 << 30;
  static const _showFor = Duration(seconds: 60);
  static const _quiet = Duration(hours: 24);

  /// The connection it was shown for (the proxy's start), and whether its
  /// minute is over: once per connection, also when the home page is
  /// built again meanwhile.
  static DateTime? _shownFor;
  static bool _started = false;
  static bool _over = false;
  static Timer? _minute;
  static final _changed = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    _changed.addListener(_rebuild);
  }

  @override
  void dispose() {
    _changed.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  bool get _due {
    final active = widget.status.activeAccount;
    final usage = active?.usage;
    if (!widget.connected || active == null || usage == null) return false;
    if (usage.unlimited || usage.limitBytes == 0) return false;
    if (usage.remainingBytes >= _left) return false;
    // Another account that can take over: the app moves to it by itself.
    final others = widget.core.accounts?.accounts ?? const <Account>[];
    final spare = others.any(
      (a) =>
          a.id != active.id &&
          a.enabled &&
          a.status == AccountStatus.ready &&
          (a.usage?.unlimited == true ||
              (a.usage?.remainingBytes ?? 0) >= _left),
    );
    if (spare) return false;
    final closed = widget.settings.lowQuotaDismissedAt;
    return closed == null || DateTime.now().difference(closed) >= _quiet;
  }

  /// Whether to show it now; the minute starts at the first look of a
  /// connection.
  bool _visible() {
    if (!_due) return false;
    final connection = widget.status.proxy?.startedAt;
    if (!_started || _shownFor != connection) {
      _started = true;
      _shownFor = connection;
      _over = false;
      _minute?.cancel();
      _minute = Timer(_showFor, () {
        _over = true;
        _changed.value++;
      });
    }
    return !_over;
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible()) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = widget.palette;
    final usage = widget.status.activeAccount!.usage!;
    String rounded(int bytes) => formatBytes(bytes).replaceAll('.0 ', ' ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: StatusColors.busy.withValues(alpha: p.dark ? 0.16 : 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: StatusColors.busy.withValues(alpha: 0.4)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.data_usage_rounded,
                      color: StatusColors.busy,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l.lowQuotaNotice(rounded(usage.limitBytes)),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: p.text,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l.close,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded, size: 18, color: p.muted),
                    onPressed: () {
                      widget.settings.update(
                        lowQuotaDismissedAt: DateTime.now(),
                      );
                      setState(() {});
                    },
                  ),
                ],
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: () =>
                      startAddAccount(context, widget.core, widget.settings),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: Text(l.addAccount),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
