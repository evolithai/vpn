import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../app_settings.dart';
import '../electron/state/app_controller.dart';
import 'core_controller.dart';

enum ToolRuntimeStatus {
  inactive,
  checking,
  preparing,
  active,
  running,
  error,
}

class HotspotClientInfo {
  const HotspotClientInfo({
    required this.ip,
    required this.activeConns,
    required this.rxBytes,
    required this.txBytes,
    required this.blocked,
  });

  final String ip;
  final int activeConns;
  final int rxBytes;
  final int txBytes;
  final bool blocked;
}

class HotspotRuntimeState {
  const HotspotRuntimeState({
    this.running = false,
    this.status = ToolRuntimeStatus.inactive,
    this.error,
    this.hotspotActive = false,
    this.hotspotIp = '',
    this.hotspotIface = '',
    this.socksPort = 0,
    this.httpPort = 0,
    this.rxBps = 0,
    this.txBps = 0,
    this.rxBytes = 0,
    this.txBytes = 0,
    this.clients = const [],
  });

  final bool running;
  final ToolRuntimeStatus status;
  final String? error;
  final bool hotspotActive;
  final String hotspotIp;
  final String hotspotIface;
  final int socksPort;
  final int httpPort;
  final int rxBps;
  final int txBps;
  final int rxBytes;
  final int txBytes;
  final List<HotspotClientInfo> clients;
}

class MultiLinkInterfaceInfo {
  const MultiLinkInterfaceInfo({
    required this.id,
    required this.name,
    required this.type,
    required this.connected,
    required this.hasInternet,
    required this.enabled,
    required this.healthy,
    required this.activeConns,
    required this.totalConns,
    required this.bytesRx,
    required this.bytesTx,
    required this.speedRxBps,
    required this.speedTxBps,
    required this.sharePercent,
    required this.latencyMs,
    this.subId = -1,
    this.slotIndex = -1,
    this.validated = true,
    this.downKbps = 0,
    this.upKbps = 0,
  });

  final String id;
  final String name;
  final String type;
  final bool connected;
  final bool hasInternet;
  final bool enabled;
  final bool healthy;
  final int activeConns;
  final int totalConns;
  final int bytesRx;
  final int bytesTx;
  final int speedRxBps;
  final int speedTxBps;
  final double sharePercent;
  final int latencyMs;
  final int subId;
  final int slotIndex;
  final bool validated;
  final int downKbps;
  final int upKbps;
}

class MultiLinkSimInfo {
  const MultiLinkSimInfo({
    required this.subId,
    required this.slot,
    required this.carrier,
    required this.isDefaultData,
  });

  final int subId;
  final int slot;
  final String carrier;
  final bool isDefaultData;
}

class MultiLinkCapabilities {
  const MultiLinkCapabilities({
    this.deviceMode = 'SINGLE_SIM',
    this.modemCount = 1,
    this.simCount = 0,
    this.hasPhonePermission = false,
    this.concurrentCellularActive = 0,
    this.sims = const [],
    this.unavailableTransports = const [],
  });

  final String deviceMode; // SINGLE_SIM, DUAL_SIM_DSDS, DUAL_SIM_DSDA
  final int modemCount;
  final int simCount;
  final bool hasPhonePermission;
  final int concurrentCellularActive;
  final List<MultiLinkSimInfo> sims;
  final List<String> unavailableTransports;
}

class MultiLinkRuntimeState {
  const MultiLinkRuntimeState({
    this.enabled = false,
    this.status = ToolRuntimeStatus.inactive,
    this.error,
    this.mode = 'smart',
    this.mobileDataEnabled = true,
    this.mobileLimitMb = 0,
    this.mobileUsedBytes = 0,
    this.excludedIds = const [],
    this.priorityOrder = const [],
    this.autoFailover = true,
    this.autoRecovery = true,
    this.links = const [],
  });

  final bool enabled;
  final ToolRuntimeStatus status;
  final String? error;
  final String mode;
  final bool mobileDataEnabled;
  final int mobileLimitMb;
  final int mobileUsedBytes;
  final List<String> excludedIds;
  final List<String> priorityOrder;
  final bool autoFailover;
  final bool autoRecovery;
  final List<MultiLinkInterfaceInfo> links;

  int get usableCount =>
      links.where((l) => l.connected && l.hasInternet && l.enabled).length;
}

enum HotspotToggleFailure {
  none,
  hotspotOff,
  vpnNotConnected,
  unsupportedPlatform,
  otherError,
}

enum MultiLinkToggleFailure {
  none,
  incompatibleElectron,
  noSecondNetwork,
  coreUnavailable,
  otherError,
}

/// Authoritative runtime state manager for Connection Tools (Hotspot Sharing &
/// Multi-Link). Never reports a feature as active unless the underlying
/// service/engine confirms it.
class ConnectionToolsController extends ChangeNotifier {
  ConnectionToolsController({
    required this.core,
    required this.electron,
    required this.settings,
  });

  static const MethodChannel _channel = MethodChannel('app/android');

  final CoreController core;
  final AppController electron;
  final AppSettings settings;

  HotspotRuntimeState hotspot = const HotspotRuntimeState();
  MultiLinkRuntimeState multiLink = const MultiLinkRuntimeState();
  MultiLinkCapabilities capabilities = const MultiLinkCapabilities();
  bool hotspotBusy = false;
  bool multiLinkBusy = false;

  Timer? _pollTimer;
  bool _disposed = false;

  bool get hotspotSupported => Platform.isAndroid;
  bool get multiLinkEnabled => multiLink.enabled;

  void startPolling() {
    _pollTimer?.cancel();
    unawaited(refreshAll());
    _pollTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(refreshAll()),
    );
  }

  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> refreshAll() async {
    if (_disposed) return;
    await Future.wait([
      refreshHotspot(),
      refreshMultiLink(),
      refreshCapabilities(),
    ]);
  }

  Future<void> refreshCapabilities() async {
    if (!Platform.isAndroid || _disposed) return;
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>(
        'multiLinkCapabilities',
      );
      if (raw == null || _disposed) return;
      final simsRaw = raw['sims'] as List<Object?>? ?? const [];
      capabilities = MultiLinkCapabilities(
        deviceMode: '${raw['device_mode'] ?? 'SINGLE_SIM'}',
        modemCount: (raw['modem_count'] as num?)?.toInt() ?? 1,
        simCount: (raw['sim_count'] as num?)?.toInt() ?? 0,
        hasPhonePermission: raw['has_phone_permission'] == true,
        concurrentCellularActive:
            (raw['concurrent_cellular_active'] as num?)?.toInt() ?? 0,
        unavailableTransports: [
          for (final u
              in (raw['unavailable_transports'] as List<Object?>? ?? const []))
            '$u',
        ],
        sims: [
          for (final s in simsRaw)
            if (s is Map)
              MultiLinkSimInfo(
                subId: (s['sub_id'] as num?)?.toInt() ?? -1,
                slot: (s['slot'] as num?)?.toInt() ?? 1,
                carrier: '${s['carrier'] ?? ''}',
                isDefaultData: s['is_default_data'] == true,
              ),
        ],
      );
      notifyListeners();
    } on PlatformException {
      // Ignore transient channel errors.
    }
  }

  Future<void> refreshHotspot() async {
    if (!Platform.isAndroid) return;
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>('hotspotState');
      if (raw == null || _disposed) return;
      hotspot = _parseHotspot(raw);
      notifyListeners();
    } on PlatformException {
      // Ignore transient channel errors.
    }
  }

  Future<void> refreshMultiLink() async {
    if (core.status == null) {
      if (multiLink.enabled || multiLink.status != ToolRuntimeStatus.inactive) {
        multiLink = MultiLinkRuntimeState(
          enabled: false,
          status: ToolRuntimeStatus.inactive,
          mode: settings.multiLinkMode,
          mobileDataEnabled: settings.multiLinkMobileDataEnabled,
          mobileLimitMb: settings.multiLinkMobileLimitMb,
          excludedIds: settings.multiLinkExcludedInterfaces,
        );
        notifyListeners();
      }
      return;
    }
    try {
      final raw = await core.call((api) => api.multiLink());
      if (_disposed) return;
      final next = _parseMultiLink(raw);
      if (Platform.isAndroid && next.enabled && !multiLink.enabled) {
        unawaited(
          _channel.invokeMethod<void>('setMultiLinkActive', {
            'active': true,
            'dual_sim': settings.multiLinkDualSimEnabled,
          }),
        );
      }
      multiLink = next;
      notifyListeners();
    } on Object {
      // Core may be restarting.
    }
  }

  bool get isCurrentVpnConnected {
    if (settings.engineMode == EngineMode.electron) {
      return electron.snapshot.isConnected;
    }
    return core.status?.proxyOn == true;
  }

  Future<({HotspotToggleFailure failure, String? error})> toggleHotspot(
    bool enable,
  ) async {
    if (hotspotBusy) {
      return (failure: HotspotToggleFailure.none, error: null);
    }
    if (!Platform.isAndroid) {
      return (failure: HotspotToggleFailure.unsupportedPlatform, error: null);
    }
    hotspotBusy = true;
    notifyListeners();
    try {
      if (!enable) {
        final raw = await _channel.invokeMapMethod<String, Object?>('stopHotspot');
        if (raw != null) hotspot = _parseHotspot(raw);
        return (failure: HotspotToggleFailure.none, error: null);
      }

      // 1. Check live hotspot state first.
      await refreshHotspot();
      if (!hotspot.hotspotActive) {
        return (failure: HotspotToggleFailure.hotspotOff, error: 'HOTSPOT_OFF');
      }

      // 2. Check VPN connected.
      if (!isCurrentVpnConnected) {
        return (
          failure: HotspotToggleFailure.vpnNotConnected,
          error: 'VPN_NOT_CONNECTED',
        );
      }

      hotspot = HotspotRuntimeState(
        status: ToolRuntimeStatus.preparing,
        hotspotActive: hotspot.hotspotActive,
        hotspotIp: hotspot.hotspotIp,
        hotspotIface: hotspot.hotspotIface,
      );
      notifyListeners();

      int electronUpstreamPort = 0;
      if (settings.engineMode == EngineMode.electron) {
        final profile = electron.activeProfile;
        if (!profile.frontends.socks5) {
          await electron.saveNetwork(
            profile.copyWith(
              frontends: profile.frontends.copyWith(socks5: true),
            ),
            changedFields: const ['frontends.socks5'],
          );
        }
        electronUpstreamPort = electron.activeProfile.proxy.socksPort;
      }

      final raw = await _channel.invokeMapMethod<String, Object?>(
        'startHotspot',
        {
          'engineMode': settings.engineMode.name,
          'socksEnabled': settings.hotspotSocksEnabled,
          'socksPort': settings.hotspotSocksPort,
          'httpEnabled': settings.hotspotHttpEnabled,
          'httpPort': settings.hotspotHttpPort,
          'authEnabled': settings.hotspotAuthEnabled,
          'username': settings.hotspotUsername,
          'password': settings.hotspotPassword,
          'autoStopVpn': settings.hotspotAutoStopVpn,
          'autoStopHotspot': settings.hotspotAutoStopHotspot,
          'electronUpstreamPort': electronUpstreamPort,
        },
      );
      if (raw != null) hotspot = _parseHotspot(raw);
      if (!hotspot.running) {
        final err = hotspot.error ?? 'START_FAILED';
        final failure = switch (err) {
          'HOTSPOT_OFF' => HotspotToggleFailure.hotspotOff,
          'VPN_NOT_CONNECTED' => HotspotToggleFailure.vpnNotConnected,
          _ => HotspotToggleFailure.otherError,
        };
        return (failure: failure, error: err);
      }
      return (failure: HotspotToggleFailure.none, error: null);
    } on PlatformException catch (e) {
      return (
        failure: HotspotToggleFailure.otherError,
        error: e.message ?? e.code,
      );
    } finally {
      hotspotBusy = false;
      notifyListeners();
    }
  }

  Future<bool> openHotspotSettings() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('openHotspotSettings') ?? false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> blockHotspotClient(String ip, bool block) async {
    if (!Platform.isAndroid) return;
    final raw = await _channel.invokeMapMethod<String, Object?>(
      'blockHotspotClient',
      {'ip': ip, 'block': block},
    );
    if (raw != null) {
      hotspot = _parseHotspot(raw);
      notifyListeners();
    }
  }

  Future<({MultiLinkToggleFailure failure, String? error})> toggleMultiLink(
    bool enable,
  ) async {
    if (multiLinkBusy) {
      return (failure: MultiLinkToggleFailure.none, error: null);
    }
    if (enable && settings.engineMode == EngineMode.electron) {
      return (
        failure: MultiLinkToggleFailure.incompatibleElectron,
        error: null,
      );
    }
    if (core.status == null) {
      return (failure: MultiLinkToggleFailure.coreUnavailable, error: null);
    }

    multiLinkBusy = true;
    if (enable) {
      multiLink = MultiLinkRuntimeState(
        enabled: multiLink.enabled,
        status: ToolRuntimeStatus.checking,
        mode: settings.multiLinkMode,
        mobileDataEnabled: settings.multiLinkMobileDataEnabled,
        mobileLimitMb: settings.multiLinkMobileLimitMb,
        excludedIds: settings.multiLinkExcludedInterfaces,
        links: multiLink.links,
      );
    }
    notifyListeners();

    try {
      if (Platform.isAndroid) {
        if (enable && !capabilities.hasPhonePermission) {
          unawaited(_channel.invokeMethod<void>('requestPhonePermission'));
        }
        await _channel.invokeMethod<void>('setMultiLinkActive', {
          'active': enable,
          'dual_sim': settings.multiLinkDualSimEnabled,
        });
        if (enable) {
          // Allow Android ConnectivityManager requestNetwork callbacks to settle.
          await Future<void>.delayed(const Duration(milliseconds: 600));
        }
      }

      if (enable) {
        final probeRaw = await core.call((api) => api.multiLink());
        final probed = _parseMultiLink(probeRaw);
        if (probed.usableCount < 2) {
          if (Platform.isAndroid) {
            await _channel.invokeMethod<void>('setMultiLinkActive', {
              'active': false,
            });
          }
          multiLink = probed;
          return (
            failure: MultiLinkToggleFailure.noSecondNetwork,
            error: 'NO_SECOND_NETWORK',
          );
        }
      }

      final raw = await core.call(
        (api) => api.setMultiLink({
          'enabled': enable,
          'mode': settings.multiLinkMode,
          'mobile_data_enabled': settings.multiLinkMobileDataEnabled,
          'mobile_limit_mb': settings.multiLinkMobileLimitMb,
          'excluded_ids': settings.multiLinkExcludedInterfaces,
          'priority_order': settings.multiLinkPriorityOrder,
          'auto_failover': settings.multiLinkAutoFailover,
          'auto_recovery': settings.multiLinkAutoRecovery,
        }),
      );
      multiLink = _parseMultiLink(raw);
      return (failure: MultiLinkToggleFailure.none, error: null);
    } on Object catch (e) {
      return (failure: MultiLinkToggleFailure.otherError, error: '$e');
    } finally {
      multiLinkBusy = false;
      notifyListeners();
    }
  }

  Future<void> applyMultiLinkSettings({
    String? mode,
    bool? mobileDataEnabled,
    int? mobileLimitMb,
    List<String>? excludedIds,
    List<String>? priorityOrder,
    bool? autoFailover,
    bool? autoRecovery,
    bool? dualSimEnabled,
  }) async {
    settings.update(
      multiLinkMode: mode,
      multiLinkMobileDataEnabled: mobileDataEnabled,
      multiLinkMobileLimitMb: mobileLimitMb,
      multiLinkExcludedInterfaces: excludedIds,
      multiLinkPriorityOrder: priorityOrder,
      multiLinkAutoFailover: autoFailover,
      multiLinkAutoRecovery: autoRecovery,
      multiLinkDualSimEnabled: dualSimEnabled,
    );
    if (dualSimEnabled != null && Platform.isAndroid && multiLink.enabled) {
      unawaited(
        _channel.invokeMethod<void>('setMultiLinkActive', {
          'active': true,
          'dual_sim': dualSimEnabled,
        }),
      );
    }
    if (core.status == null) return;
    try {
      final raw = await core.call(
        (api) => api.setMultiLink({
          'mode': ?mode,
          'mobile_data_enabled': ?mobileDataEnabled,
          'mobile_limit_mb': ?mobileLimitMb,
          'excluded_ids': ?excludedIds,
          'priority_order': ?priorityOrder,
          'auto_failover': ?autoFailover,
          'auto_recovery': ?autoRecovery,
        }),
      );
      multiLink = _parseMultiLink(raw);
      notifyListeners();
    } on Object {
      // Ignore if core not running.
    }
  }

  ({String username, String password}) generateRandomCredentials() {
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final r = Random.secure();
    String pick(int len) =>
        List.generate(len, (_) => chars[r.nextInt(chars.length)]).join();
    return (username: 'ev_${pick(5)}', password: pick(10));
  }

  HotspotRuntimeState _parseHotspot(Map<String, Object?> m) {
    final running = m['running'] == true;
    final stStr = '${m['status'] ?? 'inactive'}';
    final status = switch (stStr) {
      'preparing' => ToolRuntimeStatus.preparing,
      'running' => ToolRuntimeStatus.running,
      'active' => ToolRuntimeStatus.active,
      'error' => ToolRuntimeStatus.error,
      _ => ToolRuntimeStatus.inactive,
    };
    final clientsRaw = m['clients'] as List<Object?>? ?? const [];
    final clients = <HotspotClientInfo>[
      for (final c in clientsRaw)
        if (c is Map)
          HotspotClientInfo(
            ip: '${c['ip'] ?? ''}',
            activeConns: (c['active_conns'] as num?)?.toInt() ?? 0,
            rxBytes: (c['rx_bytes'] as num?)?.toInt() ?? 0,
            txBytes: (c['tx_bytes'] as num?)?.toInt() ?? 0,
            blocked: c['blocked'] == true,
          ),
    ];
    return HotspotRuntimeState(
      running: running,
      status: status,
      error: m['error'] as String?,
      hotspotActive: m['hotspot_active'] == true,
      hotspotIp: '${m['hotspot_ip'] ?? ''}',
      hotspotIface: '${m['hotspot_iface'] ?? ''}',
      socksPort: (m['socks_port'] as num?)?.toInt() ?? 0,
      httpPort: (m['http_port'] as num?)?.toInt() ?? 0,
      rxBps: (m['rx_bps'] as num?)?.toInt() ?? 0,
      txBps: (m['tx_bps'] as num?)?.toInt() ?? 0,
      rxBytes: (m['rx_bytes'] as num?)?.toInt() ?? 0,
      txBytes: (m['tx_bytes'] as num?)?.toInt() ?? 0,
      clients: clients,
    );
  }

  MultiLinkRuntimeState _parseMultiLink(Map<String, Object?> m) {
    final enabled = m['enabled'] == true;
    final stStr = '${m['status'] ?? 'inactive'}';
    final status = switch (stStr) {
      'running' => ToolRuntimeStatus.running,
      'active' => ToolRuntimeStatus.active,
      'error' => ToolRuntimeStatus.error,
      _ => ToolRuntimeStatus.inactive,
    };
    final linksRaw = m['links'] as List<Object?>? ?? const [];
    final links = <MultiLinkInterfaceInfo>[
      for (final l in linksRaw)
        if (l is Map)
          MultiLinkInterfaceInfo(
            id: '${l['id'] ?? ''}',
            name: '${l['name'] ?? ''}',
            type: '${l['type'] ?? 'other'}',
            connected: l['connected'] == true,
            hasInternet: l['has_internet'] == true,
            enabled: l['enabled'] == true,
            healthy: l['healthy'] == true,
            activeConns: (l['active_conns'] as num?)?.toInt() ?? 0,
            totalConns: (l['total_conns'] as num?)?.toInt() ?? 0,
            bytesRx: (l['bytes_rx'] as num?)?.toInt() ?? 0,
            bytesTx: (l['bytes_tx'] as num?)?.toInt() ?? 0,
            speedRxBps: (l['speed_rx_bps'] as num?)?.toInt() ?? 0,
            speedTxBps: (l['speed_tx_bps'] as num?)?.toInt() ?? 0,
            sharePercent: (l['share_percent'] as num?)?.toDouble() ?? 0,
            latencyMs: (l['latency_ms'] as num?)?.toInt() ?? 0,
            subId: (l['sub_id'] as num?)?.toInt() ?? -1,
            slotIndex: (l['slot_index'] as num?)?.toInt() ?? -1,
            validated: l['validated'] != false,
            downKbps: (l['down_kbps'] as num?)?.toInt() ?? 0,
            upKbps: (l['up_kbps'] as num?)?.toInt() ?? 0,
          ),
    ];
    return MultiLinkRuntimeState(
      enabled: enabled,
      status: status,
      error: m['error'] as String?,
      mode: '${m['mode'] ?? settings.multiLinkMode}',
      mobileDataEnabled: m['mobile_data_enabled'] != false,
      mobileLimitMb: (m['mobile_limit_mb'] as num?)?.toInt() ?? 0,
      mobileUsedBytes: (m['mobile_used_bytes'] as num?)?.toInt() ?? 0,
      excludedIds: [
        for (final x in (m['excluded_ids'] as List<Object?>? ?? const [])) '$x',
      ],
      priorityOrder: [
        for (final x in (m['priority_order'] as List<Object?>? ?? const []))
          '$x',
      ],
      autoFailover: m['auto_failover'] != false,
      autoRecovery: m['auto_recovery'] != false,
      links: links,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    stopPolling();
    super.dispose();
  }
}
