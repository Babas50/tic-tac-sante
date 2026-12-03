// Réglages « Sonnerie et vibreur » des rappels : deux choix indépendants
// (on peut avoir l'un, l'autre ou les deux) et un bouton d'essai.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/notifications.dart' as notifs;
import '../core/store.dart';
import 'theme.dart';
import 'widgets.dart';

class AlertSettingsPanel extends StatelessWidget {
  final AppStore store;

  /// Remplaçables dans les tests (pas de sélecteur Android ni de notification).
  final Future<notifs.PickedSound?> Function(AlertSettings current) pickSound;
  final Future<void> Function() tryAlert;

  const AlertSettingsPanel({
    super.key,
    required this.store,
    this.pickSound = notifs.pickSound,
    this.tryAlert = notifs.showAlertTest,
  });

  Future<void> _choose(BuildContext context) async {
    final a = store.data.alerts;
    notifs.PickedSound? picked;
    try {
      picked = await pickSound(a);
    } on PlatformException catch (e) {
      if (context.mounted) showMessage(context, e.message ?? 'Sélecteur de sonneries indisponible.');
      return;
    } on MissingPluginException {
      return;
    }
    if (picked == null) return;
    await store.setAlerts(picked.silent
        ? a.copyWith(sound: false)
        : a.copyWith(sound: true, soundUri: picked.uri, soundTitle: picked.title));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final a = store.data.alerts;
        return SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                key: const Key('alert-sound'),
                contentPadding: EdgeInsets.zero,
                secondary: Icon(a.sound ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                    size: 30, color: a.sound ? brand : muted),
                value: a.sound,
                onChanged: (v) => store.setAlerts(a.copyWith(sound: v)),
                title: Text('Sonnerie', style: t.titleMedium),
                subtitle: Text(a.soundLabel, style: t.bodyMedium),
              ),
              if (a.sound) ...[
                const SizedBox(height: 4),
                BigButton('Choisir la sonnerie',
                    icon: Icons.music_note_rounded,
                    kind: BigButtonKind.outline,
                    onPressed: () => _choose(context)),
              ],
              const Divider(height: 28),
              SwitchListTile(
                key: const Key('alert-vibrate'),
                contentPadding: EdgeInsets.zero,
                secondary: Icon(Icons.vibration_rounded, size: 30, color: a.vibrate ? brand : muted),
                value: a.vibrate,
                onChanged: (v) => store.setAlerts(a.copyWith(vibrate: v)),
                title: Text('Vibreur', style: t.titleMedium),
                subtitle: Text(a.vibrate ? 'Le téléphone vibre à chaque rappel.' : 'Pas de vibration.',
                    style: t.bodyMedium),
              ),
              if (a.vibrate) ...[
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final v in VibrationStyle.values)
                      ChoiceChip(
                        label: Text(v.label),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        selected: a.vibration == v,
                        onSelected: (_) => store.setAlerts(a.copyWith(vibration: v)),
                      ),
                  ],
                ),
              ],
              if (!a.sound && !a.vibrate) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: warnSoft, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: warnOrange, size: 26),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                            'Ni son ni vibration : les rappels s\'afficheront sans bruit, '
                            'vous risquez de ne pas les remarquer.',
                            style: t.bodyMedium?.copyWith(color: warnOrange)),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              BigButton('Essayer le son et la vibration',
                  icon: Icons.play_circle_outline_rounded,
                  kind: BigButtonKind.soft,
                  onPressed: () async {
                    try {
                      await tryAlert();
                    } catch (_) {}
                    if (context.mounted) {
                      showMessage(context, 'Une notification d\'essai vient d\'arriver.');
                    }
                  }),
              const SizedBox(height: 10),
              Text(
                  'En mode silencieux ou « Ne pas déranger », le téléphone peut ne pas sonner.',
                  style: t.bodySmall),
            ],
          ),
        );
      },
    );
  }
}
