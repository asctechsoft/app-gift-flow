import 'package:get/get.dart';

import '../presentation/screen_events/event_detail_screen.dart';
import '../presentation/screen_events/event_edit_screen.dart';
import '../presentation/screen_export/export_screen.dart';
import '../presentation/screen_gifts/gift_edit_screen.dart';
import '../presentation/screen_invitations/invitations_screen.dart';
import '../presentation/screen_plan/plan_screen.dart';
import '../presentation/screens_settings/widgets_screen.dart';
import '../presentation/screen_scan/scan_camera_screen.dart';
import '../presentation/screen_scan/envelope_picker_screen.dart';
import '../presentation/screen_scan/envelope_confirm_screen.dart';
import '../presentation/screens_settings/notification_settings_screen.dart';
import '../presentation/screen_recording/record_result_screen.dart';
import '../presentation/screen_recording/recording_screen.dart';
import '../presentation/screen_shell/shell_screen.dart';
import '../presentation/screen_splash/splash_screen.dart';
import '../presentation/screen_statistics/statistics_screen.dart';
import '../presentation/screens_onboarding/onboarding_screen.dart';
import '../presentation/screens_onboarding/language_screen.dart';
import '../presentation/screens_onboarding/login_screen.dart';
import '../presentation/screens_iap/premium_screen.dart';
import '../controller/language_controller.dart';
import '../presentation/screens_settings/feedback_screen.dart';
import '../presentation/screens_settings/settings_sub_screens.dart';
import 'route_name.dart';

class AppPages {
  AppPages._();

  static final List<GetPage<dynamic>> pages = [
    GetPage(name: RouteName.splash, page: () => const SplashScreen()),
    GetPage(
      name: RouteName.onboarding,
      page: () => const OnboardingScreen(),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: RouteName.login,
      page: () => const LoginScreen(),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: RouteName.shell,
      page: () => const ShellScreen(),
      transition: Transition.fadeIn,
    ),
    // Fullscreen, không navbar.
    GetPage(
      name: RouteName.recording,
      page: () => const RecordingScreen(),
      transition: Transition.downToUp,
      fullscreenDialog: true,
    ),
    GetPage(
      name: RouteName.recordResult,
      page: () => const RecordResultScreen(),
      transition: Transition.fadeIn,
    ),
    GetPage(name: RouteName.giftEdit, page: () => const GiftEditScreen()),
    GetPage(name: RouteName.eventEdit, page: () => const EventEditScreen()),
    GetPage(name: RouteName.eventDetail, page: () => const EventDetailScreen()),
    GetPage(name: RouteName.plan, page: () => const PlanScreen()),
    GetPage(name: RouteName.invitations, page: () => const InvitationsScreen()),
    GetPage(name: RouteName.widgets, page: () => const WidgetsScreen()),
    GetPage(name: RouteName.scan, page: () => const ScanCameraScreen()),
    GetPage(
      name: RouteName.language,
      page: () => const LanguageScreen(),
      binding: BindingsBuilder(() {
        final args = Get.arguments;
        final fromSettings = args is Map && args['fromSettings'] == true;
        Get.put(LanguageController(fromSettings: fromSettings));
      }),
    ),
    GetPage(name: RouteName.feedback, page: () => const FeedbackScreen()),
    GetPage(name: RouteName.premium, page: () => const PremiumScreen()),
    GetPage(name: RouteName.scanGallery, page: () => const EnvelopePickerScreen()),
    GetPage(name: RouteName.scanConfirm, page: () => const EnvelopeConfirmScreen()),
    GetPage(name: RouteName.notifSettings, page: () => const NotificationSettingsScreen()),
    GetPage(name: RouteName.notifSound, page: () => const NotificationSoundScreen()),
    GetPage(name: RouteName.notifQuiet, page: () => const QuietHoursScreen()),
    GetPage(name: RouteName.privacy, page: () => const PrivacyScreen()),
    GetPage(name: RouteName.terms, page: () => const TermsScreen()),
    GetPage(name: RouteName.statistics, page: () => const StatisticsScreen()),
    GetPage(name: RouteName.export, page: () => const ExportScreen()),
    GetPage(name: RouteName.profile, page: () => const ProfileScreen()),
    GetPage(
      name: RouteName.recordingOptions,
      page: () => const RecordingOptionsScreen(),
    ),
    GetPage(name: RouteName.backup, page: () => const BackupScreen()),
    GetPage(name: RouteName.about, page: () => const AboutScreen()),
  ];
}
