import 'package:flutter/material.dart';
import '../models/image_filter.dart';

/// Compact filter chip used in the filter picker.
class FilterItem extends StatelessWidget {
  final ImageFilter filter;
  final bool isSelected;
  final VoidCallback onTap;

  const FilterItem({
    super.key,
    required this.filter,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        label: Text(filter.label),
        selected: isSelected,
        onSelected: (_) => onTap(),
        tooltip: filter.hint,
      ),
    );
  }
}
