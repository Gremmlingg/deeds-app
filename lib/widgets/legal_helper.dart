import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../../services/api_service.dart';

class LegalHelper {
  static Future<void> showTerms(BuildContext context) {
    final title = context.tr('legal.terms_title');
    return openLegalPage(context, title, '/legal/terms');
  }

  static Future<void> openLegalPage(BuildContext context, String title, String endpoint) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final lang = Localizations.localeOf(context).languageCode;
      final separator = endpoint.contains('?') ? '&' : '?';
      final localizedEndpoint = '$endpoint${separator}lang=$lang';

      final response = await ApiService.get(localizedEndpoint);
      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop(); // Close loading indicator

      String pageTitle = title;
      String content = '';
      if (response is Map<String, dynamic>) {
        if (response.containsKey('title') && (response['title']?.toString().isNotEmpty ?? false)) {
          pageTitle = response['title'].toString();
        }
        if (response.containsKey('content')) {
          content = response['content']?.toString() ?? '';
        } else if (response['data'] is Map<String, dynamic>) {
          final data = response['data'] as Map<String, dynamic>;
          if (data.containsKey('title') && (data['title']?.toString().isNotEmpty ?? false)) {
            pageTitle = data['title'].toString();
          }
          content = data['content']?.toString() ?? '';
        }
      }

      if (!context.mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(pageTitle),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Text(
                content.trim().isEmpty ? 'No information provided yet.' : content,
                style: const TextStyle(fontSize: 14, height: 1.5),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop(); // Close loading indicator
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load $title: $e')),
      );
    }
  }
}
