import 'package:equatable/equatable.dart';
import 'package:uuid/uuid.dart';

import 'question.dart';

/// Section d'un formulaire (appelée « thème » dans le JSON).
class FormSection extends Equatable {
  final String id;
  final String title;
  final String description;
  final int order;
  final List<Question> questions;

  FormSection({
    String? id,
    required this.title,
    this.description = '',
    this.order = 1,
    this.questions = const [],
  }) : id = id ?? const Uuid().v4();

  factory FormSection.fromJson(Map<String, dynamic> json) {
    final questions = [
      for (final q in json['questions'] as List? ?? const [])
        Question.fromJson(Map<String, dynamic>.from(q as Map)),
    ];
    return FormSection(
      id: json['id'] as String?,
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      order: (json['order'] as num?)?.toInt() ?? 1,
      questions: questions,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'order': order,
    'questions': [for (final q in questions) q.toJson()],
  };

  FormSection copyWith({
    String? title,
    String? description,
    int? order,
    List<Question>? questions,
  }) => FormSection(
    id: id,
    title: title ?? this.title,
    description: description ?? this.description,
    order: order ?? this.order,
    questions: questions ?? this.questions,
  );

  @override
  List<Object?> get props => [id, title, description, order, questions];
}
