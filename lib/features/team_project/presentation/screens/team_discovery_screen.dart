import 'package:flutter/material.dart';

import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/storage/local_cache_service.dart';
import '../../../../core/utils/supabase_guard.dart';
import '../../../../core/utils/ui_feedback_helper.dart';
import '../../../../core/constants/database_tables.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../widgets/team_discovery_card.dart';
import '../widgets/team_discovery_filter_chip.dart';
import '../../../../core/localization/bilingual_text.dart';

/// Screen 9: Team Discovery ("Find Teams") with real filtering and bookmark persistence.
class TeamDiscoveryScreen extends StatefulWidget {
  const TeamDiscoveryScreen({super.key});

  @override
  State<TeamDiscoveryScreen> createState() => _TeamDiscoveryScreenState();
}

class _TeamDiscoveryScreenState extends State<TeamDiscoveryScreen> {
  static const String _savedTeamsCacheKey = 'team_discovery_saved_ids';

  String _selectedSkill = 'All Skills';
  String _selectedLocation = 'All Locations';
  String _selectedAvailability = 'Any';

  bool _isLoading = true;
  bool _hasError = false;
  List<Map<String, dynamic>> _teams = [];
  List<String> _skillOptions = const ['All Skills'];
  List<String> _locationOptions = const ['All Locations'];
  Set<String> _savedIds = {};

  @override
  void initState() {
    super.initState();
    final cachedSaved = LocalCacheService.instance.get(_savedTeamsCacheKey);
    _savedIds = cachedSaved is List
        ? cachedSaved.map((e) => e.toString()).toSet()
        : {};
    _loadTeams();
  }

  Future<void> _loadTeams() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    final client = tryGetSupabaseClient();
    if (client == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    try {
      final res = await client
          .from(DatabaseTables.teams)
          .select(
            'team_id, name, project_id, status, '
            'projects(status), '
            'team_members(role_in_team, worker_profiles(rating_average, completed_jobs, working_area, title))',
          )
          .limit(20);
      if (mounted) {
        final loadedTeams = (res as List).map((t) {
          final id = t['team_id']?.toString() ?? '';
          final memberRows =
              (t['team_members'] as List?)?.whereType<Map>().toList() ?? [];
          double ratingSum = 0.0;
          int ratedCount = 0;
          int totalJobs = 0;
          final skills = <String>{};
          String loc = 'Dhaka';

          for (final mr in memberRows) {
            final role = mr['role_in_team']?.toString().trim() ?? '';
            if (role.isNotEmpty) skills.add(role);
            final wp = mr['worker_profiles'] as Map<String, dynamic>?;
            if (wp != null) {
              final title = wp['title']?.toString().trim() ?? '';
              if (title.isNotEmpty) skills.add(title);
              final area = wp['working_area']?.toString().trim() ?? '';
              if (area.isNotEmpty) loc = area;
              final r = (wp['rating_average'] as num?)?.toDouble() ?? 0.0;
              if (r > 0) {
                ratingSum += r;
                ratedCount++;
              }
              totalJobs += (wp['completed_jobs'] as num?)?.toInt() ?? 0;
            }
          }

          final proj = t['projects'] as Map<String, dynamic>?;
          final teamStatus = t['status']?.toString() ?? 'Active';
          return {
            'id': id,
            'projectId': t['project_id']?.toString() ?? '',
            'name': t['name']?.toString() ?? 'Project Crew',
            'membersCount': memberRows.length,
            'projectsCount': proj != null ? 1 : (totalJobs > 0 ? totalJobs : 0),
            'rating': ratedCount > 0 ? ratingSum / ratedCount : 0.0,
            'reviews': ratedCount,
            'avatar': '',
            'skills': skills.take(4).toList(),
            'location': loc,
            'availability': teamStatus == 'Active' ? 'Immediate' : teamStatus,
            'isSaved': _savedIds.contains(id),
          };
        }).toList();
        final dynamicSkills = <String>{'All Skills'};
        final dynamicLocations = <String>{'All Locations'};
        for (final tm in loadedTeams) {
          for (final s in (tm['skills'] as List<dynamic>? ?? const [])) {
            final str = s.toString().trim();
            if (str.isNotEmpty) dynamicSkills.add(str);
          }
          final locStr = tm['location']?.toString().trim() ?? '';
          if (locStr.isNotEmpty) dynamicLocations.add(locStr);
        }
        try {
          final catalogSkills = await client
              .from(DatabaseTables.skills)
              .select('name')
              .limit(40);
          for (final sr in (catalogSkills as List)) {
            final sName = sr['name']?.toString().trim() ?? '';
            if (sName.isNotEmpty) dynamicSkills.add(sName);
          }
        } catch (_) {}
        setState(() {
          _teams = loadedTeams;
          _skillOptions = dynamicSkills.toList();
          _locationOptions = dynamicLocations.toList();
          if (!_skillOptions.contains(_selectedSkill)) {
            _selectedSkill = 'All Skills';
          }
          if (!_locationOptions.contains(_selectedLocation)) {
            _selectedLocation = 'All Locations';
          }
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  List<Map<String, dynamic>> get _filteredTeams {
    return _teams.where((team) {
      final skills = (team['skills'] as List<dynamic>? ?? [])
          .map((e) => e.toString().toLowerCase())
          .toList();
      final matchesSkill =
          _selectedSkill == 'All Skills' ||
          skills.contains(_selectedSkill.toLowerCase());
      final matchesLocation =
          _selectedLocation == 'All Locations' ||
          team['location'] == _selectedLocation;
      final matchesAvailability =
          _selectedAvailability == 'Any' ||
          team['availability'] == _selectedAvailability;
      return matchesSkill && matchesLocation && matchesAvailability;
    }).toList();
  }

  void _resetFilters() {
    setState(() {
      _selectedSkill = 'All Skills';
      _selectedLocation = 'All Locations';
      _selectedAvailability = 'Any';
    });
  }

  void _toggleSaved(Map<String, dynamic> team) {
    final nextSaved = !(team['isSaved'] == true);
    setState(() {
      team['isSaved'] = nextSaved;
    });
    final savedIds = _teams
        .where((t) => t['isSaved'] == true)
        .map((t) => t['id'].toString())
        .toList();
    LocalCacheService.instance.put(_savedTeamsCacheKey, savedIds);
    UiFeedbackHelper.showInfo(
      context,
      nextSaved
          ? pickText(
              '${team['name']} saved to your shortlist',
              '${team['name']} আপনার পছন্দের তালিকায় যোগ হয়েছে',
            )
          : pickText(
              '${team['name']} removed from shortlist',
              '${team['name']} পছন্দের তালিকা থেকে সরানো হয়েছে',
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.skavia;
    final visibleTeams = _filteredTeams;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppAppBar(title: context.pick('Find Teams', 'টিম খুঁজুন')),
      body: SafeArea(
        child: Column(
          children: [
            // Filter Pills Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    TeamDiscoveryFilterChip(
                      label: context.pick('Skills', 'দক্ষতা'),
                      value: _selectedSkill,
                      isActive: _selectedSkill != 'All Skills',
                      onTap: () {
                        setState(() {
                          final opts = _skillOptions;
                          final idx = opts.indexOf(_selectedSkill);
                          _selectedSkill =
                              opts[((idx < 0 ? 0 : idx) + 1) % opts.length];
                        });
                      },
                    ),
                    const SizedBox(width: 10),
                    TeamDiscoveryFilterChip(
                      label: context.pick('Location', 'এলাকা'),
                      value: _selectedLocation,
                      isActive: _selectedLocation != 'All Locations',
                      onTap: () {
                        setState(() {
                          final opts = _locationOptions;
                          final idx = opts.indexOf(_selectedLocation);
                          _selectedLocation =
                              opts[((idx < 0 ? 0 : idx) + 1) % opts.length];
                        });
                      },
                    ),
                    const SizedBox(width: 10),
                    TeamDiscoveryFilterChip(
                      label: context.pick('Availability', 'কখন পাওয়া যাবে'),
                      value: _selectedAvailability,
                      isActive: _selectedAvailability != 'Any',
                      onTap: () {
                        setState(() {
                          const opts = [
                            'Any',
                            'Immediate',
                            'Part-time',
                            'Full-time',
                          ];
                          _selectedAvailability =
                              opts[(opts.indexOf(_selectedAvailability) + 1) %
                                  opts.length];
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Teams List or Contextual Empty / Error State
            Expanded(
              child: _isLoading
                  ? Center(
                      child: CircularProgressIndicator(
                        color: tokens.brandAccent,
                      ),
                    )
                  : _hasError
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.cloud_off_rounded,
                              size: 48,
                              color: context.colorScheme.error,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              context.pick(
                                'Unable to load teams',
                                'টিম লোড করা যায়নি',
                              ),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ElevatedButton.icon(
                              onPressed: _loadTeams,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: Text(
                                context.pick('Retry', 'আবার চেষ্টা করুন'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : visibleTeams.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.groups_2_outlined,
                              size: 48,
                              color: tokens.mutedText,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              (_selectedSkill != 'All Skills' ||
                                      _selectedLocation != 'All Locations' ||
                                      _selectedAvailability != 'Any')
                                  ? context.pick(
                                      'No teams match these filters',
                                      'এই ফিল্টারে কোনো টিম পাওয়া যায়নি',
                                    )
                                  : context.pick(
                                      'No teams registered yet',
                                      'এখনও কোনো টিম নিবন্ধিত হয়নি',
                                    ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: context.colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              (_selectedSkill != 'All Skills' ||
                                      _selectedLocation != 'All Locations' ||
                                      _selectedAvailability != 'Any')
                                  ? context.pick(
                                      'Try adjusting skills, location, or availability.',
                                      'দক্ষতা, এলাকা বা সময় বদলে দেখুন।',
                                    )
                                  : context.pick(
                                      'Project teams will show here once they are formed.',
                                      'বিভিন্ন কাজের প্রজেক্ট টিম তৈরি হলে এখানে দেখা যাবে।',
                                    ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: tokens.mutedText,
                              ),
                            ),
                            if (_selectedSkill != 'All Skills' ||
                                _selectedLocation != 'All Locations' ||
                                _selectedAvailability != 'Any') ...[
                              const SizedBox(height: 14),
                              TextButton.icon(
                                onPressed: _resetFilters,
                                icon: Icon(
                                  Icons.refresh_rounded,
                                  size: 18,
                                  color: tokens.brandAccent,
                                ),
                                label: Text(
                                  context.pick(
                                    'Reset Filters',
                                    'ফিল্টার মুছুন',
                                  ),
                                  style: TextStyle(
                                    color: tokens.brandAccent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                      itemCount: visibleTeams.length,
                      itemBuilder: (context, index) {
                        final team = visibleTeams[index];
                        return TeamDiscoveryCard(
                          team: team,
                          onToggleSaved: () => _toggleSaved(team),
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
