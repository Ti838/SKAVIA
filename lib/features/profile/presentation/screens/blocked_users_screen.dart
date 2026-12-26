import 'package:flutter/material.dart';

import '../../../../core/localization/bilingual_text.dart';
import '../../../../core/utils/user_error_text.dart';
import '../../../../shared/empty_states/empty_data_view.dart';
import '../../../../shared/error_states/error_view.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/user_avatar.dart';
import '../../../chat/data/datasources/user_blocks_datasource.dart';

class BlockedUsersScreen extends StatefulWidget {
  final UserBlocksDataSource dataSource;

  const BlockedUsersScreen({
    super.key,
    this.dataSource = const UserBlocksDataSource(),
  });

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  List<BlockedUser>? _people;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final people = await widget.dataSource.fetchAll();
      if (!mounted) return;
      setState(() {
        _people = people;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = userErrorText(e));
    }
  }

  Future<void> _unblock(BlockedUser person) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.dataSource.setBlocked(person.id, false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            pickText(
              '${person.name} can message you again.',
              '${person.name} আবার আপনাকে বার্তা পাঠাতে পারবেন।',
            ),
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(userErrorText(e))));
    }
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final people = _people;
    final Widget body;
    if (people == null) {
      body = _error == null
          ? const Center(child: CircularProgressIndicator())
          : ErrorView(
              title: context.pick(
                'Could not load the list',
                'তালিকা আনা যায়নি',
              ),
              message: _error!,
              onRetry: () {
                setState(() => _error = null);
                _load();
              },
            );
    } else if (people.isEmpty) {
      body = EmptyDataView(
        icon: Icons.block_rounded,
        title: context.pick('No one is blocked', 'কাউকে ব্লক করা নেই'),
        message: context.pick(
          'You can block someone from the menu in a chat.',
          'চ্যাটের মেনু থেকে কাউকে ব্লক করতে পারবেন।',
        ),
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          for (final person in people)
            ListTile(
              leading: UserAvatar(
                imageUrl: person.avatarUrl,
                name: person.name,
                radius: 20,
              ),
              title: Text(context.localized(person.name)),
              subtitle: Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => _unblock(person),
                  child: Text(context.pick('Unblock', 'ব্লক খুলুন')),
                ),
              ),
            ),
        ],
      );
    }
    return Scaffold(
      appBar: AppAppBar(
        title: context.pick('Blocked people', 'ব্লক করা ব্যক্তি'),
      ),
      body: SafeArea(child: body),
    );
  }
}
