import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/updater.dart';
import 'theme.dart';
import 'widgets.dart';

enum _Step { idle, checking, upToDate, available, downloading, downloaded, error }

/// Réglages > Mise à jour : vérifie la dernière version publiée sur GitHub,
/// la télécharge et ouvre l'installation Android.
class UpdatePanel extends StatefulWidget {
  const UpdatePanel({super.key});

  @override
  State<UpdatePanel> createState() => _UpdatePanelState();
}

class _UpdatePanelState extends State<UpdatePanel> with WidgetsBindingObserver {
  InstalledVersion? installed;
  ReleaseInfo? release;
  _Step step = _Step.idle;
  double progress = 0;
  String? apkPath;
  String? error;

  /// Vrai quand la personne est partie autoriser l'installation : au retour
  /// dans l'appli, l'installation reprend toute seule.
  bool waitingPermission = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    installedVersion().then((v) {
      if (mounted) setState(() => installed = v);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && waitingPermission) {
      waitingPermission = false;
      _install();
    }
  }

  Future<void> _check() async {
    setState(() {
      step = _Step.checking;
      error = null;
    });
    try {
      final r = await fetchLatestRelease();
      final v = installed;
      if (!mounted) return;
      setState(() {
        release = r;
        step = v != null && !r.isNewerThan(v) ? _Step.upToDate : _Step.available;
      });
    } catch (e) {
      if (mounted) setState(() => _fail(e));
    }
  }

  Future<void> _download() async {
    final r = release;
    if (r == null) return;
    setState(() {
      step = _Step.downloading;
      progress = 0;
      error = null;
    });
    try {
      final path = await downloadApk(r, (p) {
        if (mounted) setState(() => progress = p);
      });
      if (!mounted) return;
      setState(() {
        apkPath = path;
        step = _Step.downloaded;
      });
      await _install();
    } catch (e) {
      if (mounted) setState(() => _fail(e));
    }
  }

  Future<void> _install() async {
    final path = apkPath;
    if (path == null) return;
    try {
      final r = await installApk(path);
      if (!mounted) return;
      switch (r) {
        case InstallResult.started:
          break;
        case InstallResult.needsPermission:
          waitingPermission = true;
          showMessage(context,
              'Activez « Autoriser cette source » pour Tic-Tac Santé, puis revenez en arrière : '
              'l\'installation reprendra.');
        case InstallResult.wrongSignature:
          setState(() => _fail(const UpdateError(
              'Cette version n\'est pas signée comme celle du téléphone : Android refuserait de '
              'l\'installer par-dessus. Installez-la à la main depuis GitHub (voir le mode d\'emploi).')));
      }
    } catch (e) {
      if (mounted) setState(() => _fail(e));
    }
  }

  void _fail(Object e) {
    step = _Step.error;
    error = e is UpdateError ? e.message : 'Une erreur est survenue : $e';
  }

  String _size(int bytes) => '${(bytes / 1000000).round()} Mo';

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final r = release;
    final children = <Widget>[
      Text('Version installée : ${installed?.label ?? '...'}', style: t.bodyLarge),
    ];
    void gap() => children.add(const SizedBox(height: 12));

    switch (step) {
      case _Step.idle:
      case _Step.checking:
        gap();
        children.add(BigButton(
            step == _Step.checking ? 'Recherche en cours...' : 'Rechercher une mise à jour',
            icon: Icons.system_update_rounded,
            kind: BigButtonKind.outline,
            onPressed: step == _Step.checking ? null : _check));
      case _Step.upToDate:
        gap();
        children.add(Row(children: [
          const Icon(Icons.check_circle_rounded, color: brand, size: 28),
          const SizedBox(width: 10),
          Expanded(child: Text('Vous avez la dernière version.', style: t.titleMedium)),
        ]));
        gap();
        children.add(BigButton('Rechercher à nouveau',
            icon: Icons.refresh_rounded, kind: BigButtonKind.text, onPressed: _check));
      case _Step.available:
      case _Step.downloading:
      case _Step.downloaded:
        gap();
        children.add(Text('Nouvelle version : ${r!.label}', style: t.titleMedium));
        if (r.publishedAt != null) {
          children.add(Text('Publiée le ${DateFormat('d MMMM yyyy à HH:mm', 'fr_FR').format(r.publishedAt!)}',
              style: t.bodyMedium));
        }
        if (r.changes.isNotEmpty) {
          gap();
          children.add(Text('Modifications : ${r.changes}', style: t.bodyMedium));
        }
        gap();
        if (step == _Step.downloading) {
          children.add(Text('Téléchargement : ${(progress * 100).round()} %', style: t.bodyLarge));
          children.add(const SizedBox(height: 8));
          children.add(LinearProgressIndicator(value: progress, minHeight: 10));
        } else if (step == _Step.downloaded) {
          children.add(Text(
              'Touchez « Installer » sur l\'écran d\'Android. Vos médicaments, rappels et '
              'historique sont conservés.',
              style: t.bodyMedium));
          gap();
          children.add(BigButton('Installer', icon: Icons.install_mobile_rounded, onPressed: _install));
        } else {
          children.add(BigButton(
              r.apkSize > 0 ? 'Télécharger et installer (${_size(r.apkSize)})' : 'Télécharger et installer',
              icon: Icons.download_rounded,
              onPressed: _download));
        }
      case _Step.error:
        gap();
        children.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.error_outline_rounded, color: dangerRed, size: 28),
          const SizedBox(width: 10),
          Expanded(child: Text(error ?? '', style: t.bodyLarge)),
        ]));
        gap();
        children.add(BigButton('Réessayer',
            icon: Icons.refresh_rounded,
            kind: BigButtonKind.outline,
            onPressed: apkPath != null ? _install : (release != null ? _download : _check)));
    }

    return SoftCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}
