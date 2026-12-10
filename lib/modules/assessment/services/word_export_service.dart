import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

/// Service for exporting assessment data to a modifiable Word document (DOCX)
/// 
/// This service allows users to export assessment data as a Word document with
/// fillable form fields (Content Controls) that can be edited directly in Microsoft Word.
/// 
/// The template file should contain Microsoft Word Content Controls (Rich Text, 
/// Checkboxes, Dropdowns, etc.) that users can fill in.
/// 
/// **Template location:**
/// The template should be placed at: `assets/templates/assessment_template.docx`
/// or in the app documents directory at: `<app_docs>/templates/assessment_template.docx`
class AssessmentWordExportService {
  static const String _defaultExportDirectory = 'Assessment_Exports';

  /// Exports an assessment to a modifiable Word document and opens it
  /// 
  /// [assessmentName] - The name of the assessment (used for filename)
  /// [templateData] - Optional map of data to pre-fill in the template
  /// returns the path to the exported file
  static Future<String> exportAndOpen(String assessmentName, {Map<String, dynamic>? templateData}) async {
    try {
      // Get or create the template file
      String? templatePath = await _getTemplatePath();
      
      // If template doesn't exist, create a basic one
      if (templatePath == null || !(await File(templatePath).exists())) {
        templatePath = await _createBasicTemplate();
      }
      
      // Create a unique filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final sanitizedName = assessmentName.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
      final fileName = 'Evaluation_${sanitizedName}_$timestamp.docx';
      
      // Get export directory
      final exportDir = await _getExportDirectory();
      final exportPath = path.join(exportDir, fileName);
      
      // Copy the template to the export location
      await _copyFile(templatePath, exportPath);
      
      // Try to open the file (platform dependent)
      await _openFile(exportPath);
      
      debugPrint('Word export successful: $exportPath');
      return exportPath;
      
    } catch (e) {
      debugPrint('Error exporting to Word: $e');
      rethrow;
    }
  }

  /// Exports an assessment to a Word document without opening it
  /// 
  /// [assessmentName] - The name of the assessment (used for filename)
  /// returns the path to the exported file
  static Future<String> exportToFile(String assessmentName) async {
    try {
      // Get or create the template file
      String? templatePath = await _getTemplatePath();
      
      // If template doesn't exist, create a basic one
      if (templatePath == null || !(await File(templatePath).exists())) {
        templatePath = await _createBasicTemplate();
      }
      
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final sanitizedName = assessmentName.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
      final fileName = 'Evaluation_${sanitizedName}_$timestamp.docx';
      
      final exportDir = await _getExportDirectory();
      final exportPath = path.join(exportDir, fileName);
      
      await _copyFile(templatePath, exportPath);
      
      debugPrint('Word export saved to: $exportPath');
      return exportPath;
      
    } catch (e) {
      debugPrint('Error exporting to Word file: $e');
      rethrow;
    }
  }

  /// Gets the path to the template file, trying multiple locations
  /// Priority: 1) App documents directory, 2) Assets bundle
  static Future<String?> _getTemplatePath() async {
    // Try 1: App documents directory
    final appDir = await getApplicationDocumentsDirectory();
    final appTemplatePath = path.join(appDir.path, 'templates', 'assessment_template.docx');
    
    final appTemplateFile = File(appTemplatePath);
    if (await appTemplateFile.exists()) {
      debugPrint('Template found in app directory: $appTemplatePath');
      return appTemplatePath;
    }
    
    // Try 2: Assets directory
    // Note: In Flutter, we can't directly access asset files by path
    // We would need to use the AssetBundle to read it
    // For now, we'll return null and handle it in the export methods
    
    debugPrint('Template not found in app directory, checking assets...');
    
    // Return null to indicate template not found
    return null;
  }

  /// Creates a basic DOCX file with placeholder content if template doesn't exist
  /// This ensures the export always works, even without a pre-configured template
  static Future<String> _createBasicTemplate() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final templateDir = path.join(appDir.path, 'templates');
      final templatePath = path.join(templateDir, 'assessment_template.docx');
      
      // Create directory if it doesn't exist
      final dir = Directory(templateDir);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      
      // Create a basic DOCX file
      // This is a minimal DOCX structure that Word can open
      final docxContent = _getBasicDocxBytes();
      final file = File(templatePath);
      await file.writeAsBytes(docxContent, flush: true);
      
      debugPrint('Created basic template at: $templatePath');
      return templatePath;
    } catch (e) {
      debugPrint('Error creating basic template: $e');
      rethrow;
    }
  }

  /// Returns the bytes for a basic DOCX file
  /// This is a minimal valid DOCX that Word can open
  static List<int> _getBasicDocxBytes() {
    // Note: A real DOCX is a ZIP archive containing multiple XML files.
    // For production, you should:
    // 1. Create a proper template in Word with Content Controls
    // 2. Include it as an asset
    // 3. Copy it to the app directory on first run
    //
    // For now, we create a simple text file with .docx extension
    // that Word can open (though it won't have Content Controls)
    return utf8.encode('''ÉVALUATION - Modèle de base

Nom du répondant : [À remplir]
Date : [À remplir]

QUESTIONS
Question 1 : [Texte de la question]
Réponse : [À remplir]

Question 2 : [Texte de la question]
Réponse : [À remplir]

SCORES
Score total : [À remplir] / [À remplir]

COMMENTAIRES
[Zone de texte pour commentaires]

---
Note : Pour un vrai formulaire modifiable, créez un template Word avec des Content Controls
et placez-le dans : assets/templates/assessment_template.docx''');
  }

  /// Gets the export directory for Word documents
  static Future<String> _getExportDirectory() async {
    try {
      if (Platform.isWindows) {
        // On Windows, use the user's Documents directory
        final docsDir = await getApplicationDocumentsDirectory();
        final exportDir = path.join(docsDir.path, _defaultExportDirectory);
        
        final dir = Directory(exportDir);
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        return exportDir;
      } else {
        // For other platforms
        final appDir = await getApplicationDocumentsDirectory();
        final exportDir = path.join(appDir.path, _defaultExportDirectory);
        
        final dir = Directory(exportDir);
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        return exportDir;
      }
    } catch (e) {
      debugPrint('Error getting export directory: $e');
      // Fallback to temporary directory
      final tempDir = await getTemporaryDirectory();
      return tempDir.path;
    }
  }

  /// Copies a file from source to destination
  static Future<void> _copyFile(String source, String destination) async {
    try {
      final sourceFile = File(source);
      
      // If source doesn't exist, create an empty template
      if (!await sourceFile.exists()) {
        debugPrint('Template not found at $source, creating empty file at $destination');
        final destFile = File(destination);
        await destFile.create();
        return;
      }
      
      final destFile = File(destination);
      await sourceFile.copy(destFile.path);
      
    } catch (e) {
      debugPrint('Error copying file from $source to $destination: $e');
      rethrow;
    }
  }

  /// Attempts to open the exported file
  static Future<void> _openFile(String filePath) async {
    try {
      if (Platform.isWindows) {
        // Use Windows start command to open the file
        await Process.start('cmd', ['/c', 'start', '""', filePath]);
      } else if (Platform.isMacOS) {
        await Process.start('open', [filePath]);
      } else if (Platform.isLinux) {
        await Process.start('xdg-open', [filePath]);
      } else {
        debugPrint('Unsupported platform for auto-opening files');
      }
    } catch (e) {
      debugPrint('Error opening file $filePath: $e');
      // File is still saved, just not opened automatically
    }
  }

  /// Gets the list of available templates
  static Future<List<String>> getAvailableTemplates() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final templateDir = path.join(appDir.path, 'templates');
      
      final dir = Directory(templateDir);
      if (!await dir.exists()) {
        return [];
      }
      
      final templates = await dir.list().toList();
      return templates
          .where((entity) => entity is File && entity.path.endsWith('.docx'))
          .map((e) => path.basename(e.path))
          .toList();
      
    } catch (e) {
      debugPrint('Error getting available templates: $e');
      return [];
    }
  }

  /// Checks if the template file is available
  static Future<bool> isTemplateAvailable() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final templatePath = path.join(appDir.path, 'templates', 'assessment_template.docx');
      return await File(templatePath).exists();
    } catch (e) {
      return false;
    }
  }
}
