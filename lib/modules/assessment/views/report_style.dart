/// Couleurs communes au rapport affiché et au PDF.
library;

/// Teintes catégorielles, dans un ordre lisible par les daltoniens.
const categoricalColors = [
  0x257DE0,
  0xF47230,
  0x00B894,
  0xF2A600,
  0xEE7FAC,
  0x008A17,
  0x6A4CE2,
  0xEC4647,
];

/// Dégradé d'une seule teinte, du clair au foncé.
const sequentialColors = [
  0xDBEAFB,
  0xA9CBF4,
  0x6FA8EC,
  0x257DE0,
  0x17508F,
  0x0D2F57,
];

const barColor = 0x257DE0;
const trackColor = 0xEEEEEE;

int _sequentialIndex(double ratio) =>
    (ratio.clamp(0, 1) * (sequentialColors.length - 1)).round();

/// Couleur d'une catégorie parmi [count].
int categoryColor(int index, int count, {required bool ordered}) => ordered
    ? sequentialColors[_sequentialIndex(
        count <= 1 ? 1 : index / (count - 1),
      )]
    : categoricalColors[index % categoricalColors.length];

/// Couleur d'une case de carte de chaleur et besoin d'un texte blanc.
(int, bool) heatColor(double value, double min, double max) {
  final index = _sequentialIndex((value - min) / (max - min));
  return (sequentialColors[index], index >= 3);
}
