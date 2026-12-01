import 'package:flutter/material.dart';

import '../modules/ssdm/ssdm_module.dart';
import '../modules/technical_products/technical_products_module.dart';
import '../modules/wuect/wuect_module.dart';
import '../modules/wuect_easy/wuect_easy_module.dart';
import '../modules/assessment/sebae_module.dart';
import '../modules/one2one/one2one_module.dart';
import '../modules/project/project_sebae_module.dart';
import 'module.dart';

/// Registre des modules de la plateforme Sebae.
///
/// Pour ajouter un nouveau module, il suffit de le déclarer ici.
abstract final class ModuleRegistry {
  static List<SebaeModule> get all => [
    ssdmModule,
    wuectModule,
    wuectEasyModule,
    technicalProductsModule,
    one2OneModule,
    assessmentModule,
    projectModule,
    const SebaeModule(
      id: 'maintenance',
      name: 'Contrat Maintenance',
      description: 'Gestion des contrats de maintenance - à venir.',
      icon: Icons.build_outlined,
    ),
  ];
}
