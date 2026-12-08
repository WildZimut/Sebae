import 'package:equatable/equatable.dart';

/// Élément de prix
enum PricingItemType {
  product,       // Produit
  service,       // Service
  labor,         // Main d'oeuvre
  material,      // Matériel
  subcontracting, // Sous-traitance
  other,         // Autre
}

/// Extension pour PricingItemType
extension PricingItemTypeExtension on PricingItemType {
  /// Obtient le nom du type
  String get name {
    switch (this) {
      case PricingItemType.product:
        return 'Produit';
      case PricingItemType.service:
        return 'Service';
      case PricingItemType.labor:
        return 'Main d\'oeuvre';
      case PricingItemType.material:
        return 'Matériel';
      case PricingItemType.subcontracting:
        return 'Sous-traitance';
      case PricingItemType.other:
        return 'Autre';
    }
  }

  /// Convertit en JSON
  String toJsonString() {
    return toString().split('.').last;
  }

  /// Crée depuis JSON
  static PricingItemType fromJsonString(String value) {
    switch (value) {
      case 'product':
        return PricingItemType.product;
      case 'service':
        return PricingItemType.service;
      case 'labor':
        return PricingItemType.labor;
      case 'material':
        return PricingItemType.material;
      case 'subcontracting':
        return PricingItemType.subcontracting;
      case 'other':
        return PricingItemType.other;
      default:
        return PricingItemType.other;
    }
  }
}

/// Élément de la proposition tarifaire
class PricingItem extends Equatable {
  /// ID unique
  final String? id;

  /// Nom de l'élément
  final String? name;

  /// Description
  final String? description;

  /// Type d'élément
  final PricingItemType? type;

  /// Quantité
  final double? quantity;

  /// Prix unitaire (€)
  final double? unitPrice;

  /// Taux de TVA (%)
  final double? vatRate;

  /// Remise (%)
  final double? discount;

  /// Catégorie (optionnelle)
  final String? category;

  /// Fournisseur (optionnel)
  final String? supplier;

  /// Référence (optionnelle)
  final String? reference;

  /// Position dans la liste
  final int? position;

  const PricingItem({
    this.id,
    this.name,
    this.description,
    this.type,
    this.quantity,
    this.unitPrice,
    this.vatRate,
    this.discount,
    this.category,
    this.supplier,
    this.reference,
    this.position,
  });

  @override
  List<Object?> get props => [
    id,
    name,
    description,
    type,
    quantity,
    unitPrice,
    vatRate,
    discount,
    category,
    supplier,
    reference,
    position,
  ];

  /// Crée un élément à partir d'un JSON
  factory PricingItem.fromJson(Map<String, dynamic> json) {
    return PricingItem(
      id: json['id'] as String?,
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      type: PricingItemTypeExtension.fromJsonString(
        json['type'] as String? ?? 'product',
      ),
      quantity: (json['quantity'] as num?)?.toDouble() ?? 1,
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
      vatRate: (json['vatRate'] as num?)?.toDouble() ?? 20,
      discount: (json['discount'] as num?)?.toDouble() ?? 0,
      category: json['category'] as String?,
      supplier: json['supplier'] as String?,
      reference: json['reference'] as String?,
      position: json['position'] as int? ?? 0,
    );
  }

  /// Convertit en JSON
  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (type != null) 'type': type!.toJsonString(),
      if (quantity != null) 'quantity': quantity,
      if (unitPrice != null) 'unitPrice': unitPrice,
      if (vatRate != null) 'vatRate': vatRate,
      if (discount != null) 'discount': discount,
      if (category != null) 'category': category,
      if (supplier != null) 'supplier': supplier,
      if (reference != null) 'reference': reference,
      if (position != null) 'position': position,
    };
  }

  /// Crée une copie avec des modifications
  PricingItem copyWith({
    String? id,
    String? name,
    String? description,
    PricingItemType? type,
    double? quantity,
    double? unitPrice,
    double? vatRate,
    double? discount,
    String? category,
    String? supplier,
    String? reference,
    int? position,
  }) {
    return PricingItem(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      type: type ?? this.type,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      vatRate: vatRate ?? this.vatRate,
      discount: discount ?? this.discount,
      category: category ?? this.category,
      supplier: supplier ?? this.supplier,
      reference: reference ?? this.reference,
      position: position ?? this.position,
    );
  }

  /// Calcule le montant HT
  double? get amountExcludingVat {
    if (unitPrice == null || quantity == null || discount == null) return null;
    return unitPrice! * quantity! * (1 - discount! / 100);
  }

  /// Calcule le montant de TVA
  double? get vatAmount {
    if (amountExcludingVat == null || vatRate == null) return null;
    return amountExcludingVat! * (vatRate! / 100);
  }

  /// Calcule le montant TTC
  double? get amountIncludingVat {
    if (amountExcludingVat == null || vatAmount == null) return null;
    return amountExcludingVat! + vatAmount!;
  }

  /// Montant HT formaté
  String? get formattedAmountExcludingVat => amountExcludingVat != null ? '${amountExcludingVat!.toStringAsFixed(2)} €' : null;

  /// Montant TTC formaté
  String? get formattedAmountIncludingVat => amountIncludingVat != null ? '${amountIncludingVat!.toStringAsFixed(2)} €' : null;

  /// TVA formatée
  String? get formattedVatAmount => (vatAmount != null && vatRate != null) ? '${vatAmount!.toStringAsFixed(2)} € (${vatRate!}%)' : null;

  @override
  String toString() => 'PricingItem(${name ?? 'null'}, ${quantity ?? 0} x ${unitPrice?.toStringAsFixed(2) ?? '0'}€ = ${amountIncludingVat?.toStringAsFixed(2) ?? '0'}€)';
}

/// Proposition tarifaire et planning
class PricingProposal extends Equatable {
  /// Titre de la proposition
  final String? title;

  /// Description (optionnelle)
  final String? description;

  /// Liste des éléments tarifaires
  final List<PricingItem>? items;

  /// Conditions de paiement
  final List<String>? paymentTerms;

  /// Conditions générales
  final String? generalTerms;

  /// Validité de l'offre (en jours)
  final int? validityDays;

  /// Date de création
  final DateTime? createdDate;

  /// Date de modification
  final DateTime? modifiedDate;

  /// Numéro de proposition
  final String? proposalNumber;

  /// Statut de la proposition
  final String? status;

  /// Taux de marge (optionnel)
  final double? marginRate;

  const PricingProposal({
    this.title,
    this.description,
    this.items,
    this.paymentTerms,
    this.generalTerms,
    this.validityDays,
    this.createdDate,
    this.modifiedDate,
    this.proposalNumber,
    this.status,
    this.marginRate,
  });

  @override
  List<Object?> get props => [
    title,
    description,
    items,
    paymentTerms,
    generalTerms,
    validityDays,
    createdDate,
    modifiedDate,
    proposalNumber,
    status,
    marginRate,
  ];

  /// Crée une proposition à partir d'un JSON
  factory PricingProposal.fromJson(Map<String, dynamic> json) {
    final itemsJson = json['items'] as List? ?? [];
    final paymentTermsJson = json['paymentTerms'] as List? ?? [];

    return PricingProposal(
      title: json['title'] as String? ?? 'Proposition Tarifaire',
      description: json['description'] as String?,
      items: itemsJson
          .map((item) => PricingItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      paymentTerms: List<String>.from(paymentTermsJson),
      generalTerms: json['generalTerms'] as String?,
      validityDays: json['validityDays'] as int?,
      createdDate: json['createdDate'] != null
          ? DateTime.parse(json['createdDate'] as String)
          : null,
      modifiedDate: json['modifiedDate'] != null
          ? DateTime.parse(json['modifiedDate'] as String)
          : null,
      proposalNumber: json['proposalNumber'] as String?,
      status: json['status'] as String?,
      marginRate: (json['marginRate'] as num?)?.toDouble(),
    );
  }

  /// Convertit en JSON
  Map<String, dynamic> toJson() {
    return {
      if (title != null) 'title': title,
      if (description != null) 'description': description,
      if (items != null) 'items': items!.map((item) => item.toJson()).toList(),
      if (paymentTerms != null) 'paymentTerms': paymentTerms,
      if (generalTerms != null) 'generalTerms': generalTerms,
      if (validityDays != null) 'validityDays': validityDays,
      if (createdDate != null) 'createdDate': createdDate!.toIso8601String(),
      if (modifiedDate != null) 'modifiedDate': modifiedDate!.toIso8601String(),
      if (proposalNumber != null) 'proposalNumber': proposalNumber,
      if (status != null) 'status': status,
      if (marginRate != null) 'marginRate': marginRate,
    };
  }

  /// Crée une copie avec des modifications
  PricingProposal copyWith({
    String? title,
    String? description,
    List<PricingItem>? items,
    List<String>? paymentTerms,
    String? generalTerms,
    int? validityDays,
    DateTime? createdDate,
    DateTime? modifiedDate,
    String? proposalNumber,
    String? status,
    double? marginRate,
  }) {
    return PricingProposal(
      title: title ?? this.title,
      description: description ?? this.description,
      items: items ?? this.items,
      paymentTerms: paymentTerms ?? this.paymentTerms,
      generalTerms: generalTerms ?? this.generalTerms,
      validityDays: validityDays ?? this.validityDays,
      createdDate: createdDate ?? this.createdDate,
      modifiedDate: modifiedDate ?? this.modifiedDate,
      proposalNumber: proposalNumber ?? this.proposalNumber,
      status: status ?? this.status,
      marginRate: marginRate ?? this.marginRate,
    );
  }

  /// Ajoute un élément
  PricingProposal addItem(PricingItem item) {
    final newItems = List<PricingItem>.from(items ?? [])..add(item);
    return copyWith(
      items: newItems,
      modifiedDate: DateTime.now(),
    );
  }

  /// Supprime un élément par ID
  PricingProposal removeItem(String itemId) {
    final newItems = (items ?? []).where((item) => item.id != itemId).toList();
    return copyWith(
      items: newItems,
      modifiedDate: DateTime.now(),
    );
  }

  /// Mettre à jour un élément
  PricingProposal updateItem(PricingItem updatedItem) {
    final index = (items ?? []).indexWhere((item) => item.id == updatedItem.id);
    if (index >= 0) {
      final newItems = List<PricingItem>.from(items ?? []);
      newItems[index] = updatedItem;
      return copyWith(
        items: newItems,
        modifiedDate: DateTime.now(),
      );
    }
    return this;
  }

  /// Calcule le total HT
  double? get totalExcludingVat {
    if (items == null) return null;
    return items!.fold<double>(0.0, (sum, item) => sum + (item.amountExcludingVat ?? 0.0));
  }

  /// Calcule le total TVA
  double? get totalVat {
    if (items == null) return null;
    return items!.fold<double>(0.0, (sum, item) => sum + (item.vatAmount ?? 0.0));
  }

  /// Calcule le total TTC
  double? get totalIncludingVat {
    if (totalExcludingVat == null || totalVat == null) return null;
    return totalExcludingVat! + totalVat!;
  }

  /// Total HT formaté
  String? get formattedTotalExcludingVat => totalExcludingVat != null ? '${totalExcludingVat!.toStringAsFixed(2)} €' : null;

  /// Total TVA formaté
  String? get formattedTotalVat => totalVat != null ? '${totalVat!.toStringAsFixed(2)} €' : null;

  /// Total TTC formaté
  String? get formattedTotalIncludingVat => totalIncludingVat != null ? '${totalIncludingVat!.toStringAsFixed(2)} €' : null;

  /// Nombre total d'éléments
  int get totalItems => (items?.length ?? 0);

  /// Vérifie si la proposition est vide
  bool get isEmpty => (items?.isEmpty ?? true);

  /// Date de fin de validité
  DateTime? get expirationDate {
    if (validityDays == null || createdDate == null) return null;
    return createdDate!.add(Duration(days: validityDays!));
  }

  /// Vérifie si la proposition est toujours valide
  bool get isValid => (expirationDate == null) || (expirationDate!.isAfter(DateTime.now()));

  @override
  String toString() => 'PricingProposal(${title ?? 'null'}, $totalItems items, Total: ${formattedTotalIncludingVat ?? '0 €'})';
}
