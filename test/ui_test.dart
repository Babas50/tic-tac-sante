// Vérifie qu'aucun écran ne déborde (texte coupé ou qui dépasse) avec une
// grande taille de police Android, sur un petit écran.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rappel_medicaments/core/documents.dart';
import 'package:rappel_medicaments/core/logic.dart';
import 'package:rappel_medicaments/core/med_import.dart';
import 'package:rappel_medicaments/core/models.dart';
import 'package:rappel_medicaments/core/store.dart';
import 'package:rappel_medicaments/ui/export_screen.dart';
import 'package:rappel_medicaments/ui/history_screen.dart';
import 'package:rappel_medicaments/ui/import_screen.dart';
import 'package:rappel_medicaments/ui/intake_screen.dart';
import 'package:rappel_medicaments/ui/home_shell.dart';
import 'package:rappel_medicaments/ui/library_screen.dart';
import 'package:rappel_medicaments/ui/med_edit_screen.dart';
import 'package:rappel_medicaments/ui/onboarding_screen.dart';
import 'package:rappel_medicaments/ui/reminder_edit_screen.dart';
import 'package:rappel_medicaments/ui/reminders_list_screen.dart';
import 'package:rappel_medicaments/ui/settings_screen.dart';
import 'package:rappel_medicaments/ui/theme.dart';
import 'package:rappel_medicaments/ui/today_screen.dart';
import 'package:rappel_medicaments/ui/widgets.dart';

import 'sample.dart';

AppStore makeStore(DateTime now) {
  final data = sampleData(now);
  final occ = occurrencesOn(data, now);
  final history = <HistoryEntry>[
    HistoryEntry(id: 'h1', reminderId: occ[0].reminder.id, medId: occ[0].reminder.medId,
        medName: occ[0].medName, quantity: 1, unit: 'comprimé', date: occ[0].date,
        planned: occ[0].planned, actual: occ[0].planned.add(const Duration(minutes: 3)),
        status: HistoryStatus.pris),
    HistoryEntry(id: 'h2', reminderId: occ[1].reminder.id, medId: occ[1].reminder.medId,
        medName: occ[1].medName, quantity: 1, unit: 'gélule', date: occ[1].date,
        planned: occ[1].planned, actual: now, until: now.add(const Duration(minutes: 30)),
        status: HistoryStatus.decale),
    HistoryEntry(id: 'h3', reminderId: 'r4', medId: 'm3', medName: 'Collyre', quantity: 2,
        unit: 'goutte', date: dateKey(now.subtract(const Duration(days: 1))),
        planned: now.subtract(const Duration(days: 1)), status: HistoryStatus.oublie, once: true),
  ];
  return AppStore.memory(data, history);
}

/// Plan d'import tiré du fichier d'exemple des tests (doublon, oubli de nom,
/// quantité incomprise, exemple du modèle...).
ImportPlan samplePlan(AppStore s) {
  final bytes = File('test/fixtures/import_sample.xlsx').readAsBytesSync();
  final existing = [...s.data.meds, Medication(id: 'mx', name: 'Doliprane 1000 mg')];
  return buildImportPlan(readTable(bytes, 'x.xlsx'), existing);
}

Widget wrap(Widget child, double scale) => MaterialApp(
      theme: buildTheme(),
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, w) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: w!,
      ),
      home: child,
    );

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  final now = DateTime.now();
  extraTests(now);
  final screens = <String, Widget Function(AppStore)>{
    'Accueil (onglets)': (s) => HomeShell(store: s),
    'Aujourd\'hui': (s) => Scaffold(body: TodayScreen(store: s)),
    'Bibliothèque': (s) => Scaffold(body: LibraryScreen(store: s)),
    'Historique': (s) => Scaffold(body: HistoryScreen(store: s)),
    'Réglages': (s) => Scaffold(body: SettingsScreen(store: s)),
    'Nouveau rappel': (s) => ReminderEditScreen(store: s, medId: 'm1'),
    'Modifier rappel': (s) => ReminderEditScreen(store: s, reminder: s.data.reminders.first),
    'Nouveau médicament': (s) => MedEditScreen(store: s),
    'Modifier médicament': (s) => MedEditScreen(store: s, med: s.data.meds.first),
    'Tous les rappels': (s) => RemindersListScreen(store: s),
    'Export médecin': (s) => ExportScreen(store: s),
    'Premier lancement': (s) => OnboardingScreen(store: s),
    'Prise ponctuelle': (s) => IntakeScreen(store: s),
    'Corriger une prise': (s) => IntakeScreen(store: s, entry: s.history.first),
    'Corriger un oubli': (s) => IntakeScreen(store: s, entry: s.history.last),
    'Corriger un report': (s) => IntakeScreen(store: s, entry: s.history[1]),
    'PDF enregistré': (s) => ExportScreen(store: s, initialDoc: sampleDoc()),
    'Importer une liste': (s) => ImportScreen(store: s),
    'Vérifier avant d\'importer': (s) => ImportPreviewScreen(
        store: s, plan: samplePlan(s), fileName: 'mes-medicaments-de-la-pharmacie.xlsx'),
  };

  for (final width in [320.0, 411.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      for (final e in screens.entries) {
        testWidgets('${e.key} : largeur $width, police x$scale', (tester) async {
          tester.view.physicalSize = Size(width * 2, 6000 * 2);
          tester.view.devicePixelRatio = 2;
          addTearDown(tester.view.reset);
          final store = makeStore(now);
          await tester.pumpWidget(wrap(e.value(store), scale));
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('la barre d\'onglets reste compacte et le contenu est visible', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 800 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(HomeShell(store: makeStore(now)), 1.0));
    final nav = tester.getRect(find.text('Réglages'));
    expect(nav.top, greaterThan(600));
    // Le bouton « Prise en plus » flotte au-dessus des onglets.
    expect(find.text('Prise en plus'), findsOneWidget);
    final fab = tester.getRect(find.byType(FloatingActionButton));
    expect(fab.bottom, lessThan(nav.top));
    expect(fab.top, greaterThan(400));
    // Au moins 16 de marge au-dessus des onglets, et une pilule compacte
    // alignée à droite (pas un bouton pleine largeur comme « J'ai pris »).
    final bodyBottom = tester.getRect(find.byType(IndexedStack)).bottom;
    expect(bodyBottom - fab.bottom, greaterThanOrEqualTo(16));
    // (la police de test, plus large que la vraie, gonfle la largeur.)
    expect(fab.left, greaterThan(60));
    expect(fab.right, closeTo(411 - 16, 1));
  });

  for (final label in ['1 jour sur 2', 'Tous les ... jours', 'Certains jours de la semaine', 'Une seule fois']) {
    testWidgets('fréquence « $label » en police x2', (tester) async {
      tester.view.physicalSize = const Size(320 * 2, 8000 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(wrap(ReminderEditScreen(store: makeStore(now), medId: 'm1'), 2.0));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('enregistrer un rappel 1 jour sur 3', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 8000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    final r0 = store.data.reminders.first;
    await tester.pumpWidget(wrap(ReminderEditScreen(store: store, reminder: r0), 1.0));
    await tester.tap(find.text('1 jour sur 3'));
    await tester.pump();
    await tester.tap(find.text('Enregistrer le rappel'));
    await tester.pumpAndSettle();
    final r = store.data.reminder(r0.id)!;
    expect(r.intervalDays, 3);
    expect(r.startDate, isNotNull);
  });

  testWidgets('collyre : 1 goutte dans l\'œil gauche pendant 10 jours', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 8000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    await tester.pumpWidget(wrap(ReminderEditScreen(store: store, medId: 'm3'), 1.0));
    await tester.tap(find.text('Soir 19 h'));
    await tester.pump();
    await tester.tap(find.text('goutte'));
    await tester.pump();
    await tester.tap(find.text('Yeux'));
    await tester.pump();
    await tester.tap(find.text('Œil gauche'));
    await tester.pump();
    expect(find.text('1 goutte dans l\'œil gauche'), findsOneWidget);
    await tester.tap(find.text('Pendant ... jours'));
    await tester.pump();
    await tester.tap(find.text('10 jours'));
    await tester.pump();
    await tester.tap(find.text('Enregistrer le rappel'));
    await tester.pumpAndSettle();
    final r = store.data.reminders.firstWhere((r) => r.medId == 'm3' && r.hour == 19);
    expect(r.unit, 'goutte');
    expect(r.site, 'yeux-g');
    final today = dayOnly(DateTime.now());
    expect(r.endDate, dateKey(today.add(const Duration(days: 9))));
  });

  testWidgets('nouveau rappel : plusieurs heures par jour', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 8000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    final before = store.data.reminders.length;
    await tester.pumpWidget(wrap(ReminderEditScreen(store: store, medId: 'm3'), 1.0));
    await tester.tap(find.text('Matin 8 h'));
    await tester.pump();
    await tester.tap(find.text('Soir 19 h'));
    await tester.pump();
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('19:00'), findsOneWidget);
    await tester.tap(find.text('Enregistrer le rappel'));
    await tester.pumpAndSettle();
    expect(store.data.reminders.length, before + 2);
  });

  testWidgets('modifier un rappel : ajouter des heures sans perdre la sienne', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 8000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    final r0 = store.data.reminder('r2')!; // gélule à 12 h 30
    await tester.pumpWidget(wrap(ReminderEditScreen(store: store, reminder: r0), 1.0));
    await tester.tap(find.text('Matin 8 h'));
    await tester.pump();
    await tester.tap(find.text('Soir 19 h'));
    await tester.pump();
    for (final h in ['08:00', '12:30', '19:00']) {
      expect(find.text(h), findsOneWidget);
    }
    await tester.tap(find.text('Enregistrer le rappel'));
    await tester.pumpAndSettle();
    final daily = store.data.reminders
        .where((r) => r.medId == 'm2' && r.type == ReminderType.daily)
        .toList();
    expect(daily.map((r) => r.hour * 60 + r.minute).toSet(), {8 * 60, 12 * 60 + 30, 19 * 60});
    // Le rappel modifié garde son heure, et donc l'historique de ses prises.
    final kept = store.data.reminder('r2')!;
    expect((kept.hour, kept.minute), (12, 30));
  });

  testWidgets('traitement de 10 jours commencé il y a 3 jours', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 8000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    final today = dayOnly(DateTime.now());
    final begun = today.subtract(const Duration(days: 3));
    await tester.pumpWidget(wrap(ReminderEditScreen(store: store, medId: 'm3'), 1.0));
    await tester.tap(find.text('Soir 19 h'));
    await tester.pump();
    await tester.tap(find.text('Pendant ... jours'));
    await tester.pump();
    await tester.tap(find.text('10 jours'));
    await tester.pump();
    await tester.tap(find.text('Le traitement a déjà commencé ?'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last,
        '${two(begun.day)}/${two(begun.month)}/${begun.year}');
    await tester.tap(find.text('Valider'));
    await tester.pumpAndSettle();
    // La durée reste de 10 jours, comptée depuis le vrai premier jour.
    expect(find.text('10 jours'), findsWidgets);
    expect(find.text('Aujourd\'hui : jour 4 sur 10'), findsOneWidget);
    await tester.tap(find.text('Enregistrer le rappel'));
    await tester.pumpAndSettle();
    final r = store.data.reminders.firstWhere((r) => r.medId == 'm3' && r.hour == 19);
    expect(r.treatmentStart, dateKey(begun));
    expect(r.endDate, dateKey(begun.add(const Duration(days: 9))));
    // Aucune prise n'est attendue avant la création du rappel.
    expect(r.createdAt.isAfter(today), isTrue);
    final again = Reminder.fromJson(r.toJson());
    expect(again.treatmentStart, dateKey(begun));
  });

  testWidgets('endroit et durée en police x2, écran étroit', (tester) async {
    tester.view.physicalSize = const Size(320 * 2, 9000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(ReminderEditScreen(store: makeStore(now), medId: 'm3'), 2.0));
    await tester.tap(find.text('pulvérisation'));
    await tester.pump();
    await tester.tap(find.text('Nez'));
    await tester.pump();
    await tester.tap(find.text('Pendant ... jours'));
    await tester.pumpAndSettle();
    expect(find.text('Chaque narine'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('enregistrer une prise ponctuelle', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 8000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    await tester.pumpWidget(wrap(IntakeScreen(store: store), 1.0));
    await tester.tap(find.text('Kardégic 75'));
    await tester.pump();
    await tester.tap(find.text('Enregistrer la prise'));
    await tester.pumpAndSettle();
    final m = store.history.where((h) => h.manual).toList();
    expect(m.length, 1);
    expect(m.first.medName, 'Kardégic 75');
  });

  testWidgets('corriger un oubli en prise', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 8000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    final missed = store.history.last;
    await tester.pumpWidget(wrap(IntakeScreen(store: store, entry: missed), 1.0));
    await tester.tap(find.text('Pris'));
    await tester.pump();
    await tester.tap(find.text('Enregistrer la correction'));
    await tester.pumpAndSettle();
    final e = store.history.firstWhere((h) => h.id == missed.id);
    expect(e.status, HistoryStatus.pris);
    expect(e.actual, isNotNull);
  });

  testWidgets('premier lancement : les 3 étapes', (tester) async {
    tester.view.physicalSize = const Size(320 * 2, 6000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now)..data.onboardingDone = false;
    await tester.pumpWidget(wrap(OnboardingScreen(store: store), 2.0));
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Suivant'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(find.text('1. Afficher les notifications'), findsOneWidget);
    expect(find.text('Autoriser'), findsWidgets);
  });

  testWidgets('« J\'ai pris » en un geste', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 6000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    store.history.clear();
    // 12:40 : la prise de 12:30 est à prendre.
    final noon = DateTime(now.year, now.month, now.day, 12, 40);
    await tester.pumpWidget(wrap(Scaffold(body: TodayScreen(store: store, clock: () => noon)), 1.0));
    final before = store.history.where((h) => h.status == HistoryStatus.pris).length;
    await tester.tap(find.text('J\'ai pris').first);
    await tester.pump();
    expect(store.history.where((h) => h.status == HistoryStatus.pris).length, before + 1);
  });

  testWidgets('traitement ajouté ce matin : « Je l\'ai déjà pris » pour 8 h', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 6000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    store.history.clear();
    final ten = DateTime(now.year, now.month, now.day, 10, 0);
    store.data.reminders.first.createdAt = ten.subtract(const Duration(minutes: 5));
    await tester.pumpWidget(wrap(Scaffold(body: TodayScreen(store: store, clock: () => ten)), 1.0));
    expect(find.textContaining('ne compte pas comme oubliée'), findsOneWidget);
    expect(find.text('0 prise sur 4'), findsOneWidget);
    await tester.tap(find.text('Je l\'ai déjà pris'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ne compte pas comme oubliée'), findsNothing);
    expect(find.text('1 prise sur 5'), findsOneWidget);
    // La ligne réduite n'affiche plus l'heure réelle : elle est dans le détail.
    expect(tester.widget<CompactIntakeRow>(find.byType(CompactIntakeRow)).detail, 'Pris à 08:00');
  });

  testWidgets('les boutons font au moins 52 px de haut', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 6000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(Scaffold(body: TodayScreen(store: makeStore(now))), 1.0));
    final buttons = find.byWidgetPredicate((w) => w is ButtonStyleButton);
    expect(buttons, findsWidgets);
    for (final el in buttons.evaluate()) {
      expect(tester.getSize(find.byWidget(el.widget)).height, greaterThanOrEqualTo(52));
    }
  });

  testWidgets('une prise validée est une ligne sans bouton ; on l\'annule en deux gestes', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 6000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    final noon = DateTime(now.year, now.month, now.day, 12, 40);
    await tester.pumpWidget(wrap(Scaffold(body: TodayScreen(store: store, clock: () => noon)), 1.0));
    final taken = store.history.firstWhere((h) => h.id == 'h1');
    // Plus de bouton « Annuler » sur la ligne.
    expect(find.textContaining('Annuler'), findsNothing);
    await tester.tap(find.text(taken.medName).first);
    await tester.pumpAndSettle();
    expect(find.text('Corriger l\'heure ou la quantité'), findsOneWidget);
    await tester.tap(find.text('Je ne l\'ai pas pris'));
    await tester.pumpAndSettle();
    expect(store.history.any((h) => h.id == 'h1'), isFalse);
  });

  testWidgets('une prise faite se réduit à l\'heure et au nom, sur une ligne', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 6000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    final noon = DateTime(now.year, now.month, now.day, 12, 40);
    await tester.pumpWidget(wrap(Scaffold(body: TodayScreen(store: store, clock: () => noon)), 1.0));
    final row = find.byType(CompactIntakeRow);
    expect(row, findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('08:00')), findsOneWidget);
    // Ni quantité, ni « Pris à » ; le nom tient sur une ligne.
    expect(find.descendant(of: row, matching: find.textContaining('comprimé')), findsNothing);
    expect(find.descendant(of: row, matching: find.textContaining('Pris à')), findsNothing);
    final name = tester.widget<Text>(find.descendant(of: row, matching: find.text(store.history.first.medName)));
    expect(name.maxLines, 1); // (2 en très grande police)
    expect(tester.getSize(row).height, lessThan(70));
  });

  testWidgets('toucher une case du pilulier amène à la carte de la prise, encadrée', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 700 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    final noon = DateTime(now.year, now.month, now.day, 12, 40);
    await tester.pumpWidget(wrap(Scaffold(body: TodayScreen(store: store, clock: () => noon)), 1.0));
    final card = find.byWidgetPredicate((w) => w is OccurrenceCard && hm(w.occ.planned) == '22:30');
    // Hors de l'écran au départ.
    expect(tester.getRect(card).top, greaterThan(700));
    expect(tester.widget<OccurrenceCard>(card).highlight, isFalse);
    // La case est la première occurrence du texte (le pilulier est en haut).
    await tester.tap(find.text('22:30').first);
    await tester.pumpAndSettle();
    final r = tester.getRect(card);
    expect(r.top, greaterThanOrEqualTo(0));
    expect(r.top, lessThan(700));
    expect(tester.widget<OccurrenceCard>(card).highlight, isTrue);
    // L'encadré disparaît au bout de quelques secondes.
    await tester.pump(const Duration(seconds: 4));
    expect(tester.widget<OccurrenceCard>(card).highlight, isFalse);
  });

  testWidgets('historique : toucher un oubli propose « En fait, je l\'ai pris »', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 6000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    await tester.pumpWidget(wrap(Scaffold(body: HistoryScreen(store: store)), 1.0));
    await tester.tap(find.textContaining('Oublié').first);
    await tester.pumpAndSettle();
    expect(find.text('En fait, je l\'ai pris'), findsOneWidget);
    await tester.tap(find.text('En fait, je l\'ai pris'));
    await tester.pumpAndSettle();
    expect(find.text('Enregistrer la correction'), findsOneWidget);
  });

  testWidgets('prise hors rappel : rappel de la dernière prise et de la consigne', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 6000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    final t = DateTime.now().subtract(const Duration(minutes: 30));
    await store.addManualIntake(store.data.meds.first, 1, 'comprimé', t);
    await tester.pumpWidget(wrap(IntakeScreen(store: store), 1.0));
    await tester.tap(find.text(store.data.meds.first.name));
    await tester.pump();
    expect(find.text('Dernière prise aujourd\'hui à ${hm(t)}'), findsOneWidget);
    expect(find.textContaining('Votre consigne : 3 maximum par jour'), findsOneWidget);
  });
}

SavedDoc sampleDoc() {
  final dir = Directory.systemTemp.createTempSync('tts');
  final f = File('${dir.path}/tic-tac-sante-suivi-2026-10-24-au-2026-11-22.pdf')..writeAsBytesSync(List.filled(2048, 0));
  return SavedDoc(f, 'content://exemple/1', DateTime(2026, 11, 22));
}

void extraTests(DateTime now) {
  testWidgets('recherche dans les médicaments, sans tenir compte des accents', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 2000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(Scaffold(body: LibraryScreen(store: makeStore(now))), 1.0));
    expect(find.text('Collyre'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'karde');
    await tester.pump();
    expect(find.text('1 résultat'), findsOneWidget);
    expect(find.text('Collyre'), findsNothing);
    expect(find.textContaining('gic 75', findRichText: true), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pump();
    expect(find.text('Aucun médicament ne contient « xyz »'), findsOneWidget);
    expect(find.text('Ajouter « xyz »'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la fiche d\'un médicament liste ses rappels', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 3000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    await tester.pumpWidget(wrap(MedEditScreen(store: store, med: store.data.meds.first), 1.0));
    expect(find.text('Rappels'), findsOneWidget);
    expect(find.text('Créer un rappel'), findsOneWidget);
  });

  testWidgets('vérifier avant d\'importer, puis importer', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 4000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    final plan = samplePlan(store);
    final before = store.data.meds.length;
    await tester.pumpWidget(wrap(ImportPreviewScreen(store: store, plan: plan, fileName: 'x.xlsx'), 1.0));
    expect(find.text('Ligne 5'), findsOneWidget); // nom vide
    expect(find.text('Garder'), findsOneWidget);
    expect(find.text('Importer 4 médicaments'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('Importer 4 médicaments'));
      for (var i = 0; i < 20 && store.data.meds.length == before; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
    expect(store.data.meds.length, before + 4);
  });

  testWidgets('une prise ponctuelle est signalée dans l\'historique', (tester) async {
    tester.view.physicalSize = const Size(411 * 2, 3000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = makeStore(now);
    await store.addManualIntake(store.data.meds.first, 1, 'comprimé', now.subtract(const Duration(minutes: 5)));
    await tester.pumpWidget(wrap(Scaffold(body: HistoryScreen(store: store)), 2.0));
    expect(find.text('PONCTUELLE'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
