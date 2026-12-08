import 'package:equatable/equatable.dart';
import 'project_image.dart';
import 'project_document.dart';

/// Solution proposée pour un projet
class ProposedSolution extends Equatable {
  /// Description de la solution proposée
  final String description;

  /// Avantages de la solution
  final List<String> benefits;

  /// Caractéristiques techniques
  final List<String> technicalFeatures;

  /// Images associées
  final List<ProjectImage> images;

  /// Documents associés (catalogues, fiches techniques, etc.)
  final List<ProjectDocument> documents;

  /// Coût estimé (optionnel)
  final double? estimatedCost;

  /// Durée estimée (en jours)
  final int? estimatedDurationDays;

  /// Fournisseurs impliqués
  final List<String> suppliers;

  /// Produits proposés
  final List<String> proposedProducts;

  /// Justification de la solution
  final String? justification;

  /// Comparaison avec la solution actuelle
  final String? comparisonWithCurrent;

  const ProposedSolution({
    this.description = '',
    this.benefits = const [],
    this.technicalFeatures = const [],
    this.images = const [],
    this.documents = const [],
    this.estimatedCost,
    this.estimatedDurationDays,
    this.suppliers = const [],
    this.proposedProducts = const [],
    this.justification,
    this.comparisonWithCurrent,
  });

  @override
  List<Object?> get props => [
    description,
    benefits,
    technicalFeatures,
    images,
    documents,
    estimatedCost,
    estimatedDurationDays,
    suppliers,
    proposedProducts,
    justification,
    comparisonWithCurrent,
  ];

  /// Crée une solution proposée à partir d'un JSON
  factory ProposedSolution.fromJson(Map<String, dynamic> json) {
    final imagesJson = json['images'] as List? ?? [];
    final documentsJson = json['documents'] as List? ?? [];
    final benefitsJson = json['benefits'] as List? ?? [];
    final technicalFeaturesJson = json['technicalFeatures'] as List? ?? [];
    final suppliersJson = json['suppliers'] as List? ?? [];
    final proposedProductsJson = json['proposedProducts'] as List? ?? [];

    return ProposedSolution(
      description: json['description'] as String? ?? '',
      benefits: List<String>.from(benefitsJson),
      technicalFeatures: List<String>.from(technicalFeaturesJson),
      images: imagesJson
          .map((img) => ProjectImage.fromJson(img as Map<String, dynamic>))
          .toList(),
      documents: documentsJson
          .map((doc) => ProjectDocument.fromJson(doc as Map<String, dynamic>))
          .toList(),
      estimatedCost: (json['estimatedCost'] as num?)?.toDouble(),
      estimatedDurationDays: json['estimatedDurationDays'] as int?,
      suppliers: List<String>.from(suppliersJson),
      proposedProducts: List<String>.from(proposedProductsJson),
      justification: json['justification'] as String?,
      comparisonWithCurrent: json['comparisonWithCurrent'] as String?,
    );
  }

  /// Convertit en JSON
  Map<String, dynamic> toJson() {
    return {
      'description': description,
      'benefits': benefits,
      'technicalFeatures': technicalFeatures,
      'images': images.map((img) => img.toJson()).toList(),
      'documents': documents.map((doc) => doc.toJson()).toList(),
      if (estimatedCost != null) 'estimatedCost': estimatedCost,
      if (estimatedDurationDays != null) 'estimatedDurationDays': estimatedDurationDays,
      'suppliers': suppliers,
      'proposedProducts': proposedProducts,
      if (justification != null) 'justification': justification,
      if (comparisonWithCurrent != null) 'comparisonWithCurrent': comparisonWithCurrent,
    };
  }

  /// Crée une copie avec des modifications
  ProposedSolution copyWith({
    String? description,
    List<String>? benefits,
    List<String>? technicalFeatures,
    List<ProjectImage>? images,
    List<ProjectDocument>? documents,
    double? estimatedCost,
    int? estimatedDurationDays,
    List<String>? suppliers,
    List<String>? proposedProducts,
    String? justification,
    String? comparisonWithCurrent,
  }) {
    return ProposedSolution(
      description: description ?? this.description,
      benefits: benefits ?? this.benefits,
      technicalFeatures: technicalFeatures ?? this.technicalFeatures,
      images: images ?? this.images,
      documents: documents ?? this.documents,
      estimatedCost: estimatedCost ?? this.estimatedCost,
      estimatedDurationDays: estimatedDurationDays ?? this.estimatedDurationDays,
      suppliers: suppliers ?? this.suppliers,
      proposedProducts: proposedProducts ?? this.proposedProducts,
      justification: justification ?? this.justification,
      comparisonWithCurrent: comparisonWithCurrent ?? this.comparisonWithCurrent,
    );
  }

  /// Ajoute une image
  ProposedSolution addImage(ProjectImage image) {
    final newImages = List<ProjectImage>.from(images)..add(image);
    return copyWith(images: newImages);
  }

  /// Supprime une image par ID
  ProposedSolution removeImage(String imageId) {
    final newImages = images.where((img) => img.id != imageId).toList();
    return copyWith(images: newImages);
  }

  /// Ajoute un document
  ProposedSolution addDocument(ProjectDocument document) {
    final newDocuments = List<ProjectDocument>.from(documents)..add(document);
    return copyWith(documents: newDocuments);
  }

  /// Supprime un document par ID
  ProposedSolution removeDocument(String documentId) {
    final newDocuments = documents.where((doc) => doc.id != documentId).toList();
    return copyWith(documents: newDocuments);
  }

  /// Ajoute un avantage
  ProposedSolution addBenefit(String benefit) {
    final newBenefits = List<String>.from(benefits)..add(benefit);
    return copyWith(benefits: newBenefits);
  }

  /// Ajoute une caractéristique technique
  ProposedSolution addTechnicalFeature(String feature) {
    final newFeatures = List<String>.from(technicalFeatures)..add(feature);
    return copyWith(technicalFeatures: newFeatures);
  }

  /// Ajoute un fournisseur
  ProposedSolution addSupplier(String supplier) {
    final newSuppliers = List<String>.from(suppliers)..add(supplier);
    return copyWith(suppliers: newSuppliers);
  }

  /// Ajoute un produit proposé
  ProposedSolution addProposedProduct(String product) {
    final newProducts = List<String>.from(proposedProducts)..add(product);
    return copyWith(proposedProducts: newProducts);
  }

  /// Vérifie si la solution est complète
  bool get isComplete {
    return description.isNotEmpty ||
        benefits.isNotEmpty ||
        technicalFeatures.isNotEmpty ||
        images.isNotEmpty ||
        documents.isNotEmpty;
  }

  /// Nombre total d'éléments (images + documents)
  int get totalAttachments => images.length + documents.length;

  /// Coût estimé formaté
  String get formattedCost {
    if (estimatedCost == null) return 'Non spécifié';
    return '${estimatedCost!.toStringAsFixed(2)} €';
  }

  @override
  String toString() => 'ProposedSolution(${benefits.length} benefits, ${images.length} images, ${documents.length} docs)';
}
