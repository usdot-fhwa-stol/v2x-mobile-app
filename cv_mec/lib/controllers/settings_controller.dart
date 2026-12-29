import 'package:cv_mec/models/api_responses/secrets/secret_response.dart';
import 'package:cv_mec/models/api_responses/v3/acl_rule.dart';
import 'package:cv_mec/models/api_responses/v3/provider_info.dart';
import 'package:cv_mec/models/gps_type.dart';
import 'package:cv_mec/services/api_service.dart';
import 'package:cv_mec/services/logging_service.dart';
import 'package:cv_mec/services/path_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:cv_mec/services/secure_storage.dart';
import 'package:cv_mec/services/shared_pref.dart';

import 'package:flutter/scheduler.dart';
import 'dart:io';

enum IconSize {
  small,
  medium,
  large,
  extraLarge
}

class SettingsController extends GetxController {
  SettingsController();
  SharedPrefs sharedPrefs = SharedPrefs();
  LoggingService log = Get.find<LoggingService>();
  final SecureStorage secureStorage = SecureStorage();
  late ApiService apiService;
  late PathService pathService;

  // What settings to show
  bool showBaseUri = (dotenv.env['SHOW_BASE_URI'] ?? 'false').toLowerCase() == 'true';
  bool showDeviceID = (dotenv.env['SHOW_DEVICE_ID'] ?? 'false').toLowerCase() == 'true';
  
  bool showMobileGPSType = (dotenv.env['MOBILE_GPS_ALLOWED'] ?? (Platform.isLinux ? 'false' : 'true')).toLowerCase() == 'true';
  bool showCradleGPSType = (dotenv.env['CRADLE_GPS_ALLOWED'] ?? 'true').toLowerCase() == 'true';
  bool showOBUGPSType = (dotenv.env['OBU_GPS_ALLOWED'] ?? 'true').toLowerCase() == 'true';
  bool showPathGPSType = (dotenv.env['PATH_GPS_ALLOWED'] ?? 'true').toLowerCase() == 'true';
  bool showStaticGPSType = (dotenv.env['STATIC_GPS_ALLOWED'] ?? 'true').toLowerCase() == 'true';
  bool showRemoteGPSType = (dotenv.env['REMOTE_GPS_ALLOWED'] ?? 'true').toLowerCase() == 'true';
  bool showBsmPsmMessageSending = (dotenv.env['SHOW_BSM_PSM_MESSAGE_SENDING'] ?? 'true').toLowerCase() == 'true';
  
  bool showBroadcastRate = (dotenv.env['SHOW_BROADCAST_RATE'] ?? 'false').toLowerCase() == 'true';

  bool showPc5 = (dotenv.env['SHOW_PC5_BROKER'] ?? 'false').toLowerCase() == 'true';
  bool showIss = (dotenv.env['SHOW_ISS_BROKER'] ?? 'false').toLowerCase() == 'true';
  bool showIssBrokerUrl = (dotenv.env['SHOW_ISS_BROKER_URL'] ?? 'false').toLowerCase() == 'true';
  bool showEtx = (dotenv.env['SHOW_ETX_BROKER'] ?? 'false').toLowerCase() == 'true';

  bool showManualRegistration = (dotenv.env['SHOW_MANUAL_REGISTRATION'] ?? 'false').toLowerCase() == 'true';
  bool showVzMode = (dotenv.env['SHOW_VZ_MODE'] ?? 'false').toLowerCase() == 'true';
  bool showDemoMode = (dotenv.env['SHOW_DEMO_MODE'] ?? 'false').toLowerCase() == 'true';
  bool showSigning = (dotenv.env['SHOW_SIGNING'] ?? 'false').toLowerCase() == 'true';
  bool showDisableTUMRetry = (dotenv.env['SHOW_DISABLE_TUM_RETRY'] ?? 'false').toLowerCase() == 'true';

  bool showTollingSettings = (dotenv.env['SHOW_TOLLING_SETTINGS'] ?? 'false').toLowerCase() == 'true';
  bool showTimsSettings = (dotenv.env['SHOW_TIMS_SETTINGS'] ?? 'false').toLowerCase() == 'true';

  bool latencyLoggingEnabled = (dotenv.env['ENABLE_LATENCY_LOGGING'] ?? 'false').toLowerCase() == 'true';
  bool signatureTimingLoggingEnabled =
      (dotenv.env['ENABLE_SIGNATURE_TIMING_LOGGING'] ?? 'false').trim().toLowerCase() == 'true';
  String loggingLevel = (dotenv.env['LOGGING_LEVEL'] ?? 'info').toLowerCase();

  Rx<bool> darkModeState = Get.isDarkMode.obs;
  Rx<bool> developerMode = false.obs;
  Rx<bool> soundEffectsEnabled = true.obs;
  Rx<bool> tollingEnabled = true.obs;
  Rx<bool> showTims = true.obs;
  Rx<bool> hideRemoteVehicleMessages = false.obs;
  Rx<bool> showScreenSizeSettings = false.obs;

  RxString username = dotenv.env['USERNAME']!.obs;
  RxString password = dotenv.env['PASSWORD']!.obs;
  RxString baseUri = dotenv.env['API_ENDPOINT']!.obs;
  RxString pc5BrokerUrl = (dotenv.env['PC5_MQTT_BROKER'] ?? "").obs;
  RxString issScmsToken = (dotenv.env['ISS_SCMS_TOKEN'] ?? "").obs;
  RxString cradleGPSUsername = (dotenv.env['GPS_USERNAME'] ?? "").obs;
  RxString cradleGPSPassword = (dotenv.env['GPS_PASSWORD'] ?? "").obs;
  RxString cradleGPSIP = (dotenv.env['GPS_IP'] ?? "").obs;
  RxString obuIP = (dotenv.env['OBU_IP'] ?? "").obs;
  RxString issMqttBrokerUrl = (dotenv.env['ISS_MQTT_BROKER'] ?? "").obs;
  RxString pathToFollow = ''.obs;
  RxString appVersion = ''.obs;
  Rx<bool> vzMode = false.obs;
  Rx<bool> notificationsEnabled = false.obs;
  Rx<bool> demoMode = false.obs;
  Rx<bool> readMessages = false.obs;
  Rx<bool> enableIssMqtt = false.obs;
  Rx<bool> enableEtxMqtt = false.obs;
  Rx<bool> enableBsmPsmMessages = true.obs;
  RxInt broadcastRate = 10.obs;

  RxList<String> availablePaths = <String>[].obs;

  Rx<double> staticGPSLatitude = 0.0.obs;
  Rx<double> staticGPSLongitude = 0.0.obs;

  Rx<double> remoteGPSDefaultLatitude = 0.0.obs;
  Rx<double> remoteGPSDefaultLongitude = 0.0.obs;
  RxString remoteGPSID = (dotenv.env['REMOTE_GPS_ID'] ?? "").obs;

  Rx<bool> disableTUMRetry = false.obs;
  Rx<bool> useGpsTimestampForSendTime = false.obs;

  //GPS Mode
  Rx<GPSType> gpsType = GPSType.mobile.obs; // Default to mobile
  List<GPSType> gpsTypes = GPSType.values;


  Rx<bool> enablePC5 = false.obs;


  RxString deviceID = ''.obs;
  RxString s3AccessKey = (dotenv.env['S3_ACCESS_KEY'] ?? "").obs;
  RxString s3SecretKey = (dotenv.env['S3_SECRET_KEY'] ?? "").obs;
  RxString s3BucketName = (dotenv.env['S3_BUCKET_NAME'] ?? "").obs;
  RxString s3Region = (dotenv.env['S3_REGION'] ?? "").obs;
  RxString s3DestDir = (dotenv.env['S3_DESTINATION'] ?? "").obs;

  RxBool changedBrokerSettings = false.obs;

  // Provider agent management
  RxList<ProviderInfo> providerList = <ProviderInfo>[].obs;
  RxMap<String, bool> providerAgentEnabled = <String, bool>{}.obs;
  Map<String, List<AclRule>> providerAclRulesCache = {};
  Map<String, DateTime> providerCacheTimestamp = {};

  Rx<IconSize> iconSize = IconSize.small.obs;
  Rx<int> screenWidth = 0.obs;
  Rx<int> screenHeight = 0.obs;
  Rx<Alignment> screenLocation = Alignment.center.obs;

  Rx<bool> enableIssScmsSigning = false.obs;

  initialize() async {
    baseUri.value = await secureStorage.getBaseURI();
    username.value = await secureStorage.getUsername();
    password.value = await secureStorage.getPassword();
    cradleGPSUsername.value = await secureStorage.getGPSUsername();
    cradleGPSPassword.value = await secureStorage.getGPSPassword();
    cradleGPSIP.value = await secureStorage.getGPSIP();
    obuIP.value = await secureStorage.getOBUIP();
    pathToFollow.value = await secureStorage.getPathToFollow();
    pc5BrokerUrl.value = await secureStorage.getPC5BrokerUrl();
    vzMode.value = await secureStorage.getVZMode();
    deviceID.value = await secureStorage.getDeviceID();
    notificationsEnabled.value = await secureStorage.getNotificationsEnabled();
    demoMode.value = await secureStorage.getDemoMode();
    readMessages.value = await secureStorage.getReadMessages();
    developerMode.value = await secureStorage.getDeveloperMode();
    soundEffectsEnabled.value = await secureStorage.getSoundEffectsEnabled();
    tollingEnabled.value = await secureStorage.getTollingEnabled();
    showTims.value = await secureStorage.getShowTims();
    hideRemoteVehicleMessages.value = await secureStorage.getHideRemoteVehicleMessages();
    staticGPSLatitude.value = await secureStorage.getStaticGPSLatitude();
    staticGPSLongitude.value = await secureStorage.getStaticGPSLongitude();
    remoteGPSDefaultLatitude.value = await secureStorage.getRemoteGPSDefaultLatitude();
    remoteGPSDefaultLongitude.value = await secureStorage.getRemoteGPSDefaultLongitude();
    remoteGPSID.value = await secureStorage.getRemoteGPSID();
    enablePC5.value = await secureStorage.getPC5Enabled();
    enableIssMqtt.value = await secureStorage.getISSMqttEnabled();
    issMqttBrokerUrl.value = await secureStorage.getISSMqttBrokerUrl();
    enableEtxMqtt.value = await secureStorage.getEtxMqttEnabled();
    enableIssScmsSigning.value = await secureStorage.getIssScmsSigningEnabled();
    enableBsmPsmMessages.value = await secureStorage.getEnableBsmPsmMessages();
    broadcastRate.value = await secureStorage.getBroadcastRate();
    gpsType.value = toGPSType(await secureStorage.getGPSType());
    useGpsTimestampForSendTime.value = await secureStorage.getUseGpsTimestampForSendTime();

    //filter gps types based on environment variables
    List<GPSType> filteredGPSTypes = [];
    if(showMobileGPSType) filteredGPSTypes.add(GPSType.mobile);
    if(showCradleGPSType) filteredGPSTypes.add(GPSType.cradle);
    if(showOBUGPSType) filteredGPSTypes.add(GPSType.obu);
    if(showPathGPSType) filteredGPSTypes.add(GPSType.path);
    if(showStaticGPSType) filteredGPSTypes.add(GPSType.static);
    if(showRemoteGPSType) filteredGPSTypes.add(GPSType.remote);
    gpsTypes = filteredGPSTypes;

    // The static GPS Type does not require any external hardware, or add any API dependencies and is thus a safe fallback option if no other GPS type is specified
    if(gpsTypes.isEmpty){
      log.logWarning("No GPS types specified, adding static as fallback.");
      gpsTypes.add(GPSType.static);
    }

    //check if the current gps type is in the filtered list, if not set to first available
    if(!gpsTypes.contains(gpsType.value) && gpsTypes.isNotEmpty){
      gpsType.value = gpsTypes[0];
    }

    bool? darkMode = await sharedPrefs.getDarkModeFromPrefs();
    if (darkMode != null) {
      if (darkMode) {
        Get.changeThemeMode(ThemeMode.dark);
        darkModeState.value = true;
      } else {
        Get.changeThemeMode(ThemeMode.light);
        darkModeState.value = false;
      }
    } else {
      Get.changeThemeMode(ThemeMode.system);
      bool isSystemDarkMode = SchedulerBinding.instance.window.platformBrightness == Brightness.dark;

      darkModeState.value = isSystemDarkMode;
    }

    iconSize = (await sharedPrefs.getIconSizeFromPrefs() ?? IconSize.small).obs;
    screenWidth.value = await sharedPrefs.getScreenWidthFromPrefs() ?? 0;
    screenHeight.value = await sharedPrefs.getScreenHeightFromPrefs() ?? 0;

    showScreenSizeSettings.value = await sharedPrefs.getShowScreenSizeSettingsFromPrefs() ?? false;

    screenLocation.value = await sharedPrefs.getScreenLocationFromPrefs() ?? Alignment.center;

    PackageInfo packageInfo = await PackageInfo.fromPlatform(); // Fetch the app version
    appVersion.value = '${packageInfo.version} (${packageInfo.buildNumber})';
  }

  Future<void> setup() async{
    apiService = Get.find<ApiService>();
    pathService = Get.find<PathService>();
    SecretResponse? secrets = await apiService.getSecrets();
    
    if (secrets != null) {
      issScmsToken.value = secrets.issScmsToken;
      s3AccessKey.value = secrets.s3.s3AccessKey;
      s3SecretKey.value = secrets.s3.s3SecretKey;
      s3BucketName.value = secrets.s3.s3BucketName;
      s3Region.value = secrets.s3.s3Region;
      s3DestDir.value = secrets.s3.s3Destination;
    }else{
      issScmsToken.value = await secureStorage.getIssScmsToken();
      s3AccessKey.value = await secureStorage.getS3AccessKey();
      s3SecretKey.value = await secureStorage.getS3SecretKey();
      s3BucketName.value = await secureStorage.getS3BucketName();
      s3Region.value = await secureStorage.getS3Region();
      s3DestDir.value = await secureStorage.getS3DestDir();
    }

    enableIssScmsSigning.value = issScmsToken.value.isNotEmpty;

    availablePaths.value = pathService.getPathNames();
    if(!availablePaths.contains(pathToFollow.value)){
      if(availablePaths.isEmpty){
        pathToFollow.value = '';
        return;
      }
      pathToFollow.value = availablePaths[0];
    }
  }

  Future logout() async {}

  @override
  void onInit() async {
    //await initialize();
    super.onInit();
  }

  void switchModeState() async {
    darkModeState.value = !darkModeState.value;
    if (darkModeState.value) {
      Get.changeThemeMode(ThemeMode.dark);
      await sharedPrefs.saveDarkModeToPrefs(darkModeState.value);
    } else {
      Get.changeThemeMode(ThemeMode.light);
      await sharedPrefs.saveDarkModeToPrefs(darkModeState.value);
    }
  }

  void setIconSize() async {
    await sharedPrefs.saveIconSizeToPrefs(iconSize.value);
  }

  void setShowScreenSizeSettings(bool value) async {
    showScreenSizeSettings.value = value;
    await sharedPrefs.saveShowScreenSizeSettingsToPrefs(value);
  }

  void setScreenWidth(int width) async {
    screenWidth.value = width;
    await sharedPrefs.saveScreenWidthToPrefs(width);
  }

  void setScreenHeight(int height) async {
    screenHeight.value = height;
    await sharedPrefs.saveScreenHeightToPrefs(height);
  }

  void setScreenLocation(Alignment location) async {
    screenLocation.value = location;
    await sharedPrefs.saveScreenLocationToPrefs(location);
  }

  void setHideRemoteVehicleMessages(bool value) async {
    hideRemoteVehicleMessages.value = value;
    await secureStorage.setHideRemoteVehicleMessages(value);
  }

  GPSType toGPSType(String type) {
    switch (type.toLowerCase()) {
      case 'obu':
        return GPSType.obu;
      case 'cradle':
        return GPSType.cradle;
      case 'mobile':
        return GPSType.mobile;
      case 'path':
        return GPSType.path;
      case 'static':
        return GPSType.static;
      case 'remote':
        return GPSType.remote;
      default:
        return GPSType.mobile; // Default to mobile if unknown
    }
  }

  /// Fetches the list of available providers from the API and caches them.
  /// Returns the list of providers or null if fetch fails.
  Future<List<ProviderInfo>?> fetchProviders() async {
    try {
      log.addToAppLog("Fetching provider list from API");
      
      final List<ProviderInfo>? providers = await apiService.getProviders();
      
      if (providers != null && providers.isNotEmpty) {
        providerList.value = providers;
        log.addToAppLog("Successfully fetched ${providers.length} providers");
        
        // Load ACL rules and enabled state for each provider
        for (ProviderInfo provider in providers) {
          await _loadProviderData(provider.key);
        }
        
        return providers;
      } else {
        log.showWarning("No providers available from API");
        return null;
      }
    } catch (e) {
      log.showError("Error fetching providers: $e");
      return null;
    }
  }

  /// Loads ACL rules and enabled state for a specific provider.
  Future<void> _loadProviderData(String providerKey) async {
    try {
      // Load ACL rules
      final List<AclRule>? aclRules = await apiService.getProviderAclRules(providerKey);
      if (aclRules != null) {
        providerAclRulesCache[providerKey] = aclRules;
        providerCacheTimestamp[providerKey] = DateTime.now();
      }

      // Load enabled state from secure storage
      final bool? isEnabled = await secureStorage.getProviderAgentEnabled(providerKey);
      providerAgentEnabled[providerKey] = isEnabled ?? false;
    } catch (e) {
      log.showWarning("Error loading data for provider $providerKey: $e");
    }
  }

  /// Gets the enabled state for a provider agent.
  bool isProviderAgentEnabled(String providerKey) {
    return providerAgentEnabled[providerKey] ?? false;
  }

  /// Sets the enabled state for a provider agent and persists it.
  Future<void> setProviderAgentEnabled(String providerKey, bool enabled) async {
    try {
      providerAgentEnabled[providerKey] = enabled;
      await secureStorage.setProviderAgentEnabled(providerKey, enabled);
      log.addToAppLog("Provider $providerKey enabled state set to: $enabled");
    } catch (e) {
      log.showError("Error setting provider agent enabled state: $e");
    }
  }

  /// Gets the cached ACL rules for a provider.
  List<AclRule>? getProviderAclRules(String providerKey) {
    return providerAclRulesCache[providerKey];
  }

  /// Gets a provider by its key.
  ProviderInfo? getProviderByKey(String key) {
    try {
      return providerList.firstWhere((provider) => provider.key == key);
    } catch (e) {
      return null;
    }
  }

  /// Clears all cached provider data.
  void clearProviderCache() {
    providerList.clear();
    providerAgentEnabled.clear();
    providerAclRulesCache.clear();
    providerCacheTimestamp.clear();
  }
}
