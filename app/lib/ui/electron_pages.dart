import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app_settings.dart';
import '../core/core_controller.dart';
import '../electron/core/usque_theme.dart';
import '../electron/models/app_models.dart';
import '../electron/screens/advanced_settings_screen.dart';
import '../electron/screens/home_screen.dart';
import '../electron/screens/network_quality_screen.dart';
import '../electron/screens/onboarding_screen.dart';
import '../electron/screens/per_app_proxy_screen.dart';
import '../electron/screens/profiles_screen.dart';
import '../electron/screens/proxy_screen.dart';
import '../electron/screens/settings_screen.dart' as usque_settings;
import '../electron/state/app_controller.dart';
import '../l10n/app_localizations.dart';
import 'settings_page.dart';
import 'uicons.dart';

/// Maps Evolith's [AppSettings.locale] to Electron's [LocalePreference]
/// and applies it when different, keeping both engines in the same language.
void syncElectronLocale(AppController electron, Locale? locale) {
  final code = locale == null
      ? ''
      : (locale.scriptCode != null && locale.scriptCode!.isNotEmpty
            ? '${locale.languageCode}_${locale.scriptCode}'
            : locale.languageCode);
  final pref = switch (code) {
    '' => LocalePreference.system,
    'en' => LocalePreference.english,
    'fa' => LocalePreference.persian,
    'ar' => LocalePreference.arabic,
    'es' => LocalePreference.spanish,
    'fr' => LocalePreference.french,
    'pt' => LocalePreference.portuguese,
    'ru' => LocalePreference.russian,
    'tr' => LocalePreference.turkish,
    'vi' => LocalePreference.vietnamese,
    'id' => LocalePreference.indonesian,
    'zh' => LocalePreference.simplifiedChinese,
    'zh_Hant' => LocalePreference.traditionalChineseTaiwan,
    _ => LocalePreference.system,
  };
  if (electron.localePreference != pref) {
    electron.setLocale(pref);
  }
}

/// Wraps Electron (WARP) views in Evolith's own [Theme] with harmonized
/// [UsqueTokens], ensuring consistent high-contrast colors, typography, and
/// luxury card styling across light and dark modes.
class ElectronThemeScope extends StatelessWidget {
  const ElectronThemeScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final scheme = base.colorScheme;
    final dark = base.brightness == Brightness.dark;
    final isFa = Localizations.localeOf(context).languageCode == 'fa';
    final evolithCard = dark ? const Color(0xFF161923) : Colors.white;
    final evolithBorder = dark
        ? Colors.white.withValues(alpha: 0.09)
        : Colors.black.withValues(alpha: 0.07);
    final hairlineStrong = dark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.black.withValues(alpha: 0.14);

    final tokens = UsqueTokens(
      canvas: Colors.transparent,
      hairline: evolithBorder,
      hairlineStrong: hairlineStrong,
      brand: scheme.primary,
      brandSoft: scheme.primary.withValues(alpha: dark ? 0.18 : 0.10),
      success: dark ? const Color(0xFF34D399) : const Color(0xFF059669),
      caution: dark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
      danger: scheme.error,
      inbound: dark ? const Color(0xFF34D399) : const Color(0xFF059669),
      outbound: const Color(0xFF4C8DFF),
      ringTrack: dark
          ? Colors.white.withValues(alpha: 0.10)
          : Colors.black.withValues(alpha: 0.08),
      tint: dark ? 0.18 : 0.12,
    );

    final extensions = List<ThemeExtension<dynamic>>.from(
      base.extensions.values.where((ext) => ext is! UsqueTokens),
    )..add(tokens);

    var themed = base.copyWith(
      scaffoldBackgroundColor: Colors.transparent,
      cardColor: evolithCard,
      extensions: extensions,
      cardTheme: base.cardTheme.copyWith(
        color: evolithCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: evolithBorder),
        ),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: dark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.035),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        hintStyle: TextStyle(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: evolithBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: evolithBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: evolithBorder,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        iconTheme: IconThemeData(color: scheme.onSurface),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
    );
    if (isFa) {
      themed = themed.copyWith(
        textTheme: themed.textTheme.apply(fontFamily: 'Vazirmatn'),
        primaryTextTheme: themed.primaryTextTheme.apply(
          fontFamily: 'Vazirmatn',
        ),
      );
    }
    return Theme(data: themed, child: child);
  }
}

/// Home tab content when [EngineMode.electron] is active.
class ElectronHomeView extends StatelessWidget {
  const ElectronHomeView({
    super.key,
    required this.controller,
    required this.modeSelector,
  });

  final AppController controller;
  final Widget modeSelector;

  @override
  Widget build(BuildContext context) {
    final isFa = Localizations.localeOf(context).languageCode == 'fa';
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: modeSelector,
            ),
          ),
        ),
        Expanded(
          child: ElectronThemeScope(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                if (!controller.initialized) {
                  if (controller.startupError != null) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.triangleAlert,
                              size: 40,
                              color: Colors.amber,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              controller.startupError!,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: controller.initialize,
                              icon: const Icon(LucideIcons.refreshCw, size: 16),
                              label: Text(isFa ? 'تلاش مجدد' : 'Retry'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return const Center(child: CircularProgressIndicator());
                }

                if (!controller.onboardingComplete) {
                  return OnboardingScreen(controller: controller);
                }

                return HomeScreen(
                  controller: controller,
                  onOpenChainProxy: () {},
                  onOpenDiagnostics: () {},
                );
              },
            ),
          ),
        ),
      ],
      ),
    );
  }
}

/// Servers / Proxy & Account tab when [EngineMode.electron] is active:
/// Compact luxury account card + redesigned SOCKS5/HTTP/Auth proxy controls.
class ElectronServersPage extends StatelessWidget {
  const ElectronServersPage({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final isFa = Localizations.localeOf(context).languageCode == 'fa';
    return ElectronThemeScope(
      child: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            if (!controller.initialized) {
              return const Center(child: CircularProgressIndicator());
            }

            return NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: _ElectronProfilesTopSection(
                      controller: controller,
                      isFa: isFa,
                    ),
                  ),
                ),
              ],
              body: ProxyScreen(controller: controller),
            );
          },
        ),
      ),
    );
  }
}

class _ElectronProfilesTopSection extends StatelessWidget {
  const _ElectronProfilesTopSection({
    required this.controller,
    required this.isFa,
  });

  final AppController controller;
  final bool isFa;

  @override
  Widget build(BuildContext context) {
    final profile = controller.activeProfile;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final cardBg = dark ? const Color(0xFF161923) : Colors.white;
    final border = dark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);
    final accent = scheme.primary;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: dark ? 0.16 : 0.09),
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: UIcon(UIcons.userCheck, size: 18, color: accent),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.of(context).electronAccountTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            profile.name,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: dark
                                ? Colors.white.withValues(alpha: 0.07)
                                : Colors.black.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.circleDot,
                                size: 10,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                profile.mode.name.toUpperCase(),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AddAccountButton(controller: controller),
            ],
          ),
          if (controller.profiles.isNotEmpty) ...[
            const SizedBox(height: 12),
            AccountsScreen(controller: controller),
          ],
        ],
      ),
    );
  }
}

/// Electron-only settings groups shown inside [MobileShell]'s Settings tab
/// when [EngineMode.electron] is active.
class ElectronSettingsGroups extends StatelessWidget {
  const ElectronSettingsGroups({
    super.key,
    required this.controller,
    required this.core,
    required this.settings,
  });

  final AppController controller;
  final CoreController core;
  final AppSettings settings;

  void _pushElectron(BuildContext context, String title, Widget page) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) {
          final theme = Theme.of(ctx);
          final dark = theme.brightness == Brightness.dark;
          return ElectronThemeScope(
            child: DecoratedBox(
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
                appBar: AppBar(
                  title: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                body: SafeArea(top: false, bottom: false, child: page),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final android = defaultTargetPlatform == TargetPlatform.android;

    Widget tile(
      String svg,
      String title,
      VoidCallback onTap, {
      Color? tint,
    }) {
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

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final strings = controller.strings;
        final l = AppLocalizations.of(context);
        final groupTitle = l.electronSettingsGroup;
        final generalTitle = l.generalElectronSettings;
        final perAppTitle = strings.get('per_app_proxy');
        final advTitle = strings.get('advanced_network_settings');
        final qualityTitle = strings.get('network_quality');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsGroup(
              title: groupTitle,
              tiles: [
                tile(
                  UIcons.settings,
                  generalTitle,
                  () => _pushElectron(
                    context,
                    generalTitle,
                    usque_settings.SettingsScreen(controller: controller),
                  ),
                  tint: const Color(0xFF8D23DF),
                ),
                if (android)
                  tile(
                    UIcons.layers,
                    perAppTitle,
                    () => _pushElectron(
                      context,
                      perAppTitle,
                      PerAppProxyScreen(controller: controller),
                    ),
                    tint: const Color(0xFF10B981),
                  ),
                tile(
                  UIcons.sliders,
                  advTitle,
                  () => _pushElectron(
                    context,
                    advTitle,
                    AdvancedSettingsScreen(controller: controller),
                  ),
                  tint: const Color(0xFF3B82F6),
                ),
                tile(
                  UIcons.activity,
                  qualityTitle,
                  () => _pushElectron(
                    context,
                    qualityTitle,
                    NetworkQualityScreen(controller: controller),
                  ),
                  tint: const Color(0xFF06B6D4),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
