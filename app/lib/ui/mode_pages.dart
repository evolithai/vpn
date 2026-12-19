import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../app_settings.dart';
import '../core/account_subscription.dart';
import '../core/connection_tools_controller.dart';
import '../core/core_controller.dart';
import '../electron/state/app_controller.dart';
import '../l10n/app_localizations.dart';
import 'account_card.dart';
import 'uicons.dart';

/// Compact Liquid Glass mode selector strip for Home (`Evolith` vs `Electron`).
class EngineModeSelector extends StatelessWidget {
  const EngineModeSelector({
    super.key,
    required this.settings,
    this.core,
    this.electron,
    this.tools,
    this.account,
    this.onOpenMultiLinkSettings,
    this.onOpenSettings,
    this.onChanged,
  });

  final AppSettings settings;
  final CoreController? core;
  final AppController? electron;
  final ConnectionToolsController? tools;
  final AccountSubscriptionController? account;
  final VoidCallback? onOpenMultiLinkSettings;
  final VoidCallback? onOpenSettings;
  final ValueChanged<EngineMode>? onChanged;

  Future<void> _handleTap(BuildContext context, EngineMode next) async {
    final l = AppLocalizations.of(context);
    final key = next == EngineMode.electron ? 'electron' : 'evolith';
    final access = account?.accessFor(key) ?? ModeAccess.full;
    if (access == ModeAccess.view) {
      await showProUpgradeDialog(
        context,
        onGoToSettings: onOpenSettings ?? () {},
        customBody: l.modeViewOnlyNotice,
      );
      return;
    }
    if (next == EngineMode.electron && account != null && !account!.isPro) {
      await showProUpgradeDialog(
        context,
        onGoToSettings: onOpenSettings ?? () {},
      );
      return;
    }
    final active = settings.engineMode;
    if (active == next) return;
    if (next == EngineMode.electron && (tools?.multiLinkEnabled == true)) {
      final l = AppLocalizations.of(context);
      await showDialog<void>(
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
                        child: UIcon(
                          UIcons.gitMerge,
                          size: 17,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l.disableMultiLinkTitle,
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
                    l.disableMultiLinkBody,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      height: 1.45,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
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
                            l.cancel,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            onOpenMultiLinkSettings?.call();
                          },
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            l.goToMultiLinkSettings,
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
      return;
    }
    final evolithConnected = core?.status?.proxyOn == true;
    final electronConnected =
        electron?.snapshot.isConnected == true ||
        electron?.snapshot.isTransitional == true;

    final switchingFromEvolith =
        active == EngineMode.evolith &&
        next == EngineMode.electron &&
        evolithConnected;
    final switchingFromElectron =
        active == EngineMode.electron &&
        next == EngineMode.evolith &&
        electronConnected;

    if (!switchingFromEvolith && !switchingFromElectron) {
      settings.update(engineMode: next);
      onChanged?.call(next);
      return;
    }

    final evolithLabel = l.engineEvolith;
    final electronLabel = l.engineElectron;
    final currentName =
        active == EngineMode.evolith ? evolithLabel : electronLabel;
    final nextName = next == EngineMode.evolith ? evolithLabel : electronLabel;

    final confirmed = await showDialog<bool>(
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
                        gradient: LinearGradient(
                          colors: [
                            scheme.primary.withValues(alpha: 0.22),
                            scheme.primary.withValues(alpha: 0.08),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: UIcon(
                        UIcons.refresh,
                        size: 16,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.switchEngineTitle,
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
                  l.switchEngineBody(currentName, nextName),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    height: 1.45,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          l.cancel,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          l.switchEngineConfirm,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
    if (confirmed != true) return;

    if (switchingFromEvolith) {
      await core?.setOn(false);
      settings.update(engineMode: EngineMode.electron);
      onChanged?.call(EngineMode.electron);
      if (electron != null) {
        unawaited(electron!.connectOrDisconnectAuto());
      }
    } else if (switchingFromElectron) {
      if (electron != null) {
        await electron!.connectOrDisconnect();
      }
      settings.update(engineMode: EngineMode.evolith);
      onChanged?.call(EngineMode.evolith);
      if (core != null) {
        unawaited(core!.setOn(true));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final active = settings.engineMode;
    final l = AppLocalizations.of(context);

    final evAccess = account?.accessFor('evolith') ?? ModeAccess.full;
    // The Electron engine (usque) exists only on Android.
    final elAccess = Platform.isIOS
        ? ModeAccess.hidden
        : account?.accessFor('electron') ?? ModeAccess.full;
    final modes = <(EngineMode, String, IconData, bool)>[
      if (evAccess != ModeAccess.hidden)
        (
          EngineMode.evolith,
          l.engineEvolith,
          Icons.shield_rounded,
          evAccess == ModeAccess.view,
        ),
      if (elAccess != ModeAccess.hidden)
        (
          EngineMode.electron,
          l.engineElectron,
          Icons.bolt_rounded,
          elAccess == ModeAccess.view ||
              (account != null && !account!.isPro),
        ),
    ];

    if (modes.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: dark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.07),
        ),
      ),
      child: Row(
        children: [
          for (final (mode, label, icon, locked) in modes)
            Expanded(
              child: GestureDetector(
                onTap: active == mode && !locked
                    ? null
                    : () => unawaited(_handleTap(context, mode)),
                child: AnimatedOpacity(
                  opacity: locked ? 0.55 : 1.0,
                  duration: const Duration(milliseconds: 180),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 6,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: active == mode && !locked
                          ? LinearGradient(
                              colors: [
                                scheme.primary.withValues(alpha: dark ? 0.9 : 1),
                                scheme.primary.withValues(
                                  alpha: dark ? 0.65 : 0.8,
                                ),
                              ],
                            )
                          : null,
                      boxShadow: active == mode && !locked
                          ? [
                              BoxShadow(
                                color: scheme.primary.withValues(alpha: 0.28),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          icon,
                          size: 15,
                          color: active == mode && !locked
                              ? Colors.white
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: active == mode && !locked
                                  ? Colors.white
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        if (locked) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.lock_rounded,
                            size: 11,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
