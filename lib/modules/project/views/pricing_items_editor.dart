import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/pricing_proposal.dart';

String formatEuro(double? v) => '${(v ?? 0).toStringAsFixed(2)} €';

double _parse(String s, double fallback) =>
    double.tryParse(s.trim().replaceAll(',', '.')) ?? fallback;

/// Éditeur de lignes de chiffrage avec totaux HT / TVA / TTC.
class PricingItemsEditor extends StatelessWidget {
  final List<PricingItem> items;
  final ValueChanged<List<PricingItem>> onChanged;

  const PricingItemsEditor({
    super.key,
    required this.items,
    required this.onChanged,
  });

  Future<void> _edit(BuildContext context, {int? index}) async {
    final result = await showDialog<PricingItem>(
      context: context,
      builder: (_) => _PricingItemDialog(
        item: index == null ? null : items[index],
        position: index ?? items.length,
      ),
    );
    if (result == null) return;
    final next = List<PricingItem>.from(items);
    if (index == null) {
      next.add(result);
    } else {
      next[index] = result;
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final totals = PricingProposal(items: items);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Chiffrage',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _edit(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter une ligne'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Aucune ligne de chiffrage.'),
              ),
            for (var i = 0; i < items.length; i++)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(items[i].name ?? '(sans nom)'),
                subtitle: Text(
                  '${items[i].quantity ?? 0} × ${formatEuro(items[i].unitPrice)}'
                  '${(items[i].discount ?? 0) > 0 ? ' − ${items[i].discount}%' : ''}'
                  ' · TVA ${items[i].vatRate ?? 0}%',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatEuro(items[i].amountExcludingVat),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit, size: 16),
                      onPressed: () => _edit(context, index: i),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, size: 16, color: Colors.red),
                      onPressed: () {
                        final next = List<PricingItem>.from(items)..removeAt(i);
                        onChanged(next);
                      },
                    ),
                  ],
                ),
              ),
            const Divider(),
            _totalRow('Total HT', totals.totalExcludingVat),
            _totalRow('TVA', totals.totalVat),
            _totalRow('Total TTC', totals.totalIncludingVat, bold: true),
          ],
        ),
      ),
    );
  }

  Widget _totalRow(String label, double? value, {bool bold = false}) {
    final style = TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(formatEuro(value), style: style),
        ],
      ),
    );
  }
}

class _PricingItemDialog extends StatefulWidget {
  final PricingItem? item;
  final int position;
  const _PricingItemDialog({required this.item, required this.position});

  @override
  State<_PricingItemDialog> createState() => _PricingItemDialogState();
}

class _PricingItemDialogState extends State<_PricingItemDialog> {
  late final TextEditingController _name;
  late final TextEditingController _qty;
  late final TextEditingController _price;
  late final TextEditingController _vat;
  late final TextEditingController _discount;
  late PricingItemType _type;
  String? _error;

  String _fmt(double? v, double fallback) {
    final x = v ?? fallback;
    return x == x.roundToDouble() ? x.toStringAsFixed(0) : x.toString();
  }

  @override
  void initState() {
    super.initState();
    final i = widget.item;
    _name = TextEditingController(text: i?.name ?? '');
    _qty = TextEditingController(text: _fmt(i?.quantity, 1));
    _price = TextEditingController(text: _fmt(i?.unitPrice, 0));
    _vat = TextEditingController(text: _fmt(i?.vatRate, 20));
    _discount = TextEditingController(text: _fmt(i?.discount, 0));
    _type = i?.type ?? PricingItemType.product;
  }

  @override
  void dispose() {
    _name.dispose();
    _qty.dispose();
    _price.dispose();
    _vat.dispose();
    _discount.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Le libellé est obligatoire');
      return;
    }
    final existing = widget.item;
    Navigator.pop(
      context,
      PricingItem(
        id: existing?.id ?? const Uuid().v4(),
        name: name,
        description: existing?.description,
        type: _type,
        quantity: _parse(_qty.text, 1).clamp(0, 1000000).toDouble(),
        unitPrice: _parse(_price.text, 0).clamp(0, 100000000).toDouble(),
        vatRate: _parse(_vat.text, 20).clamp(0, 100).toDouble(),
        discount: _parse(_discount.text, 0).clamp(0, 100).toDouble(),
        category: existing?.category,
        supplier: existing?.supplier,
        reference: existing?.reference,
        position: existing?.position ?? widget.position,
      ),
    );
  }

  Widget _num(TextEditingController c, String label) => TextField(
    controller: c,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: label),
  );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.item == null ? 'Nouvelle ligne' : 'Modifier la ligne'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                decoration: InputDecoration(labelText: 'Libellé *', errorText: _error),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<PricingItemType>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Type'),
                items: PricingItemType.values
                    .map((t) => DropdownMenuItem(
                          value: t,
                          child: Text(PricingItemTypeExtension(t).name),
                        ))
                    .toList(),
                onChanged: (t) {
                  if (t != null) setState(() => _type = t);
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _num(_qty, 'Quantité')),
                  const SizedBox(width: 12),
                  Expanded(child: _num(_price, 'Prix unitaire HT (€)')),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _num(_vat, 'TVA (%)')),
                  const SizedBox(width: 12),
                  Expanded(child: _num(_discount, 'Remise (%)')),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        ElevatedButton(
          onPressed: _submit,
          child: Text(widget.item == null ? 'Ajouter' : 'Enregistrer'),
        ),
      ],
    );
  }
}
