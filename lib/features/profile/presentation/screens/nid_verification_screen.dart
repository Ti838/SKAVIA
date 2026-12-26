import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/constants/database_tables.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/media_picker_service.dart';
import '../../../../core/storage/remote_storage_datasource.dart';
import '../../../../shared/widgets/app_app_bar.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../data/datasources/nid_verification_remote_datasource.dart';
import '../../data/models/nid_verification_status_model.dart';
import '../controllers/profile_controller.dart';
import '../../../../core/localization/bilingual_text.dart';

part 'nid_verification_screen_actions.dart';
part 'nid_verification_screen_sections.dart';

/// Screen allowing any citizen member or specialist to submit and inspect
/// their Bangladesh National ID (NID) compliance status.
class NidVerificationScreen extends StatefulWidget {
  final ProfileController? controller;

  const NidVerificationScreen({super.key, this.controller});

  @override
  State<NidVerificationScreen> createState() => _NidVerificationScreenState();
}

/// What the parts of this screen share.
abstract class _NidVerificationScreenStateBase
    extends State<NidVerificationScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();

  final _nidController = TextEditingController();

  final _dobController = TextEditingController();

  final _datasource = NidVerificationRemoteDataSource();

  NidVerificationStatusModel? _statusModel;

  bool _isLoading = true;

  bool _isSubmitting = false;

  bool _isResubmitting = false;

  bool _uploadingFront = false;

  bool _uploadingBack = false;

  String? _frontImageUrl;

  String? _backImageUrl;

  bool get _frontPhotoAttached =>
      _frontImageUrl != null && _frontImageUrl!.isNotEmpty;

  bool get _backPhotoAttached =>
      _backImageUrl != null && _backImageUrl!.isNotEmpty;

  ProfileController get _effectiveController =>
      widget.controller ?? ProfileController.shared;
}

class _NidVerificationScreenState extends _NidVerificationScreenStateBase
    with
        _NidVerificationScreenStateActions,
        _NidVerificationScreenStateSections {
  @override
  void initState() {
    super.initState();
    _loadInitialStatus();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nidController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isBn = context.isBengali;

    final currentStatus = _statusModel?.status ?? NidStatus.unverified;
    final showForm =
        (currentStatus == NidStatus.unverified) ||
        (currentStatus == NidStatus.rejected && _isResubmitting);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppAppBar(
        title: isBn
            ? 'জাতীয় পরিচয়পত্র যাচাইকরণ'
            : 'National ID (NID) Verification',
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
              physics: const ClampingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Status Overview Banner
                  _buildStatusOverviewBanner(context, currentStatus, isBn),
                  const SizedBox(height: 20),

                  // 2. Either Form OR Status Details
                  if (showForm)
                    _buildVerificationForm(context, isBn)
                  else
                    _buildStatusDetails(context, currentStatus, isBn),
                ],
              ),
            ),
    );
  }
}
