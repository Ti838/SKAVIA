import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skavia/core/services/skavia_ai_fallback_engine.dart';
import 'package:skavia/core/storage/local_cache_service.dart';
import 'package:skavia/features/admin/data/datasources/admin_remote_datasource.dart';
import 'package:skavia/features/matching/domain/services/matching_scoring_engine.dart';
import 'package:skavia/features/reviews/data/datasources/complaint_remote_datasource.dart';
import 'package:skavia/features/team_project/data/datasources/project_remote_datasource.dart';
import 'package:skavia/features/team_project/data/models/task_item_model.dart';
import 'package:skavia/features/worker/data/datasources/worker_profile_remote_datasource.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group(
    'Phase 6 — Integration, Fresh Empty DB & Multi-Account Parity Tests',
    () {
      test('TaskItemModel.normalizeBoardStatus maps canonical DB statuses to board columns', () {
        expect(TaskItemModel.normalizeBoardStatus('Assigned'), 'To Do');
        expect(TaskItemModel.normalizeBoardStatus('Pending'), 'To Do');
        expect(
          TaskItemModel.normalizeBoardStatus('In Progress'),
          'In Progress',
        );
        expect(TaskItemModel.normalizeBoardStatus('Submitted'), 'In Review');
        expect(TaskItemModel.normalizeBoardStatus('In Review'), 'In Review');
        expect(TaskItemModel.normalizeBoardStatus('Verified'), 'Done');
        expect(TaskItemModel.normalizeBoardStatus('Completed'), 'Done');
      });

      test('WorkerProfileRemoteDataSource.parseSkillsFromDescription strips and extracts skills', () {
        final parsed = WorkerProfileRemoteDataSource.parseSkillsFromDescription(
          'Replaced main 3-phase DB breaker panel | Skills: Electrical Wiring, Panel Testing, Load Balancing',
        );
        expect(parsed.description, 'Replaced main 3-phase DB breaker panel');
        expect(parsed.skills, [
          'Electrical Wiring',
          'Panel Testing',
          'Load Balancing',
        ]);

        final plain = WorkerProfileRemoteDataSource.parseSkillsFromDescription(
          'Clean plumbing installation',
        );
        expect(plain.description, 'Clean plumbing installation');
        expect(plain.skills, isEmpty);
      });

      test(
        'User-scoped LocalCache keys prevent leakage across accounts on logout',
        () async {
          SharedPreferences.setMockInitialValues({});
          await LocalCacheService.instance.init();

          final workerDatasource = WorkerProfileRemoteDataSource(
            supabase: null,
          );

          LocalCacheService.instance.put('worker_edit_profile_draft_userA_v1', {
            'title': 'Electrician A',
          });
          LocalCacheService.instance.put('worker_edit_profile_draft_userB_v1', {
            'title': 'Plumber B',
          });

          expect(
            workerDatasource.loadCachedDraft(userId: 'userA')?['title'],
            'Electrician A',
          );
          expect(
            workerDatasource.loadCachedDraft(userId: 'userB')?['title'],
            'Plumber B',
          );
          expect(workerDatasource.loadCachedDraft(userId: ''), isNull);

          LocalCacheService.instance.clear();
          expect(workerDatasource.loadCachedDraft(userId: 'userA'), isNull);
          expect(workerDatasource.loadCachedDraft(userId: 'userB'), isNull);
        },
      );

      test('Fresh empty database state yields zero fake projects or matching workers without throwing', () async {
        final projectDs = ProjectRemoteDataSource(client: null);
        final projects = await projectDs.getProjectsForUser(
          '00000000-0000-4000-8000-000000000099',
        );
        expect(projects, isEmpty);

        final matches = MatchingScoringEngine.rankCandidates(
          requirementId: '00000000-0000-4000-8000-000000000001',
          requirementZone: 'Banani, Dhaka',
          clientBudget: 3000.0,
          rawWorkers: const [],
        );
        expect(matches, isEmpty);
      });

      test('Smart NID validator regex rejects invalid lengths and accepts 10 or 17 digits', () {
        final nidRegex = RegExp(r'^(?:\d{10}|\d{17})$');
        expect(nidRegex.hasMatch('1234567890'), isTrue);
        expect(nidRegex.hasMatch('19952612345678901'), isTrue);
        expect(nidRegex.hasMatch('12345678'), isFalse);
        expect(nidRegex.hasMatch('1234567890123'), isFalse);
        expect(nidRegex.hasMatch('12345abcde'), isFalse);
      });

      test('ComplaintRemoteDataSource rejects unauthenticated/guest complaints cleanly', () async {
        final ds = ComplaintRemoteDataSource(supabase: null);
        expect(ds.resolveUserId(), isEmpty);
        final res = await ds.submitComplaintDetailed(
          userId: '',
          payload: {'complaint_id': 'c-1', 'description': 'Test complaint'},
        );
        expect(res.submittedOnline, isFalse);
        expect(res.queuedOffline, isFalse);
        expect(res.error, isNotNull);
      });

      test('AdminRemoteDataSource blocks direct client verification and dispute mutations', () async {
        final adminDs = AdminRemoteDataSource(client: null);
        expect(
          () => adminDs.reviewVerification('v-1', true),
          throwsUnsupportedError,
        );
        expect(
          () => adminDs.resolveDispute('d-1', 'Resolved'),
          throwsUnsupportedError,
        );
      });

      test('SkaviaAiFallbackEngine classifies core and specialized SKAVIA branches deterministically', () {
        final agri = SkaviaAiFallbackEngine.diagnoseRequirement(
          'Need irrigation pump repair on farm',
        );
        expect(agri['category_name'], 'Agriculture & Irrigation Ops');

        final digi = SkaviaAiFallbackEngine.diagnoseRequirement(
          'Install 4 CCTV cameras and POS network',
        );
        expect(digi['category_name'], 'IT & Security Infrastructure');

        final evnt = SkaviaAiFallbackEngine.diagnoseRequirement(
          'Stage lighting and sound rigging for corporate event',
        );
        expect(evnt['category_name'], 'Events & Technical AV Ops');
      });
    },
  );
}
