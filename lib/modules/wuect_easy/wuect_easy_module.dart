import 'package:flutter/material.dart';

import '../../core/module.dart';
import 'screens/wuect_easy_list_screen.dart';

const SebaeModule wuectEasyModule = SebaeModule(
  id: 'wuect_easy',
  name: 'WUECTeasy',
  description: 'Comparatif énergétique simplifié à partir des puissances, heures de fonctionnement et prix de l’électricité.',
  icon: Icons.bolt_outlined,
  builder: _buildWuectEasyHome,
);

Widget _buildWuectEasyHome(BuildContext context) {
  return const WuectEasyListScreen();
}
