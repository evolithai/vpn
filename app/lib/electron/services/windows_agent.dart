import 'dart:async';
import 'dart:io';

/// The privileged Windows helper (`usque-agent`) that applies Electron's TUN
/// adapter, the system proxy, and the kill switch. An unprivileged process
/// cannot create a TUN adapter or change WinINET's proxy: upstream Usque
/// installs this helper as the `usque-agent` service (LocalSystem) with its
/// MSI, and the Engine talks to it over its own Named Pipe.
///
/// This build copies the signed helper beside the app instead, so the app
/// registers the service itself the first time Electron needs either. That
/// is one administrator prompt; a refused prompt leaves both unavailable
/// until the user asks again, and the connection still works through the
/// local SOCKS5/HTTP listeners.
class WindowsAgent {
  WindowsAgent._();

  static const serviceName = 'UsqueAgent';

  /// SHA-256 of the `CN=Usque Release Signing` certificate both bundled
  /// binaries are signed with; the helper accepts the Engine only when its
  /// signature matches this.
  static const signerSha256 =
      '12cecd1302aba36bdd920c86b1541e2dab34a7f5a0e13a990345bb8bc6777f9d';

  static String get _directory => File(Platform.resolvedExecutable).parent.path;

  static String get agentExecutable =>
      '$_directory${Platform.pathSeparator}evolith-agent.exe';

  static String get engineExecutable =>
      '$_directory${Platform.pathSeparator}evolith-engine.exe';

  static String get wintunLibrary =>
      '$_directory${Platform.pathSeparator}wintun.dll';

  /// Whether the bundled helper is beside the app; a portable copy carries it.
  static Future<bool> isBundled() async {
    if (!Platform.isWindows) return false;
    try {
      return await File(agentExecutable).exists() &&
          await File(engineExecutable).exists();
    } on FileSystemException {
      return false;
    }
  }

  /// Whether Windows' service manager knows the helper with the current
  /// bundled executable and engine paths.
  static Future<bool> isInstalled() async {
    if (!Platform.isWindows) return false;
    try {
      final result = await Process.run('sc.exe', ['qc', serviceName]);
      if (result.exitCode != 0) return false;
      final out = '${result.stdout}'.toLowerCase();
      return out.contains(agentExecutable.toLowerCase()) &&
          out.contains(engineExecutable.toLowerCase());
    } on ProcessException {
      return false;
    }
  }

  /// Clears the post-refusal retry cooldown so an explicit user action (such
  /// as choosing TUN or System Proxy) can prompt immediately.
  static void resetRetryGate() {
    _blockedUntil = null;
  }

  /// Installs (once) and starts the helper, so TUN and the system proxy can
  /// be applied. False when Windows, the user, or the signature check
  /// refuses; the caller then keeps the local listeners.
  ///
  /// It is bounded: an administrator prompt nobody answers must not hold
  /// Connect. A refusal is remembered for [_retryGap], so a second Connect
  /// does not ask again at once.
  static Future<bool> ensureReady() async {
    if (!Platform.isWindows) return false;
    final blockedUntil = _blockedUntil;
    if (blockedUntil != null && DateTime.now().isBefore(blockedUntil)) {
      return false;
    }
    bool ready;
    try {
      ready = await _ensureReady().timeout(_promptDeadline);
    } on TimeoutException {
      ready = false;
    }
    _blockedUntil = ready ? null : DateTime.now().add(_retryGap);
    return ready;
  }

  static DateTime? _blockedUntil;

  /// How long an unanswered administrator prompt may hold Connect, and how
  /// long a refusal keeps the next Connect from asking again.
  static const _promptDeadline = Duration(seconds: 25);
  static const _retryGap = Duration(minutes: 5);

  static Future<bool> _ensureReady() async {
    if (!await isBundled()) return false;
    if (!await isInstalled() && !await _install()) return false;
    return _start();
  }

  static String _psSingleQuote(String value) =>
      "'${value.replaceAll("'", "''")}'";

  static Future<bool> _install() async {
    final binary =
        '"$agentExecutable" --service '
        '--engine-path "$engineExecutable" '
        '--signer-sha256 $signerSha256 '
        '--wintun "$wintunLibrary"';
    final script = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}'
      'evolith-agent-install.ps1',
    );
    try {
      await script.writeAsString(
        '\$ErrorActionPreference = \'Stop\'\n'
        'foreach (\$old in @(\'usque-agent\', ${_psSingleQuote(serviceName)})) {\n'
        '  \$existing = Get-Service -Name \$old -ErrorAction SilentlyContinue\n'
        '  if (\$existing) {\n'
        '    if (\$existing.Status -ne \'Stopped\') {\n'
        '      Stop-Service -Name \$old -Force -ErrorAction SilentlyContinue\n'
        '      \$existing.WaitForStatus(\'Stopped\', [TimeSpan]::FromSeconds(10))\n'
        '    }\n'
        '    & sc.exe delete \$old | Out-Null\n'
        '    Start-Sleep -Milliseconds 400\n'
        '  }\n'
        '}\n'
        'New-Service -Name ${_psSingleQuote(serviceName)} '
        '-BinaryPathName ${_psSingleQuote(binary)} '
        '-DisplayName \'Usque Agent\' -StartupType Automatic | Out-Null\n'
        'Start-Service -Name ${_psSingleQuote(serviceName)}\n',
      );
      // Await inside the try: the finally removes the script, so the
      // elevated copy must have finished reading it first.
      return await _runElevated(script.path);
    } on FileSystemException {
      return false;
    } finally {
      try {
        if (await script.exists()) await script.delete();
      } on FileSystemException {
        // The elevated copy has read it already; a leftover is harmless.
      }
    }
  }

  /// Runs the installer with the administrator prompt Windows shows for
  /// `runas`. A refused prompt answers a non-zero code instead of throwing.
  static Future<bool> _runElevated(String script) async {
    try {
      final result = await Process.run('powershell.exe', [
        '-NoProfile',
        '-ExecutionPolicy',
        'Bypass',
        '-Command',
        r'$p = Start-Process -FilePath powershell.exe -ArgumentList '
            r"'-NoProfile','-ExecutionPolicy','Bypass','-File',$env:EVOLITH_AGENT_SCRIPT "
            r'-Verb RunAs -Wait -PassThru; exit $p.ExitCode',
      ],
          environment: {'EVOLITH_AGENT_SCRIPT': script}).timeout(
        // A prompt left open, or an elevated copy that never returns, must
        // not keep this Connect waiting.
        const Duration(seconds: 40),
      );
      return result.exitCode == 0;
    } on ProcessException {
      return false;
    } on TimeoutException {
      return false;
    }
  }

  static Future<bool> _start() async {
    try {
      final query = await Process.run('sc.exe', ['query', serviceName]);
      if (query.exitCode == 0 && '${query.stdout}'.contains('RUNNING')) {
        return true;
      }
      final result = await Process.run('sc.exe', ['start', serviceName]);
      // 1056 is "the service is already running".
      if (result.exitCode == 0 || '${result.stdout}'.contains('1056')) {
        return true;
      }
      // Starting a stopped LocalSystem service usually requires elevation.
      final script = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}'
        'evolith-agent-start.ps1',
      );
      try {
        await script.writeAsString(
          '\$ErrorActionPreference = \'Stop\'\n'
          'Start-Service -Name ${_psSingleQuote(serviceName)}\n',
        );
        return await _runElevated(script.path);
      } finally {
        try {
          if (await script.exists()) await script.delete();
        } on FileSystemException {
          // Ignore cleanup errors.
        }
      }
    } on ProcessException {
      return false;
    } on FileSystemException {
      return false;
    }
  }
}
