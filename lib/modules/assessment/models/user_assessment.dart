import 'package:uuid/uuid.dart';

import 'answer.dart';
import 'assessment_structure.dart';
import 'question_type.dart';

/// Réponse d'un commercial à un formulaire, avec son évaluation.
class UserAssessment {
  final String userId;
  final String assessmentId;
  String templateId;
  String ivName;
  DateTime assessmentDate;
  AssessmentStatus status;

  /// Réponses par identifiant de question.
  final Map<String, Answer> answers;

  /// Section de chaque question répondue (nécessaire au format de stockage).
  final Map<String, String> sectionOf;

  /// Notes saisies par l'évaluateur, par question.
  final Map<String, double> manualScores;

  /// Commentaires de l'évaluateur, par question.
  final Map<String, String> comments;

  /// Synthèse générale de l'évaluateur.
  String notes;

  /// Copie du formulaire figée à l'envoi : modifier le modèle ensuite ne
  /// change pas les réponses déjà reçues.
  AssessmentStructure? snapshot;

  UserAssessment({
    String? assessmentId,
    required this.userId,
    required this.templateId,
    this.ivName = '',
    DateTime? assessmentDate,
    this.status = AssessmentStatus.in_progress,
    Map<String, Answer>? answers,
    Map<String, String>? sectionOf,
    Map<String, double>? manualScores,
    Map<String, String>? comments,
    this.notes = '',
    this.snapshot,
  }) : assessmentId = assessmentId ?? const Uuid().v4(),
       assessmentDate = assessmentDate ?? DateTime.now(),
       answers = answers ?? {},
       sectionOf = sectionOf ?? {},
       manualScores = manualScores ?? {},
       comments = comments ?? {};

  bool get isDraft => status == AssessmentStatus.in_progress;

  void setAnswer(String sectionId, String questionId, Answer? answer) {
    if (answer == null) {
      answers.remove(questionId);
      sectionOf.remove(questionId);
    } else {
      answers[questionId] = answer;
      sectionOf[questionId] = sectionId;
    }
  }

  /// [resolve] fournit le formulaire d'un modèle quand aucune copie figée
  /// n'est enregistrée avec la réponse.
  factory UserAssessment.fromJson(
    Map<String, dynamic> json,
    AssessmentStructure? Function(String templateId) resolve,
  ) {
    final templateId = json['templateId'] as String? ?? '';
    final snapshot = json['snapshot'] is Map
        ? AssessmentStructure.fromJson(
            Map<String, dynamic>.from(json['snapshot'] as Map),
          )
        : null;
    final structure = snapshot ?? resolve(templateId);

    final answers = <String, Answer>{};
    final sectionOf = <String, String>{};
    for (final theme in json['themeResponses'] as List? ?? const []) {
      final themeId = (theme as Map)['themeId'] as String;
      for (final response in theme['responses'] as List? ?? const []) {
        final questionId = (response as Map)['questionId'] as String;
        answers[questionId] = Answer.fromJson(
          Map<String, dynamic>.from(response['answer'] as Map),
          structure?.getQuestion(questionId)?.type,
        );
        sectionOf[questionId] = themeId;
      }
    }

    return UserAssessment(
      assessmentId: json['assessmentId'] as String?,
      userId: json['userId'] as String,
      templateId: templateId,
      ivName: json['ivName'] as String? ?? '',
      assessmentDate: DateTime.tryParse(
        (json['assessmentDate'] ?? json['date'] ?? '') as String,
      ),
      status: AssessmentStatusExtension.fromJson(
        json['status'] as String? ?? '',
      ),
      answers: answers,
      sectionOf: sectionOf,
      manualScores: (json['manualScores'] as Map?)?.map(
        (k, v) => MapEntry('$k', (v as num).toDouble()),
      ),
      comments: (json['comments'] as Map?)?.map(
        (k, v) => MapEntry('$k', '$v'),
      ),
      notes: json['notes'] as String? ?? '',
      snapshot: snapshot,
    );
  }

  Map<String, dynamic> toJson() {
    final bySection = <String, List<Map<String, dynamic>>>{};
    for (final entry in answers.entries) {
      bySection.putIfAbsent(sectionOf[entry.key] ?? '', () => []).add({
        'questionId': entry.key,
        'answer': entry.value.toJson(),
        'lastModified': DateTime.now().toIso8601String(),
      });
    }
    return {
      'userId': userId,
      'assessmentId': assessmentId,
      'templateId': templateId,
      'ivName': ivName,
      'assessmentDate': assessmentDate.toIso8601String(),
      'status': status.toJson(),
      'themeResponses': [
        for (final e in bySection.entries)
          {'themeId': e.key, 'responses': e.value},
      ],
      'manualScores': manualScores,
      'comments': comments,
      'notes': notes,
      if (snapshot != null) 'snapshot': snapshot!.toJson(),
    };
  }
}
