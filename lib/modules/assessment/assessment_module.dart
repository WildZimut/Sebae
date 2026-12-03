import 'package:flutter/material.dart';

import 'services/assessment_template_service.dart';
import 'services/user_assessment_service.dart';

/// Module Assessment IV : formulaires, réponses et évaluation des commerciaux.
abstract final class AssessmentModule {
  static const String title = 'Assessment IV';
  static const String description =
      'Évaluation des connaissances et compétences des Ingénieurs des Ventes';
  static const IconData icon = Icons.assessment;

  static AssessmentTemplateService createTemplateService() =>
      AssessmentTemplateService();

  static UserAssessmentService createAssessmentService(
    AssessmentTemplateService templates,
  ) => UserAssessmentService(templates);
}
