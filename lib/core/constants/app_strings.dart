/// Application-wide string constants for MealPulse.
abstract final class AppStrings {
  // ─── App Identity ─────────────────────────────────────────────────────────
  static const String appName = 'MealPulse';
  static const String tagline = 'Never Miss a Meal.';
  static const String appVersion = '1.0.0';
  static const String appBuildNumber = '1';
  static const String developerName = 'MealPulse Team';
  static const String developerEmail = 'support@mealpulse.app';
  static const String appDescription =
      'MealPulse is a smart hostel meal reminder application that automatically '
      'reads your hostel menu using OCR technology and reminds you before every meal. '
      'Works completely offline after importing your monthly menu.';

  // ─── Navigation Labels ────────────────────────────────────────────────────
  static const String navHome = 'Home';
  static const String navCalendar = 'Calendar';
  static const String navUpload = 'Upload';
  static const String navSettings = 'Settings';

  // ─── Home Screen ──────────────────────────────────────────────────────────
  static const String goodMorning = 'Good Morning';
  static const String goodAfternoon = 'Good Afternoon';
  static const String goodEvening = 'Good Evening';
  static const String goodNight = 'Good Night';
  static const String nextMeal = 'Next Meal';
  static const String todaysMeals = "Today's Meals";
  static const String noMealScheduled = 'No meal scheduled';
  static const String menuNotImported = 'Menu not imported yet';
  static const String tapToImport = 'Tap Upload to import your hostel menu';
  static const String countdown = 'Countdown';
  static const String mealTime = 'Meal Time';
  static const String markFavorite = 'Mark as Favorite';
  static const String enableReminder = 'Enable Reminder';
  static const String viewMenu = 'View Menu';
  static const String seeAll = 'See All';

  // ─── Meal Names ───────────────────────────────────────────────────────────
  static const String breakfast = 'Breakfast';
  static const String lunch = 'Lunch';
  static const String snacks = 'Snacks';
  static const String dinner = 'Dinner';

  // ─── Calendar Screen ─────────────────────────────────────────────────────
  static const String calendar = 'Meal Calendar';
  static const String selectDate = 'Select a date to view meals';
  static const String noMealsForDay = 'No meals planned for this day';
  static const String monthly = 'Monthly';
  static const String weekly = 'Weekly';

  // ─── Upload Screen ───────────────────────────────────────────────────────
  static const String upload = 'Import Menu';
  static const String uploadTitle = 'Import Your Hostel Menu';
  static const String uploadSubtitle =
      'Upload your monthly menu as a PDF or image. '
      'MealPulse will automatically read and store it for you.';
  static const String uploadPdf = 'Upload PDF';
  static const String uploadPdfSubtitle = 'Select a PDF file from your device';
  static const String uploadImage = 'Upload Image';
  static const String uploadImageSubtitle =
      'Select a photo of the menu (JPG, PNG)';
  static const String importButton = 'Import & Process';
  static const String reviewButton = 'Review Imported Menu';
  static const String importSuccess = 'Menu imported successfully!';
  static const String importFailed = 'Import failed. Please try again.';
  static const String noFileSelected = 'No file selected';
  static const String fileSelected = 'File selected';
  static const String processingOcr = 'Processing menu with OCR...';
  static const String ocrComplete = 'Menu processing complete!';

  // ─── Settings Screen ─────────────────────────────────────────────────────
  static const String settings = 'Settings';
  static const String mealTimings = 'Meal Timings';
  static const String mealTimingsSubtitle = 'Configure your hostel meal times';
  static const String reminderSettings = 'Reminder Settings';
  static const String reminderSettingsSubtitle =
      'Set how early you want to be reminded';
  static const String themeSettings = 'App Theme';
  static const String themeSettingsSubtitle = 'Light, Dark, or System default';
  static const String notificationSound = 'Notification Sound';
  static const String notificationSoundSubtitle =
      'Choose your preferred alert tone';
  static const String aboutApp = 'About MealPulse';
  static const String aboutAppSubtitle = 'Version, developer, and more';
  static const String clearData = 'Clear All Data';
  static const String clearDataSubtitle = 'Remove all stored menus and settings';
  static const String clearDataConfirm =
      'This will permanently delete all your meal data and settings. Are you sure?';
  static const String cancel = 'Cancel';
  static const String confirm = 'Confirm';
  static const String save = 'Save';
  static const String done = 'Done';
  static const String reset = 'Reset';

  // ─── Theme Options ───────────────────────────────────────────────────────
  static const String themeLight = 'Light';
  static const String themeDark = 'Dark';
  static const String themeSystem = 'System';

  // ─── About Screen ────────────────────────────────────────────────────────
  static const String about = 'About';
  static const String versionLabel = 'Version';
  static const String buildLabel = 'Build';
  static const String madeWithLove = 'Made with ❤️ for hostel students';
  static const String privacyPolicy = 'Privacy Policy';
  static const String termsOfService = 'Terms of Service';
  static const String openSource = 'Open Source Licenses';
  static const String rateApp = 'Rate the App';
  static const String shareApp = 'Share App';
  static const String shareMessage =
      'I use MealPulse to get reminders for hostel meals. '
      'It reads the mess menu and works offline.';

  // ─── Errors & Empty States ───────────────────────────────────────────────
  static const String errorGeneric = 'Something went wrong. Please try again.';
  static const String errorNoFile = 'Please select a file first.';
  static const String errorUnsupportedFile = 'Unsupported file format.';
  static const String errorPermissionDenied =
      'Storage permission is required to import files.';
  static const String emptyMenuTitle = 'No Menu Imported';
  static const String emptyMenuSubtitle =
      'Import your hostel menu to get started.';

  // ─── Notifications ───────────────────────────────────────────────────────
  static const String notifChannelId = 'mealpulse_reminders';
  static const String notifChannelName = 'Meal Reminders';
  static const String notifChannelDesc =
      'Timely reminders before each hostel meal';
  static const String notifTitle = 'Meal Reminder 🍽️';
  static const String notifBodyTemplate = '%s is ready in %d minutes!';

  // ─── Hive Box Names ──────────────────────────────────────────────────────
  static const String boxMeals = 'meals_box';
  static const String boxDailyMenu = 'daily_menu_box';
  static const String boxSettings = 'settings_box';
  static const String boxReminders = 'reminders_box';
  static const String boxFoodItems = 'food_items_box';

  // ─── Shared Preference Keys ───────────────────────────────────────────────
  static const String prefThemeMode = 'theme_mode';
  static const String prefOnboarded = 'onboarded';
  static const String prefLastImport = 'last_import_date';
  static const String prefNotificationsEnabled = 'notifications_enabled';
}
