import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../models/answer.dart';
import '../models/assessment_structure.dart';
import '../models/question.dart';
import '../models/question_type.dart';
import '../models/user_assessment.dart';
import 'scoring_service.dart';

/// Génère un vrai formulaire Word (.docx) à partir d'un formulaire du module.
///
/// Le document contient des contrôles de contenu Word : cases à cocher,
/// pseudo-boutons radio (cases rondes), listes déroulantes, sélecteurs de date
/// et zones de texte. Le répondant peut ainsi le compléter dans Word, sans
/// l'application. Si [response] est fournie, les réponses déjà saisies sont
/// pré-remplies.
///
/// Chaque contrôle porte une balise (`w:tag`) de la forme
/// `q=<id question>;o=<n° d'option>` ... : elle permet de relire le fichier
/// complété (import) sans dépendre de la mise en page.
///
/// Limite de Word : il n'existe pas de vrai bouton radio. Les choix uniques
/// sont donc des cases rondes (●/○) qu'il faut cocher une seule fois ; pour
/// une réponse strictement exclusive, cocher l'option « liste déroulante »
/// de la question dans l'éditeur.
class WordFormBuilder {
  WordFormBuilder(this.structure, {this.response, this.templateId = ''});

  final AssessmentStructure structure;
  final UserAssessment? response;

  /// Modèle d'origine, mémorisé dans le fichier pour l'import (une réponse
  /// porte déjà le sien).
  final String templateId;

  int _nextId = 1000;
  final Map<String, int> _numbers = {};

  // Largeur utile d'une page A4 avec des marges de 2 cm (en twips).
  static const int _pageWidth = 9638;

  static const _primary = '1F4E9C';
  static const _grey = '808080';

  Uint8List build() {
    final document = _documentXml();
    final files = <String, String>{
      '[Content_Types].xml': _contentTypes,
      '_rels/.rels': _rootRels,
      'word/document.xml': document,
      'word/_rels/document.xml.rels': _documentRels,
      'word/styles.xml': _styles,
      'word/settings.xml': _settings(),
      'word/footer1.xml': _footer,
    };
    final archive = Archive();
    files.forEach((name, content) {
      final bytes = utf8.encode(content);
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    });
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  // ---------------------------------------------------------------------------
  // Document
  // ---------------------------------------------------------------------------

  String _documentXml() {
    var n = 0;
    for (final section in structure.themes) {
      for (final q in section.questions) {
        _numbers[q.id] = ++n;
      }
    }

    final body = StringBuffer();
    final title = structure.title.trim().isEmpty
        ? 'Évaluation'
        : structure.title.trim();
    body.write(_p(_r(title), style: 'Title'));
    if (structure.description.trim().isNotEmpty) {
      body.write(_p(_r(structure.description.trim()), style: 'Subtitle'));
    }

    body.write(_identityTable());
    body.write(_p('', spacingAfter: 60));
    body.write(
      _p(
        _r('Comment remplir ce document : ', bold: true) +
            _r(
              'cliquez sur une case pour la cocher, choisissez dans les '
              'listes déroulantes et saisissez vos réponses dans les zones '
              'grises. Les questions marquées d’une * sont obligatoires. '
              'Enregistrez ensuite le fichier et renvoyez-le tel quel.',
            ),
        style: 'Instructions',
      ),
    );

    for (final section in structure.themes) {
      if (section.questions.isEmpty) continue;
      body.write(_p(_r(section.title), style: 'Heading1'));
      if (section.description.trim().isNotEmpty) {
        body.write(_p(_r(section.description.trim()), style: 'Hint'));
      }
      for (final q in section.questions) {
        body.write(_question(q));
      }
    }

    // Un paragraphe doit toujours précéder la mise en page de la section.
    body.write(_p(''));
    body.write(
      '<w:sectPr><w:footerReference w:type="default" r:id="rId3"/>'
      '<w:pgSz w:w="11906" w:h="16838"/>'
      '<w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134" '
      'w:header="567" w:footer="567" w:gutter="0"/></w:sectPr>',
    );

    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:document $_namespaces mc:Ignorable="w14"><w:body>$body</w:body>'
        '</w:document>';
  }

  String _identityTable() {
    final name = response?.ivName.trim() ?? '';
    final date = response?.assessmentDate;
    return _table(
      widths: const [2400, _pageWidth - 2400],
      rows: [
        [
          _cell(_p(_r('Commercial (IV)', bold: true)), shade: 'EAF0FA'),
          _cell(
            _p(
              _textControl(
                tag: 'meta=iv',
                alias: 'Commercial (IV)',
                value: name,
                placeholder: 'Nom et prénom',
              ),
            ),
          ),
        ],
        [
          _cell(_p(_r('Date', bold: true)), shade: 'EAF0FA'),
          _cell(
            _p(_dateControl(tag: 'meta=date', alias: 'Date', value: date)),
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Questions
  // ---------------------------------------------------------------------------

  Answer? _answer(Question q) => response?.answers[q.id];

  String _question(Question q) {
    final number = _numbers[q.id];
    final b = StringBuffer();
    b.write(
      _p(
        _r('$number. ${q.text}', bold: true) +
            (q.required ? _r(' *', bold: true, color: 'C00000') : ''),
        style: 'Question',
      ),
    );
    if (q.description != null && q.description!.trim().isNotEmpty) {
      b.write(_p(_r(q.description!.trim()), style: 'Hint'));
    }
    final condition = _conditionNote(q);
    if (condition != null) b.write(_p(_r(condition), style: 'Hint'));

    switch (q.type) {
      case QuestionType.text:
        b.write(_textAnswer(q));
      case QuestionType.number:
        b.write(_numberAnswer(q));
      case QuestionType.date:
        b.write(_dateAnswer(q));
      case QuestionType.boolean:
        b.write(_booleanAnswer(q));
      case QuestionType.select:
        b.write(_selectAnswer(q));
      case QuestionType.multiselect:
      case QuestionType.checkbox:
        b.write(_multiAnswer(q));
      case QuestionType.scale:
        b.write(_scaleAnswer(q));
      case QuestionType.rating:
        b.write(_ratingAnswer(q));
      case QuestionType.ranking:
        b.write(_rankingAnswer(q));
      case QuestionType.likert:
        b.write(_likertAnswer(q));
      case QuestionType.table:
        b.write(_tableAnswer(q));
    }
    return b.toString();
  }

  /// Word ne sait pas masquer une question selon une autre : on l'indique.
  String? _conditionNote(Question q) {
    final parentId = q.showIfQuestionId;
    if (parentId == null) return null;
    final parentNumber = _numbers[parentId];
    if (parentNumber == null) return null;
    final values = [
      for (final v in q.showIfValues ?? const <String>[])
        if (v.trim().isNotEmpty) '« $v »',
    ];
    final when = values.isEmpty ? '' : ' : ${values.join(' ou ')}';
    return 'À renseigner uniquement selon la réponse à la question '
        '$parentNumber$when.';
  }

  String _textAnswer(Question q) {
    final a = _answer(q);
    final value = a is TextAnswer ? a.value : '';
    final hints = <String>[
      if (q.maxLength != null) 'maximum ${q.maxLength} caractères',
    ];
    return (hints.isEmpty
            ? ''
            : _p(_r('(${hints.join(', ')})'), style: 'Hint')) +
        _p(
          _textControl(
            tag: 'q=${q.id}',
            alias: 'Question ${_numbers[q.id]}',
            value: value,
            multiLine: q.longText,
            placeholder: q.placeholder?.trim().isNotEmpty == true
                ? q.placeholder!.trim()
                : 'Cliquez ici pour saisir votre réponse',
          ),
          style: q.longText ? 'AnswerBox' : 'Answer',
        );
  }

  String _numberAnswer(Question q) {
    final a = _answer(q);
    final value = a is NumberAnswer ? Scoring.formatNumber(a.value) : '';
    final range = [
      if (q.min != null) 'minimum ${Scoring.formatNumber(q.min!)}',
      if (q.max != null) 'maximum ${Scoring.formatNumber(q.max!)}',
    ];
    return _p(
          _r(
            range.isEmpty ? '(nombre)' : '(nombre, ${range.join(', ')})',
          ),
          style: 'Hint',
        ) +
        _p(
          _textControl(
            tag: 'q=${q.id}',
            alias: 'Question ${_numbers[q.id]}',
            value: value,
            placeholder: 'Saisissez un nombre',
          ),
          style: 'Answer',
        );
  }

  String _dateAnswer(Question q) {
    final a = _answer(q);
    final date = a is TextAnswer ? DateTime.tryParse(a.value) : null;
    return _p(
      _dateControl(
        tag: 'q=${q.id}',
        alias: 'Question ${_numbers[q.id]}',
        value: date,
      ),
      style: 'Answer',
    );
  }

  String _booleanAnswer(Question q) {
    final chosen = Scoring.chosen(_answer(q));
    return _choiceLine(
          q,
          tag: 'q=${q.id};o=true',
          label: Scoring.boolLabel(q, true),
          checked: chosen.contains('true'),
          round: true,
        ) +
        _choiceLine(
          q,
          tag: 'q=${q.id};o=false',
          label: Scoring.boolLabel(q, false),
          checked: chosen.contains('false'),
          round: true,
        );
  }

  String _selectAnswer(Question q) {
    final options = cleanList(q.options);
    final chosen = Scoring.chosen(_answer(q));
    final others = [
      for (final c in chosen)
        if (!options.contains(c)) c,
    ];

    if (q.dropdown && others.isEmpty && !q.allowOther) {
      return _p(
        _dropdownControl(
          tag: 'q=${q.id}',
          alias: 'Question ${_numbers[q.id]}',
          items: options,
          selected: chosen.isEmpty ? null : chosen.first,
        ),
        style: 'Answer',
      );
    }

    final b = StringBuffer(
      _p(_r('(une seule réponse)'), style: 'Hint'),
    );
    for (var i = 0; i < options.length; i++) {
      b.write(
        _choiceLine(
          q,
          tag: 'q=${q.id};o=$i',
          label: options[i],
          checked: chosen.contains(options[i]),
          round: true,
        ),
      );
    }
    if (q.allowOther || others.isNotEmpty) {
      b.write(_otherLine(q, others, round: true));
    }
    return b.toString();
  }

  String _multiAnswer(Question q) {
    final options = cleanList(q.options);
    final chosen = Scoring.chosen(_answer(q));
    final others = [
      for (final c in chosen)
        if (!options.contains(c)) c,
    ];
    final hints = <String>[
      if (q.minSelections != null && q.maxSelections != null)
        'entre ${q.minSelections} et ${q.maxSelections} réponses'
      else if (q.minSelections != null)
        'au moins ${q.minSelections} réponse(s)'
      else if (q.maxSelections != null)
        'au plus ${q.maxSelections} réponse(s)'
      else
        'plusieurs réponses possibles',
    ];
    final b = StringBuffer(
      _p(_r('(${hints.join(', ')})'), style: 'Hint'),
    );
    for (var i = 0; i < options.length; i++) {
      b.write(
        _choiceLine(
          q,
          tag: 'q=${q.id};o=$i',
          label: options[i],
          checked: chosen.contains(options[i]),
          round: false,
        ),
      );
    }
    if (q.allowOther || others.isNotEmpty) {
      b.write(_otherLine(q, others, round: false));
    }
    return b.toString();
  }

  String _scaleAnswer(Question q) {
    final min = (q.min ?? 1).toInt();
    var max = (q.max ?? 5).toInt();
    if (max <= min) max = min + 1;
    final a = _answer(q);
    final labels = q.labels;
    return (labels != null && labels.isNotEmpty
            ? _p(
                _r(labels.entries.map((e) => '${e.key} = ${e.value}').join('   ')),
                style: 'Hint',
              )
            : '') +
        _p(
          _dropdownControl(
            tag: 'q=${q.id}',
            alias: 'Question ${_numbers[q.id]}',
            items: [for (var i = min; i <= max; i++) '$i'],
            selected: a is ScaleAnswer ? '${a.value}' : null,
            placeholder: 'Choisir une note de $min à $max',
          ),
          style: 'Answer',
        );
  }

  String _ratingAnswer(Question q) {
    final max = (q.max ?? 5).toInt().clamp(2, 10);
    final a = _answer(q);
    return _p(
      _dropdownControl(
        tag: 'q=${q.id}',
        alias: 'Question ${_numbers[q.id]}',
        items: [for (var i = 1; i <= max; i++) '$i'],
        selected: a is ScaleAnswer && a.value > 0 ? '${a.value}' : null,
        placeholder: 'Choisir une note de 1 à $max',
      ),
      style: 'Answer',
    );
  }

  String _rankingAnswer(Question q) {
    final options = cleanList(q.options);
    final a = _answer(q);
    final ranks = a is RankingAnswer ? a.value : const <String, int>{};
    final items = [for (var i = 1; i <= options.length; i++) '$i'];
    final b = StringBuffer(
      _p(
        _r('(attribuez un rang différent à chaque élément : 1 = en tête)'),
        style: 'Hint',
      ),
    );
    for (var i = 0; i < options.length; i++) {
      final rank = ranks[options[i]];
      b.write(
        _p(
          _dropdownControl(
            tag: 'q=${q.id};o=$i',
            alias: 'Rang : ${options[i]}',
            items: items,
            selected: rank == null ? null : '$rank',
            placeholder: 'Rang',
          ) +
              _r('  ${options[i]}'),
          style: 'Answer',
        ),
      );
    }
    return b.toString();
  }

  String _likertAnswer(Question q) {
    final statements = cleanList(q.statements);
    final options = cleanList(q.options);
    if (statements.isEmpty || options.isEmpty) return '';
    final a = _answer(q);
    final chosen = a is LikertAnswer ? a.value : const <String, String>{};

    const first = 3400;
    final other = ((_pageWidth - first) / options.length).floor();
    final widths = [first, for (final _ in options) other];

    final rows = <List<String>>[
      [
        _cell(_p(''), shade: 'EAF0FA'),
        for (final o in options)
          _cell(
            _p(_r(o, bold: true, size: 18), center: true),
            shade: 'EAF0FA',
          ),
      ],
      for (var s = 0; s < statements.length; s++)
        [
          _cell(_p(_r(statements[s]))),
          for (var o = 0; o < options.length; o++)
            _cell(
              _p(
                _checkbox(
                  tag: 'q=${q.id};s=$s;o=$o',
                  alias: '${statements[s]} : ${options[o]}',
                  checked: chosen[statements[s]] == options[o],
                  round: true,
                ),
                center: true,
              ),
            ),
        ],
    ];
    return _p(_r('(une seule case par ligne)'), style: 'Hint') +
        _table(widths: widths, rows: rows, headerRows: 1) +
        _p('', spacingAfter: 60);
  }

  String _tableAnswer(Question q) {
    final columns = [
      for (final c in q.columns ?? const <TableColumn>[])
        if (c.name.trim().isNotEmpty) c,
    ];
    if (columns.isEmpty) return '';

    final a = _answer(q);
    final saved = a is TableAnswer ? a.value : const <Map<String, dynamic>>[];
    final fixed = Scoring.fixedRows(q);

    // Lignes imposées (libellés non modifiables), puis lignes saisies, puis
    // quelques lignes vides si le répondant peut en ajouter.
    final rows = <_RowData>[
      for (var i = 0; i < fixed.length; i++)
        _RowData({if (i < saved.length) ...saved[i], ...fixed[i]}, fixed[i].keys.toSet()),
      for (var i = fixed.length; i < saved.length; i++)
        if (Scoring.rowTouched(q, i, saved[i])) _RowData(saved[i], const {}),
    ];
    if (q.allowAddRows) {
      final empty = rows.isEmpty ? 4 : 2;
      for (var i = 0; i < empty; i++) {
        rows.add(const _RowData({}, {}));
      }
    }

    final width = (_pageWidth / columns.length).floor();
    final widths = [for (final _ in columns) width];

    final tableRows = <List<String>>[
      [
        for (final c in columns)
          _cell(_p(_r(c.name, bold: true, size: 18)), shade: 'EAF0FA'),
      ],
      for (var r = 0; r < rows.length; r++)
        [
          for (var c = 0; c < columns.length; c++)
            _cell(_tableCell(q, columns[c], r, c, rows[r])),
        ],
    ];

    return (q.allowAddRows
            ? _p(
                _r('(ajoutez des lignes au tableau si nécessaire)'),
                style: 'Hint',
              )
            : '') +
        _table(widths: widths, rows: tableRows, headerRows: 1) +
        _p('', spacingAfter: 60);
  }

  String _tableCell(
    Question q,
    TableColumn column,
    int row,
    int col,
    _RowData data,
  ) {
    final value = data.values[column.name];
    if (data.fixedColumns.contains(column.name)) {
      return _p(_r(_cellText(value)));
    }
    final tag = 'q=${q.id};r=$row;c=$col';
    final alias = '${column.name} (ligne ${row + 1})';
    switch (column.type) {
      case QuestionType.boolean:
        return _p(
          _checkbox(tag: tag, alias: alias, checked: value == true) +
              _r(' Oui'),
        );
      case QuestionType.select:
        final options = cleanList(column.options);
        return _p(
          _dropdownControl(
            tag: tag,
            alias: alias,
            items: options,
            selected: value is String && value.isNotEmpty ? value : null,
          ),
        );
      case QuestionType.multiselect:
      case QuestionType.checkbox:
        final options = cleanList(column.options);
        final chosen = value is List ? [for (final e in value) '$e'] : const [];
        return [
          for (var o = 0; o < options.length; o++)
            _p(
              _checkbox(
                    tag: '$tag;o=$o',
                    alias: '$alias : ${options[o]}',
                    checked: chosen.contains(options[o]),
                  ) +
                  _r(' ${options[o]}'),
            ),
        ].join();
      case QuestionType.scale:
      case QuestionType.rating:
        return _p(
          _dropdownControl(
            tag: tag,
            alias: alias,
            items: [
              for (var i = column.scaleMin; i <= column.scaleMax; i++) '$i',
            ],
            selected: value is num ? '${value.toInt()}' : null,
          ),
        );
      case QuestionType.date:
        return _p(
          _dateControl(
            tag: tag,
            alias: alias,
            value: value is String ? DateTime.tryParse(value) : null,
          ),
        );
      default:
        return _p(
          _textControl(
            tag: tag,
            alias: alias,
            value: _cellText(value),
            placeholder: ' ',
          ),
        );
    }
  }

  String _cellText(Object? v) => switch (v) {
    null => '',
    bool b => b ? 'Oui' : 'Non',
    num n => Scoring.formatNumber(n),
    List l => l.join(', '),
    _ => '$v',
  };

  // ---------------------------------------------------------------------------
  // Lignes de choix
  // ---------------------------------------------------------------------------

  String _choiceLine(
    Question q, {
    required String tag,
    required String label,
    required bool checked,
    required bool round,
  }) => _p(
    _checkbox(tag: tag, alias: label, checked: checked, round: round) +
        _r('  $label'),
    style: 'Answer',
  );

  String _otherLine(Question q, List<String> others, {required bool round}) =>
      _p(
        _checkbox(
              tag: 'q=${q.id};other',
              alias: 'Autre',
              checked: others.isNotEmpty,
              round: round,
            ) +
            _r('  Autre : ') +
            _textControl(
              tag: 'q=${q.id};othertext',
              alias: 'Autre (précision)',
              value: others.join(', '),
              placeholder: 'précisez',
            ),
        style: 'Answer',
      );

  // ---------------------------------------------------------------------------
  // Contrôles de contenu Word
  // ---------------------------------------------------------------------------

  String _sdtPr(
    String tag,
    String alias, {
    bool placeholder = false,
    String kind = '',
  }) =>
      '<w:sdtPr><w:alias w:val="${_esc(_cut(alias))}"/>'
      '<w:tag w:val="${_esc(tag)}"/><w:id w:val="${_nextId++}"/>'
      '<w:lock w:val="sdtLocked"/>'
      '${placeholder ? '<w:showingPlcHdr/>' : ''}$kind</w:sdtPr>';

  String _placeholderRun(String text) =>
      '<w:r><w:rPr><w:rStyle w:val="PlaceholderText"/></w:rPr>'
      '<w:t xml:space="preserve">${_esc(text)}</w:t></w:r>';

  String _checkbox({
    required String tag,
    required String alias,
    required bool checked,
    bool round = false,
  }) {
    final on = round ? '25CF' : '2612';
    final off = round ? '25CB' : '2610';
    final glyph = String.fromCharCode(int.parse(checked ? on : off, radix: 16));
    return '<w:sdt>${_sdtPr(tag, alias, kind: '<w14:checkbox>'
        '<w14:checked w14:val="${checked ? 1 : 0}"/>'
        '<w14:checkedState w14:val="$on" w14:font="MS Gothic"/>'
        '<w14:uncheckedState w14:val="$off" w14:font="MS Gothic"/>'
        '</w14:checkbox>')}'
        '<w:sdtContent><w:r><w:rPr>'
        '<w:rFonts w:ascii="MS Gothic" w:eastAsia="MS Gothic" '
        'w:hAnsi="MS Gothic" w:hint="eastAsia"/></w:rPr>'
        '<w:t>$glyph</w:t></w:r></w:sdtContent></w:sdt>';
  }

  String _textControl({
    required String tag,
    required String alias,
    required String value,
    bool multiLine = false,
    String placeholder = 'Cliquez ici pour saisir',
  }) {
    final empty = value.trim().isEmpty;
    return '<w:sdt>${_sdtPr(
      tag,
      alias,
      placeholder: empty,
      kind: multiLine ? '<w:text w:multiLine="1"/>' : '<w:text/>',
    )}<w:sdtContent>'
        '${empty ? _placeholderRun(placeholder) : _r(value)}'
        '</w:sdtContent></w:sdt>';
  }

  String _dateControl({
    required String tag,
    required String alias,
    required DateTime? value,
  }) {
    final fullDate = value == null
        ? ''
        : ' w:fullDate="${value.year.toString().padLeft(4, '0')}-'
              '${value.month.toString().padLeft(2, '0')}-'
              '${value.day.toString().padLeft(2, '0')}T00:00:00Z"';
    return '<w:sdt>${_sdtPr(
      tag,
      alias,
      placeholder: value == null,
      kind: '<w:date$fullDate><w:dateFormat w:val="dd/MM/yyyy"/>'
          '<w:lid w:val="fr-FR"/><w:storeMappedDataAs w:val="dateTime"/>'
          '<w:calendar w:val="gregorian"/></w:date>',
    )}<w:sdtContent>'
        '${value == null ? _placeholderRun('Cliquez pour choisir une date') : _r(Scoring.formatDate(value))}'
        '</w:sdtContent></w:sdt>';
  }

  String _dropdownControl({
    required String tag,
    required String alias,
    required List<String> items,
    required String? selected,
    String placeholder = 'Choisir dans la liste',
  }) {
    final all = [
      ...items,
      if (selected != null && !items.contains(selected)) selected,
    ];
    final list = [
      for (final i in all)
        '<w:listItem w:displayText="${_esc(i)}" w:value="${_esc(i)}"/>',
    ].join();
    return '<w:sdt>${_sdtPr(
      tag,
      alias,
      placeholder: selected == null,
      kind: '<w:dropDownList>$list</w:dropDownList>',
    )}<w:sdtContent>'
        '${selected == null ? _placeholderRun(placeholder) : _r(selected)}'
        '</w:sdtContent></w:sdt>';
  }

  // ---------------------------------------------------------------------------
  // Briques XML
  // ---------------------------------------------------------------------------

  static String _esc(String s) => s
      .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  static String _cut(String s) => s.length <= 60 ? s : '${s.substring(0, 57)}...';

  /// Liste sans vides ni doublons, identique à celle de l'écran de saisie ;
  /// l'import s'en sert pour retrouver les options par leur numéro.
  static List<String> cleanList(List<String>? values) => {
    for (final v in values ?? const <String>[])
      if (v.trim().isNotEmpty) v,
  }.toList();

  String _r(String text, {bool bold = false, String? color, int? size}) {
    final props = StringBuffer();
    if (bold) props.write('<w:b/>');
    if (color != null) props.write('<w:color w:val="$color"/>');
    if (size != null) props.write('<w:sz w:val="$size"/><w:szCs w:val="$size"/>');
    final rPr = props.isEmpty ? '' : '<w:rPr>$props</w:rPr>';
    final lines = text.split('\n');
    final content = [
      for (var i = 0; i < lines.length; i++)
        '${i > 0 ? '<w:br/>' : ''}'
            '<w:t xml:space="preserve">${_esc(lines[i])}</w:t>',
    ].join();
    return '<w:r>$rPr$content</w:r>';
  }

  String _p(
    String inner, {
    String? style,
    bool center = false,
    int? spacingAfter,
  }) {
    final pPr = StringBuffer();
    if (style != null) pPr.write('<w:pStyle w:val="$style"/>');
    if (spacingAfter != null) {
      pPr.write('<w:spacing w:after="$spacingAfter"/>');
    }
    if (center) pPr.write('<w:jc w:val="center"/>');
    return '<w:p>${pPr.isEmpty ? '' : '<w:pPr>$pPr</w:pPr>'}$inner</w:p>';
  }

  String _cell(String paragraphs, {String? shade}) =>
      '<w:tc><w:tcPr>__W__${shade == null ? '' : '<w:shd w:val="clear" w:color="auto" w:fill="$shade"/>'}'
      '<w:vAlign w:val="center"/></w:tcPr>$paragraphs</w:tc>';

  String _table({
    required List<int> widths,
    required List<List<String>> rows,
    int headerRows = 0,
  }) {
    final grid = [for (final w in widths) '<w:gridCol w:w="$w"/>'].join();
    final out = StringBuffer(
      '<w:tbl><w:tblPr><w:tblStyle w:val="TableGrid"/>'
      '<w:tblW w:w="${widths.fold<int>(0, (a, b) => a + b)}" w:type="dxa"/>'
      '<w:tblLayout w:type="fixed"/>'
      '<w:tblLook w:val="04A0" w:firstRow="1" w:lastRow="0" '
      'w:firstColumn="0" w:lastColumn="0" w:noHBand="0" w:noVBand="1"/>'
      '</w:tblPr><w:tblGrid>$grid</w:tblGrid>',
    );
    for (var r = 0; r < rows.length; r++) {
      out.write('<w:tr><w:trPr><w:cantSplit/>');
      if (r < headerRows) out.write('<w:tblHeader/>');
      out.write('</w:trPr>');
      for (var c = 0; c < rows[r].length; c++) {
        out.write(rows[r][c].replaceFirst(
          '__W__',
          '<w:tcW w:w="${widths[c]}" w:type="dxa"/>',
        ));
      }
      out.write('</w:tr>');
    }
    out.write('</w:tbl>');
    return out.toString();
  }

  // ---------------------------------------------------------------------------
  // Parties statiques du paquet
  // ---------------------------------------------------------------------------

  static const _namespaces =
      'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
      'xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006" '
      'xmlns:w14="http://schemas.microsoft.com/office/word/2010/wordml"';

  static const _contentTypes =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
      '<Override PartName="/word/settings.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.settings+xml"/>'
      '<Override PartName="/word/footer1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml"/>'
      '</Types>';

  static const _rootRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
      '</Relationships>';

  static const _documentRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/settings" Target="settings.xml"/>'
      '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/footer" Target="footer1.xml"/>'
      '</Relationships>';

  /// Les variables de document servent à relire le fichier complété.
  String _settings() =>
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:settings xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:zoom w:percent="100"/><w:defaultTabStop w:val="708"/>'
      '<w:compat><w:compatSetting w:name="compatibilityMode" '
      'w:uri="http://schemas.microsoft.com/office/word" w:val="15"/></w:compat>'
      '<w:docVars>'
      '<w:docVar w:name="sebae_format" w:val="1"/>'
      '<w:docVar w:name="sebae_template" w:val="${_esc(response?.templateId ?? templateId)}"/>'
      '<w:docVar w:name="sebae_assessment" w:val="${_esc(response?.assessmentId ?? '')}"/>'
      '</w:docVars></w:settings>';

  static const _footer =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:ftr xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:p><w:pPr><w:pStyle w:val="Footer"/><w:jc w:val="right"/></w:pPr>'
      '<w:r><w:t xml:space="preserve">Page </w:t></w:r>'
      '<w:r><w:fldChar w:fldCharType="begin"/></w:r>'
      '<w:r><w:instrText xml:space="preserve"> PAGE </w:instrText></w:r>'
      '<w:r><w:fldChar w:fldCharType="separate"/></w:r><w:r><w:t>1</w:t></w:r>'
      '<w:r><w:fldChar w:fldCharType="end"/></w:r>'
      '<w:r><w:t xml:space="preserve"> / </w:t></w:r>'
      '<w:r><w:fldChar w:fldCharType="begin"/></w:r>'
      '<w:r><w:instrText xml:space="preserve"> NUMPAGES </w:instrText></w:r>'
      '<w:r><w:fldChar w:fldCharType="separate"/></w:r><w:r><w:t>1</w:t></w:r>'
      '<w:r><w:fldChar w:fldCharType="end"/></w:r></w:p></w:ftr>';

  static const _styles =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:docDefaults><w:rPrDefault><w:rPr>'
      '<w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:eastAsia="Calibri" w:cs="Calibri"/>'
      '<w:sz w:val="21"/><w:szCs w:val="21"/><w:lang w:val="fr-FR"/>'
      '</w:rPr></w:rPrDefault><w:pPrDefault><w:pPr>'
      '<w:spacing w:after="80" w:line="259" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>'
      '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>'
      '<w:style w:type="character" w:default="1" w:styleId="DefaultParagraphFont"><w:name w:val="Default Paragraph Font"/><w:uiPriority w:val="1"/><w:semiHidden/></w:style>'
      '<w:style w:type="table" w:default="1" w:styleId="TableNormal"><w:name w:val="Normal Table"/><w:uiPriority w:val="99"/><w:semiHidden/>'
      '<w:tblPr><w:tblInd w:w="0" w:type="dxa"/><w:tblCellMar><w:top w:w="0" w:type="dxa"/><w:left w:w="108" w:type="dxa"/><w:bottom w:w="0" w:type="dxa"/><w:right w:w="108" w:type="dxa"/></w:tblCellMar></w:tblPr></w:style>'
      '<w:style w:type="table" w:styleId="TableGrid"><w:name w:val="Table Grid"/><w:basedOn w:val="TableNormal"/><w:uiPriority w:val="39"/>'
      '<w:pPr><w:spacing w:before="40" w:after="40" w:line="240" w:lineRule="auto"/></w:pPr>'
      '<w:tblPr><w:tblBorders>'
      '<w:top w:val="single" w:sz="4" w:space="0" w:color="A6A6A6"/><w:left w:val="single" w:sz="4" w:space="0" w:color="A6A6A6"/>'
      '<w:bottom w:val="single" w:sz="4" w:space="0" w:color="A6A6A6"/><w:right w:val="single" w:sz="4" w:space="0" w:color="A6A6A6"/>'
      '<w:insideH w:val="single" w:sz="4" w:space="0" w:color="A6A6A6"/><w:insideV w:val="single" w:sz="4" w:space="0" w:color="A6A6A6"/>'
      '</w:tblBorders></w:tblPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>'
      '<w:pPr><w:spacing w:after="80"/></w:pPr><w:rPr><w:b/><w:color w:val="$_primary"/><w:sz w:val="40"/><w:szCs w:val="40"/></w:rPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Subtitle"><w:name w:val="Subtitle"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>'
      '<w:pPr><w:spacing w:after="160"/></w:pPr><w:rPr><w:color w:val="595959"/></w:rPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>'
      '<w:pPr><w:keepNext/><w:shd w:val="clear" w:color="auto" w:fill="$_primary"/><w:spacing w:before="320" w:after="120"/><w:ind w:left="0"/><w:outlineLvl w:val="0"/></w:pPr>'
      '<w:rPr><w:b/><w:color w:val="FFFFFF"/><w:sz w:val="26"/><w:szCs w:val="26"/></w:rPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Question"><w:name w:val="Question"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>'
      '<w:pPr><w:keepNext/><w:keepLines/><w:spacing w:before="200" w:after="40"/></w:pPr><w:rPr><w:sz w:val="22"/><w:szCs w:val="22"/></w:rPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Hint"><w:name w:val="Hint"/><w:basedOn w:val="Normal"/><w:qFormat/>'
      '<w:pPr><w:keepNext/><w:spacing w:after="40"/></w:pPr><w:rPr><w:i/><w:color w:val="$_grey"/><w:sz w:val="18"/><w:szCs w:val="18"/></w:rPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Instructions"><w:name w:val="Instructions"/><w:basedOn w:val="Normal"/>'
      '<w:pPr><w:pBdr><w:top w:val="single" w:sz="4" w:space="4" w:color="$_primary"/><w:left w:val="single" w:sz="4" w:space="4" w:color="$_primary"/>'
      '<w:bottom w:val="single" w:sz="4" w:space="4" w:color="$_primary"/><w:right w:val="single" w:sz="4" w:space="4" w:color="$_primary"/></w:pBdr>'
      '<w:shd w:val="clear" w:color="auto" w:fill="F2F6FC"/><w:spacing w:before="120" w:after="120"/></w:pPr><w:rPr><w:sz w:val="19"/><w:szCs w:val="19"/></w:rPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Answer"><w:name w:val="Answer"/><w:basedOn w:val="Normal"/><w:qFormat/>'
      '<w:pPr><w:spacing w:after="40"/><w:ind w:left="284"/></w:pPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="AnswerBox"><w:name w:val="Answer Box"/><w:basedOn w:val="Answer"/><w:qFormat/>'
      '<w:pPr><w:pBdr><w:top w:val="single" w:sz="4" w:space="4" w:color="A6A6A6"/><w:left w:val="single" w:sz="4" w:space="4" w:color="A6A6A6"/>'
      '<w:bottom w:val="single" w:sz="4" w:space="4" w:color="A6A6A6"/><w:right w:val="single" w:sz="4" w:space="4" w:color="A6A6A6"/></w:pBdr>'
      '<w:spacing w:before="40" w:after="120"/><w:ind w:left="340" w:right="113"/></w:pPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Footer"><w:name w:val="footer"/><w:basedOn w:val="Normal"/>'
      '<w:rPr><w:color w:val="$_grey"/><w:sz w:val="16"/><w:szCs w:val="16"/></w:rPr></w:style>'
      '<w:style w:type="character" w:styleId="PlaceholderText"><w:name w:val="Placeholder Text"/><w:basedOn w:val="DefaultParagraphFont"/><w:uiPriority w:val="99"/><w:semiHidden/>'
      '<w:rPr><w:color w:val="$_grey"/></w:rPr></w:style>'
      '</w:styles>';
}

/// Ligne de tableau : valeurs, et colonnes imposées (non modifiables).
class _RowData {
  const _RowData(this.values, this.fixedColumns);
  final Map<String, dynamic> values;
  final Set<String> fixedColumns;
}
