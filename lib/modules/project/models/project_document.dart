import 'package:equatable/equatable.dart';

/// Type de document
enum DocumentType {
  pdf,
  word,
  excel,
  text,
  other,
  unknown,
}

/// Extension de fichier pour chaque type
extension DocumentTypeExtension on DocumentType {
  String get extension {
    switch (this) {
      case DocumentType.pdf:
        return 'pdf';
      case DocumentType.word:
        return 'docx';
      case DocumentType.excel:
        return 'xlsx';
      case DocumentType.text:
        return 'txt';
      case DocumentType.other:
      case DocumentType.unknown:
        return '';
    }
  }

  /// Icône associée
  String get icon {
    switch (this) {
      case DocumentType.pdf:
        return 'assets/icons/pdf.png';
      case DocumentType.word:
        return 'assets/icons/word.png';
      case DocumentType.excel:
        return 'assets/icons/excel.png';
      case DocumentType.text:
        return 'assets/icons/text.png';
      case DocumentType.other:
      case DocumentType.unknown:
        return 'assets/icons/file.png';
    }
  }

  /// Couleur associée
  int get colorValue {
    switch (this) {
      case DocumentType.pdf:
        return 0xFFF44336; // Rouge
      case DocumentType.word:
        return 0xFF2196F3; // Bleu
      case DocumentType.excel:
        return 0xFF4CAF50; // Vert
      case DocumentType.text:
        return 0xFF9E9E9E; // Gris
      case DocumentType.other:
      case DocumentType.unknown:
        return 0xFF607D8B; // Bleu gris
    }
  }

  /// Détermine le type à partir de l'extension
  static DocumentType fromExtension(String extension) {
    switch (extension.toLowerCase()) {
      case 'pdf':
        return DocumentType.pdf;
      case 'doc':
      case 'docx':
        return DocumentType.word;
      case 'xls':
      case 'xlsx':
        return DocumentType.excel;
      case 'txt':
        return DocumentType.text;
      default:
        return DocumentType.other;
    }
  }

  /// Détermine le type à partir du MIME type
  static DocumentType fromMimeType(String mimeType) {
    switch (mimeType.toLowerCase()) {
      case 'application/pdf':
        return DocumentType.pdf;
      case 'application/msword':
      case 'application/vnd.openxmlformats-officedocument.wordprocessingml.document':
        return DocumentType.word;
      case 'application/vnd.ms-excel':
      case 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet':
        return DocumentType.excel;
      case 'text/plain':
        return DocumentType.text;
      default:
        return DocumentType.other;
    }
  }

  /// Convertit en JSON
  String toJsonString() {
    return toString().split('.').last;
  }

  /// Crée depuis JSON
  static DocumentType fromJsonString(String value) {
    switch (value) {
      case 'pdf':
        return DocumentType.pdf;
      case 'word':
        return DocumentType.word;
      case 'excel':
        return DocumentType.excel;
      case 'text':
        return DocumentType.text;
      case 'other':
        return DocumentType.other;
      default:
        return DocumentType.unknown;
    }
  }
}

/// Document associé à un projet
/// Stocke uniquement le lien/chemin vers le document (pas le contenu)
class ProjectDocument extends Equatable {
  /// ID unique du document
  final String? id;

  /// Nom du document
  final String? name;

  /// Chemin local ou URL vers le document
  final String? path;

  /// Type de document
  final DocumentType? type;

  /// Date d'ajout
  final DateTime? addedDate;

  /// Description (optionnelle)
  final String? description;

  /// Taille du fichier en octets (optionnelle)
  final int? fileSize;

  /// Catégorie de document (pour organisation)
  final String? category;

  /// Sous-dossier dans l'arborescence projet
  final String? subfolder;

  const ProjectDocument({
    this.id,
    this.name,
    this.path,
    this.type,
    this.addedDate,
    this.description,
    this.fileSize,
    this.category,
    this.subfolder,
  });

  @override
  List<Object?> get props => [
    id,
    name,
    path,
    type,
    addedDate,
    description,
    fileSize,
    category,
    subfolder,
  ];

  /// Crée un document à partir d'un JSON
  factory ProjectDocument.fromJson(Map<String, dynamic> json) {
    return ProjectDocument(
      id: json['id'] as String?,
      name: json['name'] as String? ?? '',
      path: json['path'] as String? ?? '',
      type: DocumentTypeExtension.fromJsonString(
        json['type'] as String? ?? 'unknown',
      ),
      addedDate: json['addedDate'] != null
          ? DateTime.parse(json['addedDate'] as String)
          : null,
      description: json['description'] as String?,
      fileSize: json['fileSize'] as int?,
      category: json['category'] as String?,
      subfolder: json['subfolder'] as String?,
    );
  }

  /// Convertit en JSON
  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (path != null) 'path': path,
      if (type != null) 'type': type!.toJsonString(),
      if (addedDate != null) 'addedDate': addedDate!.toIso8601String(),
      if (description != null) 'description': description,
      if (fileSize != null) 'fileSize': fileSize,
      if (category != null) 'category': category,
      if (subfolder != null) 'subfolder': subfolder,
    };
  }

  /// Crée une copie avec des modifications
  ProjectDocument copyWith({
    String? id,
    String? name,
    String? path,
    DocumentType? type,
    DateTime? addedDate,
    String? description,
    int? fileSize,
    String? category,
    String? subfolder,
  }) {
    return ProjectDocument(
      id: id ?? this.id,
      name: name ?? this.name,
      path: path ?? this.path,
      type: type ?? this.type,
      addedDate: addedDate ?? this.addedDate,
      description: description ?? this.description,
      fileSize: fileSize ?? this.fileSize,
      category: category ?? this.category,
      subfolder: subfolder ?? this.subfolder,
    );
  }

  /// Obtient l'extension du fichier
  String? get fileExtension {
    if (path == null) return null;
    final parts = path!.split('.');
    if (parts.length > 1) {
      return parts.last.toLowerCase();
    }
    return '';
  }

  /// Obtient le nom sans extension
  String? get nameWithoutExtension {
    if (name == null) return null;
    final parts = name!.split('.');
    if (parts.length > 1) {
      return parts.sublist(0, parts.length - 1).join('.');
    }
    return name;
  }

  /// Vérifie si le document est local
  bool get isLocal => (path?.startsWith('http://') == false) && (path?.startsWith('https://') == false);

  /// Vérifie si le document est une URL
  bool get isUrl => (path?.startsWith('http://') == true) || (path?.startsWith('https://') == true);

  /// Obtient le nom de l'icône
  String? get iconName => type?.icon;

  /// Obtient la couleur
  int? get color => type?.colorValue;

  /// Affiche le chemin pour l'UI
  String? get displayPath {
    if (path == null) return null;
    if (isUrl) {
      // Extraire le nom de domaine
      final uri = Uri.tryParse(path!);
      if (uri != null) {
        return uri.host;
      }
    }
    // Pour les chemins locaux, afficher le dossier parent
    final parts = path!.split('/');
    if (parts.length > 1) {
      return parts[parts.length - 2];
    }
    return path;
  }

  @override
  String toString() => 'ProjectDocument(${name ?? 'null'}, ${type?.toString() ?? 'null'})';
}
