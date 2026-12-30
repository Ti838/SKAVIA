import 'package:flutter/material.dart';

import '../../../../core/localization/bilingual_text.dart';
import '../widgets/organization_profile_sheet.dart';

/// Full-page organization workspace for any signed-in person: answer an
/// invitation or open the organization they belong to, whatever their account
/// type. Opened from the profile menu and from invitation notifications.
class OrganizationWorkspaceScreen extends StatelessWidget {
  const OrganizationWorkspaceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.pick('Organization', 'প্রতিষ্ঠান'))),
      body: const OrganizationProfileSheet(canCreate: false),
    );
  }
}
