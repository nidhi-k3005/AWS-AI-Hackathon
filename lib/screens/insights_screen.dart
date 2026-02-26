import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../utils/theme.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/common_widgets.dart';

class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(summaryProvider);
    final interviewsAsync = ref.watch(interviewsProvider);

    return AppShell(
      selectedIndex: 2,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Insights Overview',
                      style: GoogleFonts.spaceGrotesk(
                        color: AppColors.textPrimary,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Aggregate intelligence across all interviews',
                      style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 14),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 28),
            // Summary Cards
            summaryAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
              error: (e, _) => Text('Error loading summary',
                  style: GoogleFonts.inter(color: AppColors.error)),
              data: (summary) => _SummaryGrid(summary: summary),
            ),
            const SizedBox(height: 28),
            // Interviews List
            Text(
              'Recent Interviews',
              style: GoogleFonts.spaceGrotesk(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            interviewsAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
              error: (e, _) => Text('Error loading interviews',
                  style: GoogleFonts.inter(color: AppColors.error)),
              data: (interviews) {
                if (interviews.isEmpty) {
                  return EmptyState(
                    icon: Icons.insights_outlined,
                    title: 'No data yet',
                    subtitle: 'Complete interviews to see insights here',
                  );
                }
                final sorted = [...interviews]
                  ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
                return Column(
                  children: sorted
                      .map((iv) => _InterviewInsightRow(interview: iv))
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  final InsightsSummaryModel summary;

  const _SummaryGrid({required this.summary});

  @override
  Widget build(BuildContext context) {
    final cards = [
      _StatData(
        icon: Icons.people_outline,
        label: 'Total Interviews',
        value: summary.totalInterviews.toString(),
        color: AppColors.primary,
      ),
      _StatData(
        icon: Icons.description_outlined,
        label: 'Briefs Generated',
        value: summary.briefsGenerated.toString(),
        color: AppColors.info,
      ),
      _StatData(
        icon: Icons.transcribe_outlined,
        label: 'Transcripts Analyzed',
        value: summary.transcriptsAnalyzed.toString(),
        color: AppColors.success,
      ),
      _StatData(
        icon: Icons.timer_outlined,
        label: 'Avg Time Saved',
        value: '${summary.avgPrepTimeSaved.toStringAsFixed(1)} hrs',
        color: AppColors.warning,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 700
            ? 4
            : constraints.maxWidth > 500
                ? 2
                : 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.6,
          ),
          itemCount: cards.length,
          itemBuilder: (_, idx) => _StatCard(data: cards[idx]),
        );
      },
    );
  }
}

class _StatData {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatData({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });
}

class _StatCard extends StatelessWidget {
  final _StatData data;

  const _StatCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: data.color.withOpacity(0.25)),
        boxShadow: [
          BoxShadow(
            color: data.color.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: data.color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(data.icon, size: 18, color: data.color),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.value,
                style: GoogleFonts.spaceGrotesk(
                  color: AppColors.textPrimary,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                data.label,
                style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InterviewInsightRow extends ConsumerWidget {
  final InterviewModel interview;

  const _InterviewInsightRow({required this.interview});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final iv = interview;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iv.status.color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                iv.companyName[0],
                style: GoogleFonts.spaceGrotesk(
                  color: iv.status.color, fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(iv.companyName,
                    style: GoogleFonts.spaceGrotesk(
                        color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
                Text(
                  iv.intervieweeEmail,
                  style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusChip(label: iv.status.label, color: iv.status.color),
              const SizedBox(height: 4),
              Text(
                DateFormat('MMM d, yyyy').format(iv.dateTime),
                style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(width: 8),
          _InsightStatusBadge(status: iv.status),
        ],
      ),
    );
  }
}

class _InsightStatusBadge extends StatelessWidget {
  final InterviewStatus status;

  const _InsightStatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final hasInsights = status == InterviewStatus.completed;
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: hasInsights
            ? AppColors.success.withOpacity(0.12)
            : AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: hasInsights ? AppColors.success.withOpacity(0.3) : AppColors.border,
        ),
      ),
      child: Icon(
        hasInsights ? Icons.insights : Icons.insights_outlined,
        size: 14,
        color: hasInsights ? AppColors.success : AppColors.textSecondary,
      ),
    );
  }
}
