// هو ملف لـ صوره المكان و هو بيعرض ايقونه النوع لو المكان مالوش صوره او النت فاصل
import 'package:flutter/material.dart';

import '../../data/models/business.dart';
import '../theme/app_theme.dart';

class BusinessCover extends StatelessWidget {
  const BusinessCover({super.key, required this.type, this.imageUrl, this.iconSize = 48});
  final BusinessType type;
  final String? imageUrl;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: AppTheme.palette.deep,
      child: Center(child: Icon(type.icon, size: iconSize, color: Colors.white.withAlpha(200))),
    );
    final url = imageUrl;
    if (url == null || url.isEmpty) return fallback;
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      excludeFromSemantics: true,
      errorBuilder: (_, __, ___) => fallback,
      // لحد ما الصوره تتحمل بنعرض لون هادى مكانها عشان الكارت مايتحركش
      frameBuilder: (context, child, frame, sync) => sync || frame != null
          ? child
          : ColoredBox(color: Theme.of(context).colorScheme.surfaceContainer, child: const SizedBox.expand()),
    );
  }
}
