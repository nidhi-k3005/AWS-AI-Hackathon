import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:file_picker/file_picker.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../utils/theme.dart';
import '../../widgets/common_widgets.dart';

class InterviewDetailPanel extends ConsumerStatefulWidget {
  final InterviewModel interview;
  final VoidCallback onClose;

  const InterviewDetailPanel({
    super.key,
    required this.interview,
    required this.onClose,
  });

  @override
  ConsumerState<InterviewDetailPanel> createState() => _InterviewDetailPanelState();
}

class _InterviewDetailPanelState extends ConsumerState<InterviewDetailPanel> {
  BriefModel? _brief;
  PacketModel? _packet;
  InsightsModel? _insights;
  bool _briefLoading = true;
  bool _packetLoading = true;
  bool _insightsReady = false;
  Timer? _briefTimer;
  Timer? _packetTimer;
  Timer? _insightsTimer;
  int _insightsAttempts = 0;
  bool _uploadingTranscript = false;

  @override
  void initState() {
    super.initState();
    _pollBrief();
    _pollPacket();
    if (widget.interview.status == InterviewStatus.completed) {
      _pollInsights();
    }
  }

  @override
  void dispose() {
    _briefTimer?.cancel();
    _packetTimer?.cancel();
    _insightsTimer?.cancel();
    super.dispose();
  }

  // Polls every 10 seconds indefinitely until brief arrives.
  void _pollBrief() {
    Future.microtask(() async {
      final api = ref.read(apiServiceProvider);
      final b = await api.getInterviewBrief(widget.interview.id);
      if (b != null) {
        if (mounted) setState(() { _brief = b; _briefLoading = false; });
      } else {
        if (mounted) setState(() => _briefLoading = false);
        _briefTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
          final api2 = ref.read(apiServiceProvider);
          final b2 = await api2.getInterviewBrief(widget.interview.id);
          if (b2 != null) {
            _briefTimer?.cancel();
            if (mounted) setState(() { _brief = b2; _briefLoading = false; });
          }
        });
      }
    });
  }

  // Polls every 10 seconds indefinitely until packet arrives.
  void _pollPacket() {
    Future.microtask(() async {
      final api = ref.read(apiServiceProvider);
      final p = await api.getInterviewPacket(widget.interview.id);
      if (p != null) {
        if (mounted) setState(() { _packet = p; _packetLoading = false; });
      } else {
        if (mounted) setState(() => _packetLoading = false);
        _packetTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
          final api2 = ref.read(apiServiceProvider);
          final p2 = await api2.getInterviewPacket(widget.interview.id);
          if (p2 != null) {
            _packetTimer?.cancel();
            if (mounted) setState(() { _packet = p2; _packetLoading = false; });
          }
        });
      }
    });
  }

  void _pollInsights() {
    Future.microtask(() async {
      final api = ref.read(apiServiceProvider);
      final ins = await api.getInsights(widget.interview.id);
      if (ins != null) {
        if (mounted) setState(() { _insights = ins; _insightsReady = true; });
      } else {
        _insightsTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
          if (_insightsAttempts >= 5) { _insightsTimer?.cancel(); return; }
          _insightsAttempts++;
          final api2 = ref.read(apiServiceProvider);
          final ins2 = await api2.getInsights(widget.interview.id);
          if (ins2 != null) {
            _insightsTimer?.cancel();
            if (mounted) setState(() { _insights = ins2; _insightsReady = true; });
          }
        });
      }
    });
  }

  Future<void> _sendEmail() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Send Pre-Interview Packet',
            style: GoogleFonts.spaceGrotesk(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
        content: Text(
          'Send the Pre-Interview Packet to ${widget.interview.intervieweeEmail}?',
          style: GoogleFonts.inter(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: GoogleFonts.inter(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(apiServiceProvider).sendEmail(widget.interview.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Email sent to ${widget.interview.intervieweeEmail}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to send email'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _uploadTranscript() async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _UploadTranscriptSheet(
        interviewId: widget.interview.id,
        onUploaded: () {
          Navigator.pop(ctx);
          setState(() => _uploadingTranscript = true);
          _pollInsights();
          ref.read(interviewsProvider.notifier).updateStatus(
            widget.interview.id, InterviewStatus.completed);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Transcript uploaded. Generating insights...')),
          );
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) setState(() => _uploadingTranscript = false);
          });
        },
      ),
    );
  }

  void _viewBrief() {
    if (_brief == null) return;
    showDialog(
      context: context,
      builder: (ctx) => _BriefDialog(brief: _brief!),
    );
  }

  void _viewPacket() {
    if (_packet == null) return;
    showDialog(
      context: context,
      builder: (ctx) => _PacketDialog(packet: _packet!),
    );
  }

  void _viewInsights() {
    if (_insights == null) return;
    showDialog(
      context: context,
      builder: (ctx) => _InsightsDialog(insights: _insights!),
    );
  }

  @override
  Widget build(BuildContext context) {
    final iv = widget.interview;
    final dateStr = DateFormat('MMM d, yyyy – h:mm a').format(iv.dateTime);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(left: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        iv.companyName,
                        style: GoogleFonts.spaceGrotesk(
                          color: AppColors.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      StatusChip(
                        label: iv.status.label,
                        color: iv.status.color,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.textSecondary, size: 20),
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InfoRow(icon: Icons.person_outline, label: 'Interviewee', value: iv.intervieweeName.isNotEmpty ? iv.intervieweeName : iv.intervieweeEmail),
                  InfoRow(icon: Icons.email_outlined, label: 'Email', value: iv.intervieweeEmail),
                  InfoRow(icon: Icons.calendar_today_outlined, label: 'Date', value: dateStr),
                  InfoRow(icon: Icons.business_outlined, label: 'Industry', value: iv.industry),
                  if (iv.meetingLink != null && iv.meetingLink!.isNotEmpty)
                    InfoRow(icon: Icons.videocam_outlined, label: 'Meeting', value: iv.meetingLink!),
                  if (iv.notes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const SectionLabel('NOTES'),
                    const SizedBox(height: 6),
                    Text(
                      iv.notes,
                      style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 24),
                  const SectionLabel('ACTIONS'),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      ActionButton(
                        label: 'View Interviewer Brief',
                        icon: Icons.description_outlined,
                        enabled: _brief != null,
                        loading: _briefLoading,
                        onTap: _viewBrief,
                      ),
                      ActionButton(
                        label: 'View Pre-Interview Packet',
                        icon: Icons.folder_outlined,
                        enabled: _packet != null,
                        loading: _packetLoading,
                        onTap: _viewPacket,
                      ),
                      ActionButton(
                        label: 'Send Email to Interviewee',
                        icon: Icons.send_outlined,
                        enabled: true,
                        color: AppColors.info,
                        onTap: _sendEmail,
                      ),
                      ActionButton(
                        label: 'Upload Transcript',
                        icon: Icons.upload_file_outlined,
                        enabled: true,
                        loading: _uploadingTranscript,
                        color: AppColors.warning,
                        onTap: _uploadTranscript,
                      ),
                      ActionButton(
                        label: 'View Insights',
                        icon: Icons.insights_outlined,
                        enabled: _insightsReady && _insights != null,
                        onTap: _viewInsights,
                      ),
                    ],
                  ),
                  if (iv.attachments.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const SectionLabel('ATTACHMENTS'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: iv.attachments
                          .map((a) => Chip(
                                label: Text(a),
                                avatar: const Icon(Icons.attach_file, size: 14),
                              ))
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Upload Transcript Bottom Sheet
// ─────────────────────────────────────────────
class _UploadTranscriptSheet extends ConsumerStatefulWidget {
  final String interviewId;
  final VoidCallback onUploaded;

  const _UploadTranscriptSheet({required this.interviewId, required this.onUploaded});

  @override
  ConsumerState<_UploadTranscriptSheet> createState() => _UploadTranscriptSheetState();
}

class _UploadTranscriptSheetState extends ConsumerState<_UploadTranscriptSheet> {
  final _textCtrl = TextEditingController();
  String? _fileName;
  dynamic _pickedFile;
  bool _uploading = false;
  double _progress = 0;

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'pdf', 'docx', 'vtt'],
    );
    if (result != null && result.files.isNotEmpty) {
      setState(() {
        _fileName = result.files.first.name;
        _pickedFile = result.files.first.bytes;
      });
    }
  }

  Future<void> _upload() async {
    if (_fileName == null && _textCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please pick a file or paste transcript text')),
      );
      return;
    }
    setState(() { _uploading = true; _progress = 0; });
    // Simulate progress
    for (int i = 0; i <= 10; i++) {
      await Future.delayed(const Duration(milliseconds: 150));
      if (mounted) setState(() => _progress = i / 10);
    }
    try {
      await ref.read(apiServiceProvider).uploadTranscript(
        widget.interviewId,
        _pickedFile,
        _textCtrl.text.trim().isEmpty ? null : _textCtrl.text.trim(),
      );
      widget.onUploaded();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e'), backgroundColor: AppColors.error),
        );
        setState(() => _uploading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Upload Transcript',
            style: GoogleFonts.spaceGrotesk(
              color: AppColors.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Upload a file or paste transcript text below',
            style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            icon: const Icon(Icons.upload_file, size: 16),
            label: Text(_fileName ?? 'Pick File (.txt, .pdf, .docx, .vtt)'),
            onPressed: _uploading ? null : _pickFile,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.border),
            ),
          ),
          if (_fileName != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.success.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.success.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline, color: AppColors.success, size: 14),
                  const SizedBox(width: 8),
                  Text(_fileName!, style: GoogleFonts.inter(color: AppColors.success, fontSize: 12)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text('Or paste transcript:', style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12)),
          const SizedBox(height: 8),
          TextField(
            controller: _textCtrl,
            maxLines: 5,
            enabled: !_uploading,
            style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Paste transcript text here...',
              alignLabelWithHint: true,
            ),
          ),
          if (_uploading) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: _progress,
              backgroundColor: AppColors.border,
              valueColor: const AlwaysStoppedAnimation(AppColors.primary),
            ),
            const SizedBox(height: 8),
            Text(
              'Uploading... ${(_progress * 100).toInt()}%',
              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              TextButton(
                onPressed: _uploading ? null : () => Navigator.pop(context),
                child: Text('Cancel', style: GoogleFonts.inter(color: AppColors.textSecondary)),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                icon: _uploading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.upload, size: 16),
                label: Text(_uploading ? 'Uploading...' : 'Upload'),
                onPressed: _uploading ? null : _upload,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Brief Dialog
// ─────────────────────────────────────────────
class _BriefDialog extends StatelessWidget {
  final BriefModel brief;
  const _BriefDialog({required this.brief});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 700),
        child: Column(
          children: [
            _DialogHeader(title: 'Interviewer Brief', icon: Icons.description_outlined),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Section(title: 'Company Overview', content: brief.companyOverview),
                    _Section(title: 'Market Context', content: brief.marketContext),
                    _SectionList(title: 'Key Questions', items: brief.questions, numbered: true),
                    _Section(title: 'Suggested Conversation Flow', content: brief.conversationFlow),
                    _SectionList(title: 'Knowledge Gaps', items: brief.knowledgeGaps,
                        color: AppColors.warning),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Packet Dialog
// ─────────────────────────────────────────────
class _PacketDialog extends StatelessWidget {
  final PacketModel packet;
  const _PacketDialog({required this.packet});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 700),
        child: Column(
          children: [
            _DialogHeader(title: 'Pre-Interview Packet', icon: Icons.folder_outlined),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Section(title: 'What We Know About Your Organization', content: packet.organizationSummary),
                    _SectionList(title: 'Foundational Questions', items: packet.foundationalQuestions, numbered: true),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.warning.withOpacity(0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Icon(Icons.lightbulb_outline, color: AppColors.warning, size: 16),
                            const SizedBox(width: 8),
                            Text('AI Discoveries & Notes to Verify',
                                style: GoogleFonts.spaceGrotesk(
                                  color: AppColors.warning, fontSize: 14, fontWeight: FontWeight.w600)),
                          ]),
                          const SizedBox(height: 10),
                          Text(packet.aiDiscoveries,
                              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13, height: 1.6)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Insights Dialog
// ─────────────────────────────────────────────
class _InsightsDialog extends StatelessWidget {
  final InsightsModel insights;
  const _InsightsDialog({required this.insights});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 700),
        child: Column(
          children: [
            _DialogHeader(title: 'Interview Insights', icon: Icons.insights_outlined),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sentiment
                    const SectionLabel('SENTIMENT ANALYSIS'),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: insights.sentimentScore,
                            minHeight: 10,
                            backgroundColor: AppColors.border,
                            valueColor: AlwaysStoppedAnimation(
                              insights.sentimentScore > 0.6
                                  ? AppColors.success
                                  : insights.sentimentScore > 0.4
                                      ? AppColors.warning
                                      : AppColors.error,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${(insights.sentimentScore * 100).toInt()}%',
                        style: GoogleFonts.spaceGrotesk(
                          color: AppColors.textPrimary, fontWeight: FontWeight.w700),
                      ),
                    ]),
                    const SizedBox(height: 20),
                    // Key Themes
                    const SectionLabel('KEY THEMES'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: insights.keyThemes.map((t) => Chip(
                        label: Text(t),
                        backgroundColor: AppColors.primary.withOpacity(0.12),
                        side: BorderSide(color: AppColors.primary.withOpacity(0.3)),
                        labelStyle: GoogleFonts.inter(color: AppColors.primary, fontSize: 12),
                      )).toList(),
                    ),
                    const SizedBox(height: 20),
                    _SectionList(title: 'Business Opportunities', items: insights.opportunities,
                        color: AppColors.success),
                    _SectionList(title: 'Challenges Mentioned', items: insights.challenges,
                        color: AppColors.error),
                    // Notable quotes
                    const SectionLabel('NOTABLE QUOTES'),
                    const SizedBox(height: 8),
                    ...insights.notableQuotes.map((q) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceAlt,
                        borderRadius: BorderRadius.circular(8),
                        border: const Border(left: BorderSide(color: AppColors.primary, width: 3)),
                      ),
                      child: Text(q, style: GoogleFonts.inter(
                        color: AppColors.textPrimary, fontSize: 13, fontStyle: FontStyle.italic)),
                    )).toList(),
                    const SizedBox(height: 8),
                    _SectionList(title: 'Recommended Follow-up Actions', items: insights.followUpActions),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Shared Dialog Components
// ─────────────────────────────────────────────
class _DialogHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const _DialogHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: GoogleFonts.spaceGrotesk(
                color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, color: AppColors.textSecondary, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String content;

  const _Section({required this.title, required this.content});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(title.toUpperCase()),
        const SizedBox(height: 8),
        Text(content, style: GoogleFonts.inter(
            color: AppColors.textSecondary, fontSize: 13, height: 1.7)),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _SectionList extends StatelessWidget {
  final String title;
  final List<String> items;
  final bool numbered;
  final Color? color;

  const _SectionList({
    required this.title,
    required this.items,
    this.numbered = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(title.toUpperCase()),
        const SizedBox(height: 8),
        ...items.asMap().entries.map((e) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: c.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: numbered
                      ? Text('${e.key + 1}',
                          style: GoogleFonts.spaceGrotesk(color: c, fontSize: 10, fontWeight: FontWeight.w700))
                      : Container(width: 5, height: 5,
                          decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(e.value,
                    style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13, height: 1.5)),
              ),
            ],
          ),
        )).toList(),
        const SizedBox(height: 12),
      ],
    );
  }
}
