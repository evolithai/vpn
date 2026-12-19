import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_settings.dart';
import '../core/account_subscription.dart';
import '../core/android_core.dart';
import '../core/connection_tools_controller.dart';
import '../core/core_controller.dart';
import '../desktop/desktop_bridge.dart';
import '../electron/services/engine_client_factory.dart';
import '../electron/state/app_controller.dart';
import '../l10n/app_localizations.dart';
import 'about_page.dart';
import 'account_card.dart';
import 'announcement_panel.dart';
import 'connection_tools_page.dart';
import 'electron_pages.dart';
import 'overview_page.dart';
import 'pill_nav.dart';
import 'servers_page.dart';
import 'settings_page.dart';
import 'split_tunneling_page.dart';
import 'uicons.dart';
import 'widgets.dart';

/// Unified 3-tab shell (Home, Servers, Settings) used on both mobile and
/// desktop. Accounts and Logs are removed from navigation.
class MobileShell extends StatefulWidget {
  const MobileShell({
    super.key,
    required this.core,
    required this.settings,
    required this.banner,
    this.noCore,
  });

  final CoreController core;
  final AppSettings settings;
  final Widget? banner;
  final Widget? noCore;

  @override
  State<MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends State<MobileShell> {
  int _tab = 0;
  late final AppController _electron;
  late final ConnectionToolsController _tools;
  late final AccountSubscriptionController _account;
  final Set<int> _visitedTabs = <int>{0};
  bool _electronBootstrapped = false;
  bool _backPromptVisible = false;
  Timer? _backPromptTimer;

  @override
  void initState() {
    super.initState();
    _electron = AppController(createDefaultEngineClient());
    _electron.addListener(_onElectronChanged);
    _account = AccountSubscriptionController(settings: widget.settings);
    _account.addListener(_onAccountChanged);
    unawaited(_account.refreshPolicies());
    _tools = ConnectionToolsController(
      core: widget.core,
      settings: widget.settings,
      electron: _electron,
    );
    unawaited(_tools.refreshAll());
    AndroidCore.homeRequests.addListener(_openHome);
    widget.settings.addListener(_onSettingsChanged);
    // Coming back to the app after a Quick Settings connection must show the
    // live Electron state immediately, not wait for the next poll.
    _lifecycle = AppLifecycleListener(onResume: _onAppResume);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ensureElectronBootstrapped();
      if (widget.settings.file != null && !widget.settings.languagePicked) {
        unawaited(_showFirstRunLanguageDialog());
      }
    });
  }

  Future<void> _showFirstRunLanguageDialog() async {
    final initial = widget.settings.language.isNotEmpty
        ? widget.settings.language
        : AppLocalizations.of(context).localeName;
    var selected = AppSettings.supportedLanguages.contains(initial)
        ? initial
        : 'en';
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, anim, secondaryAnim) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final l = AppLocalizations.of(ctx);
            final theme = Theme.of(ctx);
            final scheme = theme.colorScheme;
            final dark = theme.brightness == Brightness.dark;
            final cardBg = dark ? const Color(0xFF171B26) : Colors.white;
            return PopScope(
              canPop: false,
              child: Center(
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    constraints: const BoxConstraints(
                      maxWidth: 350,
                      maxHeight: 480,
                    ),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: dark
                            ? Colors.white.withValues(alpha: 0.14)
                            : Colors.black.withValues(alpha: 0.08),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: dark ? 0.45 : 0.18,
                          ),
                          blurRadius: 28,
                          offset: const Offset(0, 12),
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
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFF3A5A8C)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.translate_rounded,
                                color: Color(0xFF3A5A8C),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l.chooseLanguageTitle,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    l.chooseLanguageSubtitle,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontSize: 11.5,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Flexible(
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: AppSettings.supportedLanguages.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 6),
                            itemBuilder: (_, idx) {
                              final code = AppSettings.supportedLanguages[idx];
                              final active = selected == code;
                              return InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () {
                                  setModalState(() => selected = code);
                                  widget.settings.update(language: code);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? const Color(0xFF3A5A8C)
                                            .withValues(alpha: dark ? 0.28 : 0.12)
                                        : (dark
                                              ? Colors.white
                                                  .withValues(alpha: 0.05)
                                              : const Color(0xFFF3F5F8)),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: active
                                          ? const Color(0xFF3A5A8C)
                                          : Colors.transparent,
                                      width: 1.2,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          languageNames[code] ?? code,
                                          style: (languageStyle(code) ??
                                                  theme.textTheme.bodyMedium)
                                              ?.copyWith(
                                            fontSize: 13.5,
                                            fontWeight: active
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      if (active)
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          size: 18,
                                          color: Color(0xFF3A5A8C),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 42,
                          child: FilledButton(
                            onPressed: () {
                              widget.settings.update(
                                language: selected,
                                languagePicked: true,
                              );
                              Navigator.of(ctx).pop();
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF3A5A8C),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              l.continueLabel,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
      transitionBuilder: (ctx, anim, secondaryAnim, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  AppLifecycleListener? _lifecycle;

  void _onAppResume() => unawaited(_syncAfterResume());

  Future<void> _syncAfterResume() async {
    if (Platform.isIOS) return;
    await _electron.refreshSnapshot(silent: true);
    if (!mounted || !_electron.initialized) return;
    if (_electron.snapshot.isConnected || _electron.snapshot.isTransitional) {
      if (widget.settings.engineMode != EngineMode.electron) {
        widget.settings.update(engineMode: EngineMode.electron);
      }
      return;
    }
    // A launch without a network leaves the default account unprovisioned;
    // the next time the app comes back is a good moment to try again.
    unawaited(_electron.ensureSilentAutoWarpReady());
  }

  void _onElectronChanged() {
    if (!mounted) return;
    if ((_electron.snapshot.isConnected || _electron.snapshot.isTransitional) &&
        widget.settings.engineMode != EngineMode.electron) {
      widget.settings.update(engineMode: EngineMode.electron);
    }
  }

  void _onAccountChanged() {
    if (!mounted) return;
    // Never hide a live Electron session: a VPN started from Quick Settings
    // while the app was closed must stay visible and disconnectable even when
    // the saved token is missing or expired. Wait until Electron's initial
    // snapshot has been read before gating the mode selector.
    final electronBusy =
        _electron.snapshot.isConnected || _electron.snapshot.isTransitional;
    if (widget.settings.engineMode == EngineMode.electron &&
        _electron.initialized &&
        _electron.initialStatusLoaded &&
        !electronBusy &&
        (!_account.isPro ||
            _account.accessFor('electron') != ModeAccess.full)) {
      widget.settings.update(engineMode: EngineMode.evolith);
    }
    setState(() {});
  }

  void _onSettingsChanged() {
    if (widget.settings.engineMode == EngineMode.electron) {
      _ensureElectronBootstrapped();
    }
    if (_electron.initialized) {
      syncElectronLocale(_electron, widget.settings.locale);
    }
    if (mounted) setState(() {});
  }

  void _ensureElectronBootstrapped() {
    if (Platform.isIOS || _electronBootstrapped) return;
    _electronBootstrapped = true;
    unawaited(
      _electron.initialize().then((_) async {
        if (!_electron.initialized) return;
        syncElectronLocale(_electron, widget.settings.locale);
        // Attach to a session the Quick Settings tile started while the app
        // was closed before deciding that the account needs provisioning.
        await _electron.refreshSnapshot(silent: true);
        if (!mounted) return;
        if (_electron.snapshot.isConnected ||
            _electron.snapshot.isTransitional) {
          // A session started from Quick Settings while the app was closed:
          // show the engine that is actually carrying traffic.
          if (widget.settings.engineMode != EngineMode.electron) {
            widget.settings.update(engineMode: EngineMode.electron);
          }
          return;
        }
        final ok = await _electron.ensureSilentAutoWarpReady();
        if (!ok && mounted) {
          await Future<void>.delayed(const Duration(seconds: 3));
          if (mounted) {
            await _electron.ensureSilentAutoWarpReady();
          }
        }
      }),
    );
  }

  void _openHome() => setState(() => _tab = 0);

  @override
  void dispose() {
    _backPromptTimer?.cancel();
    _lifecycle?.dispose();
    widget.settings.removeListener(_onSettingsChanged);
    AndroidCore.homeRequests.removeListener(_openHome);
    _account.removeListener(_onAccountChanged);
    _electron.removeListener(_onElectronChanged);
    _tools.dispose();
    _account.dispose();
    _electron.dispose();
    super.dispose();
  }

  void _selectTab(int i) {
    if (_tab == i) return;
    setState(() {
      _tab = i;
      _visitedTabs.add(i);
    });
    if (i == 2) {
      _tools.startPolling();
    } else {
      _tools.stopPolling();
    }
    if (i == 3) {
      unawaited(_account.refreshPolicies());
    }
  }

  void _handleRootBack() {
    if (_tab != 0) {
      _selectTab(0);
      return;
    }
    if (_backPromptVisible) {
      _backPromptTimer?.cancel();
      setState(() => _backPromptVisible = false);
      SystemNavigator.pop();
      return;
    }
    _backPromptTimer?.cancel();
    setState(() => _backPromptVisible = true);
    _backPromptTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _backPromptVisible = false);
    });
  }

  /// Opens [page] under a compact top bar named [title].
  void _push(String title, Widget Function() page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ListenableBuilder(
          listenable: widget.core,
          builder: (context, _) {
            final dark = Theme.of(context).brightness == Brightness.dark;
            return Scaffold(
              extendBodyBehindAppBar: true,
              appBar: AppBar(
                title: Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                centerTitle: true,
                elevation: 0,
                scrolledUnderElevation: 0,
                backgroundColor: Colors.transparent,
              ),
              body: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: dark
                        ? const [Color(0xFF101219), Color(0xFF07080C)]
                        : const [Color(0xFFF6F7FC), Color(0xFFEBEEF7)],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: OwnTopBar(child: _readable(page())),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  static Widget _readable(Widget page) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 680),
      child: page,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final core = widget.core;
    final settings = widget.settings;

    void openServers() => setState(() => _tab = 1);
    void openConnection() => _push(
      l.sectionConnection,
      () => SettingsPage(
        core: core,
        settings: settings,
        section: SettingsSection.connection,
      ),
    );
    void openUpstreamProxy() => _push(
      l.upstreamProxy,
      () => SettingsPage(
        core: core,
        settings: settings,
        section: SettingsSection.upstreamProxy,
      ),
    );

    return PopScope(
      canPop: !Platform.isAndroid && _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleRootBack();
      },
      child: Stack(
        children: [
          Scaffold(
            extendBody: true,
            body: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: Theme.of(context).brightness == Brightness.dark
                      ? const [Color(0xFF101219), Color(0xFF07080C)]
                      : const [Color(0xFFF6F7FC), Color(0xFFEBEEF7)],
                ),
              ),
              child: SafeArea(
                top:
                    _tab != 0 || widget.noCore != null || widget.banner != null,
                bottom: false,
                child: AnnouncementOverlay(
                  settings: settings,
                  onOpenUpdates: () =>
                      _push(l.checkUpdates, () => AboutPage(core: core)),
                  child: Column(
                    children: [
                      if (Platform.isWindows) const _WindowsTitleBar(),
                      ?widget.banner,
                      Expanded(
                        child: widget.noCore != null
                            ? widget.noCore!
                            : IndexedStack(
                                index: _tab,
                                children: [
                                  RepaintBoundary(
                                    child: OverviewPage(
                                      core: core,
                                      settings: settings,
                                      electron: _electron,
                                      tools: _tools,
                                      account: _account,
                                      onOpenMultiLinkSettings: () =>
                                          _selectTab(2),
                                      onOpenSettings: () => _selectTab(3),
                                      onOpenServers: openServers,
                                      onOpenConnection: openConnection,
                                      onOpenUpstreamProxy: openUpstreamProxy,
                                      phone: true,
                                    ),
                                  ),
                                  RepaintBoundary(
                                    child: _visitedTabs.contains(1)
                                        ? _readable(
                                            settings.engineMode ==
                                                    EngineMode.electron
                                                ? ElectronServersPage(
                                                    controller: _electron,
                                                  )
                                                : ServersPage(
                                                    core: core,
                                                    settings: settings,
                                                    account: _account,
                                                    onOpenSettings: () =>
                                                        _selectTab(3),
                                                  ),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                  RepaintBoundary(
                                    child: _visitedTabs.contains(2)
                                        ? _readable(
                                            ConnectionToolsPage(
                                              controller: _tools,
                                              onGoHome: _openHome,
                                              account: _account,
                                              onOpenSettings: () =>
                                                  _selectTab(3),
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                  RepaintBoundary(
                                    child: _visitedTabs.contains(3)
                                        ? _readable(
                                            _SettingsList(
                                              onOpenServers: openServers,
                                              push: _push,
                                              core: core,
                                              settings: settings,
                                              electron: _electron,
                                              account: _account,
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            bottomNavigationBar: _themed(
              context,
              home:
                  _tab == 0 &&
                  widget.noCore == null &&
                  Theme.of(context).brightness == Brightness.dark,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: PillNavBar(
                    items: [
                      (
                        UIcon(UIcons.home, size: 20),
                        UIcon(UIcons.home, size: 20),
                        l.navHome,
                      ),
                      (
                        UIcon(UIcons.globe, size: 20),
                        UIcon(UIcons.globe, size: 20),
                        l.navServers,
                      ),
                      (
                        UIcon(UIcons.sliders, size: 20),
                        UIcon(UIcons.sliders, size: 20),
                        l.navTools,
                      ),
                      (
                        UIcon(UIcons.settings, size: 20),
                        UIcon(UIcons.settings, size: 20),
                        l.navSettings,
                      ),
                    ],
                    selected: _tab,
                    onSelected: _selectTab,
                  ),
                ),
              ),
            ),
          ),
          if (Platform.isAndroid)
            Positioned(
              left: 24,
              right: 24,
              bottom: MediaQuery.paddingOf(context).bottom + 24,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _backPromptVisible ? 1 : 0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: AnimatedScale(
                    scale: _backPromptVisible ? 1 : 0.92,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    child: Center(
                      child: _BackExitPill(message: l.pressBackAgainToExit),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _themed(
    BuildContext context, {
    required bool home,
    required Widget child,
  }) => home
      ? Theme(data: midnightTheme(Theme.of(context)), child: child)
      : child;
}

/// Compact, redesigned Settings hub using UntitledUI SVG icons and Liquid Glass
/// grouped cards.
class _SettingsList extends StatelessWidget {
  const _SettingsList({
    required this.onOpenServers,
    required this.push,
    required this.core,
    required this.settings,
    required this.electron,
    required this.account,
  });

  final VoidCallback onOpenServers;
  final void Function(String title, Widget Function() page) push;
  final CoreController core;
  final AppSettings settings;
  final AppController electron;
  final AccountSubscriptionController account;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    Widget tile(String svg, String title, VoidCallback onTap, {Color? tint}) {
      final c = tint ?? scheme.primary;
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: UIcon(svg, size: 16, color: c),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
              ),
              UIcon(
                UIcons.chevronRight,
                size: 16,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.65),
              ),
            ],
          ),
        ),
      );
    }

    Widget section(
      SettingsSection section,
      String svg,
      String name, {
      Color? tint,
    }) => tile(
      svg,
      name,
      () => push(
        name,
        () => SettingsPage(core: core, settings: settings, section: section),
      ),
      tint: tint,
    );

    return ListView(
      padding: pagePadding(context),
      children: [
        PageTitle(l.settingsTitle),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 6),
          child: Text(
            l.userAccountSection,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ),
        UserAccountCard(account: account),
        const SizedBox(height: 16),
        SettingsGroup(
          title: l.sectionGeneral,
          tiles: [
            section(
              SettingsSection.general,
              UIcons.tune,
              l.sectionGeneral,
              tint: const Color(0xFF8D23DF),
            ),
            tile(
              UIcons.splitTunnel,
              l.splitTunneling,
              () => push(
                l.splitTunneling,
                () => SplitTunnelingPage(
                  core: core,
                  electron: electron,
                  settings: settings,
                ),
              ),
              tint: const Color(0xFF10B981),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (settings.engineMode == EngineMode.electron)
          ElectronSettingsGroups(
            controller: electron,
            core: core,
            settings: settings,
          )
        else ...[
          SettingsGroup(
            title: l.groupNetwork,
            tiles: [
              section(
                SettingsSection.connection,
                UIcons.sliders,
                l.sectionConnection,
                tint: const Color(0xFF3B82F6),
              ),
              section(
                SettingsSection.routing,
                UIcons.route,
                l.sectionRouting,
                tint: const Color(0xFFF59E0B),
              ),
              section(
                SettingsSection.dns,
                UIcons.server,
                l.sectionDns,
                tint: const Color(0xFF06B6D4),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SettingsGroup(
            title: l.sectionBypass,
            tiles: [
              section(
                SettingsSection.warp,
                UIcons.shield,
                l.warp,
                tint: const Color(0xFFF97316),
              ),
              section(
                SettingsSection.relay,
                UIcons.cloud,
                l.apiRelay,
                tint: const Color(0xFF8B5CF6),
              ),
              section(
                SettingsSection.fragment,
                UIcons.scissors,
                l.tlsFragment,
                tint: const Color(0xFFEC4899),
              ),
              section(
                SettingsSection.upstreamProxy,
                UIcons.network,
                l.upstreamProxy,
                tint: const Color(0xFF14B8A6),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        SettingsGroup(
          title: l.groupApp,
          tiles: [
            if (!Platform.isAndroid)
              section(
                SettingsSection.advanced,
                UIcons.cpu,
                l.sectionAdvanced,
                tint: const Color(0xFF64748B),
              ),
            tile(
              UIcons.info,
              l.navAbout,
              () => push(l.navAbout, () => AboutPage(core: core)),
              tint: const Color(0xFF6366F1),
            ),
          ],
        ),
      ],
    );
  }
}

/// Custom Windows window header with Evolith branding, drag-to-move, and
/// sleek minimize / maximize / close controls.
class _WindowsTitleBar extends StatelessWidget {
  const _WindowsTitleBar();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final fg = dark ? const Color(0xFFE5E9F2) : const Color(0xFF1A1E29);
    final subtle = dark ? const Color(0xFF8B93A7) : const Color(0xFF64748B);

    return Container(
      height: 36,
      padding: const EdgeInsetsDirectional.only(start: 12, end: 6),
      decoration: BoxDecoration(
        color: dark
            ? const Color(0xFF0A0C12).withValues(alpha: 0.85)
            : Colors.white.withValues(alpha: 0.72),
        border: Border(
          bottom: BorderSide(
            color: dark
                ? const Color(0xFF1D212E)
                : Colors.black.withValues(alpha: 0.06),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) => DesktopBridge.startDrag(),
              onDoubleTap: DesktopBridge.toggleMaximizeWindow,
              child: Row(
                children: [
                  const AppLogo(size: 17),
                  const SizedBox(width: 8),
                  Text(
                    l.appTitle,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      letterSpacing: 0.2,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
          _WinCaptionButton(
            icon: Icons.remove_rounded,
            color: subtle,
            hoverBg: dark
                ? const Color(0xFF1D2230)
                : Colors.black.withValues(alpha: 0.06),
            onTap: DesktopBridge.minimizeWindow,
          ),
          _WinCaptionButton(
            icon: Icons.crop_square_rounded,
            iconSize: 13,
            color: subtle,
            hoverBg: dark
                ? const Color(0xFF1D2230)
                : Colors.black.withValues(alpha: 0.06),
            onTap: DesktopBridge.toggleMaximizeWindow,
          ),
          _WinCaptionButton(
            icon: Icons.close_rounded,
            color: subtle,
            hoverColor: Colors.white,
            hoverBg: const Color(0xFFE5484D),
            onTap: DesktopBridge.closeWindow,
          ),
        ],
      ),
    );
  }
}

class _WinCaptionButton extends StatefulWidget {
  const _WinCaptionButton({
    required this.icon,
    required this.color,
    required this.hoverBg,
    required this.onTap,
    this.hoverColor,
    this.iconSize = 15,
  });

  final IconData icon;
  final Color color;
  final Color? hoverColor;
  final Color hoverBg;
  final VoidCallback onTap;
  final double iconSize;

  @override
  State<_WinCaptionButton> createState() => _WinCaptionButtonState();
}

class _WinCaptionButtonState extends State<_WinCaptionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 30,
          height: 24,
          margin: const EdgeInsets.only(left: 2),
          decoration: BoxDecoration(
            color: _hovered ? widget.hoverBg : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          alignment: Alignment.center,
          child: Icon(
            widget.icon,
            size: widget.iconSize,
            color: _hovered
                ? (widget.hoverColor ?? widget.color)
                : widget.color,
          ),
        ),
      ),
    );
  }
}

class _BackExitPill extends StatelessWidget {
  const _BackExitPill({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: dark
            ? const Color(0xFF1A1E2B).withValues(alpha: 0.94)
            : Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: dark
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.black.withValues(alpha: 0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.36 : 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: scheme.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            message,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
