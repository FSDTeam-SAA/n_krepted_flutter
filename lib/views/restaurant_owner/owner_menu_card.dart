import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/utils/menu_file.dart';
import '../../core/widgets/restaurant_menu_viewer.dart';
import '../../providers/owner_restaurant_provider.dart';

/// Lets the owner upload, view, replace and remove the restaurant's menu
/// (one PDF or one image).
class OwnerMenuCard extends StatelessWidget {
  const OwnerMenuCard({super.key});

  Future<void> _upload(BuildContext context, {required bool pdf}) async {
    final provider = context.read<OwnerRestaurantProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final XFile? file = pdf
        ? (await FilePicker.pickFile(
            type: FileType.custom,
            allowedExtensions: const ['pdf'],
          ))?.xFile
        : await ImagePicker().pickImage(
            source: ImageSource.gallery,
            imageQuality: 90,
          );
    if (file == null) return;

    final error = menuFileError(file.name, await file.length());
    if (error != null) {
      _show(messenger, error, failed: true);
      return;
    }
    final hadMenu = provider.restaurant?.menu != null;
    final ok = await provider.uploadMenu(file, menuMimeType(file.name)!);
    _show(
      messenger,
      ok
          ? (hadMenu ? 'Speisekarte ersetzt.' : 'Speisekarte hochgeladen.')
          : provider.errorMessage ??
                'Speisekarte konnte nicht hochgeladen werden.',
      failed: !ok,
    );
  }

  Future<void> _remove(BuildContext context) async {
    final provider = context.read<OwnerRestaurantProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Speisekarte entfernen?'),
        content: const Text('Nutzer sehen danach keine Speisekarte mehr.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Entfernen'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await provider.deleteMenu();
    _show(
      messenger,
      ok
          ? 'Speisekarte entfernt.'
          : provider.errorMessage ??
                'Speisekarte konnte nicht entfernt werden.',
      failed: !ok,
    );
  }

  void _show(
    ScaffoldMessengerState messenger,
    String message, {
    bool failed = false,
  }) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: failed ? AppColors.badgeRed : AppColors.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OwnerRestaurantProvider>();
    final menu = provider.restaurant?.menu;
    final busy = provider.isActionLoading;
    final uploaded = menu?.uploadedAt == null
        ? ''
        : ' · ${DateFormat('dd.MM.yyyy').format(menu!.uploadedAt!.toLocal())}';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE3E8EE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.menu_book_outlined, color: AppColors.primary),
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
              if (busy)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            menu == null
                ? 'Noch keine Speisekarte. Eine Datei: PDF (bis 10 MB) oder Bild (bis 20 MB). Mehrseitige Speisekarten bitte als PDF.'
                : '${menu.isPdf ? 'PDF' : 'Bild'} hochgeladen$uploaded',
            style: const TextStyle(
              fontSize: AppFontSizes.caption,
              color: AppColors.textGrey,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (menu != null)
                OutlinedButton.icon(
                  onPressed: () => showRestaurantMenu(context, menu),
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Ansehen'),
                ),
              OutlinedButton.icon(
                onPressed: busy ? null : () => _upload(context, pdf: true),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: Text(menu == null ? 'PDF hochladen' : 'Neues PDF'),
              ),
              OutlinedButton.icon(
                onPressed: busy ? null : () => _upload(context, pdf: false),
                icon: const Icon(Icons.image_outlined, size: 18),
                label: Text(menu == null ? 'Foto hochladen' : 'Neues Foto'),
              ),
              if (menu != null)
                TextButton.icon(
                  onPressed: busy ? null : () => _remove(context),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Entfernen'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.badgeRed,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
