import 'dart:async';
import 'dart:typed_data';

import 'package:evolith_vpn/electron/core/app_strings.dart';
import 'package:evolith_vpn/electron/core/user_facing_errors.dart';
import 'package:evolith_vpn/electron/models/app_models.dart';
import 'package:evolith_vpn/electron/models/diagnostics_models.dart';
import 'package:evolith_vpn/electron/services/engine_client.dart';
import 'package:evolith_vpn/electron/state/app_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeInitialIdentityEngine
    implements EngineClient, InitialIdentityClient {
  _FakeInitialIdentityEngine();

  int initializeCalls = 0;
  int getStateCalls = 0;
  int connectCalls = 0;
  bool lastResumeOnly = false;
  bool accountReady = false;
  InitialIdentityPhase nextGetStatePhase = InitialIdentityPhase.idle;
  String? nextGetStateOperationId;
  String? nextGetStateErrorCode;
  Future<InitialIdentityState> Function(
    UsqueProfile profile, {
    required String operationId,
    required IdentityProvisioningMethod method,
    bool resumeOnly,
  })? onInitializeIdentity;

  @override
  bool get supportsSnapshotEvents => false;

  @override
  Stream<EngineSnapshotEvent> get snapshotEvents => const Stream.empty();

  ProfileCatalog _catalog() {
    final profile = UsqueProfile.defaultProfile();
    return ProfileCatalog(
      profiles: [profile],
      activeProfileId: profile.id,
      identityStates: {
        profile.id: accountReady
            ? ProfileIdentityState.ready
            : ProfileIdentityState.missing,
      },
      identityStatuses: {
        profile.id: ProfileIdentityStatus(
          state: accountReady
              ? ProfileIdentityState.ready
              : ProfileIdentityState.missing,
        ),
      },
    );
  }

  @override
  Future<ProfileCatalog> importLegacyProfiles(
    List<UsqueProfile> profiles,
    String activeProfileId,
  ) async => _catalog();

  @override
  Future<InitialIdentityState> getInitialIdentityState(String profileId) async {
    getStateCalls += 1;
    return InitialIdentityState(
      operationId: nextGetStateOperationId ?? '',
      profileId: profileId,
      phase: accountReady
          ? InitialIdentityPhase.completed
          : nextGetStatePhase,
      errorCode: nextGetStateErrorCode ?? '',
      reused: accountReady,
    );
  }

  @override
  Future<InitialIdentityState> initializeIdentity(
    UsqueProfile profile, {
    required String operationId,
    required IdentityProvisioningMethod method,
    bool resumeOnly = false,
    String? licenseKey,
    String? teamName,
    String? callbackUri,
  }) async {
    initializeCalls += 1;
    lastResumeOnly = resumeOnly;
    final handler = onInitializeIdentity;
    if (handler != null) {
      return handler(
        profile,
        operationId: operationId,
        method: method,
        resumeOnly: resumeOnly,
      );
    }
    accountReady = true;
    return InitialIdentityState(
      operationId: operationId,
      profileId: profile.id,
      phase: InitialIdentityPhase.completed,
    );
  }

  @override
  Future<EngineSnapshot> connect(UsqueProfile profile) async {
    connectCalls += 1;
    return const EngineSnapshot(phase: ConnectionPhase.connected);
  }

  @override
  Future<EngineSnapshot> disconnect() async =>
      const EngineSnapshot(phase: ConnectionPhase.disconnected);

  @override
  Future<EngineSnapshot> retry() async =>
      const EngineSnapshot(phase: ConnectionPhase.disconnected);

  @override
  Future<EngineSnapshot> snapshot() async =>
      const EngineSnapshot(phase: ConnectionPhase.disconnected);

  @override
  Future<NetworkQualitySnapshot?> getNetworkQuality() async => null;

  @override
  Future<EngineCapabilities?> getCapabilities() async =>
      const EngineCapabilities(
        vpn: true,
        automaticEndpoints: true,
        endpointPresets: true,
      );

  @override
  Future<NetworkSettingsState> getNetworkSettingsState() async =>
      const NetworkSettingsState(sourceEpoch: '0', sequence: 0);

  @override
  Future<NetworkSettingsState> saveNetworkSettings(
    String operationId,
    String accountId,
    UsqueProfile values,
    List<String> changedFields,
  ) async => const NetworkSettingsState(sourceEpoch: '0', sequence: 0);

  @override
  Future<Map<String, Object?>> scenarioCommand(
    Map<String, Object?> request,
  ) async => const {'scenarios': <Object?>[], 'revision': 0};

  @override
  Future<PlatformPreferences> platformPreferences() async =>
      const PlatformPreferences();

  @override
  Future<PerAppProxySettings> perAppProxy() async =>
      const PerAppProxySettings();

  @override
  Future<PerAppProxySettings> setPerAppProxy(
    PerAppProxySettings settings,
  ) async => settings;

  @override
  Future<String?> consumeLaunchTarget() async => null;

  @override
  Future<DiagnosticSession?> getDiagnostics() async => null;

  @override
  Future<ConnectionTimeline> getConnectionTimeline() async =>
      ConnectionTimeline();

  @override
  Future<GeoRulesList> listGeoRules() async => const GeoRulesList();

  @override
  Future<UpdateCheckResult> checkForUpdates({bool manual = true}) async =>
      const UpdateCheckResult.current();

  @override
  Future<void> clearAllData({required bool confirmed}) async {}

  @override
  Future<void> upsertProfile(UsqueProfile profile) async {}

  @override
  Future<void> renameProfile(String profileId, String name) async {}

  @override
  Future<void> deleteProfile(String profileId) async {}

  @override
  Future<void> setActiveProfile(String profileId) async {}

  @override
  Future<void> provisionIdentity(
    UsqueProfile profile, {
    required IdentityProvisioningMethod method,
    String? licenseKey,
    String? teamName,
    String? callbackUri,
  }) async {}

  @override
  Future<ProfileCatalog> createProfileWithIdentity(
    UsqueProfile profile, {
    required IdentityProvisioningMethod method,
    String? licenseKey,
    String? teamName,
    String? callbackUri,
  }) async => _catalog();

  @override
  Future<void> reconfigureActiveProfile(UsqueProfile profile) async {}

  @override
  Future<void> updateProxyAuth(
    String profileId, {
    required String username,
    required String password,
    bool confirmed = true,
  }) async {}

  @override
  Future<void> copyLicenseKey(String profileId) async {}

  @override
  Future<void> updateLicenseKey(String profileId, String licenseKey) async {}

  @override
  Future<void> unbindLicenseKey(String profileId) async {}

  @override
  Future<String?> exportWarpSecret(String profileId) async => null;

  @override
  Future<String?> beginZeroTrustLogin(String teamName) async => null;

  @override
  Future<String?> consumeZeroTrustCallback() async => null;

  @override
  Future<void> cancelZeroTrustLogin() async {}

  @override
  Future<void> setStartOnBoot(bool enabled) async {}

  @override
  Future<void> setCloseToTray(bool enabled) async {}

  @override
  Future<void> setHideFromRecents(bool enabled) async {}

  @override
  Future<void> requestAddQuickSettingsTile() async {}

  @override
  Future<List<InstalledAppInfo>> listInstalledApps() async => const [];

  @override
  Future<Uint8List?> getAppIcon(String packageName) async => null;

  @override
  Future<void> openAlwaysOnVpnSettings() async {}

  @override
  Future<DiagnosticSession> startDiagnostics(DiagnosticMode mode) async =>
      DiagnosticSession(
        sessionId: '1',
        mode: DiagnosticMode.standard,
        state: DiagnosticSessionState.completed,
        startedAt: DateTime.fromMillisecondsSinceEpoch(0),
      );

  @override
  Future<DiagnosticSession> cancelDiagnostics(String sessionId) async =>
      DiagnosticSession(
        sessionId: '1',
        mode: DiagnosticMode.standard,
        state: DiagnosticSessionState.cancelled,
        startedAt: DateTime.fromMillisecondsSinceEpoch(0),
      );

  @override
  Future<String?> exportDiagnostics({String? diagnosticSessionId}) async =>
      null;

  @override
  Future<String> getUpdateCacheDirectory() async => '';

  @override
  Future<void> verifyUpdatePackage({
    required String path,
    required String version,
    required UpdatePackage package,
  }) async {}

  @override
  Future<void> installUpdatePackage({
    required String path,
    required String version,
    required UpdatePackage package,
  }) async {}

  @override
  Future<List<GeoRulesUpdateResult>> downloadGeoRules(
    String countryCode,
  ) async => const [];

  @override
  Future<List<GeoRulesUpdateResult>> updateAllGeoRules() async => const [];

  @override
  void dispose() {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('every WARP registration error category maps to a specific message', () {
    const codes = [
      'NETWORK_UNAVAILABLE',
      'DNS_FAILURE',
      'TLS_FAILURE',
      'HTTP_TIMEOUT',
      'HTTP_ERROR',
      'RATE_LIMITED',
      'REGISTRATION_REJECTED',
      'INVALID_RESPONSE',
      'JSON_PARSE_FAILURE',
      'KEY_GENERATION_FAILURE',
      'KEY_STORAGE_FAILURE',
      'ACCOUNT_PERSISTENCE_FAILURE',
      'MASQUE_CONFIG_FAILURE',
      'UNKNOWN_REGISTRATION_ERROR',
      'INITIAL_IDENTITY_BUSY',
      'INITIAL_IDENTITY_COMMIT_FAILED',
      'INITIAL_IDENTITY_REPAIR_REQUIRED',
      'REGISTRATION_FAILED',
      'INITIAL_IDENTITY_STATE_FAILED',
    ];
    for (final lang in [LocalePreference.english, LocalePreference.persian]) {
      final strings = AppStrings(lang);
      final generic = strings.get('operation_failed');
      for (final code in codes) {
        final msg = userFacingFailure(strings, code: code);
        expect(
          msg,
          isNot(generic),
          reason: '$code fell back to generic operation_failed for $lang',
        );
        expect(msg, isNotEmpty);
      }
    }
  });

  test('fresh install auto-registers once and reaches ready', () async {
    final engine = _FakeInitialIdentityEngine();
    final controller = AppController(engine);
    addTearDown(controller.dispose);

    final ok = await controller.ensureSilentAutoWarpReady();
    expect(ok, isTrue);
    expect(controller.warpRegistrationStatus, WarpRegistrationStatus.ready);
    expect(controller.onboardingComplete, isTrue);
    expect(engine.initializeCalls, 1);

    // Subsequent call or restart with saved account does not re-register.
    final okAgain = await controller.ensureSilentAutoWarpReady();
    expect(okAgain, isTrue);
    expect(engine.initializeCalls, 1);
    expect(controller.lastError, isNull);
  });

  test('concurrent auto-registration calls share a single operation', () async {
    final completer = Completer<InitialIdentityState>();
    final engine = _FakeInitialIdentityEngine()
      ..onInitializeIdentity = (
        profile, {
        required operationId,
        required method,
        resumeOnly = false,
      }) => completer.future;
    final controller = AppController(engine);
    addTearDown(controller.dispose);

    final f1 = controller.ensureSilentAutoWarpReady();
    final f2 = controller.ensureSilentAutoWarpReady();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(engine.initializeCalls, 1);

    engine.accountReady = true;
    completer.complete(
      InitialIdentityState(
        operationId: 'op-1',
        profileId: UsqueProfile.defaultProfileId,
        phase: InitialIdentityPhase.completed,
      ),
    );
    expect(await Future.wait([f1, f2]), [true, true]);
    expect(controller.warpRegistrationStatus, WarpRegistrationStatus.ready);
  });

  test('interrupted registration resumes without creating new account', () async {
    final engine = _FakeInitialIdentityEngine()
      ..nextGetStatePhase = InitialIdentityPhase.interrupted
      ..nextGetStateOperationId = '11111111-1111-4111-8111-111111111111'
      ..nextGetStateErrorCode = 'INITIAL_IDENTITY_INTERRUPTED'
      ..onInitializeIdentity = (
        profile, {
        required operationId,
        required method,
        resumeOnly = false,
      }) async {
        expect(resumeOnly, isTrue);
        expect(operationId, '11111111-1111-4111-8111-111111111111');
        return InitialIdentityState(
          operationId: operationId,
          profileId: profile.id,
          phase: InitialIdentityPhase.completed,
        );
      };
    final controller = AppController(engine);
    addTearDown(controller.dispose);

    engine.onInitializeIdentity = (
      profile, {
      required operationId,
      required method,
      resumeOnly = false,
    }) async {
      engine.accountReady = true;
      return InitialIdentityState(
        operationId: operationId,
        profileId: profile.id,
        phase: InitialIdentityPhase.completed,
      );
    };

    final ok = await controller.ensureSilentAutoWarpReady();
    expect(ok, isTrue);
    expect(engine.lastResumeOnly, isTrue);
    expect(engine.initializeCalls, 1);
    expect(controller.warpRegistrationStatus, WarpRegistrationStatus.ready);
  });

  test('categorized failures surface real error and allow retry', () async {
    const errorCodes = [
      'NETWORK_UNAVAILABLE',
      'DNS_FAILURE',
      'TLS_FAILURE',
      'HTTP_TIMEOUT',
      'HTTP_ERROR',
      'RATE_LIMITED',
      'REGISTRATION_REJECTED',
      'INVALID_RESPONSE',
      'JSON_PARSE_FAILURE',
      'KEY_GENERATION_FAILURE',
      'KEY_STORAGE_FAILURE',
      'ACCOUNT_PERSISTENCE_FAILURE',
      'MASQUE_CONFIG_FAILURE',
    ];

    for (final code in errorCodes) {
      SharedPreferences.setMockInitialValues({});
      var shouldFail = true;
      final engine = _FakeInitialIdentityEngine()
        ..onInitializeIdentity = (
          profile, {
          required operationId,
          required method,
          resumeOnly = false,
        }) async {
          if (shouldFail) {
            return InitialIdentityState(
              operationId: operationId,
              profileId: profile.id,
              phase: InitialIdentityPhase.failed,
              errorCode: code,
            );
          }
          return InitialIdentityState(
            operationId: operationId,
            profileId: profile.id,
            phase: InitialIdentityPhase.completed,
          );
        };
      final controller = AppController(engine);

      final ok = await controller.ensureSilentAutoWarpReady();
      expect(ok, isFalse, reason: '$code should fail first attempt');
      expect(
        controller.warpRegistrationStatus,
        WarpRegistrationStatus.failed,
      );
      expect(controller.lastRegistrationErrorCode, code);
      expect(
        controller.lastRegistrationErrorMessage,
        userFacingFailure(controller.strings, code: code),
      );
      expect(controller.onboardingComplete, isFalse);

      // Retry succeeds
      shouldFail = false;
      engine.accountReady = true;
      final retryOk = await controller.ensureSilentAutoWarpReady();
      expect(retryOk, isTrue, reason: '$code should recover on retry');
      expect(controller.warpRegistrationStatus, WarpRegistrationStatus.ready);
      expect(controller.lastRegistrationErrorCode, isNull);
      controller.dispose();
    }
  });
}
