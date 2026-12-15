import 'package:flutter_test/flutter_test.dart';
import 'package:rappel_medicaments/core/logic.dart';
import 'package:rappel_medicaments/core/models.dart';
import 'package:rappel_medicaments/core/store.dart';

import 'sample.dart';

var _n = 0;
String _id() => 'id${_n++}';

HistoryEntry entry(Occurrence o, HistoryStatus s, {DateTime? actual, DateTime? until}) => HistoryEntry(
      id: _id(),
      reminderId: o.reminder.id,
      medId: o.reminder.medId,
      medName: o.medName,
      quantity: o.reminder.quantity,
      unit: o.reminder.unit,
      date: o.date,
      planned: o.planned,
      actual: actual,
      status: s,
      until: until,
    );

void main() {
  test('format des quantités', () {
    expect(formatQuantity(1, 'comprimé'), '1 comprimé');
    expect(formatQuantity(0.5, 'comprimé'), '½ comprimé');
    expect(formatQuantity(1.5, 'comprimé'), '1 ½ comprimés');
    expect(formatQuantity(2, 'goutte'), '2 gouttes');
    expect(formatQuantity(10, 'ml'), '10 ml');
    expect(formatQuantity(0.25, 'comprimé'), '¼ comprimé');
  });

  test('moments de la journée', () {
    expect(momentOf(8), Moment.matin);
    expect(momentOf(12), Moment.midi);
    expect(momentOf(15), Moment.apresMidi);
    expect(momentOf(20), Moment.soir);
    expect(momentOf(23), Moment.nuit);
    expect(momentOf(3), Moment.nuit);
  });

  test('occurrences du jour, ponctuel inclus, triées', () {
    final now = DateTime(2026, 11, 22, 10, 0);
    final data = sampleData(now);
    final occ = occurrencesOn(data, now);
    expect(occ.map((o) => o.reminder.id), ['r1', 'r2', 'r5', 'r3', 'r4']);
    final tomorrow = occurrencesOn(data, now.add(const Duration(days: 1)));
    expect(tomorrow.length, 4);
  });

  test('un rappel quotidien commence à sa création', () {
    final now = DateTime(2026, 11, 22, 10, 0);
    final data = sampleData(now);
    data.reminders.first.createdAt = DateTime(2026, 11, 22, 9, 0); // 8 h déjà passée
    expect(occurrencesOn(data, now).any((o) => o.reminder.id == 'r1'), isFalse);
    expect(occurrencesOn(data, now.add(const Duration(days: 1))).any((o) => o.reminder.id == 'r1'), isTrue);
  });

  test('prise passée au moment de l\'ajout : proposée, jamais oubliée', () {
    final now = DateTime(2026, 11, 22, 10, 0);
    final data = sampleData(now);
    data.reminders.first.createdAt = DateTime(2026, 11, 22, 9, 0); // 8 h déjà passée
    final skipped = skippedAtCreation(data, now);
    expect(skipped.map((o) => o.reminder.id), ['r1']);
    expect(hm(skipped.single.planned), '08:00');
    // Rien à proposer le lendemain, ni pour les rappels créés avant.
    expect(skippedAtCreation(data, now.add(const Duration(days: 1))), isEmpty);
    // Jamais marquée oubliée, même tard le soir.
    final late = DateTime(2026, 11, 22, 23, 0);
    final missed = sweepMissed(data, [], late, days: 0, newId: _id);
    expect(missed.any((h) => h.reminderId == 'r1'), isFalse);
  });

  test('prise passée au moment de l\'ajout : pas proposée hors des jours prévus', () {
    final now = DateTime(2026, 11, 22, 10, 0); // dimanche
    final data = sampleData(now);
    final r = data.reminders.first
      ..createdAt = DateTime(2026, 11, 22, 9, 0)
      ..repeat = Recurrence.weekdays
      ..weekdays = [1, 3];
    expect(skippedAtCreation(data, now), isEmpty);
    r.weekdays = [7];
    expect(skippedAtCreation(data, now).length, 1);
    r.active = false;
    expect(skippedAtCreation(data, now), isEmpty);
  });

  test('« Je l\'ai déjà pris » : la prise compte dans la journée', () async {
    final real = DateTime.now();
    final now = DateTime(real.year, real.month, real.day, 10, 0);
    final data = sampleData(now);
    data.reminders.first.createdAt = DateTime(now.year, now.month, now.day, 9, 30);
    final store = AppStore.memory(data, []);
    final o = skippedAtCreation(data, now).single;
    await store.markTakenBeforeCreation(o);
    expect(skippedAtCreation(data, now), isEmpty);
    final occ = occurrencesOn(data, now).firstWhere((x) => x.reminder.id == 'r1');
    final st = stateOf(occ, indexHistory(store.history), now);
    expect(st.status, OccStatus.taken);
    expect(st.takenAt, occ.planned);
    // Le rappel continue les jours suivants.
    expect(occurrencesOn(data, now.add(const Duration(days: 1))).any((x) => x.reminder.id == 'r1'), isTrue);
  });

  test('statuts : à venir, à prendre, reporté, pris, oublié', () {
    final now = DateTime(2026, 11, 22, 12, 40);
    final data = sampleData(now);
    final occ = occurrencesOn(data, now);
    final o8 = occ.firstWhere((o) => o.reminder.id == 'r1');
    final o1230 = occ.firstWhere((o) => o.reminder.id == 'r2');
    final o20 = occ.firstWhere((o) => o.reminder.id == 'r3');
    final history = <HistoryEntry>[];
    var idx = indexHistory(history);
    expect(stateOf(o20, idx, now).status, OccStatus.upcoming);
    expect(stateOf(o1230, idx, now).status, OccStatus.due);
    expect(stateOf(o8, idx, now).status, OccStatus.missed); // > 3 h

    history.add(entry(o1230, HistoryStatus.decale,
        actual: now, until: now.add(const Duration(minutes: 30))));
    idx = indexHistory(history);
    final s = stateOf(o1230, idx, now);
    expect(s.status, OccStatus.snoozed);
    expect(s.snoozedUntil, now.add(const Duration(minutes: 30)));

    history.add(entry(o1230, HistoryStatus.pris, actual: now));
    idx = indexHistory(history);
    expect(stateOf(o1230, idx, now).status, OccStatus.taken);
  });

  test('balayage des oublis idempotent', () {
    final now = DateTime(2026, 11, 22, 12, 0);
    final data = sampleData(now);
    final history = <HistoryEntry>[];
    final missed = sweepMissed(data, history, now, days: 2, newId: _id);
    // J-2 et J-1 : 4 quotidiens chacun ; aujourd'hui : 8 h n'est pas encore oublié (< 3 h ? non, 4 h) 
    // 8 h + 3 h = 11 h < 12 h -> oublié aussi.
    expect(missed.length, 4 + 4 + 1);
    history.addAll(missed);
    expect(sweepMissed(data, history, now, days: 2, newId: _id), isEmpty);
  });

  test('notifications planifiées : principale + relance, rien si pris', () {
    final now = DateTime(2026, 11, 22, 7, 0);
    final data = sampleData(now);
    final plan = plannedNotifications(data, [], now);
    final w = windowDays(data);
    final todayKey = dateKey(now);
    final main8 = plan.where((p) => p.id == mainNotifId(1, todayKey)).single;
    expect(main8.time, DateTime(2026, 11, 22, 8, 0));
    final rel8 = plan.where((p) => p.id == relanceNotifId(1, todayKey)).single;
    expect(rel8.time, DateTime(2026, 11, 22, 8, 15));
    // 4 quotidiens x w jours x 2 + ponctuel x 2 + fin de fenêtre
    expect(plan.length, 4 * w * 2 + 2 + 1);
    // identifiants uniques
    expect(plan.map((p) => p.id).toSet().length, plan.length);

    final o8 = occurrencesOn(data, now).first;
    final plan2 = plannedNotifications(data, [entry(o8, HistoryStatus.pris, actual: now)], now);
    expect(plan2.any((p) => p.id == mainNotifId(1, todayKey)), isFalse);
    expect(plan2.any((p) => p.id == relanceNotifId(1, todayKey)), isFalse);
  });

  test('report : notification de report et sa relance', () {
    final now = DateTime(2026, 11, 22, 8, 5);
    final data = sampleData(now);
    final o8 = occurrencesOn(data, now).first;
    final until = now.add(const Duration(minutes: 30));
    final plan = plannedNotifications(
        data, [entry(o8, HistoryStatus.decale, actual: now, until: until)], now);
    expect(plan.where((p) => p.id == snoozeNotifId(1)).single.time, until);
    expect(plan.where((p) => p.id == snoozeRelanceNotifId(1)).single.time,
        until.add(const Duration(minutes: 15)));
    expect(plan.any((p) => p.id == relanceNotifId(1, dateKey(now))), isFalse);
  });

  test('statistiques de la période', () {
    final now = DateTime(2026, 11, 22, 23, 59);
    final data = sampleData(now);
    final occ = occurrencesOn(data, now);
    final h = <HistoryEntry>[
      entry(occ[0], HistoryStatus.pris, actual: occ[0].planned.add(const Duration(minutes: 5))),
      entry(occ[1], HistoryStatus.decale, actual: occ[1].planned, until: occ[1].planned.add(const Duration(hours: 1))),
      entry(occ[1], HistoryStatus.pris, actual: occ[1].planned.add(const Duration(hours: 1))),
      entry(occ[2], HistoryStatus.oublie),
    ];
    final s = computeStats(h, now, now);
    expect(s.total.planned, 3);
    expect(s.total.taken, 2);
    expect(s.total.onTime, 1);
    expect(s.total.late, 1);
    expect(s.total.missed, 1);
    expect(s.total.snoozed, 0); // report suivi d'une prise : non compté
    expect(percent(s.total.rate), '67 %');
  });

  test('un report ne compte et ne s\'affiche que si la prise est oubliée', () {
    final now = DateTime(2026, 11, 22, 23, 59);
    final data = sampleData(now);
    final occ = occurrencesOn(data, now);
    final until = occ[0].planned.add(const Duration(hours: 1));
    final reportPris = entry(occ[0], HistoryStatus.decale, actual: occ[0].planned, until: until);
    final reportOubli = entry(occ[1], HistoryStatus.decale, actual: occ[1].planned, until: until);
    final reportEnCours = entry(occ[2], HistoryStatus.decale, actual: occ[2].planned, until: until);
    final h = <HistoryEntry>[
      reportPris,
      entry(occ[0], HistoryStatus.pris, actual: until),
      reportOubli,
      entry(occ[1], HistoryStatus.oublie),
      reportEnCours,
    ];
    final s = computeStats(h, now, now);
    expect(s.total.snoozed, 1);
    expect(s.total.missed, 1);
    final visible = visibleHistory(h);
    expect(visible.contains(reportPris), isFalse);
    expect(visible.contains(reportEnCours), isFalse);
    expect(visible.contains(reportOubli), isTrue);
    expect(visible.length, 3);
  });

  test('migration : un ancien rappel sans fréquence reste quotidien', () {
    final r = Reminder.fromJson({
      'id': 'x', 'medId': 'm', 'type': 'daily', 'hour': 8, 'minute': 0,
      'quantity': 1, 'unit': 'comprimé', 'createdAt': '2026-01-01T00:00:00.000', 'nid': 9,
    });
    expect(r.repeat, Recurrence.interval);
    expect(r.intervalDays, 1);
    expect(frequencyLabel(r), 'Tous les jours');
    expect(repeatsOn(r, DateTime(2026, 11, 22)), isTrue);
  });

  test('1 jour sur 2 et 1 jour sur 3 à partir du premier jour', () {
    final now = DateTime(2026, 11, 22, 7, 0);
    final data = sampleData(now);
    final r = data.reminders.first
      ..intervalDays = 2
      ..startDate = '2026-11-20';
    expect(frequencyLabel(r), '1 jour sur 2');
    expect(repeatsOn(r, DateTime(2026, 11, 20)), isTrue);
    expect(repeatsOn(r, DateTime(2026, 11, 21)), isFalse);
    expect(repeatsOn(r, DateTime(2026, 11, 22)), isTrue);
    expect(repeatsOn(r, DateTime(2026, 11, 19)), isFalse); // avant le début
    r.intervalDays = 3;
    expect(repeatsOn(r, DateTime(2026, 11, 23)), isTrue);
    expect(repeatsOn(r, DateTime(2026, 11, 22)), isFalse);
    // Pas de notification ni d'oubli les jours sans prise.
    final plan = plannedNotifications(data, [], now);
    expect(plan.any((p) => p.id == mainNotifId(1, '2026-11-22')), isFalse);
    expect(plan.any((p) => p.id == mainNotifId(1, '2026-11-23')), isTrue);
    final missed = sweepMissed(data, [], DateTime(2026, 11, 24, 23), days: 4, newId: _id)
        .where((e) => e.reminderId == r.id)
        .map((e) => e.date);
    expect(missed, ['2026-11-20', '2026-11-23']);
  });

  test('certains jours de la semaine', () {
    final data = sampleData(DateTime(2026, 11, 22));
    final r = data.reminders.first
      ..repeat = Recurrence.weekdays
      ..weekdays = [1, 3, 5];
    expect(frequencyLabel(r), 'Chaque lundi, mercredi et vendredi');
    expect(repeatsOn(r, DateTime(2026, 11, 23)), isTrue); // lundi
    expect(repeatsOn(r, DateTime(2026, 11, 24)), isFalse); // mardi
    expect(repeatsOn(r, DateTime(2026, 11, 22)), isFalse); // dimanche
  });

  test('les prises ponctuelles sont listées mais hors taux', () {
    final now = DateTime(2026, 11, 22, 23, 0);
    final data = sampleData(now);
    final occ = occurrencesOn(data, now);
    final h = [
      entry(occ[0], HistoryStatus.pris, actual: occ[0].planned),
      HistoryEntry(id: 'man', reminderId: '${manualPrefix}man', medId: 'm1', medName: 'Doliprane',
          quantity: 1, unit: 'comprimé', date: dateKey(now), planned: now, actual: now,
          status: HistoryStatus.pris, once: true),
    ];
    final s = computeStats(h, now, now);
    expect(s.total.planned, 1);
    expect(s.manualList.length, 1);
    expect(h[1].manual, isTrue);
  });

  test('durée de traitement : plus de prise après le dernier jour', () {
    final now = DateTime(2026, 11, 22, 7, 0);
    final data = sampleData(now);
    final r = data.reminders.first..endDate = '2026-11-23';
    bool on(DateTime d) => occurrencesOn(data, d).any((o) => o.reminder.id == r.id);
    expect(on(DateTime(2026, 11, 22)), isTrue);
    expect(on(DateTime(2026, 11, 23)), isTrue);
    expect(on(DateTime(2026, 11, 24)), isFalse);
    expect(endLabel(r, now), 'Jusqu\'au 23/11/2026 inclus');
    expect(endLabel(r, DateTime(2026, 11, 23, 9)), 'Dernier jour aujourd\'hui');
    expect(endLabel(r, DateTime(2026, 11, 24)), 'Terminé le 23/11/2026');
    expect(endLabel(data.reminders[1], now), isNull);
    expect(treatmentDays(DateTime(2026, 11, 22), DateTime(2026, 11, 28)), 7);
    // Pas de notification au-delà du dernier jour ; le dernier jour est annoncé.
    final plan = plannedNotifications(data, [], now);
    expect(plan.any((p) => p.id == mainNotifId(1, '2026-11-23')), isTrue);
    expect(plan.any((p) => p.id == mainNotifId(1, '2026-11-24')), isFalse);
    expect(plan.firstWhere((p) => p.id == mainNotifId(1, '2026-11-23')).body,
        contains('Dernier jour du traitement'));
    // Pas d'oubli inventé après la fin.
    final missed = sweepMissed(data, [], DateTime(2026, 11, 26, 23), days: 4, newId: _id)
        .where((e) => e.reminderId == r.id)
        .map((e) => e.date);
    expect(missed, ['2026-11-22', '2026-11-23']);
  });

  test('quantité par endroit (narines, yeux, oreilles)', () {
    expect(formatDose(2, 'pulvérisation', 'nez'), '2 pulvérisations dans chaque narine');
    expect(formatDose(1, 'goutte', 'yeux-g'), '1 goutte dans l\'œil gauche');
    expect(formatDose(3, 'goutte', 'oreilles-d'), '3 gouttes dans l\'oreille droite');
    expect(formatDose(1, 'comprimé'), '1 comprimé');
    expect(formatDose(1, 'goutte', 'inconnu'), '1 goutte');
    expect(siteZone('yeux-d'), 'yeux');
    expect(siteSide('yeux-d'), 'd');
    expect(siteSide('nez'), '');
    final r = Reminder.fromJson((sampleData(DateTime(2026, 11, 22)).reminders[3]
          ..site = 'yeux'
          ..endDate = '2026-12-01')
        .toJson());
    expect(r.site, 'yeux');
    expect(r.endDate, '2026-12-01');
    final now = DateTime(2026, 11, 22, 20, 0);
    final data = sampleData(now)..reminders[3].site = 'yeux';
    final o = occurrencesOn(data, now).firstWhere((o) => o.reminder.id == 'r4');
    expect(notifBody(o), startsWith('Prendre 2 gouttes dans chaque œil'));
    // L'oubli enregistré garde l'endroit, même après correction.
    final missed = sweepMissed(data, [], DateTime(2026, 11, 23, 3), days: 0, newId: _id);
    expect(missed, isEmpty);
    final late = sweepMissed(data, [], DateTime(2026, 11, 23, 2), days: 1, newId: _id)
        .firstWhere((e) => e.reminderId == 'r4');
    final h = HistoryEntry.fromJson(late.copyWith(quantity: 3).toJson());
    expect(h.site, 'yeux');
    expect(formatDose(h.quantity, h.unit, h.site), '3 gouttes dans chaque œil');
  });
}
