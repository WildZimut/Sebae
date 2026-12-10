import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../models/answer.dart';
import '../models/assessment_structure.dart';
import '../models/question.dart';
import '../models/question_type.dart';
import '../models/user_assessment.dart';
import 'scoring_service.dart';
import 'word_form_builder.dart';

const _w = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const _w14 = 'http://schemas.microsoft.com/office/word/2010/wordml';

/// Identifiants mémorisés dans un formulaire Word exporté par l'application.
class WordImportMeta {
  const WordImportMeta({required this.templateId, required this.assessmentId});

  final String templateId;
  final String assessmentId;
}

/// Résultat de la lecture d'un formulaire Word complété.
class WordImportResult {
  const WordImportResult({
    required this.response,
    required this.warnings,
    required this.answered,
  });

  final UserAssessment response;

  /// Points à vérifier (cases en trop, nombre illisible...).
  final List<String> warnings;

  /// Nombre de questions pour lesquelles une réponse a été trouvée.
  final int answered;
}

/// Relit un fichier produit par [WordFormBuilder] et complété dans Word.
///
/// La lecture s'appuie sur les balises des contrôles de contenu (et non sur
/// la mise en page) : le répondant peut donc modifier le document sans casser
/// l'import.
class WordFormReader {
  const WordFormReader._();

  /// Lit les identifiants du formulaire. Lève une [FormatException] si le
  /// fichier n'est pas un formulaire exporté par l'application.
  static WordImportMeta readMeta(Uint8List bytes) {
    final doc = _part(_open(bytes), 'word/settings.xml');
    final vars = <String, String>{
      for (final e in doc.findAllElements('docVar', namespace: _w))
        e.getAttribute('name', namespace: _w) ?? '':
            e.getAttribute('val', namespace: _w) ?? '',
    };
    if (!vars.containsKey('sebae_format')) {
      throw const FormatException(
        'Ce fichier n’a pas été exporté par Sebae (formulaire à remplir).',
      );
    }
    return WordImportMeta(
      templateId: vars['sebae_template'] ?? '',
      assessmentId: vars['sebae_assessment'] ?? '',
    );
  }

  /// Lit les réponses du document. Avec [into], la réponse existante est
  /// mise à jour ; sinon un brouillon est créé pour le modèle [templateId].
  static WordImportResult read(
    Uint8List bytes,
    AssessmentStructure structure, {
    String templateId = '',
    UserAssessment? into,
  }) {
    final doc = _part(_open(bytes), 'word/document.xml');

    final byQuestion = <String, List<_Control>>{};
    String ivName = '';
    DateTime? date;
    for (final sdt in doc.findAllElements('sdt', namespace: _w)) {
      final control = _Control.parse(sdt);
      if (control == null) continue;
      final qid = control.params['q'];
      if (qid != null) {
        byQuestion.putIfAbsent(qid, () => []).add(control);
      } else if (control.params['meta'] == 'iv') {
        ivName = control.text.trim();
      } else if (control.params['meta'] == 'date') {
        date = control.date;
      }
    }

    final warnings = <String>[];
    final response =
        into ??
        UserAssessment(
          userId: 'user_${DateTime.now().millisecondsSinceEpoch}',
          templateId: templateId,
        );

    var number = 0;
    var answered = 0;
    for (final section in structure.themes) {
      for (final q in section.questions) {
        number++;
        final controls = byQuestion[q.id];
        if (controls == null) continue;
        final answer = _answerFor(q, controls, (message) {
          warnings.add('Question $number : $message');
        });
        response.setAnswer(section.id, q.id, answer);
        if (answer != null) answered++;
      }
    }

    if (ivName.isNotEmpty) response.ivName = ivName;
    if (date != null) response.assessmentDate = date;
    return WordImportResult(
      response: response,
      warnings: warnings,
      answered: answered,
    );
  }

  // ---------------------------------------------------------------------------

  static Archive _open(Uint8List bytes) {
    try {
      return ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw const FormatException('Ce fichier n’est pas un document Word.');
    }
  }

  static XmlDocument _part(Archive archive, String name) {
    final file = archive.findFile(name);
    if (file == null) {
      throw const FormatException('Ce fichier n’est pas un document Word.');
    }
    return XmlDocument.parse(utf8.decode(file.content as List<int>));
  }

  static Answer? _answerFor(
    Question q,
    List<_Control> controls,
    void Function(String) warn,
  ) {
    // Contrôle principal : celui qui ne porte ni option, ni ligne, ni colonne.
    _Control? main;
    for (final c in controls) {
      if (!c.params.keys.any(_partKeys.contains)) {
        main = c;
        break;
      }
    }

    switch (q.type) {
      case QuestionType.text:
        final text = main?.text.trim() ?? '';
        return text.isEmpty ? null : TextAnswer(text);

      case QuestionType.number:
        final text = main?.text.trim() ?? '';
        if (text.isEmpty) return null;
        final value = _number(text);
        if (value == null) {
          warn('« $text » n’est pas un nombre, la réponse est ignorée.');
          return null;
        }
        return NumberAnswer(value);

      case QuestionType.date:
        final date = main?.date;
        return date == null ? null : TextAnswer(date.toIso8601String());

      case QuestionType.boolean:
        final yes = controls.any(
          (c) => c.params['o'] == 'true' && c.checked,
        );
        final no = controls.any((c) => c.params['o'] == 'false' && c.checked);
        if (yes && no) {
          warn('« Oui » et « Non » sont cochés, la réponse est ignorée.');
          return null;
        }
        if (!yes && !no) return null;
        return BooleanAnswer(yes);

      case QuestionType.select:
        final chosen = _choices(q, controls);
        if (main != null && main.text.trim().isNotEmpty) {
          return SelectAnswer(main.text.trim());
        }
        if (chosen.isEmpty) return null;
        if (chosen.length > 1) {
          warn(
            'plusieurs cases cochées pour un choix unique, '
            '« ${chosen.first} » est conservé.',
          );
        }
        return SelectAnswer(chosen.first);

      case QuestionType.multiselect:
      case QuestionType.checkbox:
        final chosen = _choices(q, controls);
        if (chosen.isEmpty) return null;
        return q.type == QuestionType.checkbox
            ? CheckboxAnswer(chosen)
            : MultiSelectAnswer(chosen);

      case QuestionType.scale:
      case QuestionType.rating:
        final value = int.tryParse(main?.text.trim() ?? '');
        return value == null ? null : ScaleAnswer(value);

      case QuestionType.ranking:
        final options = WordFormBuilder.cleanList(q.options);
        final ranks = <String, int>{};
        for (final c in controls) {
          final index = int.tryParse(c.params['o'] ?? '');
          final rank = int.tryParse(c.text.trim());
          if (index == null ||
              rank == null ||
              index < 0 ||
              index >= options.length) {
            continue;
          }
          ranks[options[index]] = rank;
        }
        if (ranks.isEmpty) return null;
        if (ranks.values.toSet().length != ranks.length) {
          warn('plusieurs éléments ont le même rang.');
        }
        return RankingAnswer(ranks);

      case QuestionType.likert:
        final statements = WordFormBuilder.cleanList(q.statements);
        final options = WordFormBuilder.cleanList(q.options);
        final picked = <String, String>{};
        for (final c in controls) {
          if (!c.checked) continue;
          final s = int.tryParse(c.params['s'] ?? '');
          final o = int.tryParse(c.params['o'] ?? '');
          if (s == null ||
              o == null ||
              s < 0 ||
              s >= statements.length ||
              o < 0 ||
              o >= options.length) {
            continue;
          }
          if (picked.containsKey(statements[s])) {
            warn(
              'plusieurs cases cochées sur la ligne « ${statements[s]} », '
              'la première est conservée.',
            );
            continue;
          }
          picked[statements[s]] = options[o];
        }
        return picked.isEmpty ? null : LikertAnswer(picked);

      case QuestionType.table:
        return _table(q, controls);
    }
  }

  /// Options cochées, puis le texte de « Autre ».
  static List<String> _choices(Question q, List<_Control> controls) {
    final options = WordFormBuilder.cleanList(q.options);
    final chosen = <String>[];
    for (final c in controls) {
      final index = int.tryParse(c.params['o'] ?? '');
      if (index != null &&
          c.isCheckbox &&
          c.checked &&
          index >= 0 &&
          index < options.length) {
        chosen.add(options[index]);
      }
    }
    final otherChecked = controls.any(
      (c) => c.params.containsKey('other') && c.checked,
    );
    for (final c in controls) {
      if (c.params.containsKey('othertext')) {
        final text = c.text.trim();
        if (text.isNotEmpty && (otherChecked || chosen.isEmpty)) {
          chosen.add(text);
        }
      }
    }
    return chosen;
  }

  static Answer? _table(Question q, List<_Control> controls) {
    final columns = [
      for (final c in q.columns ?? const <TableColumn>[])
        if (c.name.trim().isNotEmpty) c,
    ];
    if (columns.isEmpty) return null;
    final fixed = Scoring.fixedRows(q);

    final cells = <int, Map<int, List<_Control>>>{};
    for (final c in controls) {
      final r = int.tryParse(c.params['r'] ?? '');
      final col = int.tryParse(c.params['c'] ?? '');
      if (r == null || col == null || col < 0 || col >= columns.length) {
        continue;
      }
      cells.putIfAbsent(r, () => {}).putIfAbsent(col, () => []).add(c);
    }

    final rows = <Map<String, dynamic>>[];
    final lastRow = cells.keys.fold<int>(-1, (a, b) => a > b ? a : b);
    final count = lastRow + 1 > fixed.length ? lastRow + 1 : fixed.length;
    for (var r = 0; r < count; r++) {
      final row = <String, dynamic>{if (r < fixed.length) ...fixed[r]};
      var touched = false;
      for (var col = 0; col < columns.length; col++) {
        final cs = cells[r]?[col];
        if (cs == null) continue;
        final value = _cellValue(columns[col], cs);
        if (value != null) {
          row[columns[col].name] = value;
          touched = true;
        }
      }
      // Les lignes imposées gardent leur rang ; les autres ne sont conservées
      // que si le répondant y a saisi quelque chose.
      if (r < fixed.length || touched) rows.add(row);
    }
    final any = [
      for (var r = 0; r < rows.length; r++)
        if (Scoring.rowTouched(q, r, rows[r])) r,
    ];
    return any.isEmpty ? null : TableAnswer(rows);
  }

  static Object? _cellValue(TableColumn column, List<_Control> cs) {
    switch (column.type) {
      case QuestionType.boolean:
        return cs.any((c) => c.checked) ? true : null;
      case QuestionType.multiselect:
      case QuestionType.checkbox:
        final options = WordFormBuilder.cleanList(column.options);
        final chosen = <String>[];
        for (final c in cs) {
          final index = int.tryParse(c.params['o'] ?? '');
          if (index != null && c.checked && index < options.length) {
            chosen.add(options[index]);
          }
        }
        return chosen.isEmpty ? null : chosen;
      case QuestionType.number:
        final text = cs.first.text.trim();
        return text.isEmpty ? null : (_number(text) ?? text);
      case QuestionType.scale:
      case QuestionType.rating:
        return int.tryParse(cs.first.text.trim());
      case QuestionType.date:
        return cs.first.date?.toIso8601String();
      default:
        final text = cs.first.text.trim();
        return text.isEmpty ? null : text;
    }
  }

  static num? _number(String text) {
    final value = double.tryParse(
      text.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.'),
    );
    if (value == null || value.isNaN || value.isInfinite) return null;
    return value == value.roundToDouble() && value.abs() < 1e15
        ? value.toInt()
        : value;
  }

  /// Clés de balise qui désignent une partie de la réponse (option, ligne...).
  static const _partKeys = {'o', 's', 'r', 'c', 'other', 'othertext'};
}

/// Contrôle de contenu relu dans le document.
class _Control {
  _Control({
    required this.params,
    required this.text,
    required this.isCheckbox,
    required this.checked,
    required this.date,
  });

  final Map<String, String> params;
  final String text;
  final bool isCheckbox;
  final bool checked;
  final DateTime? date;

  static _Control? parse(XmlElement sdt) {
    final pr = sdt.getElement('sdtPr', namespace: _w);
    final tag = pr
        ?.getElement('tag', namespace: _w)
        ?.getAttribute('val', namespace: _w);
    if (pr == null || tag == null || tag.isEmpty) return null;

    final params = <String, String>{};
    for (final part in tag.split(';')) {
      final i = part.indexOf('=');
      if (i < 0) {
        params[part] = '';
      } else {
        params[part.substring(0, i)] = part.substring(i + 1);
      }
    }

    final content = sdt.getElement('sdtContent', namespace: _w);
    final placeholder = pr.getElement('showingPlcHdr', namespace: _w) != null;
    final text = placeholder || content == null ? '' : _plainText(content);

    final checkbox = pr.getElement('checkbox', namespace: _w14);
    var checked = false;
    if (checkbox != null) {
      final v = checkbox
          .getElement('checked', namespace: _w14)
          ?.getAttribute('val', namespace: _w14);
      checked = v == '1' || v == 'true';
    }

    DateTime? date;
    final dateElement = pr.getElement('date', namespace: _w);
    if (dateElement != null && !placeholder) {
      date = _date(dateElement.getAttribute('fullDate', namespace: _w)) ??
          _date(text);
    }

    return _Control(
      params: params,
      text: text,
      isCheckbox: checkbox != null,
      checked: checked,
      date: date,
    );
  }

  /// Texte d'un contrôle : les runs bout à bout, retours à la ligne compris.
  static String _plainText(XmlElement content) {
    final out = StringBuffer();
    for (final e in content.descendantElements) {
      if (e.name.namespaceUri != _w) continue;
      switch (e.name.local) {
        case 't':
          out.write(e.innerText);
        case 'br':
          out.write('\n');
        case 'tab':
          out.write('\t');
      }
    }
    return out.toString();
  }

  /// Date au format AAAA-MM-JJ (valeur Word) ou JJ/MM/AAAA (texte affiché).
  static DateTime? _date(String? raw) {
    if (raw == null) return null;
    final iso = RegExp(r'(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
    if (iso != null) {
      return DateTime(
        int.parse(iso.group(1)!),
        int.parse(iso.group(2)!),
        int.parse(iso.group(3)!),
      );
    }
    final fr = RegExp(r'(\d{1,2})/(\d{1,2})/(\d{4})').firstMatch(raw);
    if (fr != null) {
      return DateTime(
        int.parse(fr.group(3)!),
        int.parse(fr.group(2)!),
        int.parse(fr.group(1)!),
      );
    }
    return null;
  }
}
