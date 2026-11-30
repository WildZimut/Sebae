import 'package:flutter/material.dart';
import '../../core/module.dart';
import 'views/project_list.dart';

/// Déclaration du module Gestion de Projet pour l'intégration dans le ModuleRegistry.
///
/// Ce module permet de créer et gérer des projets complets avec :
/// - Identification du projet (IV, Client, Nom de l'affaire)
/// - Objectif du projet
/// - État des lieux de la solution en place (texte, images, documents)
/// - Solution proposée (texte, images, documents)
/// - Proposition tarifaire et planning avec diagramme de GANTT
/// - Création automatique de l'architecture de dossiers
const SebaeModule projectModule = SebaeModule(
  id: 'project',
  name: 'Gestion de Projet',
  description:
      'Création et gestion de projets avec documentation complète, '
      'images, diagramme de GANTT et proposition tarifaire',
  icon: Icons.folder,
  builder: _buildProjectHome,
);

Widget _buildProjectHome(BuildContext context) => const ProjectList();
