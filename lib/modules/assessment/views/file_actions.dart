import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

/// Enregistre un fichier texte choisi par l'utilisateur.
Future<void> saveTextFile(
  BuildContext context, {
  required String fileName,
  required String extension,
  required String mimeType,
  required String content,
}) => saveBytesFile(
  context,
  fileName: fileName,
  extension: extension,
  mimeType: mimeType,
  bytes: Uint8List.fromList(utf8.encode(content)),
);

/// Enregistre un fichier binaire choisi par l'utilisateur.
Future<void> saveBytesFile(
  BuildContext context, {
  required String fileName,
  required String extension,
  required String mimeType,
  required Uint8List bytes,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final path = await FilePicker.saveFile(
      dialogTitle: 'Enregistrer',
      fileName:
          '${fileName.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_')}.$extension',
      type: FileType.custom,
      allowedExtensions: [extension],
      bytes: bytes,
      mimeType: mimeType,
    );
    if (path != null) {
      messenger.showSnackBar(SnackBar(content: Text('Enregistré : $path')));
    }
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Export impossible : $e')));
  }
}

/// Lit un fichier JSON choisi par l'utilisateur, ou `null` si annulé.
Future<String?> pickJsonFile() async {
  final result = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['json'],
  );
  if (result.isEmpty) return null;
  final path = result.first.path;
  return path == null ? null : File(path).readAsString();
}

/// Lit un document Word (.docx) choisi par l'utilisateur, ou `null` si annulé.
Future<Uint8List?> pickDocxBytes() async {
  final result = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['docx'],
  );
  if (result.isEmpty) return null;
  final path = result.first.path;
  return path == null ? null : File(path).readAsBytes();
}
