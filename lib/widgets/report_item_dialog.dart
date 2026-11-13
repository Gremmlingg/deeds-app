import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../l10n/app_localizations.dart';
import '../../services/captcha_service.dart';
import '../../services/item_service.dart';

class ReportItemDialog extends StatefulWidget {
  final int itemId;
  final String itemTitle;

  const ReportItemDialog({
    super.key,
    required this.itemId,
    required this.itemTitle,
  });

  static Future<void> show(BuildContext context, {required int itemId, required String itemTitle}) async {
    await showDialog(
      context: context,
      builder: (ctx) => ReportItemDialog(itemId: itemId, itemTitle: itemTitle),
    );
  }

  @override
  State<ReportItemDialog> createState() => _ReportItemDialogState();
}

class _ReportItemDialogState extends State<ReportItemDialog> {
  final List<Map<String, String>> _reasonOptions = const [
    {'value': 'Inappropriate Content', 'key': 'moderation.reason_inappropriate'},
    {'value': 'Copyright Violation', 'key': 'moderation.reason_copyright'},
    {'value': 'Spam or Misleading', 'key': 'moderation.reason_spam'},
    {'value': 'Harassment', 'key': 'moderation.reason_harassment'},
    {'value': 'Other', 'key': 'moderation.reason_other'},
  ];

  late String _selectedReason;
  final _detailsController = TextEditingController();
  final _captchaController = TextEditingController();
  CaptchaChallenge? _captchaChallenge;
  bool _isLoadingCaptcha = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedReason = _reasonOptions.first['value']!;
    _captchaController.addListener(_onCaptchaChanged);
    _loadCaptcha();
  }

  void _onCaptchaChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadCaptcha() async {
    setState(() {
      _isLoadingCaptcha = true;
      _captchaController.clear();
    });
    try {
      final challenge = await CaptchaService.fetchCaptcha();
      if (!mounted) return;
      setState(() {
        _captchaChallenge = challenge;
        _isLoadingCaptcha = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingCaptcha = false);
    }
  }

  @override
  void dispose() {
    _detailsController.dispose();
    _captchaController.removeListener(_onCaptchaChanged);
    _captchaController.dispose();
    super.dispose();
  }

  bool get _canSend {
    if (_isSubmitting) return false;
    final captcha = _captchaController.text.trim();
    return captcha.length >= 4 && _captchaChallenge != null;
  }

  Future<void> _submitReport() async {
    if (!_canSend) return;
    setState(() => _isSubmitting = true);
    try {
      await ItemService.reportItem(
        itemId: widget.itemId,
        reason: _selectedReason,
        details: _detailsController.text.trim(),
        captchaToken: _captchaChallenge!.token,
        captchaCode: _captchaController.text.trim(),
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr('moderation.msg_reported') != 'moderation.msg_reported'
                  ? context.tr('moderation.msg_reported')
                  : 'Thank you. Your report has been submitted to the moderation team.',
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        _loadCaptcha();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Text('🚩', style: TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Text(
            context.tr('moderation.btn_report'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.redAccent),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Reporting "${widget.itemTitle}"',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedReason,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              items: _reasonOptions.map((opt) {
                final label = context.tr(opt['key']!);
                return DropdownMenuItem<String>(
                  value: opt['value']!,
                  child: Text(
                    label != opt['key'] ? label : opt['value']!,
                    style: const TextStyle(fontSize: 13),
                  ),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedReason = val);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _detailsController,
              maxLines: 3,
              maxLength: 100,
              decoration: InputDecoration(
                hintText: context.tr('items.filter_desc'),
                contentPadding: const EdgeInsets.all(10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 12),

            // Inline Bot Defense Captcha matching Messages Support
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    height: 46,
                    width: 148,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: _isLoadingCaptcha
                        ? const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                        : (_captchaChallenge != null && _captchaChallenge!.svg.isNotEmpty)
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: SvgPicture.string(
                                  _captchaChallenge!.svg,
                                  fit: BoxFit.contain,
                                ),
                              )
                            : IconButton(
                                icon: const Icon(Icons.refresh, size: 18),
                                onPressed: _loadCaptcha,
                              ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 20),
                    tooltip: context.tr('auth.captcha_refresh'),
                    visualDensity: VisualDensity.compact,
                    onPressed: _loadCaptcha,
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 115,
                    height: 46,
                    child: TextField(
                      controller: _captchaController,
                      textCapitalization: TextCapitalization.characters,
                      textAlign: TextAlign.center,
                      textAlignVertical: TextAlignVertical.center,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 0.8),
                      maxLength: 10,
                      buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                      decoration: InputDecoration(
                        hintText: context.tr('auth.placeholder_captcha_code'),
                        hintStyle: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: isDark ? Colors.grey[400] : Colors.grey[500]),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF0F172A) : Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('common.cancel')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.redAccent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: _canSend ? _submitReport : null,
          child: _isSubmitting
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(context.tr('common.send')),
        ),
      ],
    );
  }
}
