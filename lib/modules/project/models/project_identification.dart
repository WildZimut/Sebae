import 'package:equatable/equatable.dart';

/// Identification d'un projet
class ProjectIdentification extends Equatable {
  /// IV (Interview Visuelle / Ingénieur des Ventes)
  final String? iv;

  /// Client
  final String? client;

  /// Nom de l'affaire
  final String? affairName;

  /// Date de création du projet
  final DateTime? creationDate;

  /// Numéro de projet (optionnel)
  final String? projectNumber;

  /// Référence client (optionnel)
  final String? clientReference;

  const ProjectIdentification({
    this.iv,
    this.client,
    this.affairName,
    this.creationDate,
    this.projectNumber,
    this.clientReference,
  });

  @override
  List<Object?> get props => [
    iv,
    client,
    affairName,
    creationDate,
    projectNumber,
    clientReference,
  ];

  /// Crée une identification à partir d'un JSON
  factory ProjectIdentification.fromJson(Map<String, dynamic> json) {
    return ProjectIdentification(
      iv: json['iv'] as String? ?? '',
      client: json['client'] as String? ?? '',
      affairName: json['affairName'] as String? ?? '',
      creationDate: json['creationDate'] != null
          ? DateTime.parse(json['creationDate'] as String)
          : null,
      projectNumber: json['projectNumber'] as String?,
      clientReference: json['clientReference'] as String?,
    );
  }

  /// Convertit en JSON
  Map<String, dynamic> toJson() {
    return {
      if (iv != null) 'iv': iv,
      if (client != null) 'client': client,
      if (affairName != null) 'affairName': affairName,
      if (creationDate != null) 'creationDate': creationDate!.toIso8601String(),
      if (projectNumber != null) 'projectNumber': projectNumber,
      if (clientReference != null) 'clientReference': clientReference,
    };
  }

  /// Crée une copie avec des modifications
  ProjectIdentification copyWith({
    String? iv,
    String? client,
    String? affairName,
    DateTime? creationDate,
    String? projectNumber,
    String? clientReference,
  }) {
    return ProjectIdentification(
      iv: iv ?? this.iv,
      client: client ?? this.client,
      affairName: affairName ?? this.affairName,
      creationDate: creationDate ?? this.creationDate,
      projectNumber: projectNumber ?? this.projectNumber,
      clientReference: clientReference ?? this.clientReference,
    );
  }

  /// Vérifie si tous les champs obligatoires sont remplis
  bool get isComplete {
    return (iv?.isNotEmpty ?? false) && (client?.isNotEmpty ?? false) && (affairName?.isNotEmpty ?? false);
  }

  /// Nom complet du projet (pour affichage)
  String? get displayName {
    if (projectNumber != null && projectNumber!.isNotEmpty) {
      return '[${projectNumber!}] ${affairName ?? ''}';
    }
    return affairName;
  }

  @override
  String toString() => 'ProjectIdentification($iv, $client, $affairName)';
}
