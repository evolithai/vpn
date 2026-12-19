import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

/// What the window's close button does.
enum CloseAction { ask, tray, quit }

/// How a new account signs in: with the email and password form or through
/// the in-app browser on supported platforms.
enum SignInMethod { api, browser }

/// Which VPN connection engine/mode is active on the Home screen.
enum EngineMode { evolith, electron }

/// The app's own preferences (language, theme, close button), kept in
/// `app-settings.json` in the data folder beside the core's files. The VPN
/// settings belong to the core.
class AppSettings extends ChangeNotifier {
  AppSettings({this.file});

  final File? file;

  /// A language code (`en`, `fa`, `zh`, `ru`), or empty for the system
  /// language.
  String language = '';
  ThemeMode themeMode = ThemeMode.light;
  CloseAction closeAction = CloseAction.ask;

  /// True until the user finished the welcome page.
  bool firstRun = false;

  /// Android's first-run routing suggestion, prepared before the welcome
  /// page opens. Empty means no region; null keeps desktop suggestions.
  /// This is derived locally for this run and is not saved as a preference.
  String? firstRunRegion;

  /// Shows the public IP (the address websites see). Off by default: the
  /// location is shown by its country either way.
  bool showPublicIp = false;

  /// How a new account signs in (the accounts page's row).
  SignInMethod signInMethod = SignInMethod.api;

  /// Active connection engine mode (`evolith` vs `electron`).
  EngineMode engineMode = EngineMode.evolith;

  /// Hotspot Sharing preferences (configuration only; live status comes from native service).
  bool hotspotSocksEnabled = true;
  int hotspotSocksPort = 1080;
  bool hotspotHttpEnabled = true;
  int hotspotHttpPort = 8080;
  bool hotspotAuthEnabled = false;
  String hotspotUsername = '';
  String hotspotPassword = '';
  bool hotspotAutoStopVpn = true;
  bool hotspotAutoStopHotspot = true;

  /// Multi-Link preferences (configuration only; live status comes from Go core).
  String multiLinkMode = 'smart';
  bool multiLinkMobileDataEnabled = true;
  int multiLinkMobileLimitMb = 0;
  List<String> multiLinkExcludedInterfaces = const [];
  List<String> multiLinkPriorityOrder = const [];
  bool multiLinkAutoFailover = true;
  bool multiLinkAutoRecovery = true;
  bool multiLinkDualSimEnabled = true;

  /// Web-panel token & plan policy (https://evolith.diaraedu.site/).
  String accountToken = '';
  String accountPlan = 'free';
  String accountLabel = '';
  String accountExpiresAt = '';
  Map<String, String> appModesFree = const {
    'evolith': 'full',
    'electron': 'full',
    'nexanet': 'full',
  };
  Map<String, String> appModesPremium = const {
    'evolith': 'full',
    'electron': 'full',
    'nexanet': 'full',
  };
  bool languagePicked = false;
  List<String> freeCountryCodes = const [];

  /// When the user closed the "account running out" notice; it stays away
  /// for a day after.
  DateTime? lowQuotaDismissedAt;

  /// The newer version whose notice the user closed; a later one shows.
  String dismissedUpdate = '';

  /// The last successful look for a newer version, and the newer version it
  /// found ("" for none) with its page, so the notice outlasts a restart.
  DateTime? updateCheckedAt;
  String updateVersion = '';
  String updateUrl = '';
  Map<String, Object?> updateDetails = const {};
  List<Map<String, Object?>> announcementCache = const [];
  Map<String, int> announcementSeen = const {};
  Map<String, int> announcementAcknowledged = const {};
  Future<void> _saveTail = Future.value();

  /// Starts the app in the tray when the user signs in to Windows; on
  /// unless the user turned it off.
  bool autostart = true;

  /// Connects by itself when started with the computer ([autostart]); off
  /// until the user turns it on. The core decides how (Daemon.AutoConnect).
  bool autoConnect = false;

  /// The home page's card when TUN mode refused a program's call or game
  /// (UDP); on unless the user turned it off.
  bool udpNotice = true;

  /// The traffic through the VPN this month, counted by this app from the
  /// core's own counter (see [countTraffic]): what the home page's usage
  /// card shows when the account does not say how much it used. Starts at
  /// zero each month. [usageMonth] is that month, "2026-10".
  String usageMonth = '';
  int usageBytes = 0;
  int _usageLastTotal = 0;
  DateTime? _usageSavedAt;

  /// The monthly allowance the usage card counts against when the account
  /// has none to show: 50 GB (as the app writes sizes, 1 GB = 1024 MB).
  static const usageLimitBytes = 50 * 1024 * 1024 * 1024;

  /// The columns the Logs page's Connections tab hides (ConnectionsView):
  /// at first all but the time, the destination, the rule, and the
  /// protocol. Kept in this file.
  Set<String> hiddenConnectionColumns = {'inbound', 'traffic', 'duration'};

  /// The app's languages, in the order the language menus list them.
  /// 'zh' is Simplified and 'zh_Hant' Traditional Chinese.
  static const supportedLanguages = [
    'en',
    'fa',
    'zh',
    'zh_Hant',
    'ru',
    'tr',
    'ar',
    // The rest by their own names.
    'az',
    'id',
    'es',
    'fr',
    'hu',
    'pt',
    'vi',
    'bn',
  ];

  /// Languages written right to left.
  static const rtlLanguages = {'fa', 'ar'};

  /// The locale of a language code such as 'fa' or 'zh_Hant'.
  static Locale localeOf(String language) {
    final parts = language.split('_');
    return parts.length == 2
        ? Locale.fromSubtags(languageCode: parts[0], scriptCode: parts[1])
        : Locale(language);
  }

  /// The app language for the system's [locale]: Traditional Chinese for
  /// the Hant script or Taiwan, Hong Kong, and Macau; else the language
  /// when the app has it; else English.
  static String languageFor(Locale locale) {
    if (locale.languageCode == 'zh') {
      final traditional =
          locale.scriptCode == 'Hant' ||
          const {'TW', 'HK', 'MO'}.contains(locale.countryCode);
      return traditional ? 'zh_Hant' : 'zh';
    }
    return supportedLanguages.contains(locale.languageCode)
        ? locale.languageCode
        : 'en';
  }

  /// The app language for the system's preferred [locales], in order: the
  /// first one the app has; else English (not Flutter's default, the first
  /// language it was built with).
  static String languageForList(List<Locale>? locales) {
    for (final locale in locales ?? const <Locale>[]) {
      if (locale.languageCode == 'zh' ||
          supportedLanguages.contains(locale.languageCode)) {
        return languageFor(locale);
      }
    }
    return 'en';
  }

  /// The core's routing regions (`routing.region`); empty is none.
  static const regions = ['ir', 'cn', 'ru', 'af', 'tr', 'id', 'br', ''];

  /// Prefer the current network country, then the SIM's country, then the
  /// system country. A known unsupported country means no regional bypass:
  /// an Iranian SIM roaming in another country must not imply Iran.
  static String regionForCountries(Iterable<String?> countries) {
    for (final value in countries) {
      final country = (value ?? '').trim().toLowerCase();
      if (!RegExp(r'^[a-z]{2}$').hasMatch(country)) continue;
      return regions.contains(country) ? country : '';
    }
    return '';
  }

  Locale? get locale => language.isEmpty ? null : localeOf(language);

  /// The routing region most users of [language] want: Persian is Iran,
  /// Chinese China, Russian Russia; null when a language says nothing.
  static String? regionForLanguage(String language) => switch (language) {
    'fa' => 'ir',
    'zh' => 'cn',
    'ru' => 'ru',
    'id' => 'id',
    'tr' => 'tr',
    'pt' => 'br',
    _ => null,
  };

  /// The region to offer first: from [language], else from the system's
  /// country ([countryCode], such as IR), else none.
  static String suggestedRegion(String language, String? countryCode) {
    final byLanguage = regionForLanguage(language);
    if (byLanguage != null) return byLanguage;
    final country = (countryCode ?? '').toLowerCase();
    return regions.contains(country) ? country : '';
  }

  static Future<AppSettings> load(String dataDir) async {
    final s = AppSettings(
      file: File('$dataDir${Platform.pathSeparator}app-settings.json'),
    );
    try {
      final j = jsonDecode(await s.file!.readAsString());
      if (j is Map<String, Object?>) {
        if (j['language'] case final String l
            when supportedLanguages.contains(l)) {
          s.language = l;
        }
        s.themeMode =
            ThemeMode.values.asNameMap()[j['theme']] ?? ThemeMode.light;
        s.closeAction =
            CloseAction.values.asNameMap()[j['close']] ?? CloseAction.ask;
        s.firstRun = j['welcome_done'] != true;
        s.showPublicIp = j['show_public_ip'] == true;
        s.signInMethod =
            SignInMethod.values.asNameMap()[j['signin_method']] ??
            s.signInMethod;
        s.engineMode =
            EngineMode.values.asNameMap()[j['engine_mode']] ?? s.engineMode;
        if (j['dismissed_update'] case final String v) s.dismissedUpdate = v;
        if (j['update_version'] case final String v) s.updateVersion = v;
        if (j['update_url'] case final String v) s.updateUrl = v;
        if (j['update_details'] case final Map<String, Object?> v) {
          s.updateDetails = v;
        }
        if (j['announcement_cache'] case final List<Object?> v) {
          s.announcementCache = v.whereType<Map<String, Object?>>().toList();
        }
        Map<String, int> history(Object? v) => v is Map<String, Object?>
            ? {
                for (final e in v.entries)
                  if (e.value is int) e.key: e.value! as int,
              }
            : {};
        s.announcementSeen = history(j['announcement_seen']);
        s.announcementAcknowledged = history(j['announcement_acknowledged']);
        s.updateCheckedAt = switch (j['update_checked_at']) {
          final String t => DateTime.tryParse(t),
          _ => null,
        };
        s.lowQuotaDismissedAt = switch (j['low_quota_dismissed_at']) {
          final String t => DateTime.tryParse(t),
          _ => null,
        };
        s.autostart = j['autostart'] != false;
        s.autoConnect = j['auto_connect'] == true;
        s.udpNotice = j['udp_notice'] != false;
        if (j['usage_month'] case final String v) s.usageMonth = v;
        if (j['usage_bytes'] case final int v) s.usageBytes = v;
        if (j['hotspot_socks_enabled'] is bool) {
          s.hotspotSocksEnabled = j['hotspot_socks_enabled'] == true;
        }
        if (j['hotspot_socks_port'] case final int v when v > 0 && v <= 65535) {
          s.hotspotSocksPort = v;
        }
        if (j['hotspot_http_enabled'] is bool) {
          s.hotspotHttpEnabled = j['hotspot_http_enabled'] == true;
        }
        if (j['hotspot_http_port'] case final int v when v > 0 && v <= 65535) {
          s.hotspotHttpPort = v;
        }
        s.hotspotAuthEnabled = j['hotspot_auth_enabled'] == true;
        if (j['multilink_priority_order'] case final List list) {
          s.multiLinkPriorityOrder = [for (final x in list) '$x'];
        }
        if (j['multilink_auto_failover'] is bool) {
          s.multiLinkAutoFailover = j['multilink_auto_failover'] == true;
        }
        if (j['multilink_auto_recovery'] is bool) {
          s.multiLinkAutoRecovery = j['multilink_auto_recovery'] == true;
        }
        if (j['multilink_dual_sim'] is bool) {
          s.multiLinkDualSimEnabled = j['multilink_dual_sim'] == true;
        }
        if (j['account_token'] case final String v) s.accountToken = v;
        if (j['account_plan'] case final String v) s.accountPlan = v;
        if (j['account_label'] case final String v) s.accountLabel = v;
        if (j['account_expires_at'] case final String v) {
          s.accountExpiresAt = v;
        }
        s.languagePicked = j['language_picked'] == true;
        if (j['free_country_codes'] case final List<Object?> v) {
          s.freeCountryCodes = v
              .whereType<String>()
              .map((e) => e.trim().toUpperCase())
              .where((e) => e.isNotEmpty)
              .take(2)
              .toList(growable: false);
        }
        if (j['app_modes_free'] case final Map m) {
          s.appModesFree = {
            ...s.appModesFree,
            for (final e in m.entries) '${e.key}': '${e.value}',
          };
        }
        if (j['app_modes_premium'] case final Map m) {
          s.appModesPremium = {
            ...s.appModesPremium,
            for (final e in m.entries) '${e.key}': '${e.value}',
          };
        }
        if (j['hotspot_username'] case final String v) s.hotspotUsername = v;
        if (j['hotspot_password'] case final String v) s.hotspotPassword = v;
        if (j['hotspot_auto_stop_vpn'] is bool) {
          s.hotspotAutoStopVpn = j['hotspot_auto_stop_vpn'] == true;
        }
        if (j['hotspot_auto_stop_hotspot'] is bool) {
          s.hotspotAutoStopHotspot = j['hotspot_auto_stop_hotspot'] == true;
        }
        if (j['multilink_mode'] case final String v
            when const {'smart', 'balanced', 'priority'}.contains(v)) {
          s.multiLinkMode = v;
        }
        if (j['multilink_mobile_data'] is bool) {
          s.multiLinkMobileDataEnabled = j['multilink_mobile_data'] == true;
        }
        if (j['multilink_mobile_limit_mb'] case final int v when v >= 0) {
          s.multiLinkMobileLimitMb = v;
        }
        if (j['multilink_excluded'] case final List<Object?> v) {
          s.multiLinkExcludedInterfaces = [for (final item in v) '$item'];
        }
        if (j['usage_last_total'] case final int v) s._usageLastTotal = v;
        if (j['hidden_connection_columns'] case final List<Object?> v) {
          s.hiddenConnectionColumns = {...v.whereType<String>()};
        }
      }
    } on FileSystemException {
      // First run: defaults, and the welcome page.
      s.firstRun = true;
    } on FormatException {
      // A broken file: defaults, rewritten on the next change.
    }
    return s;
  }

  void update({
    String? language,
    ThemeMode? themeMode,
    CloseAction? closeAction,
    SignInMethod? signInMethod,
    EngineMode? engineMode,
    bool? firstRun,
    bool? showPublicIp,
    DateTime? lowQuotaDismissedAt,
    String? dismissedUpdate,
    DateTime? updateCheckedAt,
    String? updateVersion,
    String? updateUrl,
    Map<String, Object?>? updateDetails,
    List<Map<String, Object?>>? announcementCache,
    Map<String, int>? announcementSeen,
    Map<String, int>? announcementAcknowledged,
    bool? autostart,
    bool? autoConnect,
    bool? udpNotice,
    Set<String>? hiddenConnectionColumns,
    bool? hotspotSocksEnabled,
    int? hotspotSocksPort,
    bool? hotspotHttpEnabled,
    int? hotspotHttpPort,
    bool? hotspotAuthEnabled,
    String? hotspotUsername,
    String? hotspotPassword,
    bool? hotspotAutoStopVpn,
    bool? hotspotAutoStopHotspot,
    String? multiLinkMode,
    bool? multiLinkMobileDataEnabled,
    int? multiLinkMobileLimitMb,
    List<String>? multiLinkExcludedInterfaces,
    List<String>? multiLinkPriorityOrder,
    bool? multiLinkAutoFailover,
    bool? multiLinkAutoRecovery,
    bool? multiLinkDualSimEnabled,
    String? accountToken,
    String? accountPlan,
    String? accountLabel,
    String? accountExpiresAt,
    bool? languagePicked,
    List<String>? freeCountryCodes,
    Map<String, String>? appModesFree,
    Map<String, String>? appModesPremium,
  }) {
    this.hotspotSocksEnabled = hotspotSocksEnabled ?? this.hotspotSocksEnabled;
    this.hotspotSocksPort = hotspotSocksPort ?? this.hotspotSocksPort;
    this.hotspotHttpEnabled = hotspotHttpEnabled ?? this.hotspotHttpEnabled;
    this.hotspotHttpPort = hotspotHttpPort ?? this.hotspotHttpPort;
    this.hotspotAuthEnabled = hotspotAuthEnabled ?? this.hotspotAuthEnabled;
    this.hotspotUsername = hotspotUsername ?? this.hotspotUsername;
    this.hotspotPassword = hotspotPassword ?? this.hotspotPassword;
    this.hotspotAutoStopVpn = hotspotAutoStopVpn ?? this.hotspotAutoStopVpn;
    this.hotspotAutoStopHotspot =
        hotspotAutoStopHotspot ?? this.hotspotAutoStopHotspot;
    this.multiLinkMode = multiLinkMode ?? this.multiLinkMode;
    this.multiLinkMobileDataEnabled =
        multiLinkMobileDataEnabled ?? this.multiLinkMobileDataEnabled;
    this.multiLinkMobileLimitMb =
        multiLinkMobileLimitMb ?? this.multiLinkMobileLimitMb;
    this.multiLinkExcludedInterfaces =
        multiLinkExcludedInterfaces ?? this.multiLinkExcludedInterfaces;
    this.multiLinkPriorityOrder =
        multiLinkPriorityOrder ?? this.multiLinkPriorityOrder;
    this.multiLinkAutoFailover =
        multiLinkAutoFailover ?? this.multiLinkAutoFailover;
    this.multiLinkAutoRecovery =
        multiLinkAutoRecovery ?? this.multiLinkAutoRecovery;
    this.multiLinkDualSimEnabled =
        multiLinkDualSimEnabled ?? this.multiLinkDualSimEnabled;
    this.accountToken = accountToken ?? this.accountToken;
    this.accountPlan = accountPlan ?? this.accountPlan;
    this.accountLabel = accountLabel ?? this.accountLabel;
    this.accountExpiresAt = accountExpiresAt ?? this.accountExpiresAt;
    this.languagePicked = languagePicked ?? this.languagePicked;
    if (freeCountryCodes != null) {
      this.freeCountryCodes = freeCountryCodes
          .map((e) => e.trim().toUpperCase())
          .where((e) => e.isNotEmpty)
          .take(2)
          .toList(growable: false);
    }
    this.appModesFree = appModesFree ?? this.appModesFree;
    this.appModesPremium = appModesPremium ?? this.appModesPremium;
    this.hiddenConnectionColumns =
        hiddenConnectionColumns ?? this.hiddenConnectionColumns;
    this.udpNotice = udpNotice ?? this.udpNotice;
    this.autostart = autostart ?? this.autostart;
    this.autoConnect = autoConnect ?? this.autoConnect;
    this.showPublicIp = showPublicIp ?? this.showPublicIp;
    this.lowQuotaDismissedAt = lowQuotaDismissedAt ?? this.lowQuotaDismissedAt;
    this.dismissedUpdate = dismissedUpdate ?? this.dismissedUpdate;
    this.updateCheckedAt = updateCheckedAt ?? this.updateCheckedAt;
    this.updateVersion = updateVersion ?? this.updateVersion;
    this.updateUrl = updateUrl ?? this.updateUrl;
    this.updateDetails = updateDetails ?? this.updateDetails;
    this.announcementCache = announcementCache ?? this.announcementCache;
    this.announcementSeen = announcementSeen ?? this.announcementSeen;
    this.announcementAcknowledged =
        announcementAcknowledged ?? this.announcementAcknowledged;
    this.firstRun = firstRun ?? this.firstRun;
    this.language = language ?? this.language;
    this.themeMode = themeMode ?? this.themeMode;
    this.closeAction = closeAction ?? this.closeAction;
    this.signInMethod = signInMethod ?? this.signInMethod;
    this.engineMode = engineMode ?? this.engineMode;
    notifyListeners();
    _saveTail = _saveTail.then((_) => _save());
  }

  /// Adds the traffic since the last call to this month's count. [total] is
  /// the core's own counter, which grows from zero each time the core starts
  /// (a smaller one means a restart: all of it is new). The count is kept in
  /// the file at most every 15 seconds, not on every status.
  void countTraffic(int total, {DateTime? now}) {
    final t = now ?? DateTime.now();
    final month = '${t.year}-${t.month.toString().padLeft(2, '0')}';
    var changed = false;
    if (usageMonth != month) {
      usageMonth = month;
      usageBytes = 0;
      changed = true;
    }
    final fresh = total >= _usageLastTotal ? total - _usageLastTotal : total;
    if (fresh > 0) {
      usageBytes += fresh;
      changed = true;
    }
    if (total != _usageLastTotal) {
      _usageLastTotal = total;
      changed = true;
    }
    final saved = _usageSavedAt;
    if (changed &&
        (saved == null || t.difference(saved) > const Duration(seconds: 15))) {
      _usageSavedAt = t;
      _save();
    }
  }

  Future<void> _save() async {
    final f = file;
    if (f == null) return;
    try {
      await f.parent.create(recursive: true);
      await f.writeAsString(
        const JsonEncoder.withIndent('  ').convert({
          'language': language,
          'theme': themeMode.name,
          'close': closeAction.name,
          'signin_method': signInMethod.name,
          'engine_mode': engineMode.name,
          'welcome_done': !firstRun,
          'show_public_ip': showPublicIp,
          'low_quota_dismissed_at': lowQuotaDismissedAt?.toIso8601String(),
          'dismissed_update': dismissedUpdate,
          'update_checked_at': updateCheckedAt?.toIso8601String(),
          'update_version': updateVersion,
          'update_url': updateUrl,
          'update_details': updateDetails,
          'announcement_cache': announcementCache,
          'announcement_seen': announcementSeen,
          'announcement_acknowledged': announcementAcknowledged,
          'autostart': autostart,
          'auto_connect': autoConnect,
          'udp_notice': udpNotice,
          'usage_month': usageMonth,
          'usage_bytes': usageBytes,
          'usage_last_total': _usageLastTotal,
          'hidden_connection_columns': hiddenConnectionColumns.toList(),
          'hotspot_socks_enabled': hotspotSocksEnabled,
          'hotspot_socks_port': hotspotSocksPort,
          'hotspot_http_enabled': hotspotHttpEnabled,
          'hotspot_http_port': hotspotHttpPort,
          'hotspot_auth_enabled': hotspotAuthEnabled,
          'hotspot_username': hotspotUsername,
          'hotspot_password': hotspotPassword,
          'hotspot_auto_stop_vpn': hotspotAutoStopVpn,
          'hotspot_auto_stop_hotspot': hotspotAutoStopHotspot,
          'multilink_mode': multiLinkMode,
          'multilink_mobile_data': multiLinkMobileDataEnabled,
          'multilink_mobile_limit_mb': multiLinkMobileLimitMb,
          'multilink_excluded': multiLinkExcludedInterfaces,
          'multilink_priority_order': multiLinkPriorityOrder,
          'multilink_auto_failover': multiLinkAutoFailover,
          'multilink_auto_recovery': multiLinkAutoRecovery,
          'multilink_dual_sim': multiLinkDualSimEnabled,
          'account_token': accountToken,
          'account_plan': accountPlan,
          'account_label': accountLabel,
          'account_expires_at': accountExpiresAt,
          'language_picked': languagePicked,
          'free_country_codes': freeCountryCodes,
          'app_modes_free': appModesFree,
          'app_modes_premium': appModesPremium,
        }),
      );
    } on FileSystemException {
      // Not fatal: the choice holds until the app quits.
    }
  }
}
