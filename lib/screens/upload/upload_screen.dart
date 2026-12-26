import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/theme/app_typography.dart';
import '../../core/services/storage_service.dart';
import '../../providers/meal_provider.dart';
import '../../providers/service_providers.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/section_title.dart';
import 'package:go_router/go_router.dart';
import '../../routes/app_router.dart';
import '../../core/utils/date_utils.dart';
import '../../core/services/impl/excel_extractor_service.dart';

/// Upload screen — import PDF or image menu with real OCR pipeline.
class UploadScreen extends ConsumerWidget {
  const UploadScreen({super.key});

  // ── File Picking ──────────────────────────────────────────────────────────

  Future<void> _pickPdf(BuildContext context, WidgetRef ref) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        withData: false,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      if (file.path == null) return;

      ref.read(uploadStateProvider.notifier).setFiles(
        paths: [file.path!],
        name: file.name,
        isPdf: true,
      );
    } catch (e) {
      ref.read(uploadStateProvider.notifier).setFailure('Could not open file picker: $e');
    }
  }

  Future<void> _pickExcel(BuildContext context, WidgetRef ref) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
        withData: false,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      if (file.path == null) return;

      ref.read(uploadStateProvider.notifier).setFiles(
        paths: [file.path!],
        name: file.name,
        isPdf: false, // Excel is not PDF; extension check in _runOcr
      );
    } catch (e) {
      ref.read(uploadStateProvider.notifier).setFailure('Could not open file picker: $e');
    }
  }

  Future<void> _pickImage(BuildContext context, WidgetRef ref) async {
    // Show bottom sheet to choose between camera and gallery
    if (!context.mounted) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ImageSourceSheet(),
    );
    if (source == null) return;

    try {
      final picker = ImagePicker();
      List<XFile> pickedFiles = [];
      
      if (source == ImageSource.camera) {
        final picked = await picker.pickImage(
          source: source,
          imageQuality: 90,
          maxWidth: 2048,
        );
        if (picked != null) pickedFiles.add(picked);
      } else {
        pickedFiles = await picker.pickMultiImage(
          imageQuality: 90,
          maxWidth: 2048,
        );
      }
      if (pickedFiles.isEmpty) return;

      final paths = pickedFiles.map((e) => e.path).toList();
      final name = pickedFiles.length == 1 
          ? pickedFiles.first.name 
          : '${pickedFiles.length} Images';

      ref.read(uploadStateProvider.notifier).setFiles(
        paths: paths,
        name: name,
        isPdf: false,
      );
    } catch (e) {
      ref.read(uploadStateProvider.notifier).setFailure('Could not access camera/gallery: $e');
    }
  }

  // ── OCR / Excel Pipeline ──────────────────────────────────────────────────

  /// Returns true when [path] is an Excel file (.xlsx or .xls).
  bool _isExcelPath(String path) {
    final ext = path.split('.').last.toLowerCase();
    return ext == 'xlsx' || ext == 'xls';
  }

  Future<void> _runOcr(BuildContext context, WidgetRef ref) async {
    final state   = ref.read(uploadStateProvider);
    final paths   = state.selectedFilePaths;
    if (paths == null || paths.isEmpty) return;

    ref.read(uploadStateProvider.notifier).setProcessing();

    final onProgress = (String msg) {
      ref.read(uploadStateProvider.notifier).setProgress(msg);
    };

    try {
      // ── Excel branch: never touch OCR ──────────────────────────────────
      if (_isExcelPath(paths.first)) {
        final excelService = ExcelExtractorService();
        final result = await excelService.extractFromExcel(
          paths.first,
          onProgress: onProgress,
        );

        if (!result.success || result.parsedMenus.isEmpty) {
          final msg = result.error ?? 'No menu data could be extracted from the Excel file.';
          ref.read(uploadStateProvider.notifier).setFailure(msg);
          _showSnackBar(context, msg, isError: true);
          return;
        }

        ref.read(uploadStateProvider.notifier).setIdle();
        if (!context.mounted) return;
        context.push(
          AppRoutes.ocrReview,
          extra: {'menus': result.parsedMenus},
        );
        return;
      }

      // ── PDF / Image branch: unchanged OCR pipeline ─────────────────────
      final ocrService = ref.read(ocrServiceProvider);

      final result = state.isPdf
          ? await ocrService.extractFromPdf(paths.first, onProgress: onProgress)
          : await ocrService.extractFromImages(paths, onProgress: onProgress);

      var finalMenus = result.parsedMenus;

      if (result.success && finalMenus.isEmpty && result.rawText.trim().isNotEmpty) {
        if (!context.mounted) return;
        final selectedDate = await showDatePicker(
          context: context,
          initialDate: DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2030),
          helpText: 'Select Menu Date',
          confirmText: 'Continue',
        );

        if (selectedDate == null) {
          ref.read(uploadStateProvider.notifier).setFailure('Import cancelled.');
          return;
        }

        finalMenus = await ocrService.parseMenuText(
          result.rawText,
          fallbackDate: MealDateUtils.toIso(selectedDate),
          onProgress: onProgress,
        );
      }

      if (!result.success || finalMenus.isEmpty) {
        final msg = result.error ?? 'No menu data could be extracted.';
        ref.read(uploadStateProvider.notifier).setFailure(msg);
        _showSnackBar(context, msg, isError: true);
        return;
      }

      ref.read(uploadStateProvider.notifier).setIdle();

      // Navigate to OCR Review Screen with all parsed menus
      if (!context.mounted) return;
      context.push(
        AppRoutes.ocrReview,
        extra: {'menus': finalMenus},
      );
    } catch (e) {
      final msg = 'Processing failed: $e';
      ref.read(uploadStateProvider.notifier).setFailure(msg);
      _showSnackBar(context, msg, isError: true);
    }
  }

  void _showSnackBar(BuildContext context, String msg, {bool isError = false}) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uploadState = ref.watch(uploadStateProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('Import Menu',
            style: AppTypography.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700)),
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Hero Illustration ──────────────────────────────────────────
            _HeroIllustration(),
            const SizedBox(height: 28),

            // ── Upload Options ─────────────────────────────────────────────
            _OptionCard(
              icon: Icons.picture_as_pdf_rounded,
              iconBg: AppColors.errorContainer,
              iconColor: AppColors.error,
              title: 'Choose PDF',
              subtitle: 'Import your menu as a PDF document',
              tag: 'Best quality',
              tagColor: AppColors.success,
              isSelected: uploadState.isPdf &&
                  uploadState.selectedFilePaths != null,
              onTap: () => _pickPdf(context, ref),
            ),
            const SizedBox(height: 12),
            _OptionCard(
              icon: Icons.table_chart_rounded,
              iconBg: const Color(0xFFE6F4EA),
              iconColor: const Color(0xFF1E8449),
              title: 'Choose Excel',
              subtitle: 'Import .xlsx menu spreadsheet directly',
              tag: 'Structured data',
              tagColor: const Color(0xFF1E8449),
              isSelected: !uploadState.isPdf &&
                  uploadState.selectedFilePaths != null &&
                  (uploadState.selectedFileName?.toLowerCase().endsWith('.xlsx') == true ||
                   uploadState.selectedFileName?.toLowerCase().endsWith('.xls') == true),
              onTap: () => _pickExcel(context, ref),
            ),
            const SizedBox(height: 12),
            _OptionCard(
              icon: Icons.image_rounded,
              iconBg: AppColors.primaryContainer,
              iconColor: AppColors.primary,
              title: 'Choose Image',
              subtitle: 'Take a photo or pick from gallery',
              tag: 'Easy import',
              tagColor: AppColors.primary,
              isSelected: !uploadState.isPdf &&
                  uploadState.selectedFilePaths != null &&
                  uploadState.selectedFileName?.toLowerCase().endsWith('.xlsx') != true &&
                  uploadState.selectedFileName?.toLowerCase().endsWith('.xls') != true,
              onTap: () => _pickImage(context, ref),
            ),
            const SizedBox(height: 20),

            // ── Selected file chip ─────────────────────────────────────────
            if (uploadState.selectedFileName != null) ...[
              _SelectedFileChip(
                name: uploadState.selectedFileName!,
                isPdf: uploadState.isPdf,
                isExcel: uploadState.selectedFileName?.toLowerCase().endsWith('.xlsx') == true ||
                         uploadState.selectedFileName?.toLowerCase().endsWith('.xls') == true,
                onClear: () => ref.read(uploadStateProvider.notifier).reset(),
              ),
              const SizedBox(height: 16),
            ],

            // ── Status Feedback ────────────────────────────────────────────
            if (uploadState.status == UploadStatus.success) ...[
              _StatusBanner(
                icon: Icons.check_circle_rounded,
                color: AppColors.success,
                bgColor: AppColors.successContainer,
                message:
                    'Import successful! ${uploadState.parsedMenus.length} days imported.',
              ),
              const SizedBox(height: 12),
            ],
            if (uploadState.status == UploadStatus.failure &&
                uploadState.errorMessage != null) ...[
              _StatusBanner(
                icon: Icons.error_rounded,
                color: AppColors.error,
                bgColor: AppColors.errorContainer,
                message: uploadState.errorMessage!,
              ),
              const SizedBox(height: 12),
            ],

            if (uploadState.status == UploadStatus.processing && uploadState.progressMessage != null) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: Text(
                  uploadState.progressMessage!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],

            // ── Import button ──────────────────────────────────────────────
            AppFilledButton(
              label: uploadState.status == UploadStatus.processing
                  ? 'Processing...'
                  : 'Import & Scan Menu',
              icon: uploadState.status == UploadStatus.processing
                  ? null
                  : Icons.auto_awesome_rounded,
              isLoading: uploadState.status == UploadStatus.processing,
              onTap: uploadState.selectedFilePaths != null &&
                      uploadState.status != UploadStatus.processing
                  ? () => _runOcr(context, ref)
                  : null,
            ),

            // ── Tip ───────────────────────────────────────────────────────
            const SizedBox(height: 16),
            _TipBanner(),
            const SizedBox(height: 32),

            // ── Recent Uploads ─────────────────────────────────────────────
            SectionTitle(title: 'Recent Imports'),
            const SizedBox(height: 12),
            const _RecentImports(),
          ],
        ),
      ),
    );
  }
}

// ─── Hero Illustration ────────────────────────────────────────────────────────

class _HeroIllustration extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      height: 180,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E3A5F), const Color(0xFF1A2F4A)]
              : [const Color(0xFFEFF6FF), const Color(0xFFDBEAFE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.15),
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background circles
          Positioned(
            right: 20,
            top: 20,
            child: Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            left: 10,
            bottom: 10,
            child: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
            ),
          ),

          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.upload_file_rounded,
                    color: Colors.white, size: 36),
              ),
              const SizedBox(height: 14),
              Text(
                'Import Your Hostel Menu',
                style: AppTypography.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Scan once. Never miss a meal.',
                style: TextStyle(
                  color: AppColors.primary.withValues(alpha: 0.6),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── Option Card ──────────────────────────────────────────────────────────────

class _OptionCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String tag;
  final Color tagColor;
  final bool isSelected;
  final VoidCallback onTap;

  const _OptionCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.tagColor,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AnimatedContainer(
      duration: AppDimensions.animMedium,
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.primaryContainer.withValues(alpha: isDark ? 0.3 : 1)
            : (isDark ? AppColors.surfaceVariantDark : Colors.white),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isSelected ? AppColors.primary : AppColors.outlineLight,
          width: isSelected ? 2 : 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: iconColor, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            title,
                            style: AppTypography.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: tagColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              tag,
                              style: TextStyle(
                                color: tagColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  isSelected
                      ? Icons.check_circle_rounded
                      : Icons.arrow_forward_ios_rounded,
                  color: isSelected
                      ? AppColors.primary
                      : theme.colorScheme.onSurfaceVariant,
                  size: isSelected ? 22 : 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Selected File Chip ───────────────────────────────────────────────────────

class _SelectedFileChip extends StatelessWidget {
  final String name;
  final bool isPdf;
  final bool isExcel;
  final VoidCallback onClear;

  const _SelectedFileChip({
    required this.name,
    required this.isPdf,
    required this.onClear,
    this.isExcel = false,
  });

  @override
  Widget build(BuildContext context) {
    final IconData fileIcon = isPdf
        ? Icons.picture_as_pdf_rounded
        : isExcel
            ? Icons.table_chart_rounded
            : Icons.image_rounded;

    return AnimatedContainer(
      duration: AppDimensions.animMedium,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.successContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            fileIcon,
            color: AppColors.success,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name,
              style: TextStyle(
                color: AppColors.success,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          GestureDetector(
            onTap: onClear,
            child: const Icon(Icons.close_rounded,
                color: AppColors.success, size: 18),
          ),
        ],
      ),
    );
  }
}

// ─── Tip Banner ───────────────────────────────────────────────────────────────

class _TipBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.infoContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.info.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lightbulb_outline_rounded,
              color: AppColors.info, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'For best results, use a clear PDF from a digital source or an .xlsx spreadsheet. '
              'If using a photo, ensure good lighting and no glare.',
              style: TextStyle(
                color: AppColors.info.withValues(alpha: 0.85),
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Recent Upload Tile ───────────────────────────────────────────────────────

class _RecentImports extends ConsumerWidget {
  const _RecentImports();

  static const _maxShown = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(importHistoryProvider).valueOrNull ?? [];
    if (history.isEmpty) {
      return Text(
        'Menus you import will be listed here.',
        style: AppTypography.textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );
    }
    return Column(
      children: [
        for (final record in history.take(_maxShown))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _RecentImportTile(record: record),
          ),
      ],
    );
  }
}

class _RecentImportTile extends StatelessWidget {
  final ImportRecord record;
  const _RecentImportTile({required this.record});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceVariantDark : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.outlineDark : AppColors.outlineLight,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: record.fileType == 'pdf'
                  ? AppColors.errorContainer
                  : AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              record.fileType == 'pdf'
                  ? Icons.picture_as_pdf_rounded
                  : record.fileType == 'excel'
                      ? Icons.table_chart_rounded
                      : Icons.image_rounded,
              color: record.fileType == 'pdf'
                  ? AppColors.error
                  : AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.monthYear,
                  style: AppTypography.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  record.fileName,
                  style: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.successContainer,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  '✓ ${record.daysImported} days',
                  style: TextStyle(
                    color: AppColors.success,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                record.daysAgoLabel,
                style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── Status Banner ────────────────────────────────────────────────────────────

class _StatusBanner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color bgColor;
  final String message;

  const _StatusBanner({
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: color,
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Image Source Sheet ───────────────────────────────────────────────────────

class _ImageSourceSheet extends StatelessWidget {
  const _ImageSourceSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Select Image Source',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          _SourceTile(
            icon: Icons.camera_alt_rounded,
            label: 'Take a Photo',
            subtitle: 'Use your camera to photograph the menu',
            color: AppColors.primary,
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          _SourceTile(
            icon: Icons.photo_library_rounded,
            label: 'Choose from Gallery',
            subtitle: 'Pick an existing image from your gallery',
            color: AppColors.snacksColor,
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _SourceTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 22),
      ),
      title: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
