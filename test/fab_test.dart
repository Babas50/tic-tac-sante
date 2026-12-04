// Bouton flottant « Prise en plus » déplaçable : appui long puis glisser,
// collage au bord, limites de l'écran, enregistrement et réinitialisation.

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rappel_medicaments/core/models.dart';
import 'package:rappel_medicaments/ui/home_shell.dart';
import 'package:rappel_medicaments/ui/intake_screen.dart';
import 'package:rappel_medicaments/ui/movable_fab.dart';
import 'package:rappel_medicaments/ui/settings_screen.dart';

import 'ui_test.dart' show makeStore, wrap;

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));
  final now = DateTime.now();

  void phone(WidgetTester tester, [Size size = const Size(411, 800)]) {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  Finder fab() => find.byType(FloatingActionButton);
  Rect body(WidgetTester tester) => tester.getRect(find.byType(IndexedStack));

  group('calculs de position', () {
    const area = Size(400, 700);
    const child = Size(180, 56);
    final b = fabBounds(area, child, EdgeInsets.zero, 16);

    test('zone autorisée = écran moins marges et taille du bouton', () {
      expect(b, const Rect.fromLTRB(16, 16, 400 - 16 - 180, 700 - 16 - 56));
    });

    test('position d\'origine en bas à droite', () {
      expect(fabOffsetFor(FabPosition.standard, b), Offset(b.right, b.bottom));
    });

    test('lâché à gauche du milieu : collé à gauche, hauteur relative', () {
      final p = fabPositionFor(Offset(b.left + 20, b.top + b.height / 2), child, area, b);
      expect(p.left, isTrue);
      expect(p.y, closeTo(0.5, 0.001));
    });

    test('écran trop petit : le bouton reste dans l\'écran', () {
      final tiny = fabBounds(const Size(150, 60), child, EdgeInsets.zero, 16);
      expect(tiny.width, 0);
      expect(tiny.height, 0);
      expect(fabPositionFor(tiny.topLeft, child, const Size(150, 60), tiny).y, 1);
    });

    test('lecture d\'une position abîmée ou absente', () {
      expect(FabPosition.fromJson(null), FabPosition.standard);
      expect(FabPosition.fromJson({'side': 'left', 'y': 7}), const FabPosition(left: true, y: 1));
      expect(FabPosition.fromJson({'side': 'x', 'y': 'a'}), FabPosition.standard);
      final d = AppData(fabPosition: const FabPosition(left: true, y: 0.25));
      expect(AppData.fromJson(d.toJson()).fabPosition, const FabPosition(left: true, y: 0.25));
      expect(AppData.fromJson({}).fabPosition, FabPosition.standard);
    });
  });

  testWidgets('un simple toucher ouvre toujours la prise en plus', (tester) async {
    phone(tester);
    final store = makeStore(now);
    await tester.pumpWidget(wrap(HomeShell(store: store), 1.0));
    await tester.tap(fab());
    await tester.pumpAndSettle();
    expect(find.byType(IntakeScreen), findsOneWidget);
    expect(store.data.fabPosition, FabPosition.standard);
  });

  testWidgets('un glisser sans appui long fait défiler, sans déplacer le bouton', (tester) async {
    phone(tester);
    final store = makeStore(now);
    await tester.pumpWidget(wrap(HomeShell(store: store), 1.0));
    final before = tester.getRect(fab());
    await tester.drag(fab(), const Offset(-250, -300));
    await tester.pumpAndSettle();
    expect(tester.getRect(fab()), before);
    expect(store.data.fabPosition, FabPosition.standard);
  });

  testWidgets('appui long puis glisser : le bouton se colle au bord et la position est gardée',
      (tester) async {
    phone(tester);
    final store = makeStore(now);
    await tester.pumpWidget(wrap(HomeShell(store: store), 1.0));
    final start = tester.getCenter(fab());
    final g = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 600));
    // Mode déplacement : icône de déplacement.
    expect(find.byIcon(Icons.open_with_rounded), findsOneWidget);
    await g.moveBy(const Offset(-120, -150));
    await tester.pump();
    await g.moveBy(const Offset(-120, -150));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    expect(find.byType(IntakeScreen), findsNothing);

    final p = store.data.fabPosition;
    expect(p.left, isTrue);
    expect(p.y, inExclusiveRange(0, 1));
    final r = tester.getRect(fab());
    expect(r.left, closeTo(16, 1));
    expect(r.center.dy, closeTo(start.dy - 300, 2));

    // Toujours un simple toucher pour l'action.
    await tester.tap(fab());
    await tester.pumpAndSettle();
    expect(find.byType(IntakeScreen), findsOneWidget);
  });

  testWidgets('le bouton ne sort jamais de l\'écran', (tester) async {
    phone(tester);
    final store = makeStore(now);
    await tester.pumpWidget(wrap(HomeShell(store: store), 1.0));
    final g = await tester.startGesture(tester.getCenter(fab()));
    await tester.pump(const Duration(milliseconds: 600));
    await g.moveBy(const Offset(-2000, -3000));
    await tester.pump();
    final during = tester.getRect(fab());
    final area = body(tester);
    // Le bouton grossit un peu pendant le déplacement, d'où la tolérance.
    expect(during.left, greaterThanOrEqualTo(area.left));
    expect(during.top, greaterThanOrEqualTo(area.top));
    await g.up();
    await tester.pumpAndSettle();
    final r = tester.getRect(fab());
    expect(r.topLeft, Offset(area.left + 16, area.top + 16));
    expect(store.data.fabPosition, const FabPosition(left: true, y: 0));

    // Et vers le bas : jamais sous la barre d'onglets.
    final g2 = await tester.startGesture(tester.getCenter(fab()));
    await tester.pump(const Duration(milliseconds: 600));
    await g2.moveBy(const Offset(3000, 3000));
    await tester.pump();
    await g2.up();
    await tester.pumpAndSettle();
    final r2 = tester.getRect(fab());
    expect(r2.bottom, closeTo(body(tester).bottom - 16, 1));
    expect(r2.right, closeTo(411 - 16, 1));
    expect(store.data.fabPosition.isStandard, isTrue);
  });

  testWidgets('rotation et grande police : la position relative est gardée', (tester) async {
    phone(tester);
    final store = makeStore(now);
    store.data.fabPosition = const FabPosition(left: true, y: 0.5);
    await tester.pumpWidget(wrap(HomeShell(store: store), 1.0));
    var r = tester.getRect(fab());
    var a = body(tester);
    expect(r.left, closeTo(16, 1));
    expect(r.top - (a.top + 16), closeTo((a.bottom - 16 - r.bottom), 1));

    // Paysage.
    tester.view.physicalSize = const Size(800, 411) * 2;
    await tester.pumpAndSettle();
    r = tester.getRect(fab());
    a = body(tester);
    expect(r.left, closeTo(16, 1));
    expect(r.top - (a.top + 16), closeTo((a.bottom - 16 - r.bottom), 1));
    expect(r.top, greaterThanOrEqualTo(a.top));
    expect(r.bottom, lessThanOrEqualTo(a.bottom));

    // Police x2 sur petit écran : toujours entièrement visible.
    tester.view.physicalSize = const Size(320, 600) * 2;
    await tester.pumpWidget(wrap(HomeShell(store: store), 2.0));
    await tester.pumpAndSettle();
    r = tester.getRect(fab());
    a = body(tester);
    expect(r.left, greaterThanOrEqualTo(a.left));
    expect(r.right, lessThanOrEqualTo(a.right));
    expect(r.top, greaterThanOrEqualTo(a.top));
    expect(r.bottom, lessThanOrEqualTo(a.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Réglages : « Réinitialiser la position » remet le bouton en bas à droite',
      (tester) async {
    phone(tester, const Size(411, 3000));
    final store = makeStore(now);
    await tester.pumpWidget(wrap(Scaffold(body: SettingsScreen(store: store)), 1.0));
    OutlinedButton button() => tester.widget<OutlinedButton>(find.ancestor(
        of: find.text('Réinitialiser la position'), matching: find.byType(OutlinedButton)));
    // Déjà à sa place : rien à réinitialiser.
    expect(button().onPressed, isNull);

    await store.setFabPosition(const FabPosition(left: true, y: 0.3));
    await tester.pump();
    expect(button().onPressed, isNotNull);
    await tester.tap(find.text('Réinitialiser la position'));
    await tester.pump();
    expect(store.data.fabPosition, FabPosition.standard);
    expect(find.text('Le bouton « Prise en plus » est revenu en bas à droite.'), findsOneWidget);
  });
}
