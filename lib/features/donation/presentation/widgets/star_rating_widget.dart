import 'package:flutter/material.dart';

/// A reusable 1–5 star rating widget.
/// Can be used as a read-only display or an interactive picker.
class StarRatingWidget extends StatelessWidget {
  final int rating;
  final Function(int)? onRatingChanged;
  final double size;
  final Color? color;

  const StarRatingWidget({
    super.key,
    required this.rating,
    this.onRatingChanged,
    this.size = 24.0,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final themeColor = color ?? Theme.of(context).colorScheme.primary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final starIndex = index + 1;
        return GestureDetector(
          onTap: onRatingChanged != null
              ? () => onRatingChanged!(starIndex)
              : null,
          child: Icon(
            starIndex <= rating
                ? Icons.star_rounded
                : Icons.star_outline_rounded,
            color: starIndex <= rating ? Colors.amber : Colors.grey.shade400,
            size: size,
          ),
        );
      }),
    );
  }
}
