import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';

/// What sits under the status bar on a page that runs up behind it
/// ([ResponsivePage.underStatusBar]).
///
/// With [underHeader], the body's own dark header reaches the top of the
/// display, so the bar is see-through with light icons over it. Once that
/// header has scrolled out from under the bar, the bar turns the page's own
/// canvas colour with the usual icons, and turns back as the header returns —
/// the bar always matches whatever is under it.
///
/// The header says where it is through [StatusBarArea.trackHeader]; the
/// switch happens when its bottom edge passes the bar, whatever its height.
///
/// Without [underHeader] — a tab whose top is plain canvas — the body keeps
/// clear of the bar as it would on any other page.
class StatusBarArea extends StatefulWidget {
  const StatusBarArea({
    super.key,
    required this.underHeader,
    required this.style,
    required this.child,
  });

  /// Whether [child] starts with a dark header that tracks itself.
  final bool underHeader;

  /// The page's own system-bar style, used once the header is gone.
  final SystemUiOverlayStyle style;

  final Widget child;

  /// Wraps a header that should colour the status bar while it is under it.
  /// [overlap] is how much of its bottom is not solid (a wave), so the bar
  /// changes only once the solid part has gone. Outside a [StatusBarArea]
  /// this is just [child].
  static Widget trackHeader({required Widget child, double overlap = 0}) =>
      _TrackedHeader(overlap: overlap, child: child);

  @override
  State<StatusBarArea> createState() => _StatusBarAreaState();
}

class _StatusBarAreaState extends State<StatusBarArea> {
  final _scope = _HeaderScope();
  bool _headerUnderBar = true;

  @override
  void initState() {
    super.initState();
    _scope.onChanged = _scheduleCheck;
  }

  bool _checkPending = false;

  /// After the frame, once per frame however many times it is asked for: a
  /// scroll can be reported mid-layout, when rebuilding is not allowed.
  void _scheduleCheck() {
    if (_checkPending) return;
    _checkPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPending = false;
      _check();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Whether the tracked header still covers the status bar.
  void _check() {
    if (!mounted) return;
    final header = _scope.header;
    var under = false;
    if (header != null && header.mounted) {
      final box = header.context.findRenderObject();
      final area = context.findRenderObject();
      if (box is RenderBox && box.hasSize && area is RenderBox) {
        final bottom = box.localToGlobal(
          Offset(0, box.size.height - header.widget.overlap),
          ancestor: area,
        );
        under = bottom.dy > MediaQuery.paddingOf(context).top;
      }
    }
    if (under != _headerUnderBar) setState(() => _headerUnderBar = under);
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.vertical) _scheduleCheck();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.underHeader) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: widget.style,
        child: SafeArea(bottom: false, child: widget.child),
      );
    }

    // A new tab, a reload: look again once it has been laid out.
    _scheduleCheck();
    final statusBar = MediaQuery.paddingOf(context).top;
    final overHeader = _headerUnderBar;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overHeader
          ? widget.style.copyWith(
              statusBarIconBrightness: Brightness.light,
              // iOS names the background, not the icons.
              statusBarBrightness: Brightness.dark,
            )
          : widget.style,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: _HeaderScopeProvider(
          scope: _scope,
          child: Stack(
            children: [
              widget.child,
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: statusBar,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: overHeader ? 0 : 1,
                    duration: const Duration(milliseconds: 160),
                    child: ColoredBox(color: AppColors.canvas),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Which header, if any, is the one to watch. One per tab.
class _HeaderScope {
  _TrackedHeaderState? header;
  VoidCallback? onChanged;
}

class _HeaderScopeProvider extends InheritedWidget {
  const _HeaderScopeProvider({required this.scope, required super.child});

  final _HeaderScope scope;

  @override
  bool updateShouldNotify(_HeaderScopeProvider oldWidget) =>
      scope != oldWidget.scope;
}

class _TrackedHeader extends StatefulWidget {
  const _TrackedHeader({required this.overlap, required this.child});

  final double overlap;
  final Widget child;

  @override
  State<_TrackedHeader> createState() => _TrackedHeaderState();
}

class _TrackedHeaderState extends State<_TrackedHeader> {
  _HeaderScope? _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = context
        .dependOnInheritedWidgetOfExactType<_HeaderScopeProvider>()
        ?.scope;
    if (scope != _scope) {
      _release();
      _scope = scope;
      scope?.header = this;
      scope?.onChanged?.call();
    }
  }

  void _release() {
    final scope = _scope;
    if (scope != null && scope.header == this) {
      scope.header = null;
      scope.onChanged?.call();
    }
  }

  // A list that scrolls this header away may take it out of the tree without
  // disposing it; a header that is out of the tree has no position to ask.
  @override
  void deactivate() {
    _release();
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    final scope = _scope;
    if (scope != null) {
      scope.header = this;
      scope.onChanged?.call();
    }
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
