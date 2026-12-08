import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import '../../../core/storage/box_names.dart';
import '../../../shared/models/client.dart';
import '../../../shared/models/iv.dart';

/// Noms des IV actifs de la base partagée (vide si la base n'est pas ouverte).
List<String> sharedIvNames() {
  if (!Hive.isBoxOpen(BoxNames.ivs)) return const [];
  return {
    for (final iv in Hive.box<Iv>(BoxNames.ivs).values)
      if (iv.active && iv.name.trim().isNotEmpty) iv.name.trim(),
  }.toList()..sort();
}

/// Noms des clients de la base partagée (vide si la base n'est pas ouverte).
List<String> sharedClientNames() {
  if (!Hive.isBoxOpen(BoxNames.clients)) return const [];
  return {
    for (final c in Hive.box<Client>(BoxNames.clients).values)
      if (c.name.trim().isNotEmpty) c.name.trim(),
  }.toList()..sort();
}

/// Champ texte avec suggestions ; la saisie libre reste possible.
class SuggestField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final List<String> options;
  final String? Function(String?)? validator;

  const SuggestField({
    super.key,
    required this.controller,
    required this.label,
    required this.options,
    this.validator,
  });

  @override
  State<SuggestField> createState() => _SuggestFieldState();
}

class _SuggestFieldState extends State<SuggestField> {
  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<String>(
      textEditingController: widget.controller,
      focusNode: _focus,
      optionsBuilder: (value) {
        final q = value.text.trim().toLowerCase();
        return widget.options.where(
          (o) => q.isEmpty || o.toLowerCase().contains(q),
        );
      },
      fieldViewBuilder: (context, controller, focusNode, onSubmit) {
        return TextFormField(
          controller: controller,
          focusNode: focusNode,
          decoration: InputDecoration(
            labelText: widget.label,
            border: const OutlineInputBorder(),
            suffixIcon: widget.options.isEmpty
                ? null
                : const Icon(Icons.arrow_drop_down),
          ),
          validator: widget.validator,
          onFieldSubmitted: (_) => onSubmit(),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220, maxWidth: 420),
              child: ListView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                children: [
                  for (final o in options)
                    ListTile(
                      dense: true,
                      title: Text(o),
                      onTap: () => onSelected(o),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
