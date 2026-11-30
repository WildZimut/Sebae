import 'package:equatable/equatable.dart';
import 'project_image.dart';
import 'project_document.dart';

/// État des lieux de la solution en place
class SiteSurvey extends Equatable {
  /// Description textuelle de l'état des lieux
  final String description;

  /// Images associées à l'état des lieux
  final List<ProjectImage> images;

  /// Documents associés à l'état des lieux
  final List<ProjectDocument> documents;

  /// Points forts identifiés
  final List<String> strengths;

  /// Points faibles identifiés
  final List<String> weaknesses;

  /// Opportunités identifiées
  final List<String> opportunities;

  /// Menaces/Risques identifiés
  final List<String> threats;

  /// Date de la visite du site
  final DateTime? visitDate;

  /// Nom du site visité
  final String? siteName;

  /// Adresse du site
  final String? siteAddress;

  /// Contact sur place
  final String? contactOnSite;

  const SiteSurvey({
    this.description = '',
    this.images = const [],
    this.documents = const [],
    this.strengths = const [],
    this.weaknesses = const [],
    this.opportunities = const [],
    this.threats = const [],
    this.visitDate,
    this.siteName,
    this.siteAddress,
    this.contactOnSite,
  });

  @override
  List<Object?> get props => [
    description,
    images,
    documents,
    strengths,
    weaknesses,
    opportunities,
    threats,
    visitDate,
    siteName,
    siteAddress,
    contactOnSite,
  ];

  /// Crée un état des lieux à partir d'un JSON
  factory SiteSurvey.fromJson(Map<String, dynamic> json) {
    final imagesJson = json['images'] as List? ?? [];
    final documentsJson = json['documents'] as List? ?? [];
    final strengthsJson = json['strengths'] as List? ?? [];
    final weaknessesJson = json['weaknesses'] as List? ?? [];
    final opportunitiesJson = json['opportunities'] as List? ?? [];
    final threatsJson = json['threats'] as List? ?? [];

    return SiteSurvey(
      description: json['description'] as String? ?? '',
      images: imagesJson
          .map((img) => ProjectImage.fromJson(img as Map<String, dynamic>))
          .toList(),
      documents: documentsJson
          .map((doc) => ProjectDocument.fromJson(doc as Map<String, dynamic>))
          .toList(),
      strengths: List<String>.from(strengthsJson),
      weaknesses: List<String>.from(weaknessesJson),
      opportunities: List<String>.from(opportunitiesJson),
      threats: List<String>.from(threatsJson),
      visitDate: json['visitDate'] != null
          ? DateTime.parse(json['visitDate'] as String)
          : null,
      siteName: json['siteName'] as String?,
      siteAddress: json['siteAddress'] as String?,
      contactOnSite: json['contactOnSite'] as String?,
    );
  }

  /// Convertit en JSON
  Map<String, dynamic> toJson() {
    return {
      'description': description,
      'images': images.map((img) => img.toJson()).toList(),
      'documents': documents.map((doc) => doc.toJson()).toList(),
      'strengths': strengths,
      'weaknesses': weaknesses,
      'opportunities': opportunities,
      'threats': threats,
      if (visitDate != null) 'visitDate': visitDate!.toIso8601String(),
      if (siteName != null) 'siteName': siteName,
      if (siteAddress != null) 'siteAddress': siteAddress,
      if (contactOnSite != null) 'contactOnSite': contactOnSite,
    };
  }

  /// Crée une copie avec des modifications
  SiteSurvey copyWith({
    String? description,
    List<ProjectImage>? images,
    List<ProjectDocument>? documents,
    List<String>? strengths,
    List<String>? weaknesses,
    List<String>? opportunities,
    List<String>? threats,
    DateTime? visitDate,
    String? siteName,
    String? siteAddress,
    String? contactOnSite,
  }) {
    return SiteSurvey(
      description: description ?? this.description,
      images: images ?? this.images,
      documents: documents ?? this.documents,
      strengths: strengths ?? this.strengths,
      weaknesses: weaknesses ?? this.weaknesses,
      opportunities: opportunities ?? this.opportunities,
      threats: threats ?? this.threats,
      visitDate: visitDate ?? this.visitDate,
      siteName: siteName ?? this.siteName,
      siteAddress: siteAddress ?? this.siteAddress,
      contactOnSite: contactOnSite ?? this.contactOnSite,
    );
  }

  /// Ajoute une image
  SiteSurvey addImage(ProjectImage image) {
    final newImages = List<ProjectImage>.from(images)..add(image);
    return copyWith(images: newImages);
  }

  /// Supprime une image par ID
  SiteSurvey removeImage(String imageId) {
    final newImages = images.where((img) => img.id != imageId).toList();
    return copyWith(images: newImages);
  }

  /// Ajoute un document
  SiteSurvey addDocument(ProjectDocument document) {
    final newDocuments = List<ProjectDocument>.from(documents)..add(document);
    return copyWith(documents: newDocuments);
  }

  /// Supprime un document par ID
  SiteSurvey removeDocument(String documentId) {
    final newDocuments = documents.where((doc) => doc.id != documentId).toList();
    return copyWith(documents: newDocuments);
  }

  /// Ajoute un point fort
  SiteSurvey addStrength(String strength) {
    final newStrengths = List<String>.from(strengths)..add(strength);
    return copyWith(strengths: newStrengths);
  }

  /// Ajoute un point faible
  SiteSurvey addWeakness(String weakness) {
    final newWeaknesses = List<String>.from(weaknesses)..add(weakness);
    return copyWith(weaknesses: newWeaknesses);
  }

  /// Ajoute une opportunité
  SiteSurvey addOpportunity(String opportunity) {
    final newOpportunities = List<String>.from(opportunities)..add(opportunity);
    return copyWith(opportunities: newOpportunities);
  }

  /// Ajoute une menace
  SiteSurvey addThreat(String threat) {
    final newThreats = List<String>.from(threats)..add(threat);
    return copyWith(threats: newThreats);
  }

  /// Supprime un point fort
  SiteSurvey removeStrength(String strength) {
    final newStrengths = strengths.where((s) => s != strength).toList();
    return copyWith(strengths: newStrengths);
  }

  /// Supprime un point faible
  SiteSurvey removeWeakness(String weakness) {
    final newWeaknesses = weaknesses.where((w) => w != weakness).toList();
    return copyWith(weaknesses: newWeaknesses);
  }

  /// Vérifie si l'état des lieux est complet
  bool get isComplete {
    return description.isNotEmpty ||
        images.isNotEmpty ||
        documents.isNotEmpty ||
        strengths.isNotEmpty ||
        weaknesses.isNotEmpty;
  }

  /// Nombre total d'éléments (images + documents)
  int get totalAttachments => images.length + documents.length;

  @override
  String toString() => 'SiteSurvey(${siteName ?? 'Unknown'}, ${images.length} images, ${documents.length} docs)';
}
