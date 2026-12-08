import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:equatable/equatable.dart';

/// Image associée à un projet
/// Stocke le binaire en base64 pour le stockage en BDD (Hive)
class ProjectImage extends Equatable {
  /// ID unique de l'image
  final String? id;

  /// Nom de l'image
  final String? name;

  /// Données binaires de l'image (encodées en base64)
  final String? base64Data;

  /// Date d'ajout
  final DateTime? addedDate;

  /// Description (optionnelle)
  final String? description;

  /// Type MIME de l'image
  final String? mimeType;

  /// Taille de l'image en octets
  final int? sizeBytes;

  /// Position dans la galerie (pour l'ordre d'affichage)
  final int? position;

  /// Catégorie (état des lieux, solution proposée, etc.)
  final String? category;

  /// Sous-dossier dans l'arborescence projet
  final String? subfolder;

  /// Chemin du fichier sur le disque (une fois l'image sortie de la base)
  final String? filePath;

  const ProjectImage({
    this.id,
    this.name,
    this.base64Data,
    this.mimeType,
    this.sizeBytes,
    this.addedDate,
    this.description,
    this.position,
    this.category,
    this.subfolder,
    this.filePath,
  });

  @override
  List<Object?> get props => [
    id,
    name,
    base64Data,
    mimeType,
    sizeBytes,
    addedDate,
    description,
    position,
    category,
    subfolder,
    filePath,
  ];

  /// Crée une image à partir d'un JSON
  factory ProjectImage.fromJson(Map<String, dynamic> json) {
    return ProjectImage(
      id: json['id'] as String?,
      name: json['name'] as String? ?? '',
      base64Data: json['base64Data'] as String? ?? '',
      mimeType: json['mimeType'] as String? ?? 'image/jpeg',
      sizeBytes: json['sizeBytes'] as int? ?? 0,
      addedDate: json['addedDate'] != null
          ? DateTime.parse(json['addedDate'] as String)
          : null,
      description: json['description'] as String?,
      position: json['position'] as int? ?? 0,
      category: json['category'] as String? ?? 'general',
      subfolder: json['subfolder'] as String?,
      filePath: json['filePath'] as String?,
    );
  }

  /// Convertit en JSON
  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (base64Data != null) 'base64Data': base64Data,
      if (mimeType != null) 'mimeType': mimeType,
      if (sizeBytes != null) 'sizeBytes': sizeBytes,
      if (addedDate != null) 'addedDate': addedDate!.toIso8601String(),
      if (description != null) 'description': description,
      if (position != null) 'position': position,
      if (category != null) 'category': category,
      if (subfolder != null) 'subfolder': subfolder,
      if (filePath != null) 'filePath': filePath,
    };
  }

  /// Crée une copie avec des modifications
  ProjectImage copyWith({
    String? id,
    String? name,
    String? base64Data,
    String? mimeType,
    int? sizeBytes,
    DateTime? addedDate,
    String? description,
    int? position,
    String? category,
    String? subfolder,
    String? filePath,
  }) {
    return ProjectImage(
      id: id ?? this.id,
      name: name ?? this.name,
      base64Data: base64Data ?? this.base64Data,
      mimeType: mimeType ?? this.mimeType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      addedDate: addedDate ?? this.addedDate,
      description: description ?? this.description,
      position: position ?? this.position,
      category: category ?? this.category,
      subfolder: subfolder ?? this.subfolder,
      filePath: filePath ?? this.filePath,
    );
  }

  /// Obtient l'extension du fichier
  String get fileExtension {
    switch (mimeType) {
      case 'image/jpeg':
      case 'image/jpg':
        return 'jpg';
      case 'image/png':
        return 'png';
      case 'image/gif':
        return 'gif';
      case 'image/webp':
        return 'webp';
      default:
        return 'img';
    }
  }

  /// Convertit les données base64 en Uint8List
  Uint8List get bytes {
    try {
      if ((base64Data == null || base64Data!.isEmpty) && filePath != null) {
        final file = File(filePath!);
        return file.existsSync() ? file.readAsBytesSync() : Uint8List(0);
      }
      if (base64Data == null) return Uint8List(0);
      // Retirer le préfixe data:... si présent
      final data = base64Data!.contains(',')
          ? base64Data!.split(',').last
          : base64Data!;
      return base64.decode(data);
    } catch (e) {
      return Uint8List(0);
    }
  }

  /// Vérifie si l'image est valide
  bool get isValid =>
      ((base64Data?.isNotEmpty ?? false) || (filePath?.isNotEmpty ?? false)) &&
      (mimeType?.isNotEmpty ?? false);

  /// Obtient la taille en Ko
  double? get sizeKB => sizeBytes != null ? sizeBytes! / 1024 : null;

  /// Obtient la taille en Mo
  double? get sizeMB => sizeKB != null ? sizeKB! / 1024 : null;

  /// Affiche la taille de manière lisible
  String get displaySize {
    if (sizeMB != null && sizeMB! >= 1) {
      return '${sizeMB!.toStringAsFixed(2)} Mo';
    } else if (sizeKB != null && sizeKB! >= 1) {
      return '${sizeKB!.toStringAsFixed(2)} Ko';
    } else {
      return '${sizeBytes ?? 0} octets';
    }
  }

  /// Crée une ProjectImage depuis des bytes
  static ProjectImage fromBytes({
    required Uint8List bytes,
    required String name,
    required String mimeType,
    String? description,
    String? category,
    String? subfolder,
    int position = 0,
  }) {
    final base64 = base64Encode(bytes);
    return ProjectImage(
      name: name,
      base64Data: base64,
      mimeType: mimeType,
      sizeBytes: bytes.length,
      description: description,
      category: category ?? 'general',
      subfolder: subfolder,
      position: position,
    );
  }

  @override
  String toString() => 'ProjectImage($name, $mimeType, $displaySize)';
}
