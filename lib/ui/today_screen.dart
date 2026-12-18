import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/logic.dart';
import '../core/models.dart';
import '../core/store.dart';
import 'intake_screen.dart';
import 'intake_sheet.dart';
import 'movable_fab.dart';
import 'reminders_list_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class TodayScreen extends StatefulWidget {
  final AppStore store;
  final DateTime Function() clock;
  const TodayScreen({super.key, required this.store, this.clock = DateTime.now});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  AppStore get store => widget.store;
  DateTime Function() get clock => widget.clock;

  /// Une clé par prise prévue, pour retrouver sa carte dans la liste.
  final _keys = <String, GlobalKey>{};

  /// Prise mise en évidence après un appui sur sa case du pilulier.
  String? _focus;
  Timer? _focusTimer;

  GlobalKey _keyFor(String k) => _keys.putIfAbsent(k, () => GlobalKey());

  /// Case du pilulier touchée : l'écran défile jusqu'à la carte de la prise,
  /// encadrée quelques secondes pour la repérer.
  void _goTo(String k) {
    setState(() => _focus = k);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[k]?.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), alignment: 0.15);
      }
    });
    _focusTimer?.cancel();
    _focusTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _focus = null);
    });
  }

  @override
  void dispose() {
    _focusTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final now = clock();
        final occs = occurrencesOn(store.data, now);
        final idx = indexHistory(store.history);
        final states = {for (final o in occs) o.key: stateOf(o, idx, now)};
        final done = states.values.where((s) => s.status == OccStatus.taken).length;
        final manual = store.history.where((h) => h.manual && h.date == dateKey(now)).toList();
        // Heures déjà passées quand le traitement a été ajouté aujourd'hui.
        final skipped = skippedAtCreation(store.data, now);

        // Prises prévues et prises en plus, mêlées dans l'ordre de l'heure.
        final items = <(DateTime, Widget)>[
          for (final o in occs)
            (o.planned, KeyedSubtree(key: _keyFor(o.key), child: _occurrenceTile(context, o, states[o.key]!))),
          for (final o in skipped) (o.planned, BeforeCreationCard(store: store, occ: o)),
          for (final h in manual)
            (
              h.actual ?? h.planned,
              CompactIntakeRow(
                kind: IntakeKind.extra,
                time: hm(h.actual ?? h.planned),
                title: h.medName,
                quantity: formatDose(h.quantity, h.unit, h.site),
                detail: 'Prise en plus',
                onTap: () => showEntrySheet(context, store, h),
              )
            ),
        ]..sort((a, b) => a.$1.compareTo(b.$1));

        final children = <Widget>[
          _Header(now: now, name: store.data.profile.name),
          if (occs.isNotEmpty) _PillBox(occs: occs, states: states, done: done, now: now, onCell: _goTo),
        ];

        if (items.isEmpty) {
          children.add(EmptyState(
            icon: Icons.event_available_rounded,
            title: 'Rien de prévu aujourd\'hui',
            text: store.data.reminders.isEmpty
                ? 'Ajoutez votre premier rappel avec « Mes rappels », en bas de l\'écran.'
                : 'Aucune prise n\'est programmée pour aujourd\'hui.',
          ));
        } else {
          Moment? current;
          for (final it in items) {
            final m = momentOf(it.$1.hour);
            if (m != current) {
              current = m;
              children.add(_MomentTitle(m));
            }
            children.add(it.$2);
          }
        }
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
          child: BigButton('Mes rappels : modifier ou ajouter',
              icon: Icons.alarm_rounded,
              kind: BigButtonKind.soft,
              color: ink,
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => RemindersListScreen(store: store)))),
        ));
        // Place pour le bouton flottant (56 de haut + 16 de marge), qui ne doit
        // jamais cacher la fin de la liste.
        children.add(const SizedBox(height: 110));
        return Stack(
          children: [
            // Pas de ListView : elle ne construit que les cartes visibles, et le
            // défilement vers une carte (case du pilulier) doit la trouver.
            SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
            // Bouton flottant volontairement différent du « J'ai pris » des
            // cartes (bleu-vert, rectangle pleine largeur) : pilule compacte,
            // jaune comme les prises ponctuelles qu'il crée, bordure dorée et
            // ombre nette pour le détacher du contenu. En bas à droite par
            // défaut ; un appui long permet de le déplacer (voir MovableFab).
            Positioned.fill(
              child: MovableFab(
                position: store.data.fabPosition,
                onMoved: store.setFabPosition,
                builder: (context, moving) => Semantics(
                  label: 'J\'ai pris un médicament en plus, hors rappel',
                  hint: 'Appui long puis glisser pour déplacer le bouton',
                  button: true,
                  excludeSemantics: true,
                  // Pas d'infobulle : elle s'ouvrirait aussi sur un appui long.
                  child: FloatingActionButton.extended(
                    heroTag: 'prise-hors-rappel',
                    onPressed: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => IntakeScreen(store: store))),
                    backgroundColor: extraTag,
                    foregroundColor: extraInk,
                    elevation: moving ? 16 : 8,
                    highlightElevation: moving ? 16 : 12,
                    shape: StadiumBorder(
                        side: BorderSide(
                            color: moving ? extraInk : extraLine, width: moving ? 2.5 : 1.5)),
                    extendedPadding: const EdgeInsetsDirectional.only(start: 16, end: 22),
                    extendedIconLabelSpacing: 8,
                    icon: Icon(moving ? Icons.open_with_rounded : Icons.add_rounded, size: 26),
                    label: const Text('Prise en plus'),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _occurrenceTile(BuildContext context, Occurrence o, OccState st) {
    if (st.status == OccStatus.taken) {
      final entry = store.history.where((h) => h.key == o.key && h.status == HistoryStatus.pris).lastOrNull;
      // Prise faite : une seule ligne (heure et nom) pour laisser voir ce qui
      // reste à prendre. Le détail s'ouvre en touchant la ligne.
      return CompactIntakeRow(
        oneLine: true,
        highlight: _focus == o.key,
        kind: IntakeKind.taken,
        time: hm(o.planned),
        title: o.medName,
        quantity: formatDose(o.reminder.quantity, o.reminder.unit, o.reminder.site),
        detail: 'Pris à ${hm(st.takenAt ?? o.planned)}',
        onTap: () {
          if (entry != null) showEntrySheet(context, store, entry);
        },
      );
    }
    return OccurrenceCard(store: store, occ: o, state: st, highlight: _focus == o.key);
  }
}

class _Header extends StatelessWidget {
  final DateTime now;
  final String name;
  const _Header({required this.now, required this.name});

  @override
  Widget build(BuildContext context) {
    final first = name.trim().split(' ').first;
    final hello = now.hour >= 18 || now.hour < 5 ? 'Bonsoir' : 'Bonjour';
    final date = DateFormat('EEEE d MMMM', 'fr_FR').format(now);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${date[0].toUpperCase()}${date.substring(1)}',
              style: const TextStyle(fontSize: 18, color: muted)),
          Text(first.isEmpty ? hello : '$hello $first',
              style: Theme.of(context).textTheme.headlineSmall),
        ],
      ),
    );
  }
}

/// Le pilulier : une case par prise de la journée.
class _PillBox extends StatelessWidget {
  final List<Occurrence> occs;
  final Map<String, OccState> states;
  final int done;
  final DateTime now;
  final ValueChanged<String> onCell;
  const _PillBox(
      {required this.occs, required this.states, required this.done, required this.now, required this.onCell});

  @override
  Widget build(BuildContext context) {
    final total = occs.length;
    final next = occs.where((o) {
      final s = states[o.key]!.status;
      return s != OccStatus.taken && s != OccStatus.missed;
    }).map((o) => states[o.key]!.snoozedUntil ?? o.planned).fold<DateTime?>(
        null, (a, b) => a == null || b.isBefore(a) ? b : a);
    final allDone = done == total;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: surfaceAlt, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(allDone ? 'Tout est pris pour aujourd\'hui' : '$done prise${done > 1 ? 's' : ''} sur $total',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              if (next != null && !allDone)
                Text(next.isAfter(now) ? 'Prochaine à ${hm(next)}' : 'À prendre maintenant',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: brand)),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            label: '$done prise${done > 1 ? 's' : ''} faite${done > 1 ? 's' : ''} sur $total',
            child: Wrap(
              spacing: 8,
              runSpacing: 10,
              children: [
                for (final o in occs)
                  _Cell(time: hm(o.planned), status: states[o.key]!.status, onTap: () => onCell(o.key)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  final String time;
  final OccStatus status;
  final VoidCallback onTap;
  const _Cell({required this.time, required this.status, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (bg, border, icon, color) = switch (status) {
      OccStatus.taken => (brand, brand, Icons.check_rounded, Colors.white),
      OccStatus.snoozed || OccStatus.due => (warnSoft, warnOrange, Icons.schedule_rounded, warnOrange),
      OccStatus.missed => (dangerSoft, dangerRed, Icons.close_rounded, dangerRed),
      OccStatus.upcoming => (Colors.white, const Color(0xFFA9BDBB), null, muted),
    };
    final label = switch (status) {
      OccStatus.taken => 'pris',
      OccStatus.snoozed || OccStatus.due => 'à prendre',
      OccStatus.missed => 'oublié',
      OccStatus.upcoming => 'prévu',
    };
    return Semantics(
      button: true,
      label: '$time, $label',
      hint: 'Aller à cette prise',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 56,
          child: Column(
            children: [
              Container(
                height: 48,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: border, width: 2),
                ),
                alignment: Alignment.center,
                child: icon == null ? null : Icon(icon, color: color, size: 26),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(time,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: muted)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MomentTitle extends StatelessWidget {
  final Moment m;
  const _MomentTitle(this.m);

  @override
  Widget build(BuildContext context) {
    final s = momentStyle(m);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
      child: Row(
        children: [
          Icon(s.icon, color: s.accent, size: 26),
          const SizedBox(width: 10),
          Expanded(child: Text(momentLabel(m), style: Theme.of(context).textTheme.titleMedium)),
        ],
      ),
    );
  }
}

/// Prise dont l'heure était passée quand le traitement a été ajouté
/// aujourd'hui. Elle ne compte pas (ni prise ni oubliée), sauf si la personne
/// indique l'avoir déjà prise.
class BeforeCreationCard extends StatelessWidget {
  final AppStore store;
  final Occurrence occ;
  const BeforeCreationCard({super.key, required this.store, required this.occ});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final big = MediaQuery.textScalerOf(context).scale(10) / 10 > 1.3;
    const timeStyle = TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: muted);
    return SoftCard(
      color: surfaceAlt,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!big) SizedBox(width: 66, child: Text(hm(occ.planned), style: timeStyle)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (big) Text(hm(occ.planned), style: timeStyle),
                    Text(occ.medName, style: t.titleMedium),
                    Text(formatDose(occ.reminder.quantity, occ.reminder.unit, occ.reminder.site),
                        style: t.bodyLarge),
                    const SizedBox(height: 4),
                    Text('Rappel ajouté après cette heure : cette prise ne compte pas comme oubliée.',
                        style: t.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          BigButton('Je l\'ai déjà pris',
              icon: Icons.check_rounded,
              kind: BigButtonKind.outline,
              onPressed: () => _take(context)),
        ],
      ),
    );
  }

  Future<void> _take(BuildContext context) async {
    await store.markTakenBeforeCreation(occ);
    if (context.mounted) {
      showMessage(context, 'Bien noté : ${occ.medName} pris à ${hm(occ.planned)}. '
          'Touchez la ligne pour corriger l\'heure.');
    }
  }
}

/// Carte d'une prise pas encore faite. Les boutons n'apparaissent que
/// lorsqu'elle est à prendre (ou reportée, ou oubliée) ; sinon on touche la
/// carte pour la noter en avance.
class OccurrenceCard extends StatelessWidget {
  final AppStore store;
  final Occurrence occ;
  final OccState state;
  /// Encadré marqué (arrivée depuis la case du pilulier).
  final bool highlight;
  const OccurrenceCard(
      {super.key, required this.store, required this.occ, required this.state, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final notes = occ.med?.notes.trim() ?? '';
    final st = state.status;
    final (IntakeKind? kind, String? text) = switch (st) {
      OccStatus.missed => (IntakeKind.missed, 'Oublié'),
      OccStatus.due => (IntakeKind.due, state.snoozedUntil != null ? 'À prendre maintenant (reporté)' : 'À prendre maintenant'),
      OccStatus.snoozed => (IntakeKind.snoozed, 'Reporté à ${hm(state.snoozedUntil!)}'),
      _ => (null, null),
    };
    final active = kind != null;
    final big = MediaQuery.textScalerOf(context).scale(10) / 10 > 1.3;
    final timeStyle = TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: active ? brand : muted);
    final accent = switch (st) {
      OccStatus.missed => dangerRed,
      OccStatus.due || OccStatus.snoozed => warnOrange,
      _ => lineColor,
    };

    return SoftCard(
      borderColor: highlight ? brand : accent,
      borderWidth: highlight ? 4 : (active ? 2 : 1),
      onTap: () => showOccurrenceSheet(context, store, occ, state,
          onTake: () => _take(context), onSnooze: () => _askSnooze(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!big)
                SizedBox(
                  width: 66,
                  child: Text(hm(occ.planned), style: timeStyle),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (big) Text(hm(occ.planned), style: timeStyle),
                    Text(occ.medName, style: t.titleMedium),
                    Text(formatDose(occ.reminder.quantity, occ.reminder.unit, occ.reminder.site), style: t.bodyLarge),
                    if (notes.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(notes, style: t.bodySmall),
                      ),
                  ],
                ),
              ),
              if (!active) const Icon(Icons.chevron_right_rounded, size: 30, color: muted),
            ],
          ),
          if (active) ...[
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerLeft, child: StatusPill(kind, text!)),
            const SizedBox(height: 14),
            if (st == OccStatus.missed)
              BigButton('Je l\'ai pris quand même',
                  icon: Icons.check_rounded, onPressed: () => _take(context))
            else
              ButtonPair(
                BigButton('J\'ai pris', icon: Icons.check_rounded, onPressed: () => _take(context)),
                BigButton('Plus tard',
                    icon: Icons.snooze_rounded,
                    kind: BigButtonKind.outline,
                    onPressed: () => _askSnooze(context)),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _take(BuildContext context) async {
    await store.markTaken(occ);
    if (context.mounted) showMessage(context, 'Bien noté : ${occ.medName} pris.');
  }

  Future<void> _askSnooze(BuildContext context) async {
    final d = await showModalBottomSheet<Duration>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Me le rappeler dans...', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              for (final (label, dur) in const [
                ('15 minutes', Duration(minutes: 15)),
                ('30 minutes', Duration(minutes: 30)),
                ('1 heure', Duration(hours: 1)),
                ('2 heures', Duration(hours: 2)),
              ]) ...[
                BigButton(label,
                    icon: Icons.snooze_rounded,
                    kind: BigButtonKind.outline,
                    onPressed: () => Navigator.pop(ctx, dur)),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
    if (d == null) return;
    await store.snooze(occ, d);
    if (context.mounted) {
      showMessage(context, 'D\'accord, nouveau rappel à ${hm(DateTime.now().add(d))}.');
    }
  }
}
