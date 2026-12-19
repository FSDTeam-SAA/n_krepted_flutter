import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../data/models/deal_model.dart';
import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';

/// Shows a restaurant's menu in a centered card: a scrollable PDF or a
/// zoomable image. Tapping outside or the close button dismisses it.
Future<void> showRestaurantMenu(BuildContext context, RestaurantMenu menu) {
  return showDialog<void>(
    context: context,
    useRootNavigator: true,
    builder: (dialogContext) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      clipBehavior: Clip.antiAlias,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SizedBox(
        width: 560,
        height: MediaQuery.sizeOf(dialogContext).height * 0.75,
        child: RestaurantMenuViewer(menu: menu),
      ),
    ),
  );
}

class RestaurantMenuViewer extends StatelessWidget {
  final RestaurantMenu menu;

  const RestaurantMenuViewer({super.key, required this.menu});

  static const _failed = 'Speisekarte konnte nicht geladen werden.';
  static const _background = Color(0xFFF4F6F6);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 8, 10),
          child: Row(
            children: [
              const Icon(
                Icons.menu_book_outlined,
                size: 20,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Speisekarte',
                  style: TextStyle(
                    fontSize: AppFontSizes.labelSmall,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Schließen',
                icon: const Icon(Icons.close_rounded, size: 22),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE8ECEE)),
        Expanded(
          child: ColoredBox(
            color: _background,
            child: menu.isPdf ? _pdf() : _image(),
          ),
        ),
      ],
    );
  }

  Widget _pdf() => PdfViewer.uri(
    Uri.parse(menu.url),
    params: PdfViewerParams(
      backgroundColor: _background,
      loadingBannerBuilder: (context, downloaded, total) => Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          value: total == null || total == 0 ? null : downloaded / total,
        ),
      ),
      errorBannerBuilder: (context, error, stackTrace, ref) =>
          const Center(child: Text(_failed)),
    ),
  );

  Widget _image() => InteractiveViewer(
    minScale: 1,
    maxScale: 5,
    child: Center(
      child: CachedNetworkImage(
        imageUrl: menu.url,
        fit: BoxFit.contain,
        placeholder: (_, _) =>
            const CircularProgressIndicator(color: AppColors.primary),
        errorWidget: (_, _, _) => const Text(_failed),
      ),
    ),
  );
}

/// Small pill that opens the restaurant menu popup.
class MenuChip extends StatelessWidget {
  final VoidCallback onTap;

  const MenuChip({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary.withValues(alpha: 0.08),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.menu_book_outlined,
                size: 16,
                color: AppColors.primary,
              ),
              SizedBox(width: 6),
              Text(
                'Speisekarte',
                style: TextStyle(
                  fontSize: AppFontSizes.small,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
