import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../providers/providers.dart';
import '../../utils/theme.dart';
import '../../widgets/common_widgets.dart';

class AppShell extends ConsumerWidget {
  final Widget child;
  final int selectedIndex;

  const AppShell({
    super.key,
    required this.child,
    this.selectedIndex = 0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider);
    final collapsed = ref.watch(sidebarCollapsedProvider);
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          _TopBar(user: user, collapsed: collapsed, isMobile: isMobile),
          Expanded(
            child: Row(
              children: [
                if (!isMobile)
                  _Sidebar(collapsed: collapsed, selectedIndex: selectedIndex),
                Expanded(child: child),
              ],
            ),
          ),
          if (isMobile)
            _BottomNav(selectedIndex: selectedIndex),
        ],
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  final dynamic user;
  final bool collapsed;
  final bool isMobile;

  const _TopBar({required this.user, required this.collapsed, required this.isMobile});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          if (!isMobile)
            IconButton(
              icon: Icon(
                collapsed ? Icons.menu : Icons.menu_open,
                color: AppColors.textSecondary,
                size: 20,
              ),
              onPressed: () => ref.read(sidebarCollapsedProvider.notifier).state = !collapsed,
            ),
          if (!isMobile) const SizedBox(width: 8),
          const AggieBriefLogo(),
          const Spacer(),
          if (user != null) ...[
            Text(
              user.email,
              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(width: 12),
            CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primary,
              child: Text(
                user.email[0].toUpperCase(),
                style: GoogleFonts.spaceGrotesk(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  final String route;

  const _NavItem(this.icon, this.label, this.route);
}

final _navItems = [
  _NavItem(Icons.calendar_today_outlined, 'My Interviews', '/interviews'),
  _NavItem(Icons.add_circle_outline, 'Schedule Interview', '/schedule'),
  _NavItem(Icons.insights_outlined, 'Insights', '/insights'),
];

class _Sidebar extends ConsumerWidget {
  final bool collapsed;
  final int selectedIndex;

  const _Sidebar({required this.collapsed, required this.selectedIndex});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      width: collapsed ? 64 : 220,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 16),
          ..._navItems.asMap().entries.map((e) {
            final idx = e.key;
            final item = e.value;
            return _SidebarItem(
              icon: item.icon,
              label: item.label,
              selected: selectedIndex == idx,
              collapsed: collapsed,
              onTap: () => context.go(item.route),
            );
          }).toList(),
          const Spacer(),
          _SidebarItem(
            icon: Icons.logout,
            label: 'Logout',
            selected: false,
            collapsed: collapsed,
            onTap: () async {
              await ref.read(authProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
            color: AppColors.error,
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;
  final Color? color;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.collapsed,
    required this.onTap,
    this.color,
  });

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.color ?? (widget.selected ? AppColors.primary : AppColors.textSecondary);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          padding: EdgeInsets.symmetric(
            horizontal: widget.collapsed ? 0 : 12,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: widget.selected
                ? AppColors.primary.withOpacity(0.15)
                : _hovering
                    ? AppColors.surfaceAlt
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: widget.selected
                  ? AppColors.primary.withOpacity(0.4)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisAlignment:
                widget.collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Icon(widget.icon, size: 18, color: c),
              if (!widget.collapsed) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.label,
                    style: GoogleFonts.inter(
                      color: c,
                      fontSize: 13,
                      fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  final int selectedIndex;

  const _BottomNav({required this.selectedIndex});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: _navItems.asMap().entries.map((e) {
          final idx = e.key;
          final item = e.value;
          final selected = selectedIndex == idx;
          return Expanded(
            child: InkWell(
              onTap: () => context.go(item.route),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.icon,
                      size: 20,
                      color: selected ? AppColors.primary : AppColors.textSecondary,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.label,
                      style: GoogleFonts.inter(
                        color: selected ? AppColors.primary : AppColors.textSecondary,
                        fontSize: 10,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
