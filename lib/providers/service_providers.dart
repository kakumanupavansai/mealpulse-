import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/services/impl/hive_storage_service.dart';
import '../core/services/impl/local_notification_service.dart';
import '../core/services/impl/mlkit_ocr_service.dart';
import '../core/services/storage_service.dart';
import '../core/services/notification_service.dart';
import '../core/services/ocr_service.dart';
import '../core/services/reminder_scheduler.dart';

// ─── Storage ─────────────────────────────────────────────────────────────────

/// Singleton [HiveStorageService] shared across the app.
/// Must be initialised before use — call [HiveStorageService.initialize()]
/// in main() after Hive.initFlutter().
final storageServiceProvider = Provider<StorageService>((ref) {
  return HiveStorageService();
});

// ─── Notifications ────────────────────────────────────────────────────────────

/// Singleton [LocalNotificationService] shared across the app.
/// Must be initialised before use — call [LocalNotificationService.initialize()]
/// in main().
final notificationServiceProvider = Provider<NotificationService>((ref) {
  return LocalNotificationService();
});

// ─── Reminders ───────────────────────────────────────────────────────────────

/// Rebuilds scheduled reminders after menus or settings change.
final reminderSchedulerProvider = Provider<ReminderScheduler>((ref) {
  return ReminderScheduler(
    ref.watch(storageServiceProvider),
    ref.watch(notificationServiceProvider),
  );
});

// ─── OCR ─────────────────────────────────────────────────────────────────────

/// Singleton [MlKitOcrService] shared across the app.
final ocrServiceProvider = Provider<OcrService>((ref) {
  return MlKitOcrService();
});
