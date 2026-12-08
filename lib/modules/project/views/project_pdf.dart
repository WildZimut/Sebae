import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart' show BuildContext;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../assessment/views/file_actions.dart' show saveBytesFile;
import '../../assessment/views/response_pdf.dart' show pdfTheme;
import '../models/gantt_task.dart';
import '../models/pricing_proposal.dart';
import '../models/project.dart';

String _date(DateTime? d) {
  if (d == null) return '—';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

String _eur(double? v) => '${(v ?? 0).toStringAsFixed(2)} €';

/// Enregistre la fiche projet en PDF (choix de l'emplacement par l'utilisateur).
Future<void> exportProjectPdf(BuildContext context, Project project) async {
  final bytes = await buildProjectPdf(project);
  if (!context.mounted) return;
  await saveBytesFile(
    context,
    fileName: 'Fiche projet ${project.affairName ?? project.id ?? ''}'.trim(),
    extension: 'pdf',
    mimeType: 'application/pdf',
    bytes: bytes,
  );
}

/// Génère la fiche projet : identification, objectif, état des lieux,
/// solution proposée, chiffrage et planning.
Future<Uint8List> buildProjectPdf(Project p) async {
  final theme = await pdfTheme();
  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      theme: theme,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      maxPages: 100,
      footer: (c) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Page ${c.pageNumber} / ${c.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
      ),
      build: (_) => _content(p),
    ),
  );
  return doc.save();
}

pw.Widget _h(String t) => pw.Padding(
  padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
  child: pw.Text(
    t,
    style: pw.TextStyle(
      fontSize: 13,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.blueGrey800,
    ),
  ),
);

pw.Widget _kv(String k, String? v) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
  child: pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.SizedBox(
        width: 130,
        child: pw.Text(k, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
      ),
      pw.Expanded(
        child: pw.Text(
          (v == null || v.trim().isEmpty) ? '—' : v,
          style: const pw.TextStyle(fontSize: 10),
        ),
      ),
    ],
  ),
);

pw.Widget _text(String t) =>
    pw.Text(t, style: const pw.TextStyle(fontSize: 10, lineSpacing: 2));

List<pw.Widget> _bullets(String title, List<String> items) {
  if (items.isEmpty) return const [];
  return [
    pw.Padding(
      padding: const pw.EdgeInsets.only(top: 6, bottom: 2),
      child: pw.Text(title, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
    ),
    for (final i in items) _text('•  $i'),
  ];
}

pw.Widget _table(List<String> header, List<List<String>> rows, {Map<int, pw.TableColumnWidth>? widths}) {
  pw.Widget cell(String t, {bool bold = false, bool right = false}) => pw.Padding(
    padding: const pw.EdgeInsets.all(4),
    child: pw.Text(
      t,
      textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
      style: pw.TextStyle(fontSize: 9, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal),
    ),
  );
  return pw.Table(
    border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
    columnWidths: widths,
    children: [
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
        children: [for (final h in header) cell(h, bold: true)],
      ),
      for (final r in rows) pw.TableRow(children: [for (final c in r) cell(c)]),
    ],
  );
}

List<pw.Widget> _content(Project p) {
  final out = <pw.Widget>[];
  out.add(
    pw.Text(
      p.displayName ?? p.affairName ?? 'Fiche projet',
      style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
    ),
  );
  out.add(pw.SizedBox(height: 8));
  out.add(_kv('IV', p.ivName));
  out.add(_kv('Client', p.clientName));
  out.add(_kv('Affaire', p.affairName));
  out.add(_kv('N° de projet', p.identification.projectNumber));
  out.add(_kv('Référence client', p.identification.clientReference));
  out.add(_kv('Statut', p.status == null ? null : ProjectStatusExtension(p.status!).name));
  out.add(_kv('Priorité', p.priority == null ? null : ProjectPriorityExtension(p.priority!).name));
  out.add(_kv('Début prévu', _date(p.startDate)));
  out.add(_kv('Fin prévue', _date(p.endDate)));

  if ((p.objective ?? '').trim().isNotEmpty) {
    out.add(_h('Objectif'));
    out.add(_text(p.objective!));
  }

  final s = p.siteSurvey;
  if (s != null) {
    out.add(_h('État des lieux'));
    out.add(_kv('Site', s.siteName));
    out.add(_kv('Adresse', s.siteAddress));
    out.add(_kv('Contact sur site', s.contactOnSite));
    out.add(_kv('Date de visite', _date(s.visitDate)));
    if (s.description.trim().isNotEmpty) {
      out.add(pw.SizedBox(height: 4));
      out.add(_text(s.description));
    }
    out.addAll(_bullets('Points forts', s.strengths));
    out.addAll(_bullets('Points faibles', s.weaknesses));
    out.addAll(_bullets('Opportunités', s.opportunities));
    out.addAll(_bullets('Menaces', s.threats));
  }

  final sol = p.proposedSolution;
  if (sol != null) {
    out.add(_h('Solution proposée'));
    if (sol.description.trim().isNotEmpty) out.add(_text(sol.description));
    if ((sol.justification ?? '').trim().isNotEmpty) {
      out.add(_kv('Justification', sol.justification));
    }
    if ((sol.comparisonWithCurrent ?? '').trim().isNotEmpty) {
      out.add(_kv('Comparaison', sol.comparisonWithCurrent));
    }
    out.addAll(_bullets('Bénéfices', sol.benefits));
    out.addAll(_bullets('Caractéristiques techniques', sol.technicalFeatures));
    out.addAll(_bullets('Fournisseurs', sol.suppliers));
    out.addAll(_bullets('Produits proposés', sol.proposedProducts));
    if (sol.estimatedCost != null) out.add(_kv('Coût estimé', _eur(sol.estimatedCost)));
    if (sol.estimatedDurationDays != null) {
      out.add(_kv('Durée estimée', '${sol.estimatedDurationDays} jours'));
    }
  }

  final items = p.pricingProposal?.items ?? const <PricingItem>[];
  if (items.isNotEmpty) {
    final proposal = PricingProposal(items: items);
    out.add(_h('Chiffrage'));
    out.add(
      _table(
        const ['Désignation', 'Qté', 'PU HT', 'Remise', 'TVA', 'Total HT'],
        [
          for (final i in items)
            [
              i.name ?? '',
              '${i.quantity ?? 0}',
              _eur(i.unitPrice),
              '${i.discount ?? 0} %',
              '${i.vatRate ?? 0} %',
              _eur(i.amountExcludingVat),
            ],
        ],
        widths: const {0: pw.FlexColumnWidth(4)},
      ),
    );
    out.add(pw.SizedBox(height: 6));
    out.add(
      pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            _text('Total HT : ${_eur(proposal.totalExcludingVat)}'),
            _text('TVA : ${_eur(proposal.totalVat)}'),
            pw.Text(
              'Total TTC : ${_eur(proposal.totalIncludingVat)}',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  final tasks = p.ganttTasks ?? const <GanttTask>[];
  if (tasks.isNotEmpty) {
    out.add(_h('Planning'));
    out.add(
      _table(
        const ['Tâche', 'Début', 'Fin', 'Statut', 'Avancement'],
        [
          for (final t in tasks)
            [
              t.name ?? '',
              _date(t.startDate),
              _date(t.endDate),
              t.status == null ? '' : TaskStatusExtension(t.status!).name,
              '${t.completionPercentage ?? 0} %',
            ],
        ],
        widths: const {0: pw.FlexColumnWidth(3)},
      ),
    );
  }
  return out;
}

// ---------------------------------------------------------------------------
// Offre commerciale (document destiné au client) et export du chiffrage
// ---------------------------------------------------------------------------

/// Enregistre l'offre commerciale en PDF.
Future<void> exportOfferPdf(BuildContext context, Project project) async {
  final bytes = await buildOfferPdf(project);
  if (!context.mounted) return;
  await saveBytesFile(
    context,
    fileName: 'Offre ${project.affairName ?? project.id ?? ''}'.trim(),
    extension: 'pdf',
    mimeType: 'application/pdf',
    bytes: bytes,
  );
}

/// Offre destinée au client : objet, solution, lignes chiffrées, totaux,
/// conditions de paiement et durée de validité. Aucune donnée interne
/// (statut, priorité, planning, notes) n'y figure.
Future<Uint8List> buildOfferPdf(Project p, {DateTime? now}) async {
  final theme = await pdfTheme();
  final doc = pw.Document();
  final date = now ?? DateTime.now();
  doc.addPage(
    pw.MultiPage(
      theme: theme,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      maxPages: 50,
      footer: (c) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Page ${c.pageNumber} / ${c.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
      ),
      build: (_) => _offerContent(p, date),
    ),
  );
  return doc.save();
}

List<pw.Widget> _offerContent(Project p, DateTime date) {
  final proposal = p.pricingProposal ?? const PricingProposal();
  final items = proposal.items ?? const <PricingItem>[];
  final totals = PricingProposal(items: items);
  final validity = proposal.validityDays ?? 30;
  final number = (proposal.proposalNumber ?? '').isNotEmpty
      ? proposal.proposalNumber
      : p.identification.projectNumber;
  final sol = p.proposedSolution;
  final out = <pw.Widget>[];

  out.add(
    pw.Text(
      proposal.title?.isNotEmpty == true ? proposal.title! : 'Offre commerciale',
      style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
    ),
  );
  out.add(pw.SizedBox(height: 8));
  out.add(_kv('Client', p.clientName));
  out.add(_kv('Affaire', p.affairName));
  out.add(_kv('Référence client', p.identification.clientReference));
  out.add(_kv('Offre n°', number));
  out.add(_kv('Date', _date(date)));
  out.add(_kv('Validité', '$validity jours (jusqu\'au ${_date(date.add(Duration(days: validity)))})'));
  out.add(_kv('Interlocuteur', p.ivName));

  if ((proposal.description ?? '').trim().isNotEmpty) {
    out.add(_h('Objet'));
    out.add(_text(proposal.description!));
  } else if ((p.objective ?? '').trim().isNotEmpty) {
    out.add(_h('Objet'));
    out.add(_text(p.objective!));
  }

  if (sol != null && sol.description.trim().isNotEmpty) {
    out.add(_h('Solution proposée'));
    out.add(_text(sol.description));
    out.addAll(_bullets('Bénéfices', sol.benefits));
  }

  out.add(_h('Chiffrage'));
  if (items.isEmpty) {
    out.add(_text('Aucune ligne chiffrée.'));
  } else {
    out.add(
      _table(
        const ['Désignation', 'Qté', 'PU HT', 'Remise', 'TVA', 'Total HT'],
        [
          for (final i in items)
            [
              i.name ?? '',
              '${i.quantity ?? 0}',
              _eur(i.unitPrice),
              '${i.discount ?? 0} %',
              '${i.vatRate ?? 0} %',
              _eur(i.amountExcludingVat),
            ],
        ],
        widths: const {0: pw.FlexColumnWidth(4)},
      ),
    );
    out.add(pw.SizedBox(height: 6));
    out.add(
      pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            _text('Total HT : ${_eur(totals.totalExcludingVat)}'),
            _text('TVA : ${_eur(totals.totalVat)}'),
            pw.Text(
              'Total TTC : ${_eur(totals.totalIncludingVat)}',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  final payment = proposal.paymentTerms ?? const <String>[];
  if (payment.isNotEmpty) {
    out.add(_h('Conditions de paiement'));
    for (final t in payment) {
      out.add(_text('•  $t'));
    }
  }
  if ((proposal.generalTerms ?? '').trim().isNotEmpty) {
    out.add(_h('Conditions générales'));
    out.add(_text(proposal.generalTerms!));
  }
  return out;
}

/// Lignes de chiffrage au format CSV (séparateur « ; », ouvrable dans Excel).
String pricingCsv(Project p) {
  String q(Object? v) => '"${(v ?? '').toString().replaceAll('"', '""')}"';
  String n(double? v) => (v ?? 0).toStringAsFixed(2).replaceAll('.', ',');
  final rows = <String>[
    ['Désignation', 'Type', 'Quantité', 'PU HT', 'Remise %', 'TVA %', 'Total HT', 'Total TTC', 'Fournisseur', 'Référence']
        .map(q)
        .join(';'),
  ];
  for (final i in p.pricingProposal?.items ?? const <PricingItem>[]) {
    rows.add([
      q(i.name),
      q(i.type == null ? '' : PricingItemTypeExtension(i.type!).name),
      q(n(i.quantity)),
      q(n(i.unitPrice)),
      q(n(i.discount)),
      q(n(i.vatRate)),
      q(n(i.amountExcludingVat)),
      q(n(i.amountIncludingVat)),
      q(i.supplier),
      q(i.reference),
    ].join(';'));
  }
  return rows.join('\r\n');
}

/// Enregistre le chiffrage en CSV (avec marque UTF-8 pour Excel).
Future<void> exportPricingCsv(BuildContext context, Project project) async {
  final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(pricingCsv(project))]);
  await saveBytesFile(
    context,
    fileName: 'Chiffrage ${project.affairName ?? project.id ?? ''}'.trim(),
    extension: 'csv',
    mimeType: 'text/csv',
    bytes: bytes,
  );
}
