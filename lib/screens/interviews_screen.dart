import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../utils/theme.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/interview_detail.dart';

class InterviewsScreen extends ConsumerStatefulWidget {
  const InterviewsScreen({super.key});

  @override
  ConsumerState<InterviewsScreen> createState() => _InterviewsScreenState();
}

class _InterviewsScreenState extends ConsumerState<InterviewsScreen>
    with SingleTickerProviderStateMixin {
  bool _calendarView = true;
  InterviewModel? _selected;
  late final AnimationController _panelCtrl;
  late final Animation<double> _panelAnim;

  @override
  void initState() {
    super.initState();
    _panelCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
    _panelAnim = CurvedAnimation(parent: _panelCtrl, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _panelCtrl.dispose();
    super.dispose();
  }

  void _selectInterview(InterviewModel? iv) {
    setState(() => _selected = iv);
    if (iv != null) {
      _panelCtrl.forward();
    } else {
      _panelCtrl.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final interviewsAsync = ref.watch(interviewsProvider);
    final isWide = MediaQuery.of(context).size.width > 1000;

    return AppShell(
      selectedIndex: 0,
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: interviewsAsync.when(
                    loading: () => const Center(
                      child: CircularProgressIndicator(color: AppColors.primary),
                    ),
                    error: (e, _) => Center(
                      child: Text('Error: $e',
                          style: GoogleFonts.inter(color: AppColors.error)),
                    ),
                    data: (interviews) => _calendarView
                        ? _CalendarView(
                            interviews: interviews,
                            onSelect: _selectInterview,
                            selected: _selected,
                          )
                        : _ListView(
                            interviews: interviews,
                            onSelect: _selectInterview,
                            selected: _selected,
                          ),
                  ),
                ),
              ],
            ),
          ),
          if (isWide && _selected != null)
            SizeTransition(
              sizeFactor: _panelAnim,
              axis: Axis.horizontal,
              child: SizedBox(
                width: 380,
                child: InterviewDetailPanel(
                  interview: _selected!,
                  onClose: () => _selectInterview(null),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'My Interviews',
                style: GoogleFonts.spaceGrotesk(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Manage and track your interview pipeline',
                style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13),
              ),
            ],
          ),
          const Spacer(),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ViewToggle(
                  icon: Icons.calendar_month_outlined,
                  label: 'Calendar',
                  active: _calendarView,
                  onTap: () => setState(() => _calendarView = true),
                ),
                _ViewToggle(
                  icon: Icons.view_list_outlined,
                  label: 'List',
                  active: !_calendarView,
                  onTap: () => setState(() => _calendarView = false),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton.icon(
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Schedule'),
            onPressed: () => context.go('/schedule'),
          ),
        ],
      ),
    );
  }
}

class _ViewToggle extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ViewToggle({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: active ? Colors.white : AppColors.textSecondary),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.inter(
                color: active ? Colors.white : AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Calendar View
// ─────────────────────────────────────────────
class _CalendarView extends ConsumerWidget {
  final List<InterviewModel> interviews;
  final ValueChanged<InterviewModel?> onSelect;
  final InterviewModel? selected;

  const _CalendarView({required this.interviews, required this.onSelect, this.selected});

  List<InterviewModel> _getForDay(DateTime day) {
    return interviews.where((i) => isSameDay(i.dateTime, day)).toList();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDay = ref.watch(selectedDayProvider);
    final dayInterviews = _getForDay(selectedDay);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              decoration: cardDecoration,
              child: TableCalendar<InterviewModel>(
                firstDay: DateTime.utc(2024, 1, 1),
                lastDay: DateTime.utc(2026, 12, 31),
                focusedDay: selectedDay,
                selectedDayPredicate: (d) => isSameDay(d, selectedDay),
                eventLoader: _getForDay,
                calendarStyle: CalendarStyle(
                  defaultTextStyle: GoogleFonts.inter(color: AppColors.textPrimary),
                  weekendTextStyle: GoogleFonts.inter(color: AppColors.textSecondary),
                  outsideDaysVisible: false,
                  todayDecoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.3),
                    shape: BoxShape.circle,
                  ),
                  selectedDecoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  markerDecoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                  cellMargin: const EdgeInsets.all(4),
                ),
                headerStyle: HeaderStyle(
                  formatButtonVisible: false,
                  titleCentered: true,
                  titleTextStyle: GoogleFonts.spaceGrotesk(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                  leftChevronIcon: const Icon(Icons.chevron_left, color: AppColors.textSecondary),
                  rightChevronIcon: const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                  headerPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
                daysOfWeekStyle: DaysOfWeekStyle(
                  weekdayStyle: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12),
                  weekendStyle: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12),
                ),
                onDaySelected: (selected, focused) {
                  ref.read(selectedDayProvider.notifier).state = selected;
                },
                calendarBuilders: CalendarBuilders(
                  markerBuilder: (ctx, day, events) {
                    if (events.isEmpty) return null;
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: events.take(3).map((e) => Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: (e as InterviewModel).status.color,
                          shape: BoxShape.circle,
                        ),
                      )).toList(),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 24, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('MMMM d').format(selectedDay),
                  style: GoogleFonts.spaceGrotesk(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${dayInterviews.length} interview${dayInterviews.length != 1 ? 's' : ''}',
                  style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 16),
                if (dayInterviews.isEmpty)
                  EmptyState(
                    icon: Icons.event_available_outlined,
                    title: 'No interviews',
                    subtitle: 'No interviews scheduled for this day',
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      itemCount: dayInterviews.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (ctx, idx) {
                        final iv = dayInterviews[idx];
                        return HoverCard(
                          selected: selected?.id == iv.id,
                          onTap: () => onSelect(selected?.id == iv.id ? null : iv),
                          child: _InterviewCardContent(iv: iv),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
// List View
// ─────────────────────────────────────────────
class _ListView extends StatelessWidget {
  final List<InterviewModel> interviews;
  final ValueChanged<InterviewModel?> onSelect;
  final InterviewModel? selected;

  const _ListView({required this.interviews, required this.onSelect, this.selected});

  @override
  Widget build(BuildContext context) {
    if (interviews.isEmpty) {
      return Center(
        child: EmptyState(
          icon: Icons.people_outline,
          title: 'No interviews yet',
          subtitle: 'Schedule your first interview to get started',
          action: ElevatedButton.icon(
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Schedule Interview'),
            onPressed: () => context.go('/schedule'),
          ),
        ),
      );
    }

    final sorted = [...interviews]..sort((a, b) => a.dateTime.compareTo(b.dateTime));

    return ListView.separated(
      padding: const EdgeInsets.all(24),
      itemCount: sorted.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (ctx, idx) {
        final iv = sorted[idx];
        return HoverCard(
          selected: selected?.id == iv.id,
          onTap: () => onSelect(selected?.id == iv.id ? null : iv),
          child: _InterviewCardContent(iv: iv, showDate: true),
        );
      },
    );
  }
}

class _InterviewCardContent extends StatelessWidget {
  final InterviewModel iv;
  final bool showDate;

  const _InterviewCardContent({required this.iv, this.showDate = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: iv.status.color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(
              iv.intervieweeName.isNotEmpty ? iv.intervieweeName[0] : iv.companyName[0],
              style: GoogleFonts.spaceGrotesk(
                color: iv.status.color,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      iv.intervieweeName.isNotEmpty ? iv.intervieweeName : iv.intervieweeEmail,
                      style: GoogleFonts.spaceGrotesk(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  StatusChip(label: iv.status.label, color: iv.status.color),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                iv.companyName,
                style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12),
              ),
              if (showDate)
                Text(
                  DateFormat('MMM d, yyyy – h:mm a').format(iv.dateTime),
                  style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
