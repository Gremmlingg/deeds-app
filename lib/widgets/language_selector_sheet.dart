import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../providers/locale_provider.dart';

class LanguageSelectorSheet extends StatelessWidget {
  const LanguageSelectorSheet({super.key});

  static Future<void> show(BuildContext context) {
    // Proactively refresh live enabled languages from server
    try {
      Provider.of<LocaleProvider>(context, listen: false).fetchRemoteLanguages();
    } catch (_) {}

    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => const LanguageSelectorSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final localeProvider = Provider.of<LocaleProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final currentCode = localeProvider.languageCode;

    final maxHeight = MediaQuery.of(context).size.height * 0.75;

    return SafeArea(
      child: Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[700] : Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  context.tr('profile.lang_pref_title'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Close',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.separated(
                itemCount: localeProvider.availableLanguages.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (ctx, idx) {
                  final lang = localeProvider.availableLanguages[idx];
                  final isSelected = (lang.code == currentCode);

                  return InkWell(
                    onTap: () {
                      final selectedCode = lang.code;
                      // Close bottom sheet immediately so it never gets stuck
                      Navigator.of(context).pop();

                      // Update locale
                      localeProvider.setLanguage(selectedCode);

                      // Update server profile in background if logged in
                      if (authProvider.isAuthenticated) {
                        authProvider.updateProfile(language: selectedCode).catchError((_) {});
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (isDark ? const Color(0xFF312E81).withValues(alpha: 0.7) : theme.primaryColor.withValues(alpha: 0.12))
                            : (isDark ? const Color(0xFF1E293B) : Colors.grey[50]),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? (isDark ? const Color(0xFF818CF8) : theme.primaryColor)
                              : (isDark ? const Color(0xFF334155) : Colors.grey[200]!),
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Text(lang.flag, style: const TextStyle(fontSize: 24)),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lang.name,
                                  style: TextStyle(
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                    fontSize: 15,
                                    color: isSelected
                                        ? (isDark ? const Color(0xFFA5B4FC) : theme.primaryColor)
                                        : (isDark ? Colors.white : Colors.black87),
                                  ),
                                ),
                                Text(
                                  lang.label,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isSelected
                                        ? (isDark ? const Color(0xFFC7D2FE) : theme.primaryColor.withValues(alpha: 0.8))
                                        : (isDark ? Colors.grey[400] : Colors.grey[600]),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isSelected)
                            Icon(Icons.check_circle, color: isDark ? const Color(0xFF818CF8) : theme.primaryColor, size: 22)
                          else
                            Icon(Icons.radio_button_unchecked, color: isDark ? Colors.grey[600] : Colors.grey, size: 20),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
