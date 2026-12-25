import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../shared/empty_states/empty_data_view.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../core/localization/bilingual_text.dart';

class SupportFaqScreen extends StatefulWidget {
  const SupportFaqScreen({super.key});

  @override
  State<SupportFaqScreen> createState() => _SupportFaqScreenState();
}

class _SupportFaqScreenState extends State<SupportFaqScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'All';

  static const List<String> _categories = [
    'All',
    'Booking',
    'Payments',
    'Teams',
    'Safety',
  ];

  static const List<Map<String, String>> _faqs = [
    {
      'category': 'Booking',
      'q': 'How does the 4-digit Job OTP verification work?',
      'qBn': '৪-সংখ্যার কাজ শেষের কোড কীভাবে কাজ করে?',
      'aBn': 'সার্ভিস বুক করলে আপনার অনুরোধের জন্য একটি গোপন ৪-সংখ্যার কোড তৈরি হয়। কাজ শেষ হয়েছে কি না দেখে নেওয়ার পরই কোডটি বিশেষজ্ঞকে দিন। কোড দিলে এসক্রো থেকে তাঁর পেমেন্ট ছাড় হয়।',
      'a': 'When you book a service, a secret 4-digit OTP is generated for your service request. Share this code with your SKAVIA specialist only after inspecting the completed job so payout escrow can be released safely.',
    },
    {
      'category': 'Payments',
      'q': 'What is the SKAVIA transparent 15% fee?',
      'qBn': 'SKAVIA-র ১৫% ফি কী?',
      'aBn': 'SKAVIA-তে বুক করলে গ্রাহকের কোনো লুকানো চার্জ নেই। ১৫% প্ল্যাটফর্ম ফি দিয়ে এসক্রো সুরক্ষা, এনআইডি যাচাই, কাজের মান দেখা ও বিরোধ মীমাংসার খরচ চলে।',
      'a': 'Booking on SKAVIA carries zero hidden surcharges for clients. A 15% transparent platform management fee covers escrow protection, NID verification, quality coordination, and dispute mediation.',
    },
    {
      'category': 'Teams',
      'q': 'How do multi-skill Turnkey Business Projects work?',
      'qBn': 'একাধিক দক্ষতার ব্যবসায়িক প্রজেক্ট কীভাবে চলে?',
      'aBn': 'প্রতিষ্ঠান ও ব্যবসায়িক গ্রাহক এক অনুরোধেই কয়েক ধরনের কাজ পোস্ট করতে পারেন। SKAVIA যাচাইকৃত বিশেষজ্ঞ দেয়, একজন টিম লিডার ঠিক করে এবং টাস্ক ও মাইলস্টোন এক জায়গায় রাখে।',
      'a': 'Organizations and Business Clients can post complex requirements spanning multiple trades. SKAVIA assigns verified specialists, coordinates a dedicated Team Leader, and tracks tasks and milestones centrally.',
    },
    {
      'category': 'Safety',
      'q': 'Are SKAVIA specialists verified before dispatch?',
      'qBn': 'কাজে পাঠানোর আগে কি বিশেষজ্ঞদের যাচাই করা হয়?',
      'aBn': 'হ্যাঁ। যাচাইকৃত ব্যাজ ও কাজ পাওয়ার আগে বিশেষজ্ঞরা জাতীয় পরিচয়পত্র (এনআইডি) ও কাজের সার্টিফিকেট SKAVIA-র সুরক্ষিত জায়গায় জমা দেন।',
      'a': 'Yes. Specialists submit National ID (NID) and trade certificates into SKAVIA restricted storage before receiving verified badges and live dispatch eligibility.',
    },
    {
      'category': 'Payments',
      'q': 'Where can I download my receipts?',
      'qBn': 'আমার রসিদ কোথায় পাব?',
      'aBn': 'প্রোফাইল -> লেনদেনের ইতিহাস ও ইনভয়েস (অথবা সেটিংস -> লেনদেনের ইতিহাস) খুলে শেষ হওয়া লেনদেন ও বিস্তারিত ইনভয়েস দেখুন।',
      'a': 'Open Profile -> Transaction History & Invoices (or Settings -> Transaction History) to inspect completed transactions and itemized escrow invoices.',
    },
    {
      'category': 'Safety',
      'q': 'What happens if I request account deletion?',
      'qBn': 'অ্যাকাউন্ট মুছে ফেলার অনুরোধ করলে কী হয়?',
      'aBn': 'অনুরোধ করলে অ্যাকাউন্টে প্রবেশ বন্ধ হয় এবং অবস্থার পরিবর্তন রেকর্ড হয়। এখনকার ব্যবস্থায় ব্যক্তিগত তথ্য স্থায়ীভাবে মুছে গেছে কি না তা নিশ্চিত করা হয় না; তথ্য সংরক্ষণ নিয়ে প্রশ্ন থাকলে সাপোর্টে যোগাযোগ করুন।',
      'a': 'The request disables account access and records an account status change. The current flow does not confirm permanent erasure of personal data; contact support for data-retention questions.',
    },
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _launchContact(Uri uri, String fallbackText) async {
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
        return;
      }
    } catch (_) {}
    if (mounted) {
      UiFeedbackHelper.showInfo(context, fallbackText);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = context.skavia;
    final query = _searchController.text.trim().toLowerCase();

    final filtered = _faqs.where((item) {
      final matchesCat =
          _selectedCategory == 'All' || item['category'] == _selectedCategory;
      final matchesQuery =
          query.isEmpty ||
          item['q']!.toLowerCase().contains(query) ||
          item['a']!.toLowerCase().contains(query) ||
          item['qBn']!.contains(query) ||
          item['aBn']!.contains(query);
      return matchesCat && matchesQuery;
    }).toList();

    return Scaffold(
      appBar: AppAppBar(
        title: context.pick('Help Center & FAQ', 'সাহায্য ও প্রশ্নোত্তর'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDimensions.paddingLarge),
          children: [
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: context.pick(
                  'Search FAQs, OTP, escrow, verification...',
                  'প্রশ্ন, কোড, এসক্রো, যাচাই খুঁজুন...',
                ),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _categories.map((cat) {
                final selected = _selectedCategory == cat;
                return ChoiceChip(
                  label: Text(context.localized(cat)),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            if (filtered.isEmpty)
              EmptyDataView(
                icon: Icons.help_outline_rounded,
                title: context.pick(
                  'No Matching Questions',
                  'মিল আছে এমন প্রশ্ন নেই',
                ),
                message: context.pick(
                  'Try clearing your search filter or contact support directly.',
                  'খোঁজার লেখাটি মুছে দেখুন অথবা সরাসরি সাপোর্টে যোগাযোগ করুন।',
                ),
              )
            else
              ...filtered.map(
                (faq) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 2,
                    ),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 6),
                      childrenPadding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
                      shape: const Border(),
                      title: Text(
                        context.pick(faq['q']!, faq['qBn']!),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        context.localized(faq['category']!),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: tokens.brandAccent,
                        ),
                      ),
                      children: [
                        Text(
                          context.pick(faq['a']!, faq['aBn']!),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: colorScheme.onSurfaceVariant,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            const SizedBox(height: 16),
            Text(
              context.pick('Need Direct Assistance?', 'সরাসরি সাহায্য দরকার?'),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _launchContact(
                    Uri(
                      scheme: 'mailto',
                      path: AppConstants.supportEmail,
                      queryParameters: {'subject': 'SKAVIA Support Request'},
                    ),
                    context.pick(
                      'Email support: ${AppConstants.supportEmail}',
                      'সাপোর্টে ইমেইল করুন: ${AppConstants.supportEmail}',
                    ),
                  ),
                  icon: const Icon(Icons.email_outlined, size: 18),
                  label: Text(
                    context.pick('Email Support', 'সাপোর্টে ইমেইল করুন'),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () =>
                      Navigator.pushNamed(context, AppRoutes.submitComplaint),
                  icon: const Icon(Icons.report_problem_outlined, size: 18),
                  label: Text(context.pick('File a Complaint', 'অভিযোগ করুন')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
