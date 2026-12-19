import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../app_settings.dart';
import 'models.dart';

/// Access level configured by the admin panel (`getAppModes()` in managevpn).
enum ModeAccess {
  /// Visible in the app and allowed to connect.
  full,

  /// Visible in the app, but connecting is blocked.
  view,

  /// Completely hidden from the app UI.
  hidden,
}

/// Manages user subscription tokens (`EVO-...`), plan status (free vs Pro),
/// and admin-configured connection mode policies from
/// `https://evolith.diaraedu.site/`.
class AccountSubscriptionController extends ChangeNotifier {
  AccountSubscriptionController({required this.settings});

  static const String baseUrl = 'https://evolith.diaraedu.site/';
  static const String buyTokenUrl = 'https://t.me/EvolithVPN_bot';
  static const String _userAgent = 'EvolithVPN/1.3.0';

  final AppSettings settings;

  bool busy = false;
  String? lastError;

  String get token => settings.accountToken.trim();
  String get plan => settings.accountPlan;
  String get label => settings.accountLabel.trim();
  String get expiresAtRaw => settings.accountExpiresAt.trim();

  DateTime? get expiresAt {
    if (expiresAtRaw.isEmpty) return null;
    return DateTime.tryParse(expiresAtRaw.replaceFirst(' ', 'T'));
  }

  bool get isExpired {
    final exp = expiresAt;
    if (exp == null) return false;
    return exp.isBefore(DateTime.now());
  }

  bool get isPro => token.isNotEmpty && plan == 'premium' && !isExpired;

  int? get remainingDays {
    final exp = expiresAt;
    if (exp == null) return null;
    final diff = exp.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }

  String get maskedToken {
    if (token.isEmpty) return '';
    if (token.length <= 12) return token;
    return '${token.substring(0, 12)}....';
  }

  ModeAccess accessFor(String modeKey) {
    final map = isPro ? settings.appModesPremium : settings.appModesFree;
    final raw = (map[modeKey] ?? 'full').toLowerCase();
    return switch (raw) {
      'hidden' => ModeAccess.hidden,
      'view' => ModeAccess.view,
      _ => ModeAccess.full,
    };
  }

  /// For Free users, only 2 Evolith servers are unlocked — preferring servers
  /// with ping >= 300ms (or the 2 slowest servers if fewer than 2 exceed 300ms).
  /// The chosen 2 codes are persisted in [AppSettings.freeCountryCodes] so Home
  /// [FlagStrip] and [ServersPage] always agree across re-pings and restarts.
  Set<String> freeAllowedCountryCodes(List<Location> locations) {
    final countries = [
      for (final loc in locations)
        if (loc.code.length == 2 && loc.code.toLowerCase() != 'fastest') loc,
    ];
    if (countries.isEmpty) {
      return settings.freeCountryCodes.take(2).toSet();
    }

    final availableCodes = countries
        .map((c) => c.code.trim().toUpperCase())
        .toSet();
    final saved = settings.freeCountryCodes
        .map((c) => c.trim().toUpperCase())
        .where(availableCodes.contains)
        .toList(growable: false);
    if (saved.length >= 2) {
      return saved.take(2).toSet();
    }

    final highPing = [
      for (final c in countries)
        if (c.answered && c.pingMs >= 300) c,
    ]..sort((a, b) {
        final cmp = a.pingMs.compareTo(b.pingMs);
        return cmp != 0 ? cmp : a.code.compareTo(b.code);
      });

    final fallback = List<Location>.from(countries)
      ..sort((a, b) {
        final pa = a.answered ? a.pingMs : 9999;
        final pb = b.answered ? b.pingMs : 9999;
        final cmp = pb.compareTo(pa);
        return cmp != 0 ? cmp : a.code.compareTo(b.code);
      });

    final picked = <String>[...saved];
    for (final c in [...highPing, ...fallback]) {
      final code = c.code.trim().toUpperCase();
      if (!picked.contains(code)) {
        picked.add(code);
        if (picked.length == 2) break;
      }
    }
    if (picked.isNotEmpty && !listEquals(picked, settings.freeCountryCodes)) {
      Future.microtask(() => settings.update(freeCountryCodes: picked));
    }
    return picked.toSet();
  }

  bool isCountryAllowed(String code, List<Location> locations) {
    if (isPro) return true;
    final upper = code.trim().toUpperCase();
    if (upper.isEmpty || upper == 'FASTEST') return false;
    return freeAllowedCountryCodes(locations).contains(upper);
  }

  Future<({bool ok, String? message})> activateToken(String rawToken) async {
    var cleaned = rawToken.trim().replaceAll(RegExp(r'\s+'), '');
    // The panel mints tokens as `EVO-` + 12 uppercase hex characters; accept a
    // pasted lowercase token by normalising it before the lookup.
    if (cleaned.toUpperCase().startsWith('EVO-') && cleaned.length > 4) {
      cleaned = 'EVO-${cleaned.substring(4).toUpperCase()}';
    }
    if (cleaned.isEmpty) {
      return (ok: false, message: 'token_empty');
    }
    busy = true;
    lastError = null;
    notifyListeners();
    try {
      final res = await _getJson(
        '?api=token/validate&token=${Uri.encodeQueryComponent(cleaned)}',
        headers: {'X-Token': cleaned},
      );
      if (res['ok'] == true && res['valid'] == true) {
        final nextPlan = '${res['plan'] ?? 'premium'}' == 'premium'
            ? 'premium'
            : 'free';
        final nextLabel = '${res['label'] ?? ''}';
        final nextExp = '${res['expires_at'] ?? ''}';
        final modesRaw = res['modes'];
        final parsedModes = _parseModeMap(modesRaw);
        settings.update(
          accountToken: '${res['token'] ?? cleaned}',
          accountPlan: nextPlan,
          accountLabel: nextLabel,
          accountExpiresAt: nextExp,
          appModesPremium: nextPlan == 'premium' ? parsedModes : null,
          appModesFree: nextPlan == 'free' ? parsedModes : null,
        );
        unawaited(refreshPolicies());
        return (ok: true, message: null);
      }
      final errKey = '${res['error'] ?? ''}'.toLowerCase();
      final rawMsg = '${res['message'] ?? ''}'.toLowerCase();
      final code = switch (errKey) {
        'token_expired' || 'expired' => 'token_expired',
        'token_disabled' || 'token_revoked' || 'disabled' => 'token_disabled',
        _ when rawMsg.contains('منقضی') || rawMsg.contains('expired') =>
          'token_expired',
        _ when rawMsg.contains('غیرفعال') ||
                rawMsg.contains('مسدود') ||
                rawMsg.contains('disabled') =>
          'token_disabled',
        _ => 'token_not_found',
      };
      lastError = code;
      return (ok: false, message: code);
    } on Object {
      lastError = 'network_error';
      return (ok: false, message: 'network_error');
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> refreshPolicies() async {
    try {
      if (token.isNotEmpty) {
        final info = await _getJson(
          '?api=token/info&token=${Uri.encodeQueryComponent(token)}',
          headers: {'X-Token': token},
        );
        if (info['ok'] == true) {
          final active = info['active'] == true;
          final expired = info['expired'] == true;
          settings.update(
            accountPlan: (active && !expired)
                ? '${info['plan'] ?? 'premium'}'
                : 'free',
            accountLabel: '${info['label'] ?? settings.accountLabel}',
            accountExpiresAt:
                '${info['expires_at'] ?? settings.accountExpiresAt}',
          );
        } else if (info['error'] == 'token_not_found') {
          settings.update(accountPlan: 'free');
        }
      }

      final planQuery = isPro ? 'premium' : 'free';
      final modesRes = await _getJson(
        '?api=app/modes&plan=$planQuery${token.isNotEmpty ? '&token=${Uri.encodeQueryComponent(token)}' : ''}',
        headers: {if (token.isNotEmpty) 'X-Token': token},
      );
      if (modesRes['ok'] == true) {
        final all = modesRes['all_modes'];
        if (all is Map) {
          settings.update(
            appModesFree: _parseModeMap(all['free']),
            appModesPremium: _parseModeMap(all['premium']),
          );
        } else if (modesRes['modes'] is Map) {
          final m = _parseModeMap(modesRes['modes']);
          settings.update(
            appModesFree: planQuery == 'free' ? m : null,
            appModesPremium: planQuery == 'premium' ? m : null,
          );
        }
      }
      notifyListeners();
    } on Object {
      // Offline / transient network errors keep cached policy intact.
    }
  }

  void clearToken() {
    settings.update(
      accountToken: '',
      accountPlan: 'free',
      accountLabel: '',
      accountExpiresAt: '',
    );
    unawaited(refreshPolicies());
    notifyListeners();
  }

  Map<String, String> _parseModeMap(Object? raw) {
    final out = <String, String>{
      'evolith': 'full',
      'electron': 'full',
      'nexanet': 'full',
    };
    if (raw is Map) {
      for (final key in ['evolith', 'electron', 'nexanet']) {
        final v = '${raw[key] ?? 'full'}'.toLowerCase();
        if (v == 'full' || v == 'view' || v == 'hidden') {
          out[key] = v;
        }
      }
    }
    return out;
  }

  Future<Map<String, Object?>> _getJson(
    String query, {
    Map<String, String> headers = const {},
  }) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 10);
    try {
      final uri = Uri.parse('$baseUrl$query');
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      headers.forEach((k, v) => req.headers.set(k, v));
      final resp = await req.close().timeout(const Duration(seconds: 12));
      final body = await utf8.decodeStream(resp);
      final decoded = jsonDecode(body);
      if (decoded is Map<String, Object?>) return decoded;
      if (decoded is Map) {
        return {for (final e in decoded.entries) '${e.key}': e.value};
      }
      return const {'ok': false, 'error': 'invalid_json'};
    } finally {
      client.close(force: true);
    }
  }
}
