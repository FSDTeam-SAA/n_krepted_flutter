import 'package:flutter/material.dart';
import '../../core/constants/app_spacing.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/owner_page_background.dart';
import '../../core/utils/open_external_link.dart';
import '../../data/repositories/site_content_repository.dart';
import '../../providers/auth_provider.dart';
import '../../providers/app_language_provider.dart';
import '../auth/signin_screen.dart';
import 'edit_profile_screen.dart';
import 'change_password_screen.dart';
import 'terms_screen.dart';
import 'privacy_policy_screen.dart';
import 'my_check_ins_screen.dart';
import 'information_screen.dart';
import 'app_info_screen.dart';
import '../reviews/my_reviews_screen.dart';
import '../../core/widgets/social_account_links.dart';
import '../../core/constants/app_text_styles.dart';

/// Accounts created in the app must also be deletable in the app (App Store
/// guideline 5.1.1(v)); the backend cascade lives behind DELETE /auth/delete/user.
Future<void> confirmAccountDeletion(
  BuildContext context, {
  VoidCallback? onDeleted,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Konto löschen?'),
      content: const Text(
        'Ihr Konto und alle zugehörigen Daten (Bewertungen, Check-ins, '
        'gespeicherte Einträge) werden dauerhaft gelöscht. Dies kann nicht '
        'rückgängig gemacht werden.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Abbrechen'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text(
            'Endgültig löschen',
            style: TextStyle(color: Colors.red),
          ),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final auth = context.read<AuthProvider>();
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final success = await auth.deleteAccount();
  if (!success) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          auth.errorMessage ?? 'Konto konnte nicht gelöscht werden.',
        ),
      ),
    );
    return;
  }
  onDeleted?.call();
  navigator.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const SignInScreen()),
    (_) => false,
  );
}

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});
  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  late final Future<Map<String, String>> _social = SiteContentRepository()
      .getSocialLinks();
  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;
    final language = context.watch<AppLanguageProvider>();
    return Scaffold(
      appBar: AppBar(
        title: Text(language.text('Profil', 'Profile')),
        automaticallyImplyLeading: Navigator.canPop(context),
      ),
      body: OwnerPageBackground(
        child: ListView(
          padding: AppSpacing.pagePadding,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  colors: [Color(0xFFE8F8FF), Color(0xFFFFFBDC)],
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.white,
                    radius: 24,
                    backgroundImage: user?.avatar?.isNotEmpty == true
                        ? CachedNetworkImageProvider(user!.avatar!)
                        : null,
                    child: user?.avatar?.isNotEmpty == true
                        ? null
                        : const Icon(Icons.person, color: AppColors.textGrey),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? '',
                          style: const TextStyle(fontSize: AppFontSizes.button),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          user?.email ?? '',
                          style: const TextStyle(
                            fontSize: AppFontSizes.captionSmall,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _section(language.text('Konto', 'Account'), [
              _tile(
                Icons.rate_review_outlined,
                'Meine Bewertungen',
                () => _open(const MyReviewsScreen()),
              ),
              _tile(
                Icons.manage_accounts_outlined,
                language.text('Profil bearbeiten', 'Edit profile'),
                () => _open(const EditProfileScreen()),
              ),
              _tile(
                Icons.key_outlined,
                language.text('Passwort ändern', 'Change password'),
                () => _open(const ChangePasswordScreen()),
              ),
              _tile(
                Icons.location_on_outlined,
                language.text('Meine Check-ins', 'My check-ins'),
                () => _open(const MyCheckInsScreen()),
              ),
            ]),
            FutureBuilder<Map<String, String>>(
              future: _social,
              builder: (context, snapshot) {
                final links = snapshot.data ?? {};
                if (links.isEmpty) return const SizedBox.shrink();
                return _section(language.text('Folgen Sie uns', 'Follow us'), [
                  for (final link in links.entries)
                    _tile(
                      link.key == 'Instagram'
                          ? Icons.camera_alt_outlined
                          : Icons.music_note_outlined,
                      link.key,
                      () => openExternalLink(context, link.value),
                    ),
                ]);
              },
            ),
            _section(language.text('Hilfe & Recht', 'Help & legal'), [
              _tile(
                Icons.info_outline_rounded,
                'Über Signature Dish',
                () => _open(const AppInfoScreen()),
              ),
              _tile(
                Icons.info_outline,
                'Impressum',
                () => _open(const ImpressumScreen()),
              ),
              _tile(
                Icons.contact_support_outlined,
                'Kontakt',
                () => _open(const ContactScreen()),
              ),
              _tile(
                Icons.verified_user_outlined,
                language.text('Geschäftsbedingungen', 'Terms and conditions'),
                () => _open(const TermsScreen()),
              ),
              _tile(
                Icons.shield_outlined,
                language.text('Datenschutzerklärung', 'Privacy policy'),
                () => _open(const PrivacyPolicyScreen()),
              ),
            ]),
            const SocialAccountLinks(),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
                alignment: Alignment.centerLeft,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () async {
                await auth.logout();
                if (!context.mounted) return;
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const SignInScreen()),
                  (_) => false,
                );
              },
              icon: const Icon(Icons.logout),
              label: Text(language.text('Abmelden', 'Log out')),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              onPressed: auth.isLoading
                  ? null
                  : () => confirmAccountDeletion(context),
              child: const Text('Konto löschen'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: AppColors.cardBorder),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            title,
            style: const TextStyle(
              fontSize: AppFontSizes.small,
              color: AppColors.textGrey,
            ),
          ),
        ),
        ...children,
      ],
    ),
  );
  Widget _tile(IconData icon, String title, VoidCallback action) => ListTile(
    leading: Icon(icon, size: 20),
    title: Text(title, style: const TextStyle(fontSize: AppFontSizes.body)),
    trailing: const Icon(Icons.chevron_right, size: 18),
    onTap: action,
  );
}
