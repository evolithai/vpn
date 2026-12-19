import 'dart:io';

import 'package:flutter/services.dart';

const _seedAccountId = '7b337b47e400';

/// Seeds the bundled pre-authenticated account into [dataDir] so the user can
/// connect immediately without signing in.
///
/// It also repairs a partial seed left by a build that shipped without the
/// credential assets: any missing file of the seed account is written again.
Future<bool> ensureSeedAccount(String dataDir) async {
  try {
    final sep = Platform.pathSeparator;
    final accountsDir = Directory('$dataDir${sep}accounts');
    final hasAccount =
        accountsDir.existsSync() &&
        accountsDir.listSync().whereType<Directory>().any((d) {
          final path = d.path;
          return File('$path${sep}account.json').existsSync() &&
              File('$path${sep}credentials.json').existsSync();
        });
    if (hasAccount) return false;

    final targetAccountDir = Directory(
      '${accountsDir.path}$sep$_seedAccountId',
    );
    await targetAccountDir.create(recursive: true);

    var wrote = false;
    Future<void> copyIfMissing(String assetPath, String destPath) async {
      final dest = File(destPath);
      if (dest.existsSync() && await dest.length() > 0) return;
      final data = await rootBundle.load(assetPath);
      await dest.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      wrote = true;
    }

    await copyIfMissing(
      'assets/seed_account/secret.key',
      '${accountsDir.path}${sep}secret.key',
    );
    await copyIfMissing(
      'assets/seed_account/account.json',
      '${targetAccountDir.path}${sep}account.json',
    );
    await copyIfMissing(
      'assets/seed_account/credentials.json',
      '${targetAccountDir.path}${sep}credentials.json',
    );

    final stateFile = File('$dataDir${sep}state.json');
    if (!stateFile.existsSync()) {
      await stateFile.writeAsString(
        '{"active_account": "$_seedAccountId"}\n',
        flush: true,
      );
    }
    return wrote;
  } catch (_) {
    return false;
  }
}
