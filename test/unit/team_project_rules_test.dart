import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/features/team_project/data/models/task_item_model.dart';
import 'package:skavia/features/team_project/domain/entities/project_permissions.dart';
import 'package:skavia/features/team_project/presentation/screens/team_discovery_screen.dart';

void main() {
  group('ProjectPermissions', () {
    final members = [
      {'userId': 'lead', 'isLeader': true},
      {'userId': 'worker', 'isLeader': false},
    ];
    ProjectPermissions forUser(String? id, {String? orgRole}) =>
        ProjectPermissions.resolve(
          userId: id,
          clientId: 'client',
          members: members,
          orgRole: orgRole,
        );

    test('money actions belong to the client only', () {
      expect(forUser('client').canManageMoney, isTrue);
      expect(forUser('lead').canManageMoney, isFalse);
      expect(forUser('worker').canManageMoney, isFalse);
    });

    test('only the Team Leader submits a milestone', () {
      expect(forUser('lead').canSubmitMilestone, isTrue);
      expect(forUser('client').canSubmitMilestone, isFalse);
    });

    test('a plain member submits work but cannot manage', () {
      final p = forUser('worker');
      expect(p.canSubmitWork, isTrue);
      expect(p.canManageTasks, isFalse);
      expect(p.canAddMember, isFalse);
      expect(p.canReviewWork, isFalse);
    });

    test('organization managers manage tasks, outsiders do nothing', () {
      expect(forUser('boss', orgRole: 'Manager').canManageTasks, isTrue);
      expect(forUser('boss', orgRole: 'Member').canManageTasks, isFalse);
      expect(forUser(null).canSubmitWork, isFalse);
    });
  });

  group('milestones', () {
    test('suggested amount never exceeds a small budget', () {
      expect(suggestedMilestoneAmount(300), 300);
      expect(suggestedMilestoneAmount(800), 500);
      expect(suggestedMilestoneAmount(10000), 5000);
    });

    test('funding picks the stored unpaid milestone', () {
      final found = unpaidMilestone([
        {'status': 'Released', 'gross_amount': 100},
        {'status': 'AwaitingPayment', 'gross_amount': 700},
      ]);
      expect(found?['gross_amount'], 700);
    });

    test('a project completes only when nothing is held', () {
      Map<String, dynamic> m(String s) => {'status': s};
      expect(canCompleteProject('Requested', [m('Released')]), isTrue);
      expect(canCompleteProject('Requested', [m('Pending')]), isFalse);
      expect(
        canCompleteProject('Requested', [m('Released'), m('EscrowHeld')]),
        isFalse,
      );
      expect(canCompleteProject('Completed', [m('Released')]), isFalse);
    });
  });

  test('a loaded task keeps its priority, payout and assignee', () {
    final task = TaskItemModel.fromJson({
      'task_id': 't1',
      'priority': 'Urgent',
      'budget_weight': 8500,
      'team_members': {
        'worker_profiles': {
          'users': {'full_name': 'Rahim'},
        },
      },
    });
    expect(task.priority, 'Urgent');
    expect(task.budgetWeight, 8500);
    expect(task.assignedWorkerName, 'Rahim');
  });

  test('a public team row gets no invented figures', () {
    final team = teamFromPublicRow({'team_id': 'a', 'member_count': 2});
    expect(team['location'], '');
    expect(team['reviews'], 0);
    expect(team['completedJobs'], 0);
    expect(team['projectId'], '');
    expect(team['availability'], 'Busy');
  });
}
