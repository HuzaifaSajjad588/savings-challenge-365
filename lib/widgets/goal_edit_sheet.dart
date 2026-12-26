import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../core/services/goal_photo_service.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/formatters.dart';
import '../data/providers/challenge_provider.dart';
import 'goal_photo_preview.dart';

/// Opens a bottom sheet to edit the user's goal name, optional custom goal amount,
/// and (on mobile) optional photo.
Future<void> showGoalEditSheet(BuildContext context, WidgetRef ref) async {
  final config = ref.read(challengeProvider).config;
  final nameController = TextEditingController(text: config.goalName ?? '');
  final amountController = TextEditingController(
    text: config.goalAmount != null ? '${config.goalAmount}' : '',
  );

  String? currentPhotoFileName = config.goalPhotoFileName;
  String? previewPath = kIsWeb
      ? null
      : await GoalPhotoService.resolvePhotoPath(currentPhotoFileName);
  String? amountError;

  if (!context.mounted) {
    nameController.dispose();
    amountController.dispose();
    return;
  }

  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          final colors = context.appColors;
          final bottomInset = MediaQuery.of(context).viewInsets.bottom;

          return Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Edit Goal',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),

                  // Optional photo picker (mobile only; hidden on web)
                  if (!kIsWeb) ...[
                    Row(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: colors.secondarySurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: colors.border),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: GoalPhotoPreview(
                            photoPath: previewPath,
                            fallbackIcon: Icons.image_outlined,
                            iconColor: colors.mutedText,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final files = await FilePicker.pickFiles(
                                    type: FileType.image,
                                  );
                                  if (files.isEmpty ||
                                      files.first.path == null) {
                                    return;
                                  }
                                  final newFileName =
                                      await GoalPhotoService.saveNewPhoto(
                                    sourcePath: files.first.path!,
                                    oldFileName: currentPhotoFileName,
                                  );
                                  final resolved =
                                      await GoalPhotoService.resolvePhotoPath(
                                    newFileName,
                                  );
                                  setModalState(() {
                                    currentPhotoFileName = newFileName;
                                    previewPath = resolved;
                                  });
                                },
                                icon: const Icon(
                                  Icons.photo_library_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  previewPath == null ? 'Add photo' : 'Change',
                                ),
                              ),
                              if (previewPath != null)
                                OutlinedButton(
                                  onPressed: () async {
                                    await GoalPhotoService.deletePhoto(
                                      currentPhotoFileName,
                                    );
                                    setModalState(() {
                                      currentPhotoFileName = null;
                                      previewPath = null;
                                    });
                                  },
                                  child: const Text('Remove'),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],

                  TextField(
                    controller: nameController,
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 50,
                    decoration: const InputDecoration(
                      labelText: 'Goal name (optional)',
                      hintText: 'e.g. New Laptop, Emergency Fund',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: amountController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Goal amount (optional)',
                      prefixText: 'Rs ',
                      hintText:
                          'Default: ${AppFormatters.formatNumber(config.goal)}',
                      errorText: amountError,
                    ),
                  ),
                  const SizedBox(height: 18),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: () {
                            final rawAmt = amountController.text.trim();
                            if (rawAmt.isNotEmpty) {
                              final parsed = int.tryParse(rawAmt);
                              if (parsed == null || parsed <= 0) {
                                setModalState(() {
                                  amountError = 'Enter an amount above 0';
                                });
                                return;
                              }
                            }
                            Navigator.of(context).pop(true);
                          },
                          child: const Text('Save goal'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  final goalName = nameController.text;
  final rawAmount = amountController.text.trim();
  nameController.dispose();
  amountController.dispose();

  if (saved == true) {
    final parsedAmount = rawAmount.isEmpty ? null : int.tryParse(rawAmount);
    await ref.read(challengeProvider.notifier).updateGoal(
          goalName: goalName,
          goalAmount: parsedAmount,
          clearGoalAmount: parsedAmount == null,
          goalPhotoFileName: currentPhotoFileName,
          clearGoalPhoto: currentPhotoFileName == null,
        );
  }
}
