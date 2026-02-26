import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/models.dart';

// Toggle between mock and real API
const bool useMockApi = false;
const String baseUrl = 'https://2f8i344kpj.execute-api.us-west-2.amazonaws.com/development';

// ─────────────────────────────────────────────
// Abstract ApiService
// ─────────────────────────────────────────────
abstract class ApiService {
  Future<UserModel> login(String email, String password);
  Future<InterviewModel> createInterview(InterviewModel data);
  Future<List<InterviewModel>> getInterviews();
  Future<BriefModel?> getInterviewBrief(String id);
  Future<PacketModel?> getInterviewPacket(String id);
  Future<void> sendEmail(String id);
  Future<void> uploadTranscript(String id, dynamic file, String? text);
  Future<InsightsModel?> getInsights(String id);
  Future<InsightsSummaryModel> getInsightsSummary();
}

// ─────────────────────────────────────────────
// Real ApiService (Dio)
// ─────────────────────────────────────────────
class RealApiService implements ApiService {
  late final Dio _dio;

  RealApiService() {
    _dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ));

    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString('token');
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
    ));
  }

  // Unwraps the Lambda response envelope when API Gateway proxy integration
  // is not enabled. Returns the actual payload (Map or List).
  dynamic _unwrap(dynamic data) {
    if (data is Map && data['body'] != null) {
      final body = data['body'];
      return body is String ? json.decode(body) : body;
    }
    return data;
  }

  @override
  Future<UserModel> login(String email, String password) async {
    // Auth not implemented yet — bypass network call and return a local user
    return UserModel(
      id: 'local-user',
      name: email.split('@')[0].replaceAll('.', ' ').toUpperCase(),
      email: email,
      token: 'no-auth',
    );
  }

  @override
  Future<InterviewModel> createInterview(InterviewModel data) async {
    final res = await _dio.post('/interviews', data: data.toJson());
    return InterviewModel.fromJson(_unwrap(res.data) as Map<String, dynamic>);
  }

  @override
  Future<List<InterviewModel>> getInterviews() async {
    final res = await _dio.get('/interviews');
    return (_unwrap(res.data) as List<dynamic>)
        .map((e) => InterviewModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<BriefModel?> getInterviewBrief(String id) async {
    final res = await _dio.get('/interviews/$id/brief');
    final data = _unwrap(res.data);
    if (data == null) return null;
    return BriefModel.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PacketModel?> getInterviewPacket(String id) async {
    final res = await _dio.get('/interviews/$id/packet');
    final data = _unwrap(res.data);
    if (data == null) return null;
    return PacketModel.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<void> sendEmail(String id) async {
    await _dio.post('/interviews/$id/send-email');
  }

  @override
  Future<void> uploadTranscript(String id, dynamic file, String? text) async {
    await _dio.post('/interviews/$id/transcript', data: {'text': text});
  }

  @override
  Future<InsightsModel?> getInsights(String id) async {
    final res = await _dio.get('/interviews/$id/insights');
    final data = _unwrap(res.data);
    if (data == null) return null;
    return InsightsModel.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<InsightsSummaryModel> getInsightsSummary() async {
    final res = await _dio.get('/insights/summary');
    return InsightsSummaryModel.fromJson(_unwrap(res.data) as Map<String, dynamic>);
  }
}

// ─────────────────────────────────────────────
// Mock ApiService
// ─────────────────────────────────────────────
class MockApiService implements ApiService {
  static final _mockInterviews = <InterviewModel>[
    InterviewModel(
      id: 'iv-001',
      interviewerName: 'Dr. Sarah Mitchell',
      intervieweeName: 'Juan Rodriguez',
      intervieweeEmail: 'j.rodriguez@dell.com',
      dateTime: DateTime.now().add(const Duration(days: 2, hours: 10)),
      linkedinUrl: 'https://linkedin.com/in/jrodriguez',
      meetingLink: 'https://zoom.us/j/123456789',
      companyName: 'Dell Technologies',
      industry: 'Technology',
      notes: 'Focus on cloud infrastructure initiatives and AI/ML roadmap.',
      status: InterviewStatus.briefReady,
      attachments: ['dell_annual_report_2024.pdf'],
    ),
    InterviewModel(
      id: 'iv-002',
      interviewerName: 'Dr. Sarah Mitchell',
      intervieweeName: 'Michelle Chen',
      intervieweeEmail: 'm.chen@chevron.com',
      dateTime: DateTime.now().add(const Duration(days: 5, hours: 14)),
      meetingLink: 'https://teams.microsoft.com/meet/abc123',
      companyName: 'Chevron Corporation',
      industry: 'Energy',
      notes: 'Energy transition strategy discussion.',
      status: InterviewStatus.pending,
    ),
    InterviewModel(
      id: 'iv-003',
      interviewerName: 'Dr. Sarah Mitchell',
      intervieweeName: 'Alex Thompson',
      intervieweeEmail: 'a.thompson@heb.com',
      dateTime: DateTime.now().subtract(const Duration(days: 3)),
      companyName: 'H-E-B Grocery',
      industry: 'Retail',
      notes: 'Supply chain innovation and Texas market strategy.',
      status: InterviewStatus.completed,
    ),
  ];

  static final _mockBrief = BriefModel(
    companyOverview:
        'Dell Technologies is a multinational technology company headquartered in Round Rock, Texas. '
        'Founded in 1984 by Michael Dell, it has grown to become one of the largest tech corporations globally '
        'with revenues exceeding \$102 billion. Dell operates across three segments: ISG (Infrastructure Solutions Group), '
        'CSG (Client Solutions Group), and VMware.',
    marketContext:
        'The enterprise technology market is undergoing rapid transformation driven by hybrid cloud adoption, '
        'AI/ML workloads, and edge computing. Dell holds ~18% of the global server market share. '
        'Key competitors include HPE, Lenovo, and cloud-native players like AWS and Azure. '
        'The PC market has seen post-pandemic normalization with enterprise refresh cycles expected in 2025–2026.',
    questions: [
      'How is Dell Technology\'s AI-optimized infrastructure portfolio (PowerEdge XE9680) positioned against hyperscaler competition?',
      'What is the current adoption rate of APEX as-a-service offerings among enterprise customers?',
      'How is Dell managing the transition from traditional hardware sales to subscription-based models?',
      'What role does Dell play in Texas A&M\'s research computing infrastructure?',
      'How is the company addressing supply chain vulnerabilities identified post-2021?',
      'What partnerships exist between Dell and major cloud providers (AWS, Azure, GCP)?',
      'How does Dell\'s sustainability roadmap align with corporate customer ESG requirements?',
      'What is the competitive differentiation of Dell\'s Professional Services vs. Accenture/IBM?',
    ],
    conversationFlow:
        'Open with company overview and recent strategic milestones (5 min) → '
        'Transition to AI infrastructure discussion and current client pain points (10 min) → '
        'Explore APEX adoption and as-a-service evolution (8 min) → '
        'Discuss Texas A&M and higher education market strategy (7 min) → '
        'Wrap with sustainability and talent pipeline initiatives (5 min).',
    knowledgeGaps: [
      'Specific ARR targets for APEX subscription services',
      'Internal org structure post-VMware spinoff',
      'Details on Dell\'s AgriTech vertical investments',
    ],
  );

  static final _mockPacket = PacketModel(
    organizationSummary:
        'Dell Technologies serves over 180 countries and employs approximately 120,000 people. '
        'The company recently spun off VMware in 2021 and has been reinvesting capital into its core '
        'infrastructure and PC business. Texas A&M has an existing Dell partnership through the HPRC '
        '(High Performance Research Computing) division.',
    foundationalQuestions: [
      'What does Dell Technologies do, and what are its core business units?',
      'What is the APEX platform and how does it differ from traditional Dell offerings?',
      'Who are Dell\'s primary competitors in the enterprise server market?',
      'What was the significance of the VMware spinoff for Dell\'s business model?',
      'What is Dell\'s current strategy for AI accelerated computing?',
      'How does Dell engage with universities and research institutions?',
    ],
    aiDiscoveries:
        'AI identified a recent strategic partnership announcement with NVIDIA for AI factory infrastructure. '
        'Note: AI confidence is 87% — please verify the specifics of the NVIDIA partnership scope before the interview. '
        'Also flagged: recent layoffs in the PC division (February 2024) may be a sensitive topic.',
  );

  static final _mockInsights = InsightsModel(
    keyThemes: [
      'AI Infrastructure Investment',
      'Hybrid Cloud Adoption',
      'Cost Optimization',
      'Talent Pipeline',
      'ESG Commitments',
    ],
    opportunities: [
      'TAMU research computing partnership expansion — Dell\'s XE9680 GPU servers align with HPRC roadmap',
      'APEX as-a-service model could reduce TAMU\'s capital expenditure burden by ~40%',
      'Collaborative AI research initiatives with Dell\'s CTO office',
    ],
    challenges: [
      'Budget constraints within higher education sector limit large infrastructure purchases',
      'Procurement cycle at TAMU averages 9–14 months for major contracts',
      'Competition from cloud-native alternatives (AWS, Azure) favored by younger faculty',
    ],
    notableQuotes: [
      '"We\'re seeing universities move from owning compute to consuming compute as a utility." — J. Rodriguez',
      '"The AI workload growth at TAMU is unprecedented — we need partners who can scale with us."',
      '"Sustainability metrics are now a mandatory part of every vendor evaluation at Dell."',
    ],
    followUpActions: [
      'Send APEX for Higher Education case studies within 48 hours',
      'Schedule a technical deep-dive with Dell\'s HPC team and TAMU HPRC',
      'Request a customized TCO analysis for a potential APEX pilot program',
      'Follow up on the NVIDIA partnership scope and relevance to TAMU AI initiatives',
    ],
    sentimentScore: 0.78,
  );

  static final _mockSummary = InsightsSummaryModel(
    totalInterviews: 12,
    briefsGenerated: 10,
    transcriptsAnalyzed: 7,
    avgPrepTimeSaved: 3.5,
  );

  final _insightsReady = <String, bool>{};

  @override
  Future<UserModel> login(String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 500));
    return UserModel(
      id: 'u-001',
      name: email.split('@')[0].replaceAll('.', ' ').toUpperCase(),
      email: email,
      token: 'mock-jwt-token-xxxxx',
    );
  }

  @override
  Future<InterviewModel> createInterview(InterviewModel data) async {
    await Future.delayed(const Duration(seconds: 2));
    final created = InterviewModel(
      id: 'iv-${DateTime.now().millisecondsSinceEpoch}',
      interviewerName: data.interviewerName,
      intervieweeName: data.intervieweeName,
      intervieweeEmail: data.intervieweeEmail,
      dateTime: data.dateTime,
      linkedinUrl: data.linkedinUrl,
      meetingLink: data.meetingLink,
      companyName: data.companyName,
      industry: data.industry,
      notes: data.notes,
      status: InterviewStatus.pending,
      attachments: data.attachments,
    );
    _mockInterviews.add(created);
    return created;
  }

  @override
  Future<List<InterviewModel>> getInterviews() async {
    await Future.delayed(const Duration(seconds: 1));
    return List.from(_mockInterviews);
  }

  @override
  Future<BriefModel?> getInterviewBrief(String id) async {
    await Future.delayed(const Duration(seconds: 2));
    // Only iv-001 and iv-003 have briefs
    if (id == 'iv-001' || id == 'iv-003') return _mockBrief;
    return null;
  }

  @override
  Future<PacketModel?> getInterviewPacket(String id) async {
    await Future.delayed(const Duration(seconds: 2));
    if (id == 'iv-001' || id == 'iv-003') return _mockPacket;
    return null;
  }

  @override
  Future<void> sendEmail(String id) async {
    await Future.delayed(const Duration(seconds: 1));
  }

  @override
  Future<void> uploadTranscript(String id, dynamic file, String? text) async {
    await Future.delayed(const Duration(seconds: 2));
    _insightsReady[id] = true;
    // Mark interview completed
    final idx = _mockInterviews.indexWhere((i) => i.id == id);
    if (idx != -1) {
      _mockInterviews[idx] = _mockInterviews[idx].copyWith(status: InterviewStatus.completed);
    }
  }

  @override
  Future<InsightsModel?> getInsights(String id) async {
    await Future.delayed(const Duration(seconds: 1));
    if (_insightsReady[id] == true || id == 'iv-003') return _mockInsights;
    return null;
  }

  @override
  Future<InsightsSummaryModel> getInsightsSummary() async {
    await Future.delayed(const Duration(seconds: 1));
    return _mockSummary;
  }
}

// Factory
ApiService createApiService() => useMockApi ? MockApiService() : RealApiService();
