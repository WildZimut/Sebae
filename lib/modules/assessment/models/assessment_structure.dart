import 'package:equatable/equatable.dart';

import 'question.dart';
import 'section.dart';

/// Contenu d'un formulaire : titre, description et sections.
class AssessmentStructure extends Equatable {
  final String title;
  final String description;
  final List<FormSection> themes;

  const AssessmentStructure({
    required this.title,
    this.description = '',
    this.themes = const [],
  });

  factory AssessmentStructure.fromJson(Map<String, dynamic> json) {
    final metadata = json['metadata'] as Map? ?? const {};
    final themes = [
      for (final t in json['themes'] as List)
        FormSection.fromJson(Map<String, dynamic>.from(t as Map)),
    ]..sort((a, b) => a.order.compareTo(b.order));
    return AssessmentStructure(
      title: metadata['title'] as String? ?? '',
      description: metadata['description'] as String? ?? '',
      themes: themes,
    );
  }

  Map<String, dynamic> toJson() => {
    'metadata': {'title': title, 'description': description},
    'themes': [
      for (var i = 0; i < themes.length; i++)
        themes[i].copyWith(order: i + 1).toJson(),
    ],
  };

  AssessmentStructure copyWith({
    String? title,
    String? description,
    List<FormSection>? themes,
  }) => AssessmentStructure(
    title: title ?? this.title,
    description: description ?? this.description,
    themes: themes ?? this.themes,
  );

  List<Question> get allQuestions => [for (final t in themes) ...t.questions];

  Question? getQuestion(String id) {
    for (final q in allQuestions) {
      if (q.id == id) return q;
    }
    return null;
  }

  @override
  List<Object?> get props => [title, description, themes];
}
