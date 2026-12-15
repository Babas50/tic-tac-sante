// Logique pure (sans Flutter) : occurrences, statuts, statistiques, planning
// des notifications. Testée dans test/logic_test.dart.

import 'dart:convert';

import 'models.dart';

/// Délai après lequel une prise sans réponse est notée « oubliée ».
const missedAfter = Duration(hours: 3);

/// Délai de la relance automatique si aucune réponse.
const relanceAfter = Duration(minutes: 15);

/// Une prise est « à l'heure » si elle a lieu dans cet écart.
const onTimeTolerance = Duration(minutes: 30);

String two(int n) => n.toString().padLeft(2, '0');

String dateKey(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

DateTime parseDateKey(String k) {
  final p = k.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String hm(DateTime d) => '${two(d.hour)}:${two(d.minute)}';

String hmOf(int h, int m) => '${two(h)}:${two(m)}';

/// Numéro de jour depuis l'époque (indépendant de l'heure d'été).
int epochDay(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

// ---------------------------------------------------------------------------
// Quantités
// ---------------------------------------------------------------------------

const units = <String>[
  'comprimé',
  'gélule',
  'goutte',
  'ml',
  'sachet',
  'cuillère',
  'bouffée',
  'dose',
  'injection',
  'patch',
  'application',
  'pulvérisation',
];

/// Pas du bouton +/- selon l'unité.
double quantityStep(String unit) =>
    (unit == 'comprimé' || unit == 'cuillère') ? 0.25 : 1;

String formatNumber(double q) {
  final whole = q.floor();
  final frac = q - whole;
  String f = '';
  if ((frac - 0.25).abs() < 0.01) f = '¼';
  if ((frac - 0.5).abs() < 0.01) f = '½';
  if ((frac - 0.75).abs() < 0.01) f = '¾';
  if (f.isEmpty) {
    if (frac.abs() < 0.01) return '$whole';
    return q.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '').replaceAll('.', ',');
  }
  return whole == 0 ? f : '$whole $f';
}

String unitLabel(String unit, double q) {
  if (q <= 1 || unit == 'ml') return unit;
  if (unit.endsWith('s') || unit.endsWith('x')) return unit;
  return '${unit}s';
}

String formatQuantity(double q, String unit) =>
    '${formatNumber(q)} ${unitLabel(unit, q)}';

// ---------------------------------------------------------------------------
// Endroit d'application (narines, yeux, oreilles)
// ---------------------------------------------------------------------------

/// Zones proposées : clé et libellé du bouton. La clé seule veut dire « des
/// deux côtés » ; suivie de « -g » ou « -d », un seul côté.
const siteZones = <(String, String)>[
  ('nez', 'Nez'),
  ('yeux', 'Yeux'),
  ('oreilles', 'Oreilles'),
];

const _sitePhrases = <String, String>{
  'nez': 'dans chaque narine',
  'nez-g': 'dans la narine gauche',
  'nez-d': 'dans la narine droite',
  'yeux': 'dans chaque œil',
  'yeux-g': 'dans l\'œil gauche',
  'yeux-d': 'dans l\'œil droit',
  'oreilles': 'dans chaque oreille',
  'oreilles-g': 'dans l\'oreille gauche',
  'oreilles-d': 'dans l\'oreille droite',
};

/// Unités pour lesquelles on propose de choisir l'endroit.
const siteUnits = {'goutte', 'pulvérisation', 'dose', 'application'};

/// « dans chaque narine », « dans l'œil gauche »... ou vide.
String sitePhrase(String site) => _sitePhrases[site] ?? '';

/// Zone d'un endroit (« nez-g » → « nez »), vide si aucun.
String siteZone(String site) => _sitePhrases.containsKey(site) ? site.split('-').first : '';

/// Côté : '' (les deux), 'g' ou 'd'.
String siteSide(String site) => site.contains('-') ? site.split('-').last : '';

/// Quantité avec son endroit : « 2 pulvérisations dans chaque narine ».
String formatDose(double q, String unit, [String site = '']) {
  final where = sitePhrase(site);
  final base = formatQuantity(q, unit);
  return where.isEmpty ? base : '$base $where';
}

// ---------------------------------------------------------------------------
// Moments de la journée
// ---------------------------------------------------------------------------

enum Moment { matin, midi, apresMidi, soir, nuit }

Moment momentOf(int hour) {
  if (hour >= 5 && hour < 11) return Moment.matin;
  if (hour >= 11 && hour < 14) return Moment.midi;
  if (hour >= 14 && hour < 18) return Moment.apresMidi;
  if (hour >= 18 && hour < 22) return Moment.soir;
  return Moment.nuit;
}

String momentLabel(Moment m) => switch (m) {
      Moment.matin => 'Matin',
      Moment.midi => 'Midi',
      Moment.apresMidi => 'Après-midi',
      Moment.soir => 'Soir',
      Moment.nuit => 'Nuit',
    };

// ---------------------------------------------------------------------------
// Occurrences
// ---------------------------------------------------------------------------

class Occurrence {
  final Reminder reminder;
  final Medication? med;
  final String date;
  final DateTime planned;
  Occurrence(this.reminder, this.med, this.date, this.planned);
  String get key => occurrenceKey(reminder.id, date);
  String get medName => med?.name ?? 'Médicament supprimé';
}

/// Le rappel récurrent tombe-t-il ce jour-là ?
bool repeatsOn(Reminder r, DateTime day) {
  if (r.repeat == Recurrence.weekdays) {
    return r.weekdays.isEmpty || r.weekdays.contains(day.weekday);
  }
  if (r.intervalDays <= 1) return true;
  final start = r.startDate != null ? parseDateKey(r.startDate!) : r.createdAt;
  final diff = epochDay(day) - epochDay(start);
  return diff >= 0 && diff % r.intervalDays == 0;
}

const weekdayLong = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];

/// « Tous les jours », « 1 jour sur 2 », « Lundi, mercredi », « Le 24/11/2026 ».
String frequencyLabel(Reminder r) {
  if (r.type == ReminderType.once) {
    final d = parseDateKey(r.date!);
    return 'Le ${two(d.day)}/${two(d.month)}/${d.year}';
  }
  if (r.repeat == Recurrence.weekdays && r.weekdays.isNotEmpty && r.weekdays.length < 7) {
    final days = [...r.weekdays]..sort();
    final names = days.map((d) => weekdayLong[d - 1]).join(', ');
    return 'Chaque ${names.replaceFirst(RegExp(r', (?=[^,]*$)'), ' et ')}';
  }
  if (r.repeat == Recurrence.weekdays || r.intervalDays <= 1) return 'Tous les jours';
  return '1 jour sur ${r.intervalDays}';
}

/// Le traitement est-il terminé avant ce jour ?
bool endedBefore(Reminder r, DateTime day) =>
    r.type == ReminderType.daily &&
    r.endDate != null &&
    dateKey(day).compareTo(r.endDate!) > 0;

String _dmy(DateTime d) => '${two(d.day)}/${two(d.month)}/${d.year}';

/// « Jusqu'au 22/12/2026 inclus », « Dernier jour aujourd'hui »,
/// « Terminé le 22/12/2026 », ou null pour un traitement sans fin.
String? endLabel(Reminder r, DateTime now) {
  final end = r.endDate;
  if (r.type != ReminderType.daily || end == null) return null;
  final today = dateKey(now);
  final c = today.compareTo(end);
  if (c > 0) return 'Terminé le ${_dmy(parseDateKey(end))}';
  if (c == 0) return 'Dernier jour aujourd\'hui';
  return 'Jusqu\'au ${_dmy(parseDateKey(end))} inclus';
}

/// Nombre de jours du traitement, du premier au dernier jour inclus.
int treatmentDays(DateTime first, DateTime last) => epochDay(last) - epochDay(first) + 1;

DateTime plannedFor(Reminder r, String date) {
  final d = parseDateKey(date);
  return DateTime(d.year, d.month, d.day, r.hour, r.minute);
}

/// Occurrences d'un rappel pour un jour donné (0 ou 1).
Occurrence? occurrenceOn(AppData data, Reminder r, DateTime day) {
  if (!r.active) return null;
  final dk = dateKey(day);
  if (r.type == ReminderType.once) {
    if (r.date != dk) return null;
  } else {
    final planned = plannedFor(r, dk);
    // Un rappel récurrent commence à partir de sa création.
    if (planned.isBefore(r.createdAt.subtract(const Duration(minutes: 1)))) {
      return null;
    }
    if (!repeatsOn(r, day)) return null;
    if (endedBefore(r, day)) return null;
  }
  return Occurrence(r, data.med(r.medId), dk, plannedFor(r, dk));
}

List<Occurrence> occurrencesOn(AppData data, DateTime day) {
  final list = <Occurrence>[];
  for (final r in data.reminders) {
    final o = occurrenceOn(data, r, day);
    if (o != null) list.add(o);
  }
  list.sort((a, b) => a.planned.compareTo(b.planned));
  return list;
}

/// Prises du jour dont l'heure était déjà passée quand le rappel a été créé
/// (traitement ajouté à 10 h avec une prise à 8 h). Elles ne font pas partie
/// des prises du jour, ne sont jamais marquées oubliées, mais la personne
/// peut indiquer qu'elle les a déjà prises (`AppStore.markTakenBeforeCreation`) :
/// elles deviennent alors des prises normales.
List<Occurrence> skippedAtCreation(AppData data, DateTime now) {
  final dk = dateKey(now);
  final list = <Occurrence>[];
  for (final r in data.reminders) {
    if (!r.active || r.type != ReminderType.daily) continue;
    if (dateKey(r.createdAt) != dk) continue;
    if (!repeatsOn(r, dayOnly(now)) || endedBefore(r, dayOnly(now))) continue;
    final planned = plannedFor(r, dk);
    if (!planned.isBefore(r.createdAt.subtract(const Duration(minutes: 1)))) continue;
    list.add(Occurrence(r, data.med(r.medId), dk, planned));
  }
  list.sort((a, b) => a.planned.compareTo(b.planned));
  return list;
}

Map<String, List<HistoryEntry>> indexHistory(List<HistoryEntry> history) {
  final map = <String, List<HistoryEntry>>{};
  for (final h in history) {
    map.putIfAbsent(h.key, () => []).add(h);
  }
  return map;
}

enum OccStatus { upcoming, snoozed, due, taken, missed }

class OccState {
  final OccStatus status;
  final DateTime? takenAt;
  final DateTime? snoozedUntil;
  final int snoozeCount;
  const OccState(this.status,
      {this.takenAt, this.snoozedUntil, this.snoozeCount = 0});
}

OccState stateOf(Occurrence o, Map<String, List<HistoryEntry>> idx, DateTime now) {
  final entries = idx[o.key] ?? const <HistoryEntry>[];
  HistoryEntry? taken;
  HistoryEntry? lastSnooze;
  var missed = false;
  var snoozes = 0;
  for (final e in entries) {
    switch (e.status) {
      case HistoryStatus.pris:
        taken = e;
      case HistoryStatus.oublie:
        missed = true;
      case HistoryStatus.decale:
        snoozes++;
        if (lastSnooze == null ||
            (e.actual ?? e.planned).isAfter(lastSnooze.actual ?? lastSnooze.planned)) {
          lastSnooze = e;
        }
    }
  }
  if (taken != null) {
    return OccState(OccStatus.taken, takenAt: taken.actual, snoozeCount: snoozes);
  }
  if (missed) return OccState(OccStatus.missed, snoozeCount: snoozes);
  final until = lastSnooze?.until;
  final effective = until ?? o.planned;
  if (now.isBefore(effective)) {
    return OccState(until != null ? OccStatus.snoozed : OccStatus.upcoming,
        snoozedUntil: until, snoozeCount: snoozes);
  }
  if (now.isBefore(effective.add(missedAfter))) {
    return OccState(OccStatus.due, snoozedUntil: until, snoozeCount: snoozes);
  }
  return OccState(OccStatus.missed, snoozeCount: snoozes);
}

/// Crée les lignes « oublié » pour les prises restées sans réponse.
List<HistoryEntry> sweepMissed(
    AppData data, List<HistoryEntry> history, DateTime now,
    {int days = 31, required String Function() newId}) {
  final idx = indexHistory(history);
  final result = <HistoryEntry>[];
  final today = dayOnly(now);
  for (var i = days; i >= 0; i--) {
    final day = today.subtract(Duration(days: i));
    for (final o in occurrencesOn(data, day)) {
      final entries = idx[o.key] ?? const [];
      if (entries.any((e) =>
          e.status == HistoryStatus.pris || e.status == HistoryStatus.oublie)) {
        continue;
      }
      if (stateOf(o, idx, now).status == OccStatus.missed) {
        result.add(HistoryEntry(
          id: newId(),
          reminderId: o.reminder.id,
          medId: o.reminder.medId,
          medName: o.medName,
          quantity: o.reminder.quantity,
          unit: o.reminder.unit,
          site: o.reminder.site,
          date: o.date,
          planned: o.planned,
          status: HistoryStatus.oublie,
          once: o.reminder.type == ReminderType.once,
        ));
      }
    }
  }
  return result;
}

// ---------------------------------------------------------------------------
// Planning des notifications
// ---------------------------------------------------------------------------

const windowEndNotificationId = 1;
const testNotificationId = 2;

int mainNotifId(int nid, String date) =>
    nid * 100 + (epochDay(parseDateKey(date)) % 30) * 2;
int relanceNotifId(int nid, String date) => mainNotifId(nid, date) + 1;
int snoozeNotifId(int nid) => nid * 100 + 60;
int snoozeRelanceNotifId(int nid) => nid * 100 + 61;

/// Tous les identifiants de notification liés à une occurrence.
List<int> notifIdsFor(int nid, String date) => [
      mainNotifId(nid, date),
      relanceNotifId(nid, date),
      snoozeNotifId(nid),
      snoozeRelanceNotifId(nid),
    ];

class PlannedNotification {
  final int id;
  final DateTime time;
  final String title;
  final String body;
  final String payload;
  final bool withActions;
  PlannedNotification(this.id, this.time, this.title, this.body, this.payload,
      {this.withActions = true});
}

String payloadFor(String reminderId, String date) =>
    jsonEncode({'rid': reminderId, 'date': date});

/// Nombre de jours programmés à l'avance (limite Android ~500 alarmes).
int windowDays(AppData data) {
  final n = data.reminders.where((r) => r.active).length;
  if (n == 0) return 14;
  return (200 ~/ (2 * n)).clamp(3, 14);
}

String notifTitle(Occurrence o) => 'Il est l\'heure : ${o.medName}';

String notifBody(Occurrence o) {
  final b = StringBuffer(
      'Prendre ${formatDose(o.reminder.quantity, o.reminder.unit, o.reminder.site)}'
      ' (prévu à ${hm(o.planned)})');
  if (o.reminder.endDate == o.date) b.write('. Dernier jour du traitement');
  final notes = o.med?.notes.trim() ?? '';
  if (notes.isNotEmpty) b.write('. $notes');
  return b.toString();
}

List<PlannedNotification> plannedNotifications(
    AppData data, List<HistoryEntry> history, DateTime now) {
  final idx = indexHistory(history);
  final w = windowDays(data);
  final today = dayOnly(now);
  final out = <PlannedNotification>[];
  var hasDaily = false;
  for (final r in data.reminders) {
    if (!r.active) continue;
    if (r.type == ReminderType.daily && !endedBefore(r, today)) hasDaily = true;
    // On regarde aussi la veille (prise décalée après minuit).
    for (var i = -1; i < w; i++) {
      final day = today.add(Duration(days: i));
      final o = occurrenceOn(data, r, day);
      if (o == null) continue;
      final st = stateOf(o, idx, now);
      if (st.status == OccStatus.taken || st.status == OccStatus.missed) continue;
      final payload = payloadFor(r.id, o.date);
      final snooze = st.snoozedUntil;
      final effective = snooze ?? o.planned;
      final mainId =
          snooze != null ? snoozeNotifId(r.nid) : mainNotifId(r.nid, o.date);
      final relId = snooze != null
          ? snoozeRelanceNotifId(r.nid)
          : relanceNotifId(r.nid, o.date);
      if (effective.isAfter(now)) {
        out.add(PlannedNotification(
            mainId, effective, notifTitle(o), notifBody(o), payload));
      }
      final rel = effective.add(relanceAfter);
      if (rel.isAfter(now)) {
        out.add(PlannedNotification(relId, rel,
            'Rappel : ${o.medName} pas encore pris', notifBody(o), payload));
      }
    }
  }
  if (hasDaily) {
    final end = today.add(Duration(days: w));
    out.add(PlannedNotification(
      windowEndNotificationId,
      DateTime(end.year, end.month, end.day, 7, 30),
      'Ouvrez Tic-Tac Santé',
      'Ouvrez l\'application pour que vos prochains rappels restent programmés.',
      '{}',
      withActions: false,
    ));
  }
  return out;
}

// ---------------------------------------------------------------------------
// Statistiques pour le médecin
// ---------------------------------------------------------------------------

class MedStats {
  final String medName;
  int planned = 0; // prises terminées (prises + oubliées)
  int taken = 0;
  int onTime = 0;
  int late = 0;
  int missed = 0;
  int snoozed = 0; // oublis précédés d'au moins un report (un report suivi d'une prise n'est pas compté)
  MedStats(this.medName);
  double get rate => planned == 0 ? 0 : taken / planned;
}

class PeriodStats {
  final MedStats total = MedStats('Total');
  final Map<String, MedStats> byMed = {};
  final List<HistoryEntry> missedList = [];
  final List<HistoryEntry> lateList = [];
  final List<HistoryEntry> manualList = [];
}

PeriodStats computeStats(List<HistoryEntry> history, DateTime from, DateTime to) {
  final fromK = dateKey(from);
  final toK = dateKey(to);
  final inPeriod = history
      .where((h) => h.date.compareTo(fromK) >= 0 && h.date.compareTo(toK) <= 0)
      .toList();
  final stats = PeriodStats();
  // Les prises ponctuelles hors rappel ne comptent pas dans le taux.
  stats.manualList.addAll(inPeriod.where((h) => h.manual));
  stats.manualList.sort((a, b) => (a.actual ?? a.planned).compareTo(b.actual ?? b.planned));
  final idx = indexHistory(inPeriod.where((h) => !h.manual).toList());
  final keys = idx.keys.toList()..sort();
  for (final k in keys) {
    final entries = idx[k]!;
    final first = entries.first;
    final s = stats.byMed.putIfAbsent(first.medName, () => MedStats(first.medName));
    final taken = entries.where((e) => e.status == HistoryStatus.pris).toList();
    final missed = entries.any((e) => e.status == HistoryStatus.oublie);
    final snoozed = entries.any((e) => e.status == HistoryStatus.decale);
    if (taken.isEmpty && !missed) continue; // occurrence pas encore terminée
    for (final t in [s, stats.total]) {
      t.planned++;
      if (snoozed && taken.isEmpty) t.snoozed++;
      if (taken.isNotEmpty) {
        t.taken++;
        final e = taken.first;
        final delay = (e.actual ?? e.planned).difference(e.planned);
        if (delay.abs() <= onTimeTolerance) {
          t.onTime++;
        } else {
          t.late++;
        }
      } else {
        t.missed++;
      }
    }
    if (taken.isNotEmpty) {
      final e = taken.first;
      if ((e.actual ?? e.planned).difference(e.planned).abs() > onTimeTolerance) {
        stats.lateList.add(e);
      }
    } else {
      stats.missedList.add(entries.firstWhere((e) => e.status == HistoryStatus.oublie));
    }
  }
  stats.missedList.sort((a, b) => a.planned.compareTo(b.planned));
  stats.lateList.sort((a, b) => a.planned.compareTo(b.planned));
  return stats;
}

/// Entrées à afficher dans l'historique : un report n'apparaît que si la prise
/// a finalement été oubliée. Un report suivi d'une prise est masqué.
List<HistoryEntry> visibleHistory(List<HistoryEntry> history) {
  final missedKeys = {
    for (final h in history)
      if (h.status == HistoryStatus.oublie) h.key
  };
  return history
      .where((h) => h.status != HistoryStatus.decale || missedKeys.contains(h.key))
      .toList();
}

String percent(double r) => '${(r * 100).round()} %';

/// Dernière prise confirmée d'un médicament le jour de [now] (rappel ou prise
/// hors rappel), pour rappeler l'écart avant une nouvelle prise.
HistoryEntry? lastTakenOn(List<HistoryEntry> history, String medId, DateTime now) {
  HistoryEntry? best;
  final day = dateKey(now);
  for (final h in history) {
    final a = h.actual;
    if (h.medId != medId || h.status != HistoryStatus.pris || a == null) continue;
    if (dateKey(a) != day || a.isAfter(now)) continue;
    if (best == null || a.isAfter(best.actual!)) best = h;
  }
  return best;
}

/// « 2 h 12 », « 45 min ».
String durationLabel(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')}';
}

// --- Son et vibration -------------------------------------------------------

/// Préfixe des canaux de notification des rappels (l'ancien canal
/// « rappels_prises_v1 » en fait partie).
const alertChannelPrefix = 'rappels_';

/// Identifiant du canal Android pour ces réglages. Sur Android 8 et plus, le
/// son et la vibration appartiennent au canal et ne changent plus après sa
/// création : chaque combinaison a donc son propre canal.
String alertChannelId(AlertSettings a) {
  final key = '${a.sound ? (a.soundUri.isEmpty ? 'defaut' : a.soundUri) : 'muet'}'
      '|${a.vibrate ? a.vibration.name : 'sans'}';
  // FNV-1a 32 bits : stable d'une version de Dart à l'autre.
  var h = 0x811c9dc5;
  for (final b in utf8.encode(key)) {
    h = ((h ^ b) * 0x01000193) & 0xffffffff;
  }
  return '${alertChannelPrefix}v2_${h.toRadixString(16).padLeft(8, '0')}';
}

/// Canaux de rappels devenus inutiles, à supprimer.
List<String> staleAlertChannels(Iterable<String> existing, String current) =>
    existing.where((id) => id.startsWith(alertChannelPrefix) && id != current).toList();
