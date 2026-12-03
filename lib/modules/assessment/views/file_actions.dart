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
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final path = await FilePicker.saveFile(
      dialogTitle: 'Enregistrer',
      fileName:
          '${fileName.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_')}.$extension',
      type: FileType.custom,
      allowedExtensions: [extension],
      bytes: Uint8List.fromList(utf8.encode(content)),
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
