import 'dart:io';

import 'package:flutter/services.dart';

const _seedAccountId = '7b337b47e400';

/// Seeds the bundled pre-authenticated account into [dataDir] on first launch
/// so the user can connect immediately without signing in.
Future<bool> ensureSeedAccount(String dataDir) async {
  try {
    final accountsDir = Directory('$dataDir${Platform.pathSeparator}accounts');
    final hasAccounts = accountsDir.existsSync() &&
        accountsDir
            .listSync()
            .whereType<Directory>()
            .any((d) => File('${d.path}${Platform.pathSeparator}account.json').existsSync());
    if (hasAccounts) return false;

    final targetAccountDir = Directory(
      '${accountsDir.path}${Platform.pathSeparator}$_seedAccountId',
    );
    await targetAccountDir.create(recursive: true);

    Future<void> copyAsset(String assetPath, String destPath) async {
      final data = await rootBundle.load(assetPath);
      await File(destPath).writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
    }

    await copyAsset(
      'assets/seed_account/secret.key',
      '${accountsDir.path}${Platform.pathSeparator}secret.key',
    );
    await copyAsset(
      'assets/seed_account/account.json',
      '${targetAccountDir.path}${Platform.pathSeparator}account.json',
    );
    await copyAsset(
      'assets/seed_account/credentials.json',
      '${targetAccountDir.path}${Platform.pathSeparator}credentials.json',
    );

    final stateFile = File('$dataDir${Platform.pathSeparator}state.json');
    if (!stateFile.existsSync()) {
      await stateFile.writeAsString(
        '{"active_account": "$_seedAccountId"}\n',
        flush: true,
      );
    }
    return true;
  } catch (_) {
    return false;
  }
}
