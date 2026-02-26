import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:file_picker/file_picker.dart';
import 'package:uuid/uuid.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../utils/theme.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/common_widgets.dart';

const _industries = [
  'Technology',
  'Finance',
  'Energy',
  'Healthcare',
  'Manufacturing',
  'Retail',
  'Agriculture',
  'Education',
  'Government',
  'Other',
];

class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key});

  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<ScheduleScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _interviewerCtrl;
  final _intervieweeNameCtrl = TextEditingController();
  final _intervieweeEmailCtrl = TextEditingController();
  final _linkedinCtrl = TextEditingController();
  final _meetingCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  String _selectedIndustry = _industries[0];
  List<String> _attachmentNames = [];
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider);
    _interviewerCtrl = TextEditingController(
      text: user?.name ?? '',
    );
  }

  @override
  void dispose() {
    _interviewerCtrl.dispose();
    _intervieweeNameCtrl.dispose();
    _intervieweeEmailCtrl.dispose();
    _linkedinCtrl.dispose();
    _meetingCtrl.dispose();
    _companyCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppColors.primary,
            surface: AppColors.surface,
          ),
        ),
        child: child!,
      ),
    );
    if (d != null) setState(() => _selectedDate = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: _selectedTime ?? const TimeOfDay(hour: 9, minute: 0),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppColors.primary,
            surface: AppColors.surface,
          ),
        ),
        child: child!,
      ),
    );
    if (t != null) setState(() => _selectedTime = t);
  }

  Future<void> _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: ['pdf', 'docx', 'png', 'jpg', 'jpeg'],
    );
    if (result != null) {
      setState(() {
        _attachmentNames = [
          ..._attachmentNames,
          ...result.files.map((f) => f.name),
        ];
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDate == null || _selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select date and time')),
      );
      return;
    }

    final dateTime = DateTime(
      _selectedDate!.year,
      _selectedDate!.month,
      _selectedDate!.day,
      _selectedTime!.hour,
      _selectedTime!.minute,
    );

    final interview = InterviewModel(
      id: const Uuid().v4(),
      interviewerName: _interviewerCtrl.text.trim(),
      intervieweeName: _intervieweeNameCtrl.text.trim(),
      intervieweeEmail: _intervieweeEmailCtrl.text.trim(),
      dateTime: dateTime,
      linkedinUrl: _linkedinCtrl.text.trim().isEmpty ? null : _linkedinCtrl.text.trim(),
      meetingLink: _meetingCtrl.text.trim().isEmpty ? null : _meetingCtrl.text.trim(),
      companyName: _companyCtrl.text.trim(),
      industry: _selectedIndustry,
      notes: _notesCtrl.text.trim(),
      attachments: _attachmentNames,
    );

    // Show loading dialog
    final done = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const LoadingStepsDialog(steps: [
        'Scheduling interview...',
        'Gathering public data...',
        'Generating Interviewer Brief...',
        'Creating Pre-Interview Packet...',
      ]),
    );

    if (done != true) return;

    try {
      await ref.read(interviewsProvider.notifier).create(interview);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(children: [
              Icon(Icons.check_circle, color: AppColors.success, size: 16),
              SizedBox(width: 8),
              Text('Interview scheduled successfully!'),
            ]),
          ),
        );
        context.go('/interviews');
      }
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: Text('Error', style: GoogleFonts.spaceGrotesk(color: AppColors.error)),
            content: Text('Failed to schedule interview: $e',
                style: GoogleFonts.inter(color: AppColors.textSecondary)),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      selectedIndex: 1,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Schedule Interview',
                  style: GoogleFonts.spaceGrotesk(
                    color: AppColors.textPrimary,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Fill in the details to schedule an interview and generate AI-powered briefs',
                  style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 14),
                ),
                const SizedBox(height: 28),
                Container(
                  decoration: cardDecoration,
                  padding: const EdgeInsets.all(28),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _FormSection(
                          title: 'Interviewer Details',
                          child: TextFormField(
                            controller: _interviewerCtrl,
                            style: GoogleFonts.inter(color: AppColors.textPrimary),
                            decoration: const InputDecoration(
                              labelText: 'Interviewer Name',
                              prefixIcon: Icon(Icons.person_outline, size: 18),
                            ),
                            validator: (v) =>
                                v == null || v.isEmpty ? 'Required' : null,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _FormSection(
                          title: 'Schedule',
                          child: GestureDetector(
                            onTap: () async {
                              await _pickDate();
                              if (_selectedDate != null) await _pickTime();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceAlt,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.calendar_today_outlined,
                                      size: 18, color: AppColors.textSecondary),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      _selectedDate != null && _selectedTime != null
                                          ? DateFormat('MMMM d, yyyy').format(_selectedDate!) +
                                              ' at ' +
                                              _selectedTime!.format(context)
                                          : 'Select Date & Time',
                                      style: GoogleFonts.inter(
                                        color: _selectedDate != null
                                            ? AppColors.textPrimary
                                            : AppColors.textSecondary,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  const Icon(Icons.arrow_drop_down,
                                      color: AppColors.textSecondary),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        _FormSection(
                          title: 'Interviewee',
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _intervieweeNameCtrl,
                                style: GoogleFonts.inter(color: AppColors.textPrimary),
                                decoration: const InputDecoration(
                                  labelText: 'Interviewee Name',
                                  prefixIcon: Icon(Icons.person_outline, size: 18),
                                ),
                                validator: (v) =>
                                    v == null || v.isEmpty ? 'Required' : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _intervieweeEmailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                style: GoogleFonts.inter(color: AppColors.textPrimary),
                                decoration: const InputDecoration(
                                  labelText: 'Interviewee Email',
                                  prefixIcon: Icon(Icons.email_outlined, size: 18),
                                ),
                                validator: (v) {
                                  if (v == null || v.isEmpty) return 'Required';
                                  if (!v.contains('@')) return 'Enter a valid email';
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _linkedinCtrl,
                                style: GoogleFonts.inter(color: AppColors.textPrimary),
                                decoration: const InputDecoration(
                                  labelText: 'LinkedIn Profile URL (Optional)',
                                  prefixIcon: Icon(Icons.link, size: 18),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        _FormSection(
                          title: 'Company Information',
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _companyCtrl,
                                style: GoogleFonts.inter(color: AppColors.textPrimary),
                                decoration: const InputDecoration(
                                  labelText: 'Company / Organization Name',
                                  prefixIcon: Icon(Icons.business_outlined, size: 18),
                                ),
                                validator: (v) =>
                                    v == null || v.isEmpty ? 'Required' : null,
                              ),
                              const SizedBox(height: 12),
                              DropdownButtonFormField<String>(
                                value: _selectedIndustry,
                                dropdownColor: AppColors.surface,
                                style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 14),
                                decoration: const InputDecoration(
                                  labelText: 'Industry / Sector',
                                  prefixIcon: Icon(Icons.category_outlined, size: 18),
                                ),
                                items: _industries
                                    .map((i) => DropdownMenuItem(value: i, child: Text(i)))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) setState(() => _selectedIndustry = v);
                                },
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _meetingCtrl,
                                style: GoogleFonts.inter(color: AppColors.textPrimary),
                                decoration: const InputDecoration(
                                  labelText: 'Zoom / Teams Meeting Link (Optional)',
                                  prefixIcon: Icon(Icons.videocam_outlined, size: 18),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        _FormSection(
                          title: 'Additional Notes',
                          child: TextFormField(
                            controller: _notesCtrl,
                            maxLines: 4,
                            style: GoogleFonts.inter(color: AppColors.textPrimary),
                            decoration: const InputDecoration(
                              labelText: 'Notes',
                              alignLabelWithHint: true,
                              prefixIcon: Padding(
                                padding: EdgeInsets.only(bottom: 60),
                                child: Icon(Icons.notes, size: 18),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        _FormSection(
                          title: 'Attachments',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              OutlinedButton.icon(
                                icon: const Icon(Icons.attach_file, size: 16),
                                label: const Text('Attach Files'),
                                onPressed: _pickFiles,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.textPrimary,
                                  side: const BorderSide(color: AppColors.border),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Accepts PDF, DOCX, images',
                                style: GoogleFonts.inter(
                                    color: AppColors.textSecondary, fontSize: 11),
                              ),
                              if (_attachmentNames.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: _attachmentNames
                                      .map((name) => Chip(
                                            label: Text(name),
                                            deleteIcon: const Icon(Icons.close, size: 14),
                                            onDeleted: () => setState(
                                                () => _attachmentNames.remove(name)),
                                          ))
                                      .toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton.icon(
                            icon: _submitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.rocket_launch, size: 18),
                            label: Text(
                              _submitting ? 'Scheduling...' : 'Schedule & Generate Brief',
                              style: GoogleFonts.spaceGrotesk(
                                  fontSize: 15, fontWeight: FontWeight.w600),
                            ),
                            onPressed: _submitting ? null : _submit,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FormSection extends StatelessWidget {
  final String title;
  final Widget child;

  const _FormSection({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(title.toUpperCase()),
        const SizedBox(height: 10),
        child,
      ],
    );
  }
}
