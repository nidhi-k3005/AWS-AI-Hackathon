import 'package:flutter/material.dart';

// ─────────────────────────────────────────────
// UserModel
// ─────────────────────────────────────────────
class UserModel {
  final String id;
  final String name;
  final String email;
  final String token;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.token,
  });

  factory UserModel.fromJson(Map<String, dynamic> j) => UserModel(
        id: j['id'] as String,
        name: j['name'] as String,
        email: j['email'] as String,
        token: j['token'] as String,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'token': token,
      };
}

// ─────────────────────────────────────────────
// InterviewStatus
// ─────────────────────────────────────────────
enum InterviewStatus { pending, briefReady, completed }

extension InterviewStatusExt on InterviewStatus {
  String get label {
    switch (this) {
      case InterviewStatus.pending:
        return 'Pending';
      case InterviewStatus.briefReady:
        return 'Brief Ready';
      case InterviewStatus.completed:
        return 'Completed';
    }
  }

  Color get color {
    switch (this) {
      case InterviewStatus.pending:
        return const Color(0xFFF39C12);
      case InterviewStatus.briefReady:
        return const Color(0xFF500000);
      case InterviewStatus.completed:
        return const Color(0xFF2ECC71);
    }
  }
}

// ─────────────────────────────────────────────
// InterviewModel
// ─────────────────────────────────────────────
class InterviewModel {
  final String id;
  final String interviewerName;
  final String intervieweeName;
  final String intervieweeEmail;
  final DateTime dateTime;
  final String? linkedinUrl;
  final String? meetingLink;
  final String companyName;
  final String industry;
  final String notes;
  final InterviewStatus status;
  final List<String> attachments;

  const InterviewModel({
    required this.id,
    required this.interviewerName,
    required this.intervieweeName,
    required this.intervieweeEmail,
    required this.dateTime,
    this.linkedinUrl,
    this.meetingLink,
    required this.companyName,
    required this.industry,
    this.notes = '',
    this.status = InterviewStatus.pending,
    this.attachments = const [],
  });

  factory InterviewModel.fromJson(Map<String, dynamic> j) => InterviewModel(
        id: j['id'] as String,
        interviewerName: j['interviewerName'] as String,
        intervieweeName: j['intervieweeName'] as String? ?? '',
        intervieweeEmail: j['intervieweeEmail'] as String,
        dateTime: DateTime.parse(j['dateTime'] as String),
        linkedinUrl: j['linkedinUrl'] as String?,
        meetingLink: j['meetingLink'] as String?,
        companyName: j['companyName'] as String,
        industry: j['industry'] as String,
        notes: j['notes'] as String? ?? '',
        status: InterviewStatus.values.firstWhere(
          (s) => s.name == (j['status'] as String? ?? 'pending'),
          orElse: () => InterviewStatus.pending,
        ),
        attachments: (j['attachments'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            [],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'interviewerName': interviewerName,
        'intervieweeName': intervieweeName,
        'intervieweeEmail': intervieweeEmail,
        'dateTime': dateTime.toIso8601String(),
        'linkedinUrl': linkedinUrl,
        'meetingLink': meetingLink,
        'companyName': companyName,
        'industry': industry,
        'notes': notes,
        'status': status.name,
        'attachments': attachments,
      };

  InterviewModel copyWith({InterviewStatus? status}) => InterviewModel(
        id: id,
        interviewerName: interviewerName,
        intervieweeName: intervieweeName,
        intervieweeEmail: intervieweeEmail,
        dateTime: dateTime,
        linkedinUrl: linkedinUrl,
        meetingLink: meetingLink,
        companyName: companyName,
        industry: industry,
        notes: notes,
        status: status ?? this.status,
        attachments: attachments,
      );
}

// ─────────────────────────────────────────────
// BriefModel
// ─────────────────────────────────────────────
class BriefModel {
  final String companyOverview;
  final String marketContext;
  final List<String> questions;
  final String conversationFlow;
  final List<String> knowledgeGaps;

  const BriefModel({
    required this.companyOverview,
    required this.marketContext,
    required this.questions,
    required this.conversationFlow,
    required this.knowledgeGaps,
  });

  factory BriefModel.fromJson(Map<String, dynamic> j) => BriefModel(
        companyOverview: j['companyOverview'] as String,
        marketContext: j['marketContext'] as String,
        questions: (j['questions'] as List<dynamic>).map((e) => e as String).toList(),
        conversationFlow: j['conversationFlow'] as String,
        knowledgeGaps: (j['knowledgeGaps'] as List<dynamic>).map((e) => e as String).toList(),
      );
}

// ─────────────────────────────────────────────
// PacketModel
// ─────────────────────────────────────────────
class PacketModel {
  final String organizationSummary;
  final List<String> foundationalQuestions;
  final String aiDiscoveries;

  const PacketModel({
    required this.organizationSummary,
    required this.foundationalQuestions,
    required this.aiDiscoveries,
  });

  factory PacketModel.fromJson(Map<String, dynamic> j) => PacketModel(
        organizationSummary: j['organizationSummary'] as String,
        foundationalQuestions: (j['foundationalQuestions'] as List<dynamic>)
            .map((e) => e as String)
            .toList(),
        aiDiscoveries: j['aiDiscoveries'] as String,
      );
}

// ─────────────────────────────────────────────
// InsightsModel
// ─────────────────────────────────────────────
class InsightsModel {
  final List<String> keyThemes;
  final List<String> opportunities;
  final List<String> challenges;
  final List<String> notableQuotes;
  final List<String> followUpActions;
  final double sentimentScore; // 0..1

  const InsightsModel({
    required this.keyThemes,
    required this.opportunities,
    required this.challenges,
    required this.notableQuotes,
    required this.followUpActions,
    required this.sentimentScore,
  });

  factory InsightsModel.fromJson(Map<String, dynamic> j) => InsightsModel(
        keyThemes: (j['keyThemes'] as List<dynamic>).map((e) => e as String).toList(),
        opportunities: (j['opportunities'] as List<dynamic>).map((e) => e as String).toList(),
        challenges: (j['challenges'] as List<dynamic>).map((e) => e as String).toList(),
        notableQuotes: (j['notableQuotes'] as List<dynamic>).map((e) => e as String).toList(),
        followUpActions: (j['followUpActions'] as List<dynamic>).map((e) => e as String).toList(),
        sentimentScore: (j['sentimentScore'] as num).toDouble(),
      );
}

// ─────────────────────────────────────────────
// InsightsSummaryModel
// ─────────────────────────────────────────────
class InsightsSummaryModel {
  final int totalInterviews;
  final int briefsGenerated;
  final int transcriptsAnalyzed;
  final double avgPrepTimeSaved;

  const InsightsSummaryModel({
    required this.totalInterviews,
    required this.briefsGenerated,
    required this.transcriptsAnalyzed,
    required this.avgPrepTimeSaved,
  });

  factory InsightsSummaryModel.fromJson(Map<String, dynamic> j) => InsightsSummaryModel(
        totalInterviews: j['totalInterviews'] as int,
        briefsGenerated: j['briefsGenerated'] as int,
        transcriptsAnalyzed: j['transcriptsAnalyzed'] as int,
        avgPrepTimeSaved: (j['avgPrepTimeSaved'] as num).toDouble(),
      );
}
