import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Mise à jour de l'appli depuis la dernière Release GitHub du dépôt.
///
/// La CI publie à chaque modification de `main` une Release `v1.2.0-build27`
/// contenant `tic-tac-sante.apk`, signé avec la même clé. L'appli compare
/// son numéro de build (versionCode Android) à celui de la Release, télécharge
/// l'APK puis ouvre l'écran d'installation d'Android, qui demande confirmation.
///
/// Internet n'est utilisé qu'ici, quand la personne appuie sur le bouton :
/// aucune donnée n'est envoyée.

const latestReleaseUrl =
    'https://api.github.com/repos/Babas50/tic-tac-sante/releases/latest';
const apkAssetName = 'tic-tac-sante.apk';

/// Version installée sur le téléphone.
class InstalledVersion {
  final String name;
  final int build;
  const InstalledVersion(this.name, this.build);
  String get label => '$name (build $build)';
}

/// Dernière version publiée.
class ReleaseInfo {
  final String name;
  final int build;
  final String apkUrl;
  final int apkSize;
  final DateTime? publishedAt;
  final String changes;
  const ReleaseInfo({
    required this.name,
    required this.build,
    required this.apkUrl,
    required this.apkSize,
    required this.publishedAt,
    required this.changes,
  });

  String get label => '$name (build $build)';
  bool isNewerThan(InstalledVersion v) => build > v.build;
}

/// Lit le numéro de build d'une étiquette `v1.2.0-build27` (27).
int? buildFromTag(String tag) {
  final m = RegExp(r'build(\d+)$').firstMatch(tag.trim());
  return m == null ? null : int.parse(m.group(1)!);
}

/// Lit le nom de version d'une étiquette `v1.2.0-build27` (1.2.0).
String nameFromTag(String tag) {
  final m = RegExp(r'^v?(.+?)-build\d+$').firstMatch(tag.trim());
  return m?.group(1) ?? tag;
}

/// Extrait le résumé des modifications du texte de la Release : ce qui suit
/// « Modifications : », sans la ligne technique « Merge pull request ... ».
String changesFromBody(String body) {
  final i = body.indexOf('Modifications :');
  if (i < 0) return '';
  final lines = body
      .substring(i + 'Modifications :'.length)
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty && !l.startsWith('Merge pull request') && !l.startsWith('Merge branch'))
      .toList();
  return lines.join('\n');
}

/// Interprète la réponse JSON de l'API GitHub (dernière Release).
/// Lève [FormatException] si la Release n'a pas d'APK ou de numéro de build.
ReleaseInfo parseRelease(Map<String, dynamic> json) {
  final tag = (json['tag_name'] as String?) ?? '';
  final build = buildFromTag(tag);
  if (build == null) throw FormatException('Version publiée illisible : « $tag ».');
  final assets = (json['assets'] as List?) ?? const [];
  final apk = assets.cast<Map<String, dynamic>>().where((a) => a['name'] == apkAssetName).firstOrNull;
  if (apk == null) throw const FormatException('La dernière version publiée ne contient pas d\'APK.');
  return ReleaseInfo(
    name: nameFromTag(tag),
    build: build,
    apkUrl: apk['browser_download_url'] as String,
    apkSize: (apk['size'] as num?)?.toInt() ?? 0,
    publishedAt: DateTime.tryParse((json['published_at'] as String?) ?? '')?.toLocal(),
    changes: changesFromBody((json['body'] as String?) ?? ''),
  );
}

/// Erreur affichable telle quelle.
class UpdateError implements Exception {
  final String message;
  const UpdateError(this.message);
  @override
  String toString() => message;
}

const _channel = MethodChannel('fr.babas50.tictac/maj');

Future<InstalledVersion> installedVersion() async {
  final r = await _channel.invokeMapMethod<String, dynamic>('version');
  return InstalledVersion(r?['name'] as String? ?? '?', (r?['code'] as num?)?.toInt() ?? 0);
}

HttpClient _client() => HttpClient()
  ..connectionTimeout = const Duration(seconds: 15)
  ..userAgent = 'TicTacSante-app';

/// Interroge GitHub pour connaître la dernière version publiée.
Future<ReleaseInfo> fetchLatestRelease() async {
  final client = _client();
  try {
    final req = await client.getUrl(Uri.parse(latestReleaseUrl));
    req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
    final res = await req.close().timeout(const Duration(seconds: 20));
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode == 403 || res.statusCode == 429) {
      throw const UpdateError('GitHub limite les vérifications. Réessayez dans une heure.');
    }
    if (res.statusCode != 200) {
      throw UpdateError('GitHub ne répond pas correctement (code ${res.statusCode}).');
    }
    return parseRelease(jsonDecode(body) as Map<String, dynamic>);
  } on SocketException {
    throw const UpdateError('Pas de connexion Internet. Vérifiez le Wi-Fi ou les données mobiles.');
  } on TimeoutException {
    throw const UpdateError('GitHub met trop de temps à répondre. Réessayez plus tard.');
  } on HandshakeException {
    throw const UpdateError('Connexion sécurisée impossible. Réessayez plus tard.');
  } on FormatException catch (e) {
    throw UpdateError(e.message);
  } finally {
    client.close();
  }
}

/// Télécharge l'APK dans le cache de l'appli et renvoie son chemin.
/// [onProgress] reçoit la part téléchargée, de 0 à 1.
Future<String> downloadApk(ReleaseInfo r, void Function(double) onProgress) async {
  final dir = Directory('${(await getTemporaryDirectory()).path}/maj');
  await dir.create(recursive: true);
  final file = File('${dir.path}/$apkAssetName');
  final client = _client();
  try {
    final res = await (await client.getUrl(Uri.parse(r.apkUrl))).close();
    if (res.statusCode != 200) {
      throw UpdateError('Téléchargement refusé par GitHub (code ${res.statusCode}).');
    }
    final total = res.contentLength > 0 ? res.contentLength : r.apkSize;
    var received = 0;
    final sink = file.openWrite();
    try {
      await for (final chunk in res.timeout(const Duration(seconds: 30))) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress(received / total);
      }
    } finally {
      await sink.close();
    }
    if (total > 0 && received != total) {
      throw const UpdateError('Téléchargement incomplet. Réessayez.');
    }
    return file.path;
  } on SocketException {
    throw const UpdateError('Connexion perdue pendant le téléchargement. Réessayez.');
  } on HttpException {
    throw const UpdateError('Connexion perdue pendant le téléchargement. Réessayez.');
  } on TimeoutException {
    throw const UpdateError('Le téléchargement est bloqué. Vérifiez la connexion et réessayez.');
  } finally {
    client.close();
  }
}

/// Résultat d'une demande d'installation.
enum InstallResult {
  /// L'écran d'installation d'Android est ouvert.
  started,

  /// Il faut d'abord autoriser l'appli à installer des applis : l'écran de
  /// réglage d'Android est ouvert.
  needsPermission,

  /// L'APK n'est pas signé avec la même clé que l'appli installée.
  wrongSignature,
}

Future<InstallResult> installApk(String path) async {
  try {
    final r = await _channel.invokeMethod<String>('install', {'path': path});
    return switch (r) {
      'permission' => InstallResult.needsPermission,
      'signature' => InstallResult.wrongSignature,
      _ => InstallResult.started,
    };
  } on PlatformException catch (e) {
    throw UpdateError('Installation impossible : ${e.message}');
  }
}
