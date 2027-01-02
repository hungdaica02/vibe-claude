import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Điều khiển cả app bằng remote tivi: mũi tên chuyển nút, OK bấm, Back quay lại.
class Remote extends StatelessWidget {
  final GlobalKey<NavigatorState> nav;
  final Widget child;
  const Remote({super.key, required this.nav, required this.child});

  /// Người dùng đã chạm hoặc bấm phím chưa: trước đó trình duyệt không cho phát tiếng.
  static bool touched = false;

  static final _ways = {
    LogicalKeyboardKey.arrowUp: TraversalDirection.up, LogicalKeyboardKey.arrowDown: TraversalDirection.down,
    LogicalKeyboardKey.arrowLeft: TraversalDirection.left, LogicalKeyboardKey.arrowRight: TraversalDirection.right,
  };

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    touched = true;
    final now = FocusManager.instance.primaryFocus, k = e.logicalKey;
    final field = now?.context?.findAncestorWidgetOfExactType<EditableText>();
    if (_ways[k] case final TraversalDirection d) {
      final across = d == TraversalDirection.left || d == TraversalDirection.right;
      if (now == null || field != null && (across || field.maxLines != 1)) return KeyEventResult.ignored;
      if (!now.focusInDirection(d) && !across) _scroll(now.context, d == TraversalDirection.down ? 1 : -1);
      return KeyEventResult.handled;
    }
    if (field != null || e is KeyRepeatEvent) return KeyEventResult.ignored;
    if (k == LogicalKeyboardKey.select || k == LogicalKeyboardKey.gameButtonA) {
      if (now?.context case final BuildContext c) Actions.maybeInvoke(c, const ActivateIntent());
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.goBack || k == LogicalKeyboardKey.browserBack) {
      nav.currentState?.maybePop();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Hết nút theo hướng đó thì cuộn trang để lộ thêm nút.
  void _scroll(BuildContext? c, int way) {
    var s = c == null ? null : Scrollable.maybeOf(c, axis: Axis.vertical);
    if (s == null && nav.currentContext != null) {
      void find(Element e) {
        if (e is StatefulElement && e.state is ScrollableState) {
          final x = e.state as ScrollableState;
          if (x.position.axis == Axis.vertical && (ModalRoute.of(e)?.isCurrent ?? false)) { s = x; return; }
        }
        e.visitChildren(find);
      }
      (nav.currentContext! as Element).visitChildren(find);
    }
    final p = s?.position;
    if (p == null || !p.hasContentDimensions) return;
    p.animateTo((p.pixels + way * p.viewportDimension * .5).clamp(p.minScrollExtent, p.maxScrollExtent),
        duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) => Listener(
      onPointerDown: (_) => touched = true,
      child: Focus(canRequestFocus: false, skipTraversal: true, onKeyEvent: _key, child: BigScreen(child: child)));
}

/// Màn hình lớn (tivi) thì phóng to cả app, vì người xem ngồi xa: vẽ như màn 1280 rồi kéo giãn ra.
class BigScreen extends StatelessWidget {
  final Widget child;
  const BigScreen({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    final m = MediaQuery.of(context), size = m.size;
    final k = max(1.0, min(size.width / 1280, size.height / 640));
    return FittedBox(
      fit: BoxFit.fill,
      child: SizedBox(
        width: size.width / k, height: size.height / k,
        child: MediaQuery(data: m.copyWith(size: size / k, devicePixelRatio: m.devicePixelRatio * k, padding: m.padding / k,
            viewInsets: m.viewInsets / k, viewPadding: m.viewPadding / k), child: child),
      ),
    );
  }
}
