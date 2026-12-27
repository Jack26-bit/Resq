import 'package:flutter/material.dart';
import '../theme/colors.dart';

// ─── News Ticker ────────────────────────────────────────────────────────────
class NewsTicker extends StatefulWidget {
  final String text;
  final Color bg;
  final Color fg;
  const NewsTicker({
    super.key,
    required this.text,
    this.bg = C.surfaceLowest,
    this.fg = C.outline,
  });
  @override
  State<NewsTicker> createState() => _NewsTickerState();
}

class _NewsTickerState extends State<NewsTicker> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 25))..repeat();
    _anim = Tween<double>(begin: 1.0, end: -1.5).animate(CurvedAnimation(parent: _ctrl, curve: Curves.linear));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26,
      color: widget.bg,
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _anim,
          builder: (_, child) => FractionalTranslation(
            translation: Offset(_anim.value, 0),
            child: child,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              widget.text,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.0,
                color: widget.fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Top App Bar ─────────────────────────────────────────────────────────────
class ResQAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showBack;
  final List<Widget>? actions;
  final VoidCallback? onMenu;
  final double height;

  const ResQAppBar({
    super.key,
    required this.title,
    this.showBack = false,
    this.actions,
    this.onMenu,
    this.height = 64,
  });

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              C.surfaceLowest.withValues(alpha: 0.96),
              C.surfaceLowest.withValues(alpha: 0.88),
            ],
          ),
          border: Border(bottom: BorderSide(color: C.outlineVar.withValues(alpha: 0.6))),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 36,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  InkResponse(
                    onTap: showBack ? () => Navigator.of(context).pop() : onMenu,
                    radius: 22,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Icon(
                        showBack ? Icons.arrow_back : Icons.menu,
                        color: C.onSurface,
                        size: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title.toUpperCase(),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: C.onSurface,
                          ),
                    ),
                  ),
                  if (actions != null) ...actions!,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Bottom Nav Bar ───────────────────────────────────────────────────────────
class ResQBottomNav extends StatelessWidget {
  final int activeIndex;
  final ValueChanged<int> onTap;

  const ResQBottomNav({
    super.key,
    required this.activeIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: activeIndex,
      onDestinationSelected: onTap,
      backgroundColor: C.surfaceLowest,
      indicatorColor: C.primaryContainer,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          selectedIcon: Icon(Icons.dashboard),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.sos_outlined),
          selectedIcon: Icon(Icons.sos, color: C.error),
          label: 'SOS',
        ),
        NavigationDestination(
          icon: Icon(Icons.chat_bubble_outline),
          selectedIcon: Icon(Icons.chat_bubble),
          label: 'Mesh',
        ),
        NavigationDestination(
          icon: Icon(Icons.smart_toy_outlined),
          selectedIcon: Icon(Icons.smart_toy),
          label: 'AI',
        ),
      ],
    );
  }
}

class ResqShellHeader extends StatelessWidget {
  const ResqShellHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: C.surfaceLowest,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Open menu',
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.shield_outlined, color: C.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text('ResQ', style: Theme.of(context).textTheme.titleLarge),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Pulse dot ────────────────────────────────────────────────────────────────
class PulseDot extends StatefulWidget {
  final Color color;
  final double size;
  const PulseDot({super.key, this.color = Colors.white, this.size = 8});

  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  }
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color.withValues(alpha: 0.4 + _ctrl.value * 0.6),
        ),
      ),
    );
  }
}

// ─── Section label ────────────────────────────────────────────────────────────
class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              letterSpacing: 3,
              color: C.onSurfaceVar,
            ),
      );
}
