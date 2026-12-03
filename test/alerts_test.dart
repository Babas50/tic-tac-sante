// Sonnerie et vibreur des rappels : canal de notification, sauvegarde,
// écran de réglage.

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rappel_medicaments/core/logic.dart';
import 'package:rappel_medicaments/core/models.dart';
import 'package:rappel_medicaments/core/notifications.dart';
import 'package:rappel_medicaments/ui/alert_settings_panel.dart';

import 'ui_test.dart' show makeStore, wrap;

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  group('canal de notification', () {
    const base = AlertSettings();
    final combos = <AlertSettings>[
      base,
      base.copyWith(sound: false),
      base.copyWith(vibrate: false),
      base.copyWith(sound: false, vibrate: false),
      base.copyWith(soundUri: 'content://media/internal/audio/media/12'),
      base.copyWith(soundUri: 'content://media/internal/audio/media/13'),
      for (final v in VibrationStyle.values) base.copyWith(vibration: v),
    ];

    test('un canal différent pour chaque combinaison son / vibration', () {
      final ids = combos.map(alertChannelId).toSet();
      // « normale » figure deux fois dans la liste (base et motif normale).
      expect(ids.length, combos.length - 1);
      for (final id in ids) {
        expect(id, startsWith(alertChannelPrefix));
        expect(id, isNot('rappels_prises_v1'));
      }
    });

    test('identifiant stable, indépendant du nom affiché de la sonnerie', () {
      final a = base.copyWith(soundUri: 'content://x/1', soundTitle: 'Carillon');
      expect(alertChannelId(a), alertChannelId(a.copyWith(soundTitle: 'Autre nom')));
      expect(alertChannelId(base), alertChannelId(const AlertSettings()));
      expect(alertChannelId(base), matches(RegExp(r'^rappels_v2_[0-9a-f]{8}$')));
    });

    test('sans son, la sonnerie choisie n\'entre pas dans le canal', () {
      final a = base.copyWith(sound: false, soundUri: 'content://x/1');
      expect(alertChannelId(a), alertChannelId(base.copyWith(sound: false)));
    });

    test('les anciens canaux de rappels sont supprimés, pas les autres', () {
      final current = alertChannelId(base);
      expect(
          staleAlertChannels(
              ['rappels_prises_v1', current, 'rappels_v2_deadbeef', 'autre_canal'], current),
          ['rappels_prises_v1', 'rappels_v2_deadbeef']);
    });
  });

  group('enregistrement', () {
    test('aller-retour JSON et valeurs par défaut', () {
      const a = AlertSettings(
          sound: false,
          soundUri: 'content://x/1',
          soundTitle: 'Carillon',
          vibrate: true,
          vibration: VibrationStyle.insistante);
      final back = AppData.fromJson(AppData(alerts: a).toJson()).alerts;
      expect(back, a);
      expect(back.soundTitle, 'Carillon');
      // Données d'une version précédente : son et vibration actifs.
      final old = AppData.fromJson({'meds': [], 'reminders': []}).alerts;
      expect(old.sound, isTrue);
      expect(old.vibrate, isTrue);
      expect(old.vibration, VibrationStyle.normale);
      expect(AlertSettings.fromJson({'vibration': 'inconnu'}).vibration, VibrationStyle.normale);
    });

    test('libellé de la sonnerie', () {
      expect(const AlertSettings().soundLabel, 'Son de notification du téléphone');
      expect(const AlertSettings(sound: false).soundLabel, 'Aucun son');
      expect(const AlertSettings(soundUri: 'u', soundTitle: 'Carillon').soundLabel, 'Carillon');
    });

    test('motifs de vibration : pause puis vibrations', () {
      for (final v in VibrationStyle.values) {
        expect(v.pattern.first, 0);
        expect(v.pattern.length, greaterThanOrEqualTo(2));
      }
    });

    test('une sauvegarde restaurée garde la sonnerie de ce téléphone', () async {
      final now = DateTime.now();
      final source = makeStore(now);
      await source.setAlerts(const AlertSettings(soundUri: 'content://autre/9'));
      final backup = source.exportBackup();
      final target = makeStore(now);
      await target.setAlerts(const AlertSettings(vibration: VibrationStyle.courte));
      await target.restoreBackup(backup);
      expect(target.data.alerts, const AlertSettings(vibration: VibrationStyle.courte));
    });
  });

  group('écran', () {
    Future<void> setSize(WidgetTester tester) async {
      tester.view.physicalSize = const Size(411 * 2, 1600 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
    }

    testWidgets('son et vibration se règlent indépendamment', (tester) async {
      await setSize(tester);
      final store = makeStore(DateTime.now());
      var tries = 0;
      await tester.pumpWidget(wrap(
          Scaffold(
              body: ListView(children: [
            AlertSettingsPanel(store: store, pickSound: (_) async => null, tryAlert: () async => tries++),
          ])),
          1.0));
      expect(find.text('Choisir la sonnerie'), findsOneWidget);
      expect(find.text('Insistante'), findsOneWidget);

      await tester.tap(find.byKey(const Key('alert-sound')));
      await tester.pump();
      expect(store.data.alerts.sound, isFalse);
      expect(store.data.alerts.vibrate, isTrue);
      expect(find.text('Choisir la sonnerie'), findsNothing);
      expect(find.text('Aucun son'), findsOneWidget);

      await tester.tap(find.text('Insistante'));
      await tester.pump();
      expect(store.data.alerts.vibration, VibrationStyle.insistante);

      await tester.tap(find.byKey(const Key('alert-vibrate')));
      await tester.pump();
      expect(store.data.alerts.vibrate, isFalse);
      expect(find.text('Insistante'), findsNothing);
      expect(find.textContaining('Ni son ni vibration'), findsOneWidget);

      await tester.tap(find.byKey(const Key('alert-sound')));
      await tester.pump();
      expect(store.data.alerts.sound, isTrue);
      expect(find.textContaining('Ni son ni vibration'), findsNothing);

      await tester.tap(find.text('Essayer le son et la vibration'));
      await tester.pump();
      expect(tries, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sonnerie choisie dans le sélecteur, ou « Aucun »', (tester) async {
      await setSize(tester);
      final store = makeStore(DateTime.now());
      PickedSound? next = const PickedSound(uri: 'content://media/internal/audio/media/7', title: 'Carillon');
      AlertSettings? seen;
      await tester.pumpWidget(wrap(
          Scaffold(
              body: ListView(children: [
            AlertSettingsPanel(
                store: store,
                pickSound: (cur) async {
                  seen = cur;
                  return next;
                },
                tryAlert: () async {}),
          ])),
          1.0));
      await tester.tap(find.text('Choisir la sonnerie'));
      await tester.pump();
      expect(seen, const AlertSettings());
      expect(store.data.alerts.soundUri, 'content://media/internal/audio/media/7');
      expect(find.text('Carillon'), findsOneWidget);

      // Annuler ne change rien.
      next = null;
      await tester.tap(find.text('Choisir la sonnerie'));
      await tester.pump();
      expect(find.text('Carillon'), findsOneWidget);

      // « Aucun » dans le sélecteur coupe le son mais garde la vibration.
      next = const PickedSound(silent: true);
      await tester.tap(find.text('Choisir la sonnerie'));
      await tester.pump();
      expect(store.data.alerts.sound, isFalse);
      expect(store.data.alerts.vibrate, isTrue);
      expect(find.text('Aucun son'), findsOneWidget);
    });
  });
}
