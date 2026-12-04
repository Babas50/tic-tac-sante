// Bouton flottant déplaçable : un simple toucher garde l'action du bouton ;
// un appui long (environ une demi-seconde) passe en mode déplacement, avec une
// petite vibration et le bouton qui grossit. Au lâcher, il se colle au bord
// gauche ou droit le plus proche, sans jamais sortir de l'écran.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';

/// Zone où peut se trouver le coin haut-gauche du bouton : l'écran moins les
/// bords système ([insets]), une marge, et la taille du bouton.
Rect fabBounds(Size area, Size child, EdgeInsets insets, double margin) {
  final left = insets.left + margin;
  final top = insets.top + margin;
  final right = area.width - insets.right - margin - child.width;
  final bottom = area.height - insets.bottom - margin - child.height;
  return Rect.fromLTRB(left, top, right < left ? left : right, bottom < top ? top : bottom);
}

/// Coin haut-gauche du bouton pour une position enregistrée.
Offset fabOffsetFor(FabPosition p, Rect bounds) =>
    Offset(p.left ? bounds.left : bounds.right, bounds.top + p.y * bounds.height);

/// Position à enregistrer quand le bouton est lâché à [topLeft] : bord le
/// plus proche du centre du bouton, hauteur en fraction de l'espace libre.
FabPosition fabPositionFor(Offset topLeft, Size child, Size area, Rect bounds) {
  final left = topLeft.dx + child.width / 2 < area.width / 2;
  if (bounds.height <= 0 || bounds.bottom - topLeft.dy < 1) {
    return FabPosition(left: left, y: 1);
  }
  final y = ((topLeft.dy - bounds.top) / bounds.height).clamp(0.0, 1.0);
  // Trois décimales suffisent et évitent des écritures pour rien.
  return FabPosition(left: left, y: (y * 1000).roundToDouble() / 1000);
}

class MovableFab extends StatefulWidget {
  final FabPosition position;
  final ValueChanged<FabPosition> onMoved;

  /// Construit le bouton ; [moving] est vrai pendant le déplacement.
  final Widget Function(BuildContext context, bool moving) builder;
  final double margin;

  const MovableFab({
    super.key,
    required this.position,
    required this.onMoved,
    required this.builder,
    this.margin = 16,
  });

  @override
  State<MovableFab> createState() => _MovableFabState();
}

class _MovableFabState extends State<MovableFab> with SingleTickerProviderStateMixin {
  final _childKey = GlobalKey();
  late final _snap = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))
    ..addListener(_onSnapTick)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) setState(() => _drag = null);
    });
  Animation<Offset>? _snapAnim;

  Size _area = Size.zero;
  bool _moving = false;

  /// Coin haut-gauche imposé pendant le glisser et l'animation de collage.
  Offset? _drag;
  Offset _dragStart = Offset.zero;

  @override
  void dispose() {
    _snap.dispose();
    super.dispose();
  }

  void _onSnapTick() {
    final a = _snapAnim;
    if (a != null) setState(() => _drag = a.value);
  }

  Size get _childSize => _childKey.currentContext?.size ?? Size.zero;

  Rect get _bounds => fabBounds(_area, _childSize, MediaQuery.paddingOf(context), widget.margin);

  Offset _clamp(Offset o, Rect b) =>
      Offset(o.dx.clamp(b.left, b.right), o.dy.clamp(b.top, b.bottom));

  void _start(LongPressStartDetails _) {
    final b = _bounds;
    _snap.stop();
    _dragStart = _clamp(_drag ?? fabOffsetFor(widget.position, b), b);
    HapticFeedback.mediumImpact();
    setState(() {
      _moving = true;
      _drag = _dragStart;
    });
  }

  void _move(LongPressMoveUpdateDetails d) {
    if (!_moving) return;
    setState(() => _drag = _clamp(_dragStart + d.offsetFromOrigin, _bounds));
  }

  void _end([LongPressEndDetails? _]) {
    if (!_moving) return;
    final b = _bounds;
    final from = _drag ?? fabOffsetFor(widget.position, b);
    final pos = fabPositionFor(from, _childSize, _area, b);
    HapticFeedback.selectionClick();
    setState(() => _moving = false);
    _snapAnim = Tween(begin: from, end: fabOffsetFor(pos, b))
        .animate(CurvedAnimation(parent: _snap, curve: Curves.easeOutCubic));
    _snap.forward(from: 0);
    widget.onMoved(pos);
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    return LayoutBuilder(builder: (context, constraints) {
      _area = constraints.biggest;
      return CustomSingleChildLayout(
        delegate: _FabLayout(
          position: widget.position,
          drag: _drag,
          insets: insets,
          margin: widget.margin,
        ),
        child: GestureDetector(
          key: _childKey,
          onLongPressStart: _start,
          onLongPressMoveUpdate: _move,
          onLongPressEnd: _end,
          onLongPressCancel: _end,
          child: AnimatedScale(
            scale: _moving ? 1.1 : 1,
            duration: const Duration(milliseconds: 120),
            child: widget.builder(context, _moving),
          ),
        ),
      );
    });
  }
}

class _FabLayout extends SingleChildLayoutDelegate {
  final FabPosition position;
  final Offset? drag;
  final EdgeInsets insets;
  final double margin;

  _FabLayout({required this.position, required this.drag, required this.insets, required this.margin});

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    // Jamais plus large ni plus haut que l'espace disponible (petit écran,
    // très grande police) : le bouton reste entièrement visible.
    final c = constraints.loosen();
    double room(double max, double a, double b) => (max - a - b - 2 * margin).clamp(0.0, max);
    return c.copyWith(
      maxWidth: room(c.maxWidth, insets.left, insets.right),
      maxHeight: room(c.maxHeight, insets.top, insets.bottom),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final b = fabBounds(size, childSize, insets, margin);
    final d = drag;
    if (d == null) return fabOffsetFor(position, b);
    return Offset(d.dx.clamp(b.left, b.right), d.dy.clamp(b.top, b.bottom));
  }

  @override
  bool shouldRelayout(_FabLayout old) =>
      old.position != position || old.drag != drag || old.insets != insets || old.margin != margin;
}
