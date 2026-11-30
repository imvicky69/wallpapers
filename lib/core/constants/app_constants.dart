class AppConstants {
  AppConstants._();

  static const String appName = 'Xweet Wallpapers';
  static const String packageName = 'in.xweet.wallpapers';
  static const String appConfigEndpoint =
      'https://api.xweet.in/v1/apps/wallpapers/config';
  static const String defaultPlayStoreUrl =
      'https://play.google.com/store/apps/details?id=in.xweet.wallpapers';

  // App Remote Config Cache Keys
  static const String keyAppConfigLastCheckDate = 'app_config_last_check_date';
  static const String keyAppConfigLastPromptDate = 'app_config_last_prompt_date';
  static const String keyAppConfigCachedJson = 'app_config_cached_json';
}
