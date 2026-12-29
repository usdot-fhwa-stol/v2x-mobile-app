import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:core';
import 'dart:ui' show RootIsolateToken;
import 'package:asn1_plugin/generated_bindings.dart' as C;
import 'package:asn1_plugin/j2735/2024/basic_safety_message/basic_safety_message.dart';
import 'package:asn1_plugin/j2735/2024/basic_safety_message/bsmpart_iiextension.dart';
import 'package:asn1_plugin/j2735/2024/basic_safety_message/special_vehicle_extensions.dart';
import 'package:asn1_plugin/j2735/2024/basic_safety_message/supplemental_vehicle_extensions.dart';
import 'package:asn1_plugin/j2735/2024/common/basic_vehicle_class.dart';
import 'package:asn1_plugin/j2735/2024/common/d_day.dart';
import 'package:asn1_plugin/j2735/2024/common/d_hour.dart';
import 'package:asn1_plugin/j2735/2024/common/d_minute.dart';
import 'package:asn1_plugin/j2735/2024/common/d_month.dart';
import 'package:asn1_plugin/j2735/2024/common/d_second.dart';
import 'package:asn1_plugin/j2735/2024/common/d_year.dart';
import 'package:asn1_plugin/j2735/2024/common/intersection_reference_id.dart';
import 'package:asn1_plugin/j2735/2024/common/lightbar_in_use.dart';
import 'package:asn1_plugin/j2735/2024/map_data/intersection_geometry.dart';
import 'package:asn1_plugin/j2735/2024/common/minute_of_the_year.dart';
import 'package:asn1_plugin/j2735/2024/common/msg_count.dart';
import 'package:asn1_plugin/j2735/2024/common/node_set_xy.dart';
import 'package:asn1_plugin/j2735/2024/common/siren_in_use.dart';
import 'package:asn1_plugin/j2735/2024/map_data/generic_lane.dart';
import 'package:asn1_plugin/j2735/2024/map_data/lane_attributes_crosswalk.dart';
import 'package:asn1_plugin/j2735/2024/map_data/map_data.dart';
import 'package:asn1_plugin/j2735/2024/personal_safety_message/personal_device_user_type.dart';
import 'package:asn1_plugin/j2735/2024/personal_safety_message/personal_safety_message.dart';
import 'package:asn1_plugin/j2735/2024/sensor_data_sharing_message/detected_object_data.dart';
import 'package:asn1_plugin/j2735/2024/sensor_data_sharing_message/sensor_data_sharing_message.dart';
import 'package:asn1_plugin/j2735/2024/spat/intersection_state.dart';
import 'package:asn1_plugin/j2735/2024/spat/movement_event.dart';
import 'package:asn1_plugin/j2735/2024/spat/movement_phase_state.dart';
import 'package:asn1_plugin/j2735/2024/spat/movement_state.dart';
import 'package:asn1_plugin/j2735/2024/spat/spat.dart';
import 'package:asn1_plugin/j2735/2024/spat/time_mark.dart';
import 'package:asn1_plugin/j2735/2024/traveler_information/traveler_data_frame.dart';
import 'package:asn1_plugin/j2735/2024/traveler_information/traveler_information.dart';
import 'package:asn1_plugin/j3217/2022/toll_advertisement_message/toll_advertisement_message.dart';
import 'package:asn1_plugin/j3217/2022/toll_usage_ack_message/toll_usage_ack_message.dart';
import 'package:asn1_plugin/j3217/2022/toll_usage_message/loc_and_time_stamp.dart';
import 'package:asn1_plugin/j3217/2022/toll_usage_message/toll_usage_message.dart';
import 'package:bluetooth_classic/models/device.dart';
import 'package:cv_mec/controllers/obd_controller.dart';
import 'package:cv_mec/controllers/settings_controller.dart';
import 'package:cv_mec/main.dart';
import 'package:cv_mec/models/api_responses/path_response/vehicle_path.dart';
import 'package:cv_mec/models/api_responses/v3/provider_info.dart';
import 'package:cv_mec/models/augmented_position.dart';
import 'package:cv_mec/models/data_queue.dart';
import 'package:cv_mec/models/geometry_direction.dart';
import 'package:cv_mec/models/gps_status.dart';
import 'package:cv_mec/models/gps_type.dart';
import 'package:cv_mec/models/icon_manager.dart';
import 'package:cv_mec/models/itis/itis_converter.dart';
import 'package:cv_mec/models/itis/itis_sequence.dart';
import 'package:cv_mec/models/data_frame_geometry.dart';
import 'package:cv_mec/models/geo_map.dart';
import 'package:cv_mec/models/leidos_date_extraction.dart';
import 'package:cv_mec/models/mappable_tam.dart';
import 'package:cv_mec/models/message_builders/bsm_message_builder.dart';
import 'package:cv_mec/models/message_builders/psm_message_builder.dart';
import 'package:cv_mec/models/message_builders/tum_message_builder.dart';
import 'package:cv_mec/models/message_managers/map_manager.dart';
import 'package:cv_mec/models/message_managers/message_latency_tracker.dart';
import 'package:cv_mec/models/message_managers/received_message_manager.dart';
import 'package:cv_mec/models/message_managers/signature_timing_logger.dart';
import 'package:cv_mec/models/message_managers/tam_manager.dart';
import 'package:cv_mec/models/message_managers/tum_ack_manager.dart';
import 'package:cv_mec/models/message_managers/tum_manager.dart';
import 'package:cv_mec/models/mqtt/etx_mqtt_agent.dart';
import 'package:cv_mec/models/mqtt/iss_mqtt_agent.dart';
import 'package:cv_mec/models/mqtt/mqtt_agent_manager.dart';
import 'package:cv_mec/models/mqtt/pc5_mqtt_agent.dart';
import 'package:cv_mec/models/mqtt/api_provider_agent.dart';
import 'package:cv_mec/models/mqtt_decode_settings.dart';
import 'package:cv_mec/models/msg_types.dart';
import 'package:cv_mec/models/received_messages/receieved_msg.dart';
import 'package:cv_mec/models/received_messages/received_bsm.dart';
import 'package:cv_mec/models/received_messages/received_psm.dart';
import 'package:cv_mec/models/received_messages/received_sdsm.dart';
import 'package:cv_mec/models/render_models/render_lane_connection.dart';
import 'package:cv_mec/models/render_models/render_light_location.dart';
import 'package:cv_mec/models/message_managers/spat_manager.dart';
import 'package:cv_mec/models/test_data.dart';
import 'package:cv_mec/models/message_managers/tim_manager.dart';
import 'package:cv_mec/models/type_definitions.dart';
import 'package:cv_mec/models/light_change_time.dart';
import 'package:cv_mec/models/vehicle.dart';
import 'package:cv_mec/services/gpsd_service.dart';
import 'package:cv_mec/services/logging_service.dart';
import 'package:cv_mec/services/path_service.dart';
import 'package:cv_mec/services/api_service.dart';
import 'package:cv_mec/services/remote_gps.dart';
import 'package:cv_mec/services/remote_location_service.dart';
import 'package:cv_mec/services/asn_service.dart';
import 'package:cv_mec/services/aws_service.dart';
import 'package:cv_mec/services/geometry_service.dart';
import 'package:cv_mec/services/location_service.dart';
import 'package:cv_mec/services/mqtt_decode_isolate.dart';
import 'package:cv_mec/services/param_controller.dart';
import 'package:cv_mec/services/secure_storage.dart';
import 'package:cv_mec/services/vehicle_notification_manager.dart';
import 'package:cv_mec/styles/app_colors.dart';
import 'package:cv_mec/styles/arc_painter.dart';
import 'package:cv_mec/styles/screen_size.dart';
import 'package:cv_mec/styles/spacing.dart';
import 'package:cv_mec/styles/widgets/appbar.dart';
import 'package:cv_mec/styles/widgets/autosizetext.dart';
import 'package:cv_mec/views/bluetooth_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:cv_mec/services/timing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geodesy/geodesy.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:iss_scms/iss_scms.dart';
import 'package:iss_scms/models/psid.dart';
import 'package:iss_scms/models/validate_status.dart';
import 'package:uuid/uuid.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:cv_mec/controllers/configuration_controller.dart';
import 'package:toastification/toastification.dart';

enum ConnectedStatus { UNKNOWN, DISCONNECTED, CONNECTED, PARTIAL }

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  MapState createState() => MapState();
}

class MapState extends State<MapPage> with RouteAware {
  late MapController _mapController;

  ParamController paramController = Get.find<ParamController>();
  GeometryService geometryService = Get.find<GeometryService>();
  ASNService asnService = Get.find<ASNService>();

  RemoteGPSService gpsService = Get.find<RemoteGPSService>();
  GPSDService gpsdService = Get.find<GPSDService>();
  PathService pathService = Get.find<PathService>();
  RemoteLocationService remoteLocationService = Get.find<RemoteLocationService>();
  StreamSubscription<AugmentedPosition>? positionSubscription;

  Timing timingService = Get.find<Timing>();

  LocationService locationService = Get.find<LocationService>();
  LoggingService loggingService = Get.find<LoggingService>();
  SettingsController settingsController = Get.find<SettingsController>();
  S3Service awsService = Get.find<S3Service>();
  ConfigurationController configController = Get.find<ConfigurationController>();
  ApiService apiService = Get.find<ApiService>();
  IssScms scms = Get.find<IssScms>();

  TimManager timManager = TimManager();
  MapManager mapManager = MapManager();
  SpatManager spatManager = SpatManager();
  ReceivedMessageManager messageManager = ReceivedMessageManager();
  TamManager tamManager = TamManager();
  TumManager tumManager = TumManager();
  TumAckManager tumAckManager = TumAckManager();
  late MessageLatencyTracker latencyTracker = MessageLatencyTracker(enabled: settingsController.latencyLoggingEnabled);
  late SignatureTimingLogger signatureTimingLogger =
      SignatureTimingLogger(enabled: settingsController.signatureTimingLoggingEnabled);

  SecureStorage secureStorage = SecureStorage();

  Uuid uuid = const Uuid();

  AugmentedPosition? currentPosition;

  Timer? sendMessageTimer;
  late BsmMessageBuilder bsmBuilder;
  late PsmMessageBuilder psmBuilder;
  late TumMessageBuilder tumBuilder;

  Timer? uploadTimer;
  Timer? graphicsUpdateTimer;

  Color connectedButtonColor = Colors.red;

  List<ItisSequence> showTims = [];
  List<Polygon<HitValue>> drawnPolygons = [];
  List<Polyline<PolyLineHitValue>> drawnPolylines = [];
  List<Marker> lightMarkerList = [];
  List<Marker> drawnMarkers = [];
  int? _polygonLayerSignature;
  int? _polylineLayerSignature;
  int? _markerLayerSignature;
  bool _invalidatePolygonLayer = true;
  bool _invalidatePolylineLayer = true;
  bool _invalidateMarkerLayer = true;

  bool followUser = true;

  late DataQueue recDataQueue;
  late DataQueue pubDataQueue;
  late DataQueue timDataQueue;
  DataQueue? latencyDataQueue;
  DataQueue? signatureTimingDataQueue;

  final LayerHitNotifier<HitValue> _hitNotifier = ValueNotifier(null);
  final LayerHitNotifier<PolyLineHitValue> _polyLineHitNotifier = ValueNotifier(null);
  List<HitValue>? _prevHitValues;
  List<Polygon<HitValue>>? _hoverGons;

  late FlutterTts flutterTts;

  final MqttAgentManager mqttAgents = MqttAgentManager();
  final MqttDecodeIsolate mqttDecodeIsolate = MqttDecodeIsolate();
  late MqttDecodeSettings _mqttDecodeSettings;
  bool decodeIsolateReady = false;

  final Map<MovementPhaseState, Image> lightStateMap = {
    MovementPhaseState.UNAVAILABLE: Image.asset("assets/images/Lights/traffic-light-icon-unknown.png"),
    MovementPhaseState.DARK: Image.asset("assets/images/Lights/traffic-light-icon-unknown.png"),
    MovementPhaseState.STOP_THEN_PROCEED: Image.asset("assets/images/Lights/traffic-light-icon-red-flashing.png"),
    MovementPhaseState.STOP_AND_REMAIN: Image.asset("assets/images/Lights/traffic-light-icon-red.png"),
    MovementPhaseState.PRE_MOVEMENT: Image.asset("assets/images/Lights/traffic-light-yellow-red.png"),
    MovementPhaseState.PERMISSIVE_MOVEMENT_ALLOWED: Image.asset("assets/images/Lights/traffic-light-icon-green.png"),
    MovementPhaseState.PROTECTED_MOVEMENT_ALLOWED: Image.asset("assets/images/Lights/traffic-light-icon-green.png"),
    MovementPhaseState.PROTECTED_CLEARANCE: Image.asset("assets/images/Lights/traffic-light-icon-yellow.png"),
    MovementPhaseState.PERMISSIVE_CLEARANCE: Image.asset("assets/images/Lights/traffic-light-icon-yellow.png"),
    MovementPhaseState.CAUTION_CONFLICTING_TRAFFIC: Image.asset("assets/images/Lights/traffic-light-icon-yellow.png")
  };

  late Image currentLightState;
  late String nextLightText = "";

  bool debugMode = false;
  bool showLoadingIcon = true;
  bool showLightText = true;
  bool scmsActive = false;

  bool showVehicleStats = false;
  RxBool obdConnecting = false.obs;

  OBDController obdController = Get.find<OBDController>();

  DateTime lastRedrawTime = DateTime.now();

  List<int> vehicleId = [];

  double heightBottomDisplay = 0.0;
  double markerSize = 60.0;
  double zoomLevel = 16.0;

  void _safeSetState(VoidCallback fn) {
    if (mounted) {
      setState(fn);
    }
  }

  @override
  void initState() {
    super.initState();

    _mqttDecodeSettings = MqttDecodeSettings.fromSettingsController(settingsController);

    vehicleId = randomizeId();

    _mapController = MapController();
    timingService.startAllUpdates();
    bsmBuilder = BsmMessageBuilder(vehicleId.sublist(0, 4));
    psmBuilder = PsmMessageBuilder(vehicleId.sublist(0, 4));

    tumBuilder = TumMessageBuilder();

    startGraphicsUpdateLoop();

    _safeSetState(() {
      showLoadingIcon = true;
    });

    updateConnectedStatus(ConnectedStatus.PARTIAL);

    if (configController.selectedVehicle.value.classification == VehicleType.LIGHT_TRUCK) {
      configController.isFourTire.value = true;
    }

    currentLightState = lightStateMap[MovementPhaseState.UNAVAILABLE]!;

    
    if (debugMode) {

      TravelerInformation plugfest5 = asnService.decodeTim(TestData.plugfestWeatherPolygonTim);
      timManager.addOrUpdate(plugfest5,TestData.plugfestWeatherPolygonTim);

      TravelerInformation plugfest6 = asnService.decodeTim(TestData.plugfestWorkZoneTim);
      timManager.addOrUpdate(plugfest6,TestData.plugfestWorkZoneTim);

      TravelerInformation mdotTim = asnService.decodeTim(TestData.mdotTestTim);
      timManager.addOrUpdate(mdotTim, TestData.mdotTestTim);

    } else if (settingsController.demoMode.value) {
      TravelerInformation weatherTimDemo = asnService.decodeTim(TestData.tfhrcWeatherTIMDemo);
      timManager.addOrUpdate(weatherTimDemo, TestData.tfhrcWeatherTIMDemo);

      TravelerInformation vslTimDemo = asnService.decodeTim(TestData.tfhrcVSLTIMDemo);
      timManager.addOrUpdate(vslTimDemo, TestData.tfhrcWeatherTIMDemo);
    }

    flutterTts = FlutterTts();



    Future.delayed(Duration.zero, () async {
      try {
        await mqttDecodeIsolate.start(
          decodeSettings: _mqttDecodeSettings,
          rootIsolateToken: RootIsolateToken.instance,
          enableScmsValidation: settingsController.enableIssScmsSigning.value,
          enableSignatureTimingLogging: settingsController.signatureTimingLoggingEnabled,
          scmsToken: settingsController.issScmsToken.value,
          scmsDeviceId: "obu",
        );
        decodeIsolateReady = mqttDecodeIsolate.isReady;
      } catch (e) {
        decodeIsolateReady = false;
        loggingService.showWarning("Decode isolate failed to start. Falling back to main isolate decoding: $e");
      }

      int loggingEnabled = await enableLogging();
      if (loggingEnabled != 0) {
        return;
      }

      if (!mounted) {
        return;
      }

      if (Platform.isIOS) {
        await flutterTts.setSharedInstance(true);

        await flutterTts.setIosAudioCategory(
            IosTextToSpeechAudioCategory.ambient,
            [
              IosTextToSpeechAudioCategoryOptions.allowBluetooth,
              IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
              IosTextToSpeechAudioCategoryOptions.mixWithOthers
            ],
            IosTextToSpeechAudioMode.voicePrompt);
      }

      if(settingsController.enableIssScmsSigning.value){
        scms.activateScms(settingsController.issScmsToken.value, "obu").then((result) {
          scmsActive = result;
          if(!scmsActive){
            loggingService.showError("Unable to Activate SCMS Signing");
          }else{
            loggingService.addToAppLog("SCMS Signing Activated");
          }
        }).catchError((Object error) {
          scmsActive = false;
          loggingService.showError("Error Activating SCMS Signing: $error");
        });
      }else{
        scmsActive = false;
      }

      await createGPSStream();
      if (!mounted) {
        return;
      }

      // Fetch provider list from API
      await settingsController.fetchProviders();

      await connectMqttAgents();
      
      if (!mounted) {
        return;
      }

      startSendingBSM();

      if (Platform.isAndroid || Platform.isIOS) {
        WakelockPlus.enable();
      }

      updateConnectedStatus(ConnectedStatus.CONNECTED);
      _safeSetState(() {
        showLoadingIcon = false;
      });


    });

    obdController.checkRootStatus();
  }

  @override
  void didPopNext() {
    updateGPSStreamType();
    SettingsController settingsController = Get.find<SettingsController>();
    if (settingsController.changedBrokerSettings.value) {
      connectMqttAgents();
      settingsController.changedBrokerSettings.value = false;
    }
    heightBottomDisplay = getHeightBottomDisplay(MediaQuery.of(context).size.height);
  }


  @override
  void didPush() {
    if (positionSubscription != null) {
      positionSubscription!.cancel();
      positionSubscription = null;
    }
  }

  @override
  void didPushNext() {
    if (positionSubscription != null) {
      positionSubscription!.cancel();
      positionSubscription = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context)! as PageRoute);
  }

  List<int> randomizeId() {
    Random random = Random();
    List<int> randomNumbers = List.generate(16, (_) => random.nextInt(255));
    return randomNumbers;
  }

  // Helper function to disconnect and reconnect all mqtt agents
  Future<void> connectMqttAgents() async {
    _safeSetState(() {
      showLoadingIcon = true;
    });
    mqttAgents.disconnectAll();
    mqttAgents.clearAgents();

    if(settingsController.enableEtxMqtt.value){
      loggingService.addToAppLog("Adding ETX MQTT Agent");
      mqttAgents.addAgent(EtxMqttAgent(processIncomingMessage));

    }

    if(settingsController.enablePC5.value){
      loggingService.addToAppLog("Adding PC5 MQTT Agent");
      mqttAgents.addAgent(Pc5MqttAgent(processIncomingMessage));
    }

    if(settingsController.enableIssMqtt.value){
      loggingService.addToAppLog("Adding ISS MQTT Agent");
      mqttAgents.addAgent(IssMqttAgent(processIncomingMessage));
    }

    // Add provider agents from API
    for (ProviderInfo provider in settingsController.providerList) {
      if (settingsController.isProviderAgentEnabled(provider.key)) {
        try {

          if (provider.key == 'etx' && settingsController.enableEtxMqtt.value) {
            loggingService.addToAppLog("Skipping provider agent 'etx' because legacy ETX MQTT is enabled");
            continue;
          }
          loggingService.addToAppLog("Adding provider MQTT agent: ${provider.key} (${provider.type})");
          mqttAgents.addAgent(
            ApiProviderAgent(provider, processIncomingMessage),
          );
          
          
        } catch (e) {
          loggingService.showError("Error adding provider agent ${provider.key}: $e");
        }
      }
    }

    mqttAgents.setPosition(currentPosition);
    var success = await mqttAgents.connectAll();
    if(success != 0){
      loggingService.showError("Unable to connect all configured MQTT Agents");
      return;
    }
    success = await mqttAgents.subscribeAll();
    if(success != 0){
      loggingService.showError("Unable to Subscribe all configured MQTT Agents");
      return;
    }
    updateConnectedStatus(ConnectedStatus.CONNECTED);
    _safeSetState(() {
      showLoadingIcon = false;
    });
  }

  Future<void> createGPSStream() async{
    Stream<AugmentedPosition> stream;
    if (debugMode) {
      stream = fakePosition(TestData.mdotTestTimPosition);
    } else if (settingsController.gpsType.value == GPSType.static) {
      List<List<double>> pos = [[settingsController.staticGPSLongitude.value, settingsController.staticGPSLatitude.value]];
      stream = fakePosition(pos);
    } else if (settingsController.gpsType.value == GPSType.path) {
      VehiclePath? path = pathService.getPathByName(settingsController.pathToFollow.value);
      if(path!=null){
        stream = pathService.followPath(path);
      }else{
        stream = locationService.locationStream;
      }
    } else if (settingsController.gpsType.value == GPSType.cradle) {
      stream = gpsService.positionStream(interval: const Duration(milliseconds: 500));
    } else if (settingsController.gpsType.value == GPSType.obu) {
      loggingService.addToAppLog("Using OBU GPSD Service for GPS Data");
      Map<String, dynamic> hostAndPort = gpsdService.parseHostAndPort(settingsController.obuIP.value);
      loggingService.addToAppLog("Connecting to GPSD at ${hostAndPort["host"]}:${hostAndPort["port"]}");
      gpsdService.connectToGPSD(hostAndPort["host"], hostAndPort["port"]);
      stream = gpsdService.locationStream.stream;
      loggingService.addToAppLog("Using GPSD location stream");
    } else if (settingsController.gpsType.value == GPSType.remote) {
      loggingService.addToAppLog("Using Remote GPS Service - Following Remote Device ID: ${settingsController.remoteGPSID.value}");
      stream = remoteLocationService.positionStream;
    } else {
      loggingService.addToAppLog("Using Standard Location Service for GPS Data Location Permissions: ${await locationService.isPermissionGranted()} Tracking Status: ${locationService.areLocationUpdatesActive()}");
      stream = locationService.locationStream;
    }

    positionSubscription = stream.listen(
      (position) {
        updatePosition(position).catchError((error, stackTrace) {
          loggingService.showError("Position update failed: $error");
        });
      },
      onError: (error, stackTrace) {
        loggingService.showError("GPS stream error: $error");
      },
    );
    if(currentPosition == null){
      try{
        await stream.first;
      }on StateError catch(e){
        // Catch exception in case stream has already been listened to.
        loggingService.showWarning("caught error with stream.first called on existing stream");
      }
    }
  }

  void updateGPSStreamType(){
    positionSubscription?.cancel();
    createGPSStream();
  }


  void updateGraphics(){
    if (mounted) {
      bool cacheInvalidated = false;
      if (!settingsController.tollingEnabled.value && tamManager.storedTams.isNotEmpty) {
        tamManager.storedTams.clear();
        cacheInvalidated = true;
        invalidateAllLayers();
      }
      if (!settingsController.showTims.value && timManager.geometryMap.isNotEmpty) {
        timManager.storedTims.clear();
        timManager.geometryMap.clear();
        cacheInvalidated = true;
        invalidatePolygonLayer();
      }

      final bool evaluatePolygons = cacheInvalidated || _invalidatePolygonLayer || _polygonLayerSignature == null;
      final bool evaluatePolylines = cacheInvalidated || _invalidatePolylineLayer || _polylineLayerSignature == null;
      final bool evaluateMarkers = cacheInvalidated || _invalidateMarkerLayer || _markerLayerSignature == null;

      if (!evaluatePolygons && !evaluatePolylines && !evaluateMarkers) {
        return;
      }

      int? polygonSignature;
      int? polylineSignature;
      int? markerSignature;

      if (evaluatePolygons) {
        polygonSignature = _buildPolygonLayerSignature();
      }

      if (evaluatePolylines) {
        polylineSignature = _buildPolylineLayerSignature();
      }

      if (evaluateMarkers) {
        markerSignature = _buildMarkerLayerSignature();
      }

      final bool rebuildPolygons = evaluatePolygons && (cacheInvalidated || _polygonLayerSignature != polygonSignature);
      final bool rebuildPolylines = evaluatePolylines && (cacheInvalidated || _polylineLayerSignature != polylineSignature);
      final bool rebuildMarkers = evaluateMarkers && (cacheInvalidated || _markerLayerSignature != markerSignature);

      if (!rebuildPolygons && !rebuildPolylines && !rebuildMarkers) {
        return;
      }

      List<Polygon<HitValue>>? nextPolygons;
      List<Polyline<PolyLineHitValue>>? nextPolylines;
      List<Marker>? nextMarkers;

      if (rebuildPolygons) {
        nextPolygons = getPolygons();
      }

      if (rebuildPolylines) {
        nextPolylines = getPolylines();
      }

      if (rebuildMarkers) {
        nextMarkers = getMarkerList();
      }

      setState(() {
        if (nextPolygons != null) {
          drawnPolygons = nextPolygons;
          _polygonLayerSignature = polygonSignature;
          _invalidatePolygonLayer = false;
        }

        if (nextPolylines != null) {
          drawnPolylines = nextPolylines;
          _polylineLayerSignature = polylineSignature;
          _invalidatePolylineLayer = false;
        }

        if (nextMarkers != null) {
          drawnMarkers = nextMarkers;
          // Marker generation can evict expired messages; resnapshot post-build state.
          _markerLayerSignature = _buildMarkerLayerSignature();
          _invalidateMarkerLayer = false;
        }

        lastRedrawTime = DateTime.now();
      });
    }
  }

  void invalidatePolygonLayer() {
    _invalidatePolygonLayer = true;
  }

  void invalidatePolylineLayer() {
    _invalidatePolylineLayer = true;
  }

  void invalidateMarkerLayer() {
    _invalidateMarkerLayer = true;
  }

  void invalidateAllLayers() {
    _invalidatePolygonLayer = true;
    _invalidatePolylineLayer = true;
    _invalidateMarkerLayer = true;
  }

  int _buildPolygonLayerSignature() {
    final nowBucket = timingService.getTime().millisecondsSinceEpoch ~/ 1000;
    int runningHash = Object.hash(nowBucket, settingsController.showTims.value, settingsController.tollingEnabled.value);

    for (final entry in timManager.storedTims.entries) {
      runningHash ^= Object.hash(entry.key, entry.value.dataFrames.travelerDataFrameList.length);
    }

    for (final frame in timManager.geometryMap.values) {
      runningHash ^= Object.hash(
        frame.active,
        frame.shown,
        frame.geometry.length,
      );
    }

    for (final tam in tamManager.storedTams.values) {
      runningHash ^= Object.hash(tam.entireTollZoneBorder.length, tam.laneTollZoneGeometries.length);
    }

    return runningHash;
  }

  int _buildPolylineLayerSignature() {
    final nowBucket = timingService.getTime().millisecondsSinceEpoch ~/ 1000;
    final pos = currentPosition;

    int runningHash = Object.hash(
      nowBucket,
      settingsController.tollingEnabled.value,
      pos == null ? 0 : pos.latitude.toStringAsFixed(5),
      pos == null ? 0 : pos.longitude.toStringAsFixed(5),
    );

    for (final map in mapManager.storedMaps.values) {
      runningHash ^= Object.hash(
        map.intersectionGeometry.id.id.intersectionID,
        map.map.msgIssueRevision.msgCount,
        map.laneConnections.length,
      );
    }

    for (final intersection in spatManager.storedIntersections.values) {
      runningHash ^= Object.hash(
        intersection.id.id.intersectionID,
        intersection.getUtcTime().millisecondsSinceEpoch ~/ 1000,
        intersection.states.movementList.length,
      );
    }

    for (final tam in tamManager.storedTams.values) {
      runningHash ^= Object.hash(
        tam.tollZonePolylinePoints.length,
        tam.approachPolylinePoints.length,
      );
    }

    return runningHash;
  }

  int _buildMarkerLayerSignature() {
    final nowBucket = timingService.getTime().millisecondsSinceEpoch ~/ 500;
    final pos = currentPosition;

    int runningHash = Object.hash(
      nowBucket,
      _mapController.camera.zoom.toStringAsFixed(1),
      pos == null ? 0 : pos.latitude.toStringAsFixed(5),
      pos == null ? 0 : pos.longitude.toStringAsFixed(5),
      configController.isSirenOn.value,
      configController.isBusWarningOn.value,
      configController.isIceCreamSongOn.value,
      settingsController.tollingEnabled.value,
    );

    for (final entry in messageManager.receivedMsgs.entries) {
      final msg = entry.value;
      runningHash ^= Object.hash(
        entry.key,
        msg.runtimeType,
        msg.dateTime.millisecondsSinceEpoch ~/ 500,
        msg.position.latitude.toStringAsFixed(5),
        msg.position.longitude.toStringAsFixed(5),
      );
    }

    for (final tam in tamManager.storedTams.values) {
      runningHash ^= Object.hash(
        tam.markerPoints.length,
        tam.approachMarkerPoints.length,
        tam.approachMarkerRotation.toStringAsFixed(2),
      );
    }

    for (final map in mapManager.storedMaps.values) {
      runningHash ^= Object.hash(
        map.intersectionGeometry.id.id.intersectionID,
        map.lightLocations.length,
      );
    }

    for (final intersection in spatManager.storedIntersections.values) {
      runningHash ^= Object.hash(
        intersection.id.id.intersectionID,
        intersection.getUtcTime().millisecondsSinceEpoch ~/ 500,
      );
    }

    return runningHash;
  }

  @override
  void dispose() {
    mqttDecodeIsolate.stop();
    positionSubscription?.cancel();
    sendMessageTimer?.cancel();
    uploadTimer?.cancel();
    graphicsUpdateTimer?.cancel();
    mqttAgents.disconnectAll();
    routeObserver.unsubscribe(this);
    configController.stopSiren();
    configController.isBusWarningOn.value = false;
    configController.isIceCreamSongOn.value = false;
    if (obdController.isConnected.value) {
      obdController.disconnect();
    }
    super.dispose();
  }

  void fakeSpatMessages(List<String> fakeSpats) {
    int spatSimStartTime = timingService.getTime().toUtc().millisecondsSinceEpoch;
    int yearStartMs = DateTime(timingService.getTime().year, 1, 1).millisecondsSinceEpoch;

    int revision = 0;

    int minEndTime = 0;
    int maxEndTime = 0;

    Timer.periodic(const Duration(milliseconds: 100), (timer) async {
      DateTime now = timingService.getTime().toUtc().subtract(DateTime.now().timeZoneOffset);
      int deltaMs = (now.millisecondsSinceEpoch - spatSimStartTime);

      int index = (deltaMs ~/ 100) % fakeSpats.length;

      if ((deltaMs ~/ 100) % 600 == 0) {
        minEndTime = now.minute * 600 + now.second * 10 + 300;
        maxEndTime = now.minute * 600 + now.second * 10 + 350;
      }

      Spat spat = asnService.decodeSpat(fakeSpats[index]);

      spat.timeStamp = MinuteOfTheYear((now.millisecondsSinceEpoch - yearStartMs) ~/ 60000);

      for (IntersectionState state in spat.intersections.intersectionStateList) {
        state.moy = spat.timeStamp;
        state.timeStamp = DSecond(now.second * 1000 + now.millisecond);
        state.revision = MsgCount(revision);

        for (MovementState movementState in state.states.movementList) {
          for (MovementEvent event in movementState.state_time_speed.movementEventList) {
            if (event.timing != null) {
              event.timing!.minEndTime = TimeMark(minEndTime);
              event.timing!.maxEndTime = TimeMark(maxEndTime);
            }
          }
        }
      }

      revision = (revision + 1) % 127;
      spatManager.addOrUpdate(spat);

      await Future.delayed(const Duration(milliseconds: 100)); // Simulate an async task
    });
  }



  Stream<AugmentedPosition> fakePosition(List<List<double>> fakePosition) {
    return Stream<AugmentedPosition>.periodic(const Duration(milliseconds: 500), (count) {
      List<List<double>> route = fakePosition.reversed.toList();
      int index = count % route.length;
      int prevIndex = (count - 1) % route.length;

      List<double> pos = route[index];
      List<double> lastPos = route[prevIndex];

      double heading = radianToDeg(atan2(pos[1] - lastPos[1], pos[0] - lastPos[0]));

      num distance =
          geometryService.geodesy.distanceBetweenTwoGeoPoints(LatLng(pos[1], pos[0]), LatLng(lastPos[1], lastPos[0]));

      double speed = distance / 0.5;

      heading = -heading + 90;
      if (heading < 0) {
        heading += 360;
      }

      //round longitude / latitude to 6 decimal places to simulate gps precision
      double roundedLongitude = double.parse(route[index][0].toStringAsFixed(6));
      double roundedLatitude = double.parse(route[index][1].toStringAsFixed(6));

      return AugmentedPosition(
          longitude: roundedLongitude,
          latitude: roundedLatitude,
          timestamp: DateTime.now(),
          accuracy: 0,
          altitude: 1600,
          altitudeAccuracy: 0,
          heading: heading,
          headingAccuracy: 0,
          speed: speed,
          speedAccuracy: 0,
          gpsType: GPSType.static,
          gpsStatus: GPSStatus.simulated,
        );
    });
  }

  void createMessageDataQueues(){
    DateTime logTime = timingService.getTime();

    recDataQueue = DataQueue("MQTT_SUB_LOG_${logTime.millisecondsSinceEpoch}.csv");
    pubDataQueue = DataQueue("MQTT_PUB_LOG_${logTime.millisecondsSinceEpoch}.csv");
    timDataQueue = DataQueue("TIM_LOG_${logTime.millisecondsSinceEpoch}.csv");
    String subHeader =
        "topic,message_type,receive_time_ms,send_time_ms,generation_time_ms,send_rec_delta_time_ms,gen_rec_delta_time_ms,longitude,latitude,broker,msg_bytes,msg_source,signature\n";
    String pubHeader = "topic,send_time_ms,longitude,latitude,broker,msg_bytes,signed,gps_source,gps_status\n";
    String timHeader = "action,time,longitude,latitude,heading,asn1\n";

    recDataQueue.addItem(subHeader);
    pubDataQueue.addItem(pubHeader);
    timDataQueue.addItem(timHeader);

    if (settingsController.latencyLoggingEnabled) {
      latencyDataQueue = DataQueue("LATENCY_LOG_${logTime.millisecondsSinceEpoch}.csv");
      latencyDataQueue!.addItem("message_type,key,status,rec_time_ms,drawn_time_ms,latency_ms\n");
    }

    if (settingsController.signatureTimingLoggingEnabled) {
      signatureTimingDataQueue = DataQueue(SignatureTimingLogger.fileNameForTime(logTime));
      signatureTimingDataQueue!.addItem(SignatureTimingLogger.csvHeader);
    }
  }

  Future<int> enableLogging() async {

    createMessageDataQueues();
    uploadTimer = Timer.periodic(const Duration(minutes: 5), (timer) async {
      await rotateAndUploadMessageLogs();
      await loggingService.rotateAndUploadAppLog(settingsController.deviceID.value);
    });

    return 0;
  }

  void processIncomingMessage(String? broker, String topic, List<int> bytes, DateTime recTime, DateTime? sendTime, String source) async {
    
    decodeIsolateReady = false;
    // if the decode isolate is ready, use it to decode the message asynchronously
    if (decodeIsolateReady && mqttDecodeIsolate.isReady && !Platform.isLinux) {
      mqttDecodeIsolate.decodeMessage(
        broker: broker,
        topic: topic,
        bytes: bytes,
        recTime: recTime,
        sendTime: sendTime,
        source: source,
        onResult: _processDecodedMessage,
      );
      return;
    }

    // if the decode isolate is not ready, decode the message on the main isolate. This is uncommon, but may be used for a few messages during system initialization

    String hex = ASNService.bytesToHex(bytes);
    MsgType msgType = asnService.determineHexMessageType(hex);
    String startFlag = asnService.getStartFlagForMessageType(msgType) ?? "";
    String? trimmedHex = asnService.trimMessageHeaders(hex, startFlag);
    ValidateStatus validity = ValidateStatus.FAILURE;
    if (settingsController.signatureTimingLoggingEnabled) {
      final Stopwatch verifyStopwatch = Stopwatch()..start();
      int? sdkDurationUs;
      try {
        final ValidateResult validateResult = await scms.validateWithTiming(bytes);
        validity = validateResult.status;
        sdkDurationUs = validateResult.sdkDurationUs;
      } catch (e) {
        loggingService.showError("SCMS validation failed: $e");
      } finally {
        verifyStopwatch.stop();
        addToSignatureTimingLog(
          SignatureTimingOperation.verify,
          msgType,
          validity.name,
          recTime,
          verifyStopwatch.elapsedMicroseconds,
          sdkDurationUs,
          bytes.length,
        );
      }
    } else {
      try {
        validity = await scms.validate(bytes);
      } catch (e) {
        loggingService.showError("SCMS validation failed: $e");
      }
    }


    switch (msgType) {
      case MsgType.BSM:
        BasicSafetyMessage bsm = asnService.decodeBsm(trimmedHex ?? hex);
        processNewBsm(broker, topic, trimmedHex ?? hex, recTime, sendTime, source, validity, bsm);
        break;
      case MsgType.PSM:
        PersonalSafetyMessage psm = asnService.decodePsm(trimmedHex ?? hex);
        processNewPsm(broker, topic, trimmedHex ?? hex, recTime, sendTime, source, validity, psm);
        break;
      case MsgType.SPAT:
        Spat spat = asnService.decodeSpat(trimmedHex ?? hex);
        processNewSpat(broker, topic, trimmedHex ?? hex, recTime, sendTime, source, validity, spat);
        break;
      case MsgType.MAP:
        MapData map = asnService.decodeMap(trimmedHex ?? hex);
        processNewMap(broker, topic, trimmedHex ?? hex, recTime, sendTime, source, validity, map);
        break;
      case MsgType.TIM:
        if (settingsController.showTims.value) {
          TravelerInformation tim = asnService.decodeTim(trimmedHex ?? hex);
          processNewTim(broker, topic, trimmedHex ?? hex, recTime, sendTime, source, validity, tim);
        }
        break;
      case MsgType.SDSM:
        SensorDataSharingMessage sdsm = asnService.decodeSdsm(trimmedHex ?? hex);
        processNewSdsm(broker, topic, trimmedHex ?? hex, recTime, sendTime, source, validity, sdsm);
        break;
      case MsgType.TAM:
        if (settingsController.tollingEnabled.value) {
          TollAdvertisementMessage tam = asnService.decodeTam(trimmedHex ?? hex);
          processNewTam(broker, topic, trimmedHex ?? hex, recTime, sendTime, source, validity, tam);
        }
        break;
      case MsgType.TUMACK:
        TollUsageAckMessage tumAck = asnService.decodeTumAck(trimmedHex ?? hex);
        processNewTumAck(broker, topic, trimmedHex ?? hex, recTime, sendTime, source, validity, tumAck);
        break;
      case MsgType.RTCM:
        break;
      default:
        loggingService.showError("Unknown message type: $msgType");
        break;
    }
  }

  T? getDecodedPayload<T>(Map<String, dynamic> result) {
      final dynamic decoded = result['decoded'];
      if (decoded == null) {
        loggingService.showWarning(
            "Decode isolate returned null decoded payload for ${T.toString()}. Skipping local re-decode.");
        return null;
      }
      if (decoded is! T) {
        loggingService.showWarning(
            "Decode isolate returned unexpected payload type for ${T.toString()}: ${decoded.runtimeType}. Skipping local re-decode.");
        return null;
      }
      return decoded;
    }

  void _processDecodedMessage(Map<String, dynamic> result) {
    if (!mounted) {
      return;
    }

    final MsgType msgType = result["msgType"];
    final DateTime recTime = DateTime.fromMillisecondsSinceEpoch(result['recTimeMs'] as int, isUtc: true);
    final String validityName = result['validity'] as String? ?? ValidateStatus.FAILURE.name;
    final ValidateStatus validity = ValidateStatus.values.firstWhere(
      (status) => status.name == validityName,
      orElse: () => ValidateStatus.FAILURE,
    );
    final int? verifyDurationUs = result['verifyDurationUs'] as int?;
    if (verifyDurationUs != null) {
      final int? verifySdkDurationUs = result['verifySdkDurationUs'] as int?;
      final int payloadBytes = result['payloadBytes'] as int? ?? 0;
      addToSignatureTimingLog(
        SignatureTimingOperation.verify,
        msgType,
        validity.name,
        recTime,
        verifyDurationUs,
        verifySdkDurationUs,
        payloadBytes,
      );
    }

    final String? error = result['error'] as String?;
    if (error != null) {
      loggingService.showError("Decode isolate error: $error");
      return;
    }

    final String? broker = result['broker'] as String?;
    final String topic = result['topic'] as String? ?? "";
    final String source = result['source'] as String? ?? "";
    final String hex = result['hex'] as String? ?? "";
    final String? validationError = result['validationError'] as String?;
    final int? sendTimeMs = result['sendTimeMs'] as int?;
    final DateTime? sendTime = sendTimeMs == null ? null : DateTime.fromMillisecondsSinceEpoch(sendTimeMs);
    if (validationError != null && validationError.isNotEmpty) {
      loggingService.showWarning("SCMS validation failed in decode isolate: $validationError");
    }

    switch (msgType) {
      case MsgType.BSM:
        final BasicSafetyMessage? decodedBsm = getDecodedPayload<BasicSafetyMessage>(result);
        if (decodedBsm == null) {
          return;
        }
        processNewBsm(
          broker,
          topic,
          hex,
          recTime,
          sendTime,
          source,
          validity,
          decodedBsm,
        );
        break;
      case MsgType.PSM:
        final PersonalSafetyMessage? decodedPsm = getDecodedPayload<PersonalSafetyMessage>(result);
        if (decodedPsm == null) {
          return;
        }
        processNewPsm(
          broker,
          topic,
          hex,
          recTime,
          sendTime,
          source,
          validity,
          decodedPsm,
        );
        break;
      case MsgType.SPAT:
        final Spat? decodedSpat = getDecodedPayload<Spat>(result);
        if (decodedSpat == null) {
          return;
        }
        processNewSpat(
          broker,
          topic,
          hex,
          recTime,
          sendTime,
          source,
          validity,
          decodedSpat,
        );
        break;
      case MsgType.MAP:
        final MapData? decodedMap = getDecodedPayload<MapData>(result);
        if (decodedMap == null) {
          return;
        }
        processNewMap(
          broker,
          topic,
          hex,
          recTime,
          sendTime,
          source,
          validity,
          decodedMap,
        );
        break;
      case MsgType.TIM:
        if (settingsController.showTims.value) {
          final TravelerInformation? decodedTim = getDecodedPayload<TravelerInformation>(result);
          if (decodedTim == null) {
            return;
          }
          processNewTim(
            broker,
            topic,
            hex,
            recTime,
            sendTime,
            source,
            validity,
            decodedTim,
          );
        }
        break;
      case MsgType.SDSM:
        final SensorDataSharingMessage? decodedSdsm = getDecodedPayload<SensorDataSharingMessage>(result);
        if (decodedSdsm == null) {
          return;
        }
        processNewSdsm(
          broker,
          topic,
          hex,
          recTime,
          sendTime,
          source,
          validity,
          decodedSdsm,
        );
        break;
      case MsgType.TAM:
        if (settingsController.tollingEnabled.value) {
          final TollAdvertisementMessage? decodedTam =
              getDecodedPayload<TollAdvertisementMessage>(result);
          if (decodedTam == null) {
            return;
          }
          processNewTam(
            broker,
            topic,
            hex,
            recTime,
            sendTime,
            source,
            validity,
            decodedTam,
          );
        }
        break;
      case MsgType.TUMACK:
        final TollUsageAckMessage? decodedTumAck = getDecodedPayload<TollUsageAckMessage>(result);
        if (decodedTumAck == null) {
          return;
        }
        processNewTumAck(
          broker,
          topic,
          hex,
          recTime,
          sendTime,
          source,
          validity,
          decodedTumAck,
        );
        break;
      case MsgType.RTCM:
        loggingService.logInfo("RTCM Message Received: $hex");
        break;
      default:
        loggingService.logWarning("Unable to Identify Message Type: $msgType $hex");
    }
  }

  void processNewBsm(String? broker, String topic, String hex, DateTime recTime, DateTime? sendTime, String source,
      ValidateStatus validity, BasicSafetyMessage bsm) {
    VehicleClass vehicleClass = VehicleClass.unknownVehicleClass;
    String vehicleID = ASNService.bytesToHex(bsm.coreData.id.temporaryID);

    // if (vehicleID == bsmBuilder.vehicleId) {
    //   return;
    // }

    LightbarInUse lights = LightbarInUse.unavailable;
    SirenInUse sirens = SirenInUse.unavailable;
    if (bsm.partII != null) {
      for (BSMpartIIExtension ext in bsm.partII!) {
        if (ext is SupplementalVehicleExtensions) {
          if (ext.classification != null) {
            vehicleClass = ext.classification!.getVehicleClass();
          }
        } else if (ext is SpecialVehicleExtensions) {
          if (ext.vehicleAlerts != null) {
            lights = ext.vehicleAlerts!.lightsUse;
            sirens = ext.vehicleAlerts!.sirenUse;
          }
        }
      }
    }
    LatLng position = LatLng(bsm.coreData.lat.getDecimalLatitude(), bsm.coreData.long.getDecimalLongitude());

    DateTime bsmTime = bsm.coreData.secMark.getDateTime(recTime);

    ReceivedMsg msg = ReceivedBsm(vehicleID, bsmTime, position, vehicleClass, lights, sirens);
    bool isNewBsm = settingsController.latencyLoggingEnabled && !messageManager.receivedMsgs.containsKey(msg.getKey());
    messageManager.addOrUpdate(msg);
    invalidateMarkerLayer();
    if (settingsController.latencyLoggingEnabled) {
      recordAndLogReceived(msg.type.name, msg.getKey(), recTime, isNewBsm);
    }

    if (settingsController.gpsType.value == GPSType.remote && vehicleID.toLowerCase() == settingsController.remoteGPSID.toLowerCase()) {
      remoteLocationService.updateRemotePosition(Position(
        latitude: position.latitude,
        longitude: position.longitude,
        altitude: bsm.coreData.elev.getDecimalElevation(),
        speed: bsm.coreData.speed.getSpeedMps(),
        heading: bsm.coreData.heading.getHeadingDegrees(),
        timestamp: timingService.getTime(),
        accuracy: bsm.coreData.accuracy.semiMajor.getDecimalAccuracy(),
        altitudeAccuracy: 0.0,
        headingAccuracy: 0.0,
        speedAccuracy: 0.0
      ));
    }

    addToReceiveLog(broker, topic, "BSM", recTime, sendTime, bsmTime, hex, source, validity);

  }

  void processNewPsm(String? broker, String topic, String hex, DateTime recTime, DateTime? sendTime, String source,
      ValidateStatus validity, PersonalSafetyMessage psm) {

    String remoteDeviceId = ASNService.bytesToHex(psm.id.temporaryID);

    if(remoteDeviceId == psmBuilder.deviceId){
      return;
    }

    LatLng position = LatLng(psm.position.lat.getDecimalLatitude(), psm.position.long.getDecimalLongitude());
    String pedestrianID = ASNService.bytesToHex(psm.id.temporaryID);

    DateTime psmTime = psm.secMark.getDateTime(recTime);

    ReceivedMsg msg = ReceivedPsm(pedestrianID, psmTime, position, psm.basicType, psm.eventResponderType);
    bool isNewPsm = settingsController.latencyLoggingEnabled && !messageManager.receivedMsgs.containsKey(msg.getKey());
    messageManager.addOrUpdate(msg);
    invalidateMarkerLayer();
    if (settingsController.latencyLoggingEnabled) {
      recordAndLogReceived(msg.type.name, msg.getKey(), recTime, isNewPsm);
    }

    if (settingsController.gpsType.value == GPSType.remote && pedestrianID.toLowerCase() == settingsController.remoteGPSID.toLowerCase()) {
      remoteLocationService.updateRemotePosition(Position(
        latitude: position.latitude,
        longitude: position.longitude,
        altitude: psm.position.elevation?.getDecimalElevation() ?? 0, // Use 0 as default for consistency with other position sources
        speed: psm.speed.getVelocityMps(),
        heading: psm.heading.getHeadingDegrees(),
        timestamp: timingService.getTime(),
        accuracy: psm.accuracy.semiMajor.getDecimalAccuracy(),
        altitudeAccuracy: 0.0,
        headingAccuracy: 0.0,
        speedAccuracy: 0.0
      ));
    }
    addToReceiveLog(broker, topic, "PSM", recTime, sendTime, psmTime, hex, source, validity);
  }

  void processNewSpat(String? broker, String topic, String hex, DateTime recTime, DateTime? sendTime, String source,
      ValidateStatus validity, Spat spat) {

    bool latencyLoggingEnabled = settingsController.latencyLoggingEnabled;

    List<int> newSpatIds = [];
    if (latencyLoggingEnabled) {
      for (IntersectionState state in spat.intersections.intersectionStateList) {
        if (!spatManager.storedIntersections.containsKey(state.id.id.intersectionID)) {
          newSpatIds.add(state.id.id.intersectionID);
        }
      }
    }

    spatManager.addOrUpdate(spat);

    if (latencyLoggingEnabled) {
      for (IntersectionState state in spat.intersections.intersectionStateList) {
        int intersectionID = state.id.id.intersectionID;
        if (spatManager.storedIntersections[intersectionID] == state && isSpatDrawable(intersectionID)) {
          recordAndLogReceived("SPAT", "SPAT:$intersectionID", recTime, newSpatIds.contains(intersectionID));
        }
      }
    }
    invalidateMarkerLayer();
    invalidatePolylineLayer();

    DateTime? spatGenTime;
    if (spat.intersections.intersectionStateList.isNotEmpty) {
      spatGenTime = spat.intersections.intersectionStateList.first.getUtcTime();
    }

    addToReceiveLog(broker, topic, "SPAT", recTime, sendTime, spatGenTime, hex, source, validity);
  }

  void processNewMap(String? broker,String topic, String hex, DateTime recTime, DateTime? sendTime, String source,
      ValidateStatus validity, MapData map) {

    bool latencyLoggingEnabled = settingsController.latencyLoggingEnabled;
    
    List<IntersectionReferenceID> newMapIds = [];
    if (latencyLoggingEnabled && map.intersections != null) {
      for (IntersectionGeometry geo in map.intersections!.intersectionGeometryList) {
        if (!mapManager.storedMaps.containsKey(geo.id)) {
          newMapIds.add(geo.id);
        }
      }
    }

    mapManager.addOrUpdate(map);

    if (latencyLoggingEnabled && map.intersections != null && currentPosition != null) {
      for (IntersectionGeometry geo in map.intersections!.intersectionGeometryList) {
        if (mapManager.storedMaps[geo.id]?.map == map) {
          recordAndLogReceived("MAP", "MAP:${geo.id.id.intersectionID}", recTime, newMapIds.contains(geo.id));
        }
      }
    }
    invalidateAllLayers();


    addToReceiveLog(broker, topic, "MAP", recTime, sendTime, LeidosDateExtraction.extractDateFromMap(map), hex, source, validity);
  }

  void processNewTim(String? broker, String topic, String hex, DateTime recTime, DateTime? sendTime, String source,
      ValidateStatus validity, TravelerInformation tim) {
    bool latencyLoggingEnabled = settingsController.latencyLoggingEnabled;
    TravelerInformation? storedTim = !latencyLoggingEnabled || tim.packetID == null
        ? null
        : timManager.storedTims[ASNService.bytesToHex(tim.packetID!.uniqueMSGID)];
    timManager.addOrUpdate(tim, hex);

    invalidatePolygonLayer();
    if (latencyLoggingEnabled) {
      if (storedTim != null) {
        for (TravelerDataFrame frame in storedTim.dataFrames.travelerDataFrameList) {
          if (!timManager.geometryMap.containsKey(frame)) {
            clearAndLog("TIM", frame);
          }
        }
      }
      for (TravelerDataFrame frame in tim.dataFrames.travelerDataFrameList) {
        if (timManager.geometryMap.containsKey(frame) && timManager.isDataFrameTimeActive(frame)) {
          recordAndLogReceived("TIM", frame, recTime, true);
        }
      }
    }
    DateTime? generationTime = LeidosDateExtraction.extractDateFromTim(tim);
    Future.delayed(const Duration(milliseconds: 0), () async {
      String messageType = "TIM";
      if (tim.dataFrames.travelerDataFrameList.isNotEmpty) {
        ItisSequence sequence = await timManager.getItisRepresentationForDataFrame(tim.dataFrames.travelerDataFrameList.first);
        messageType = "TIM ${sequence.description}";
      }
      addToReceiveLog(broker, topic, messageType, recTime, sendTime, generationTime, hex, source, validity);
    });
  }

  void processNewSdsm(String? broker, String topic, String hex, DateTime recTime, DateTime? sendTime, String source,
      ValidateStatus validity, SensorDataSharingMessage sdsm) {

    sdsm.sDSMTimeStamp.year ??= DYear(recTime.year);
    sdsm.sDSMTimeStamp.month ??= DMonth(recTime.month);
    sdsm.sDSMTimeStamp.day ??= DDay(recTime.day);
    sdsm.sDSMTimeStamp.hour ??= DHour(recTime.hour);
    sdsm.sDSMTimeStamp.minute ??= DMinute(recTime.minute);
    sdsm.sDSMTimeStamp.second ??= DSecond(recTime.second * 1000 + recTime.millisecond);

    LatLng refPos = LatLng(sdsm.refPos.lat.getDecimalLatitude(), sdsm.refPos.long.getDecimalLongitude());


    for (DetectedObjectData object in sdsm.objects.objects) {
      String id = "${sdsm.sourceID}_${object.detObjCommon.objectID.objectID}";
      DateTime objectTime =
          recTime.add(Duration(milliseconds: object.detObjCommon.measurementTime.mesurementTimeOffset));

      LatLng shiftedPosition = geometryService.shiftLatLngByMeters(refPos, object.detObjCommon.pos.offsetX.getDistanceInMeters(),
          object.detObjCommon.pos.offsetY.getDistanceInMeters());
      ReceivedSdsm receivedSdsm = ReceivedSdsm(id, objectTime, shiftedPosition, object.detObjCommon.objType);
      bool isNewSdsm = settingsController.latencyLoggingEnabled && !messageManager.receivedMsgs.containsKey(receivedSdsm.getKey());
      messageManager.addOrUpdate(receivedSdsm);
      if (settingsController.latencyLoggingEnabled) {
        recordAndLogReceived(receivedSdsm.type.name, receivedSdsm.getKey(), recTime, isNewSdsm);
      }

      if (settingsController.gpsType.value == GPSType.remote && "${object.detObjCommon.objectID.objectID}" == settingsController.remoteGPSID.toLowerCase()) {
        remoteLocationService.updateRemotePosition(Position(
          latitude: shiftedPosition.latitude,
          longitude: shiftedPosition.longitude,
          altitude: object.detObjCommon.pos.offsetZ?.getDistanceInMeters() ?? -4096, // Value used in J2735 for an unknown elevation
          speed: object.detObjCommon.speed.getSpeedMps(),
          heading: object.detObjCommon.heading.getHeadingDegrees(),
          timestamp: timingService.getTime(),
          accuracy:  object.detObjCommon.posConfidence.pos.getAsMeters(),
          altitudeAccuracy: object.detObjCommon.posConfidence.elevation.getAsMeters(),
          headingAccuracy: object.detObjCommon.headingConf.getAsDegrees(),
          speedAccuracy: object.detObjCommon.speedConfidence.getAsMps(),
        ));
      }
    }

    invalidateMarkerLayer();

    

    addToReceiveLog(broker, topic, "SDSM", recTime, sendTime, sdsm.sDSMTimeStamp.getAsDateTime(), hex, source, validity);
  }

  void processNewTam(String? broker, String topic, String hex, DateTime recTime, DateTime? sendTime, String source,
      ValidateStatus validity, TollAdvertisementMessage tam) {
    int? tollPointId = tam.tollAdvInfo?.tollChargerInfo.tollPointId.tollPointID;
    bool latencyLoggingEnabled = settingsController.latencyLoggingEnabled;
    bool isNewTam = latencyLoggingEnabled && tollPointId != null && !tamManager.storedTams.containsKey(tollPointId);
    tamManager.addOrUpdate(tam);
    if (latencyLoggingEnabled && tollPointId != null) {
      recordAndLogReceived("TAM", "TAM:$tollPointId", recTime, isNewTam);
    }
    invalidateAllLayers();
    addToReceiveLog(broker, topic, "TAM", recTime, sendTime, tam.tollAdvInfo!.timestamp.getAsDateTime(), hex, source, validity);
  }

  void processNewTumAck(String? broker, String topic, String hex, DateTime recTime, DateTime? sendTime, String source,
      ValidateStatus validity, TollUsageAckMessage tumAck) {

    if(tumAckManager.isNewTumAck(tumAck)){
      tumManager.cancelTimer(tumAck.tumAck.tumAck.first.tempId);
      VehicleNotificationManager.sendPaymentMessage("Toll Message Acknowledged");
      tumAckManager.add(tumAck);
    }else{
      loggingService.addToAppLog("Duplicate TUMAck Received. Ignoring.");
    }
    addToReceiveLog(broker, topic, "TUMAck", recTime, sendTime, null, hex, source, validity);
  }

  void checkAndSendTum() {
    late MappableTam? currentTam;
    late ZoneType? zoneType;
    (currentTam, zoneType) = tamManager.checkIfInZone(currentPosition);
    if (currentTam == null) {
      return;
    }
    if (zoneType == ZoneType.TOLL) {
      bool sent = sendTumMessage(currentTam.tam!);
      if (!sent) {
        VehicleNotificationManager.sendPaymentMessage("Error while sending Toll information");
      }
    }
    if (zoneType == ZoneType.APPROACH) {
      final feeResult = tumBuilder.getPaymentFeeFromTamForApproach(currentTam.tam!);
      if (feeResult != null) {
        var (amount, unit) = feeResult;
        VehicleNotificationManager.sendPaymentMessage("Toll Zone Ahead", description: "Expected Fee: ${amount.toStringAsFixed(2)} $unit");
      } else {
        VehicleNotificationManager.sendPaymentMessage("Toll Zone Ahead");
      }
    }
  }

  void addToReceiveLog(String? broker, String topic, String msgType, DateTime recTime, DateTime? sendTime, DateTime? generationTime,
      String hex, String source, ValidateStatus validity) async {
    int delta = 0;
    int logSendTime = 0;
    if (sendTime != null) {
      delta = recTime.millisecondsSinceEpoch - sendTime.millisecondsSinceEpoch;
      logSendTime = sendTime.millisecondsSinceEpoch;
    }

    int generationDelta = 0;
    int messageGenerationTime = 0;
    if (generationTime != null) {
      generationDelta = recTime.millisecondsSinceEpoch - generationTime.millisecondsSinceEpoch;
      messageGenerationTime = generationTime.millisecondsSinceEpoch;
    }

    double longitude = 0;
    double latitude = 0;
    if (currentPosition != null) {
      longitude = currentPosition!.longitude;
      latitude = currentPosition!.latitude;
    }

    String record =
        "$topic, ${msgType.toString().split('.').last}, ${recTime.millisecondsSinceEpoch},$logSendTime,$messageGenerationTime,$delta,$generationDelta,$longitude,$latitude,$broker,$hex,$source,${validity.name}\n";
    recDataQueue.addItem(record);
  }
  
  void recordAndLogReceived(String msgType, Object key, DateTime recTime, bool isNew) {
    if (isNew) {
      clearAndLog(msgType, key);
    }
    DateTime? supersededRecTime = latencyTracker.recordReceived(key, recTime);
    if (supersededRecTime != null) {
      addToLatencyLog(msgType, key, LatencyStatus.SUPERSEDED, supersededRecTime, null);
    }
  }

  // Records the first draw of a message since its last reception, and logs the resulting
  // reception-to-render latency. Subsequent draws of the same key before the next reception are ignored.
  void recordAndLogDraw(String msgType, Object key, DateTime drawTime) {
    DateTime? recTime = latencyTracker.recordDrawn(key, drawTime);
    if (recTime != null) {
      addToLatencyLog(msgType, key, LatencyStatus.RENDERED, recTime, drawTime);
    }
  }

  void clearAndLog(String msgType, Object key) {
    DateTime? recTime = latencyTracker.clear(key);
    if (recTime != null) {
      addToLatencyLog(msgType, key, LatencyStatus.EXPIRED, recTime, null);
    }
  }

  void addToLatencyLog(String msgType, Object key, LatencyStatus status, DateTime recTime, DateTime? drawTime) {
    if (latencyDataQueue == null) {
      return;
    }
    String drawTimeMs = drawTime == null ? "" : "${drawTime.millisecondsSinceEpoch}";
    String latencyMs = drawTime == null ? "" : "${drawTime.difference(recTime).inMilliseconds}";
    latencyDataQueue!.addItem(
        "$msgType,$key,${status.name},${recTime.millisecondsSinceEpoch},$drawTimeMs,$latencyMs\n");
  }

  void addToSignatureTimingLog(
    SignatureTimingOperation operation,
    MsgType messageType,
    String status,
    DateTime timestamp,
    int totalDurationUs,
    int? sdkDurationUs,
    int payloadBytes,
  ) {
    if (signatureTimingDataQueue == null) {
      return;
    }
    final String? record = signatureTimingLogger.formatRecord(
      operation: operation,
      messageType: messageType,
      status: status,
      timestamp: timestamp,
      totalDurationUs: totalDurationUs,
      sdkDurationUs: sdkDurationUs,
      payloadBytes: payloadBytes,
    );
    if (record != null) {
      signatureTimingDataQueue!.addItem(record);
    }
  }

  bool isSpatDrawable(int intersectionID) {
    Position? pos = currentPosition;
    if (pos == null || spatManager.getActiveSpats(intersectionID, timingService.getTime()).isEmpty) {
      return false;
    }
    for (GeoMap map in mapManager.getActiveMaps(pos.longitude, pos.latitude)) {
      if (map.intersectionGeometry.id.id.intersectionID == intersectionID) {
        return true;
      }
    }
    return false;
  }

  void startSendingBSM() {
    // Stop any previous timer
    sendMessageTimer?.cancel();

    int broadcastIntervalMilliseconds = (1000 / settingsController.broadcastRate.value).toInt();

    sendMessageTimer = Timer.periodic(Duration(milliseconds: broadcastIntervalMilliseconds), (timer) {
      sendMessage();
    });
  }

  void startGraphicsUpdateLoop(){
    graphicsUpdateTimer?.cancel();

    graphicsUpdateTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      updateGraphics();
    });
  }


  List<int>? lastSignedMessage = null;

  DateTime getMessageSendTime() {
    if (settingsController.useGpsTimestampForSendTime.value) {
      return currentPosition!.timestamp.toUtc();
    }
    return timingService.getTime();
  }

  void sendMessage() async {
    if (!settingsController.enableBsmPsmMessages.value) {
      return;
    }

    if (currentPosition == null) {
      loggingService.addToAppLog("Cannot Send BSM. Location is Null");
      updateConnectedStatus(ConnectedStatus.PARTIAL);
      return;
    }

    DateTime sendTime = timingService.getTime();
    DateTime msgTime = getMessageSendTime(); // Use GPS timestamp if configured
    String hex = "";
    int psid = PSID.BSM.code;
    MsgType messageType = MsgType.BSM;


    // Switch to PSM messages depending on config settings.
    if (configController.isVehicleConfig.value) {
      bsmBuilder.setPosition(currentPosition!);
      bsmBuilder.incrementMsgCnt();
      bsmBuilder.setTime(msgTime);

      bsmBuilder.setVehicleClass(
          BasicVehicleClass(VehicleType.toVehicleClass(configController.selectedVehicle.value.classification).code));

      LightbarInUse lightStatus = LightbarInUse.unavailable;
      SirenInUse sirenUse = SirenInUse.unavailable;

      if (configController.isBusWarningOn.value || configController.isIceCreamSongOn.value) {
        lightStatus = LightbarInUse.inUse;
      }

      if (configController.isSirenOn.value) {
        sirenUse = SirenInUse.inUse;
      }

      bsmBuilder.setEmergencyVehicleLights(lightStatus, sirenUse);
      psid = PSID.BSM.code;
      messageType = MsgType.BSM;
      hex = bsmBuilder.build();
    } else {
      psmBuilder.setPosition(currentPosition!);
      psmBuilder.incrementMsgCnt();
      psmBuilder.setTime(msgTime);
      psmBuilder.setPersonalDeviceUserType(configController.selectedPedestrian);
      if (configController.selectedPedestrian == PersonalDeviceUserType.APUBLICSAFETYWORKER) {
        psmBuilder.setPublicSafetyWorkerType(configController.selectedPublicSafetyWorker);
      }
      psid = PSID.PSM.code;
      messageType = MsgType.PSM;
      hex = psmBuilder.build();
    }

    bool signed = false;
    if (hex != "") {
      List<int> messageBytes = ASNService.hexToBytes(hex);

      if(scmsActive){
        if (settingsController.signatureTimingLoggingEnabled) {
          final int inputByteLength = messageBytes.length;
          final Stopwatch signStopwatch = Stopwatch()..start();
          String signStatus = 'FAILURE';
          int? sdkDurationUs;
          try {
            final SignResult signResult = await scms.signWithTiming(psid, messageBytes);
            sdkDurationUs = signResult.sdkDurationUs;
            final List<int>? signedMessageBytes = signResult.signedBytes;
            if (signedMessageBytes != null && signedMessageBytes.isNotEmpty) {
              messageBytes = signedMessageBytes;
              signed = true;
              signStatus = 'SUCCESS';
            } else {
              loggingService.showError("Result of Message Signing was Null or Empty");
            }
          } catch (e) {
            loggingService.showError("SCMS signing failed: $e");
          } finally {
            signStopwatch.stop();
            addToSignatureTimingLog(
              SignatureTimingOperation.sign,
              messageType,
              signStatus,
              sendTime,
              signStopwatch.elapsedMicroseconds,
              sdkDurationUs,
              inputByteLength,
            );
          }
        } else {
          try {
            List<int>? signedMessageBytes = await scms.sign(psid, messageBytes);
            if (signedMessageBytes != null && signedMessageBytes.isNotEmpty) {
              messageBytes = signedMessageBytes;
              signed = true;
            } else {
              loggingService.showError("Result of Message Signing was Null or Empty");
            }
          } catch (e) {
            loggingService.showError("SCMS signing failed: $e");
          }
        }
      }

      mqttAgents.sendMessage(messageBytes, messageType, sendTime, pubDataQueue, signed, currentPosition!.gpsType, currentPosition!.gpsStatus);
      int connectionCount = mqttAgents.getConnectionCount();
      if( connectionCount == mqttAgents.agents.length){
        updateConnectedStatus(ConnectedStatus.CONNECTED);
      }else if(connectionCount > 0){
        updateConnectedStatus(ConnectedStatus.PARTIAL);
      }else{
        updateConnectedStatus(ConnectedStatus.DISCONNECTED);
      }
    }
  }

  bool sendTumMessage(TollAdvertisementMessage tam) {
    if (currentPosition == null) {
      loggingService.addToAppLog("Cannot Send TUM. Location is Null");
      updateConnectedStatus(ConnectedStatus.PARTIAL);
      return false;
    }

    DateTime msgTime = getMessageSendTime();
    DateTime sendTime = timingService.getTime();
    MsgType messageType = MsgType.TUM;

    TollUsageMessageResult tumResult = tumBuilder.generateTumFromTam(tam, vehicleId, msgTime);
    if (!tumResult.isSuccess) {
      loggingService.showError(tumResult.errorMessage!);
      return false;
    }

    TollUsageMessage tum = tumResult.tollUsageMessage!;

    String tumHex = tumBuilder.convertTumToHex(tum);
    if(tumHex == ""){
      loggingService.showError("Failed to convert TUM to Hex");
      return false;
    }
    loggingService.addToAppLog("Generated TUM Hex $tumHex");
    if (tumHex != "") {
      List<int> tumBytes = ASNService.hexToBytes(tumHex);
      int numOfRetries = tam.tollAdvInfo!.ackPolicy.numOfRetries.numOfRetriesInteger;
      int timeout = tam.tollAdvInfo!.ackPolicy.timeout.timeoutInteger;
      mqttAgents.sendMessage(tumBytes, messageType, sendTime, pubDataQueue, false, currentPosition!.gpsType, currentPosition!.gpsStatus);
      VehicleNotificationManager.sendPaymentMessage("Sending Toll Message");
      if (!settingsController.disableTUMRetry.value) {
        Timer sendingTumTimer = Timer.periodic(Duration(milliseconds: timeout), (timer) {
          if (numOfRetries > 0) {
            numOfRetries--;
            tum.incrementTumSequenceNumber();
            String tumHex = tumBuilder.convertTumToHex(tum);
            List<int> tumBytes = ASNService.hexToBytes(tumHex);
            mqttAgents.sendMessage(tumBytes, messageType, sendTime, pubDataQueue, false, currentPosition!.gpsType, currentPosition!.gpsStatus);
            VehicleNotificationManager.sendPaymentMessage("Resending Toll Message");
          } else {
            tumManager.cancelTimer(tum.tempID);
          }
        });
        tumManager.addTimer(tum.tempID, sendingTumTimer);
      }
      return true;
    }
    return false;
  }

  void stopSendingBSM() {
    sendMessageTimer?.cancel();
  }

  DateTime prevNtp = DateTime.now();
  DateTime prevKronos = DateTime.now();
  DateTime prevLocal = DateTime.now();
  DateTime prevSystemTime = DateTime.now();

  Future<void> updatePosition(AugmentedPosition position) async {
    currentPosition = position;
    mqttAgents.setPosition(currentPosition);
    invalidateMarkerLayer();
    invalidatePolylineLayer();

    DateTime now = DateTime.now();

    DateTime ntp = timingService.getNtpTime();
    DateTime kronos = timingService.getTime();

    prevNtp = ntp;
    prevKronos = kronos;
    prevLocal = now;

    if (settingsController.tollingEnabled.value) {
      checkAndSendTum();
    }

    if (tamManager.inTamZone) {
      tumBuilder.addLocation(position, kronos);
    }

    updateTimeToChange();

    if (followUser) {
      _mapController.moveAndRotate(getUserLocation(), _mapController.camera.zoom, _mapController.camera.rotation);
    }


    if(!configController.isVehicleConfig.value && configController.selectedPedestrian != PersonalDeviceUserType.APEDALCYCLIST) {
      return; // Skip all of the TIM logic if we are a not a vehicle or a cyclist.
    }

    List<TravelerDataFrame> newActiveTims = [];
    List<ReceivedMsg> newReceivedMessages = messageManager.getNewReceivedMessages(
        LatLng(currentPosition!.latitude, currentPosition!.longitude), currentPosition!.heading);

    List<ItisSequence> receivedMessageItisSequence = messageManager.convertToItisSequence(newReceivedMessages);

    secureStorage.getNotificationsEnabled().then((enabled) {
      if (enabled) {
        timManager.getItisRepresentationForDataFrames(newActiveTims).then((sequences) async {
          for (ItisSequence sequence in sequences) {
            await VehicleNotificationManager.notifyVehicleFromItisSequence(sequence);
          }
        });

        for (ItisSequence sequence in receivedMessageItisSequence) {
          VehicleNotificationManager.notifyVehicleFromItisSequence(sequence);
        }
      }
    });

    secureStorage.getReadMessages().then((enabled) {
      if (enabled) {
        timManager.getItisRepresentationForDataFrames(newActiveTims).then((sequences) async {
          for (ItisSequence sequence in sequences) {
            String message = ItisConverter.getItisListAsString(sequence.associatedCodes);
            await flutterTts.speak(message);
          }

          for (ItisSequence sequence in receivedMessageItisSequence) {
            await flutterTts.speak(sequence.description);
          }
        });
      }
    });

    List<TravelerDataFrame> frames = [];

    // if speed is less than 1 meter / second (~2.2 mph)
    if (position.speed < 1) {
      newActiveTims = timManager.getNewActiveTims(
          position.longitude, position.latitude, position.heading, true, settingsController.demoMode.value || debugMode);

      frames = timManager.getTimsToShow(
          position.longitude, position.latitude, position.heading, true, settingsController.demoMode.value || debugMode);
    } else {
      newActiveTims = timManager.getNewActiveTims(
          position.longitude, position.latitude, position.heading, false, settingsController.demoMode.value || debugMode);

      frames = timManager.getTimsToShow(
          position.longitude, position.latitude, position.heading, false, settingsController.demoMode.value || debugMode);
    }

    List<ItisSequence> sequences = await timManager.getItisRepresentationForDataFrames(frames);
    List<ItisSequence> msgs = messageManager.convertToItisSequence(
        messageManager.getActiveMessages(LatLng(position.latitude, position.longitude), position.heading));

    List<String> hex = timManager.getUniqueAsnFromDataFrames(frames);
    for (String str in hex) {
      addToTimLog("ALERT", str);
    }

    sequences.addAll(msgs);

    Map<ImageProvider, ItisSequence> uniqueSequences = <ImageProvider, ItisSequence>{};

    // Tims with Identical Images are considerd the same. All images are pulled from image map so object comparison is sufficient.
    for(ItisSequence sequence in sequences){
      if(!uniqueSequences.containsKey(sequence.image)){
        uniqueSequences[sequence.image] = sequence;
      }
    }

    if (mounted) {
      setState(() {
        showTims = uniqueSequences.values.toList();
      });
    }
  }

  void onMqttDisconnect() {
    loggingService.showError("Lost Connection to All MQTT Brokers");
    updateConnectedStatus(ConnectedStatus.DISCONNECTED);
    stopSendingBSM();
    mqttAgents.clearAgents();
    if (Platform.isAndroid || Platform.isIOS) {
      WakelockPlus.disable();
    }
    uploadTimer?.cancel();
  }

  bool isConnected() {
    return mqttAgents.getConnectionCount() > 0;
  }

  LatLng getUserLocation() {
    if (currentPosition != null) {
      return LatLng(currentPosition!.latitude, currentPosition!.longitude);
    } else {
      return LatLng(paramController.registrationLatitude.value, paramController.registrationLongitude.value);
    }
  }

  void updateConnectedStatus(ConnectedStatus status) {
    if (mounted) {
      setState(() {
        if (status == ConnectedStatus.UNKNOWN) {
          connectedButtonColor = Colors.grey;
        } else if (status == ConnectedStatus.CONNECTED) {
          connectedButtonColor = Colors.green;
        } else if (status == ConnectedStatus.DISCONNECTED) {
          connectedButtonColor = Colors.red;
        } else if (status == ConnectedStatus.PARTIAL) {
          connectedButtonColor = Colors.orange;
        }
      });
    }
  }

  void updateTimeToChange() {
    DateTime now = timingService.getTime();
    LightChangeTime? next;
    Position? pos = currentPosition;
    if (pos != null) {
      List<GeoMap> geoMaps = mapManager.getActiveMaps(pos.longitude, pos.latitude);

      for (GeoMap map in geoMaps) {
        List<int> activeLaneIds = mapManager.getActiveLaneIds(map, pos.longitude, pos.latitude);

        List<int> signalGroups = [];
        for (int activeLane in activeLaneIds) {
          if (map.laneSignalGroups.containsKey(activeLane)) {
            signalGroups.addAll(map.laneSignalGroups[activeLane]!);
          }
        }

        for (int signalGroup in signalGroups) {
          LightChangeTime? timing =
              spatManager.getNextLaneTimeChange(map.intersectionGeometry.id.id.intersectionID, signalGroup, now);
          if (timing != null) {
            if (next == null || timing.minEndTime.isBefore(next.minEndTime)) {
              next = timing;
            }
          }
        }
      }

      if (next != null) {
        String text = "";
        if (next.likelyTime != null) {
          int nextExpectedChange = (next.likelyTime!.millisecondsSinceEpoch - now.millisecondsSinceEpoch) ~/ 1000;
          text = "$nextExpectedChange S";
          if (nextExpectedChange > 60) {
            text = "Change in:\n > 1\n Minute";
          } else if (nextExpectedChange < 0) {
            text = "Changing Now";
          }
        } else if (next.maxEndTime != null) {
          int expectedMaxTime = (next.maxEndTime!.millisecondsSinceEpoch - now.millisecondsSinceEpoch) ~/ 1000;
          int expectedMinTime = (next.minEndTime.millisecondsSinceEpoch - now.millisecondsSinceEpoch) ~/ 1000;

          text = "Change in:\n $expectedMinTime - $expectedMaxTime\n Seconds";
          if (expectedMinTime > 60) {
            text = "Change in:\n > 1\n Minute";
          } else if (expectedMinTime < 0) {
            text = "Changing Now";
          }else if (expectedMaxTime == expectedMinTime) {
            text = "Change in:\n $expectedMinTime\n Seconds";
          }
        } else {
          int expectedMinTime = (next.minEndTime.millisecondsSinceEpoch - now.millisecondsSinceEpoch) ~/ 1000;
          text = "> $expectedMinTime Seconds";
          if (expectedMinTime > 60) {
            text = "Change in:\n > 1\n Minute";
          } else if (expectedMinTime < 0) {
            text = "Changing Now";
          }
        }

        if (mounted) {
          setState(() {
            currentLightState = lightStateMap[next!.currentPhaseState]!;
            nextLightText = text;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            currentLightState = lightStateMap[MovementPhaseState.UNAVAILABLE]!;
            nextLightText = "";
          });
        }
      }
    }
  }

  List<Marker> getMarkerList() {

    List<Marker> markerList = [];

    Position? pos = currentPosition;

    DateTime compTime = timingService.getTime();
    DateTime endTime = compTime.add(const Duration(seconds: 3));
    DateTime startTime = compTime.subtract(const Duration(seconds: 3));

    List<String> removeKeys = [];
    for (String key in messageManager.receivedMsgs.keys) {
      ReceivedMsg msg = messageManager.receivedMsgs[key]!;

      if (msg.dateTime.isAfter(startTime) && msg.dateTime.isBefore(endTime) && !(settingsController.hideRemoteVehicleMessages.value && (msg.id == settingsController.remoteGPSID.value))) {
        if (settingsController.latencyLoggingEnabled) {
          recordAndLogDraw(msg.type.name, msg.getKey(), compTime);
        }


        if (msg is ReceivedBsm) {
          Marker remoteMarker = Marker(
            point: msg.position,
            width: markerSize,
            height: markerSize,
            child: GestureDetector(
              onTap: () => _onMessageMarkerTap(msg),
              child: iconBase(IconManager.getReceivedMessageIcon(msg), Colors.grey[700]!,
                  sirensOn: msg.sirens == SirenInUse.inUse, busWarningOn: msg.lights == LightbarInUse.inUse),
            ),
          );
          markerList.add(remoteMarker);
        } else if (msg is ReceivedPsm || msg is ReceivedSdsm) {
          Marker remoteMarker = Marker(
            point: msg.position,
            width: markerSize,
            height: markerSize,
            child: GestureDetector(
              onTap: () => _onMessageMarkerTap(msg),
              child: iconBase(IconManager.getReceivedMessageIcon(msg), Colors.grey[700]!),
            ),
          );
          markerList.add(remoteMarker);
        } else {
          Marker remoteMarker = Marker(
            point: msg.position,
            width: markerSize,
            height: markerSize,
            child: iconBase(IconManager.getReceivedMessageIcon(msg), Colors.grey[700]!),
          );
          markerList.add(remoteMarker);
        }
      } else {
        removeKeys.add(key);
      }
    }
    
    for (String key in removeKeys) {
      ReceivedMsg msg = messageManager.receivedMsgs.remove(key)!;
      if (messageManager.shown.containsKey(key)) {
        messageManager.shown.remove(key);
      }
      if (settingsController.latencyLoggingEnabled) {
        clearAndLog(msg.type.name, key);
      }
    }

    for (MappableTam mappableTam in tamManager.storedTams.values) {
      if (settingsController.latencyLoggingEnabled) {
        recordAndLogDraw("TAM", "TAM:${mappableTam.tam!.tollAdvInfo!.tollChargerInfo.tollPointId.tollPointID}", compTime);
      }
      for (LatLng coord in mappableTam.markerPoints) {
        markerList.add(Marker(
          width: markerSize * 0.8,
          height: markerSize * 0.8,
          point: coord,
          rotate: true,
          child: GestureDetector(
            onTap: () {
              // Location to add functionality when TAM marker is tapped
            },
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.green,
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.attach_money,
                color: Colors.green,
                size: 32,
              ),
            ),
          ),
        ));
      }
      for (LatLng coord in mappableTam.approachMarkerPoints) {
        markerList.add(Marker(
          width: markerSize * 0.8,
          height: markerSize * 0.8,
          point: coord,
          rotate: false,
          child: Transform.rotate(
              angle: mappableTam.approachMarkerRotation * pi / 180,
              child: const Icon(
                Icons.arrow_back_ios_new,
                color: Colors.white,
                size: 40,
            )
          ),
        ));
      }
    }

    if (pos != null) {
      Marker userMarker = Marker(
        point: getUserLocation(),
        width: markerSize,
        height: markerSize,
        child: iconBase(getSenderIcon(), Theme.of(context).primaryColor,
            sirensOn: configController.isIceCreamSongOn.value || configController.isSirenOn.value,
            busWarningOn: configController.isBusWarningOn.value),
      );
      markerList.add(userMarker);
      if (_mapController.camera.zoom > 17.5) {
        // Get Maps that the user is near or in
        List<GeoMap> geoMaps = mapManager.getActiveMaps(pos.longitude, pos.latitude);

        for (GeoMap map in geoMaps) {
          if (settingsController.latencyLoggingEnabled) {
            recordAndLogDraw("MAP", "MAP:${map.intersectionGeometry.id.id.intersectionID}", compTime);
          }
          // Get SPaT messages associated with the relavent MAP messages
          List<IntersectionState> states =
              spatManager.getActiveSpats(map.intersectionGeometry.id.id.intersectionID, timingService.getTime());

          for (IntersectionState state in states) {
            if (settingsController.latencyLoggingEnabled) {
              recordAndLogDraw("SPAT", "SPAT:${state.id.id.intersectionID}", compTime);
            }
            // This code indexes light colors by signal group to allow easy lookup down the line
            Map<int, MovementEvent> stateMap = {};
            for (MovementState movement in state.states.movementList) {
              if (movement.state_time_speed.movementEventList.isNotEmpty) {
                stateMap[movement.signalGroup.signalGroupID] = movement.state_time_speed.movementEventList.first;
              }
            }

            for (RenderLightLocation lightLocation in map.lightLocations.values) {
              MovementPhaseState dominantState = MovementPhaseState.UNAVAILABLE;
              for (int signalGroup in lightLocation.signalGroups) {
                if (stateMap.containsKey(signalGroup)) {
                  dominantState = getDominantMovementPhaseState(stateMap[signalGroup]!.eventState, dominantState);
                }
              }
              markerList.add(Marker(
                width: markerSize * 0.8 * 0.5,
                height: markerSize * 0.8,
                point: lightLocation.coordinate,
                child: lightStateMap[dominantState] ??
                    const Icon(
                      Icons.traffic,
                      color: Colors.grey,
                    ),
              ));
            }
          }
        }
      }
    }

    return markerList;
  }

  void _onMessageMarkerTap(ReceivedMsg msg) {
    if (settingsController.gpsType.value != GPSType.remote) {
      return;
    }

    showDialog(
      context: context,
      builder: (BuildContext context) {
        String messageType = msg.type.name;
        String deviceId = msg.id;

        return AlertDialog(
          title: const Text('Follow Device?'),
          content: Text('Start following this $messageType device?\n\nDevice ID: $deviceId'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                settingsController.remoteGPSID.value = deviceId;
                await settingsController.secureStorage.setRemoteGPSID(deviceId);
                Navigator.of(context).pop();
                loggingService.addToAppLog(
                    'Now following remote device ID: $deviceId (from $messageType)');
              },
              child: const Text('Follow'),
            ),
          ],
        );
      },
    );
  }

  IconData getSenderIcon() {
    if (configController.isVehicleConfig()) {
      return IconManager.getIconForBSM(configController.selectedVehicle.value.classification);
    } else {
      return IconManager.getIconForPSM(
          configController.selectedPedestrian, configController.selectedPublicSafetyWorker);
    }
  }

  Widget iconBase(IconData icon, Color color, {bool sirensOn = false, bool busWarningOn = false}) {
    sendMessageTimer;
    return sirensOn
        ? Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              //color: Colors.red,
              gradient: RadialGradient(
                colors: [Colors.white.withOpacity(0.8), Colors.red, Colors.transparent],
                stops: [0.4, 0.6, 1.0], // Adjust the gradient spread
              ),
            ),
            child: Icon(
              icon,
              size: markerSize * 0.4,
              color: color,
            ),
          )
        : busWarningOn
            ? Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  //color: Colors.red,
                  gradient: RadialGradient(
                    colors: [Colors.white.withOpacity(0.8), Colors.orange, Colors.transparent],
                    stops: [0.4, 0.6, 1.0], // Adjust the gradient spread
                  ),
                ),
                child: Icon(
                  icon,
                  size: markerSize * 0.4,
                  color: color,
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(12.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.8),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: color,
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    icon,
                    size: markerSize * 0.4,
                    color: color,
                  ),
                ),
              );
  }

  MovementPhaseState getDominantMovementPhaseState(MovementPhaseState a, MovementPhaseState b) {
    final priorityOrder = [
      MovementPhaseState.PROTECTED_MOVEMENT_ALLOWED,
      MovementPhaseState.PROTECTED_CLEARANCE,
      MovementPhaseState.PERMISSIVE_MOVEMENT_ALLOWED,
      MovementPhaseState.PERMISSIVE_CLEARANCE,
      MovementPhaseState.STOP_AND_REMAIN,
      MovementPhaseState.STOP_THEN_PROCEED,
      MovementPhaseState.PRE_MOVEMENT,
      MovementPhaseState.CAUTION_CONFLICTING_TRAFFIC,
      MovementPhaseState.DARK,
      MovementPhaseState.UNAVAILABLE,
    ];

    if (priorityOrder.indexOf(a) < priorityOrder.indexOf(b)) {
      return a;
    } else {
      return b;
    }
  }

  List<Polyline<PolyLineHitValue>> getPolylines() {
    DateTime start = timingService.getTime();
    List<Polyline<PolyLineHitValue>> polylines = [];
    StrokePattern dashedPattern = StrokePattern.dashed(segments: [5, 8]);

    Position? pos = currentPosition;

    if (pos != null) {
      // Get Maps that the user is near or in
      List<GeoMap> geoMaps = mapManager.getActiveMaps(pos.longitude, pos.latitude);
      for (GeoMap map in geoMaps) {
        if (settingsController.latencyLoggingEnabled) {
          recordAndLogDraw("MAP", "MAP:${map.intersectionGeometry.id.id.intersectionID}", start);
        }
        List<IntersectionState> states =
            spatManager.getActiveSpats(map.intersectionGeometry.id.id.intersectionID, timingService.getTime());
        for (IntersectionState state in states) {
          if (settingsController.latencyLoggingEnabled) {
            recordAndLogDraw("SPAT", "SPAT:${state.id.id.intersectionID}", start);
          }
          // This code indexes light colors by signal group to allow easy lookup down the line
          Map<int, MovementEvent> stateMap = {};
          for (MovementState movement in state.states.movementList) {
            if (movement.state_time_speed.movementEventList.isNotEmpty) {
              stateMap[movement.signalGroup.signalGroupID] = movement.state_time_speed.movementEventList.first;
            }
          }

          // Iterate over the pre-calculated lines and assign each connection a color
          for (RenderLaneConnection connection in map.laneConnections) {
            Color connectionColor = Colors.grey;
            StrokePattern pattern = dashedPattern;
            if (stateMap.containsKey(connection.signalGroup)) {
              MovementPhaseState lightState = stateMap[connection.signalGroup]!.eventState;

              if (lightState == MovementPhaseState.DARK) {
                connectionColor = Colors.grey.shade900;
                pattern = dashedPattern;
              } else if (lightState == MovementPhaseState.STOP_THEN_PROCEED) {
                connectionColor = Colors.red;
                pattern = dashedPattern;
              } else if (lightState == MovementPhaseState.STOP_AND_REMAIN) {
                connectionColor = Colors.red;
                pattern = const StrokePattern.solid();
              } else if (lightState == MovementPhaseState.PRE_MOVEMENT) {
                connectionColor = Colors.orange;
                pattern = dashedPattern;
              } else if (lightState == MovementPhaseState.PERMISSIVE_MOVEMENT_ALLOWED) {
                connectionColor = Colors.green;
                pattern = dashedPattern;
              } else if (lightState == MovementPhaseState.PROTECTED_MOVEMENT_ALLOWED) {
                connectionColor = Colors.green;
                pattern = const StrokePattern.solid();
              } else if (lightState == MovementPhaseState.PROTECTED_CLEARANCE) {
                connectionColor = Colors.yellow;
                pattern = const StrokePattern.solid();
              } else if (lightState == MovementPhaseState.CAUTION_CONFLICTING_TRAFFIC) {
                connectionColor = Colors.orange;
                pattern = const StrokePattern.solid();
              } else if (lightState == MovementPhaseState.PERMISSIVE_CLEARANCE) {
                connectionColor = Colors.yellow;
                pattern = dashedPattern;
              }
            }

            Polyline<PolyLineHitValue> hitPoly = Polyline(
                points: connection.coordinates,
                color: connectionColor,
                strokeWidth: 3,
                hitValue: (name: "Connection ${polylines.length}"),
                pattern: pattern);

            polylines.add(hitPoly);
          }
        }


        for (GenericLane lane in map.intersectionGeometry.laneSet.laneList) {

          List<LatLng> laneCoordinates = geometryService.getLatLngCoordinatesFromNodeSetXY(
              lane.nodeList.nodeListXY as NodeSetXY, map.intersectionGeometry.refPoint);

          // Adds Ingress and Egress Map Lanes
          Color laneColor = Colors.blue.shade900;
          if(lane.laneAttributes.laneType is LaneAttributesCrosswalk){
            laneColor = Colors.purple.shade900;
          } else if (lane.ingressApproach != null) {
            laneColor = Colors.pink.shade300;
          }

          Polyline<PolyLineHitValue> hitPoly = Polyline(
            points: laneCoordinates,
            borderColor: laneColor,
            color: laneColor,
            borderStrokeWidth: 1,
            strokeWidth: 1,
            hitValue: (name: "Lane: ${lane.laneID}"),
          );
          polylines.add(hitPoly);
        }
      }

      for (MappableTam mappableTam in tamManager.storedTams.values) {
        if (settingsController.latencyLoggingEnabled) {
          recordAndLogDraw("TAM", "TAM:${mappableTam.tam!.tollAdvInfo!.tollChargerInfo.tollPointId.tollPointID}", start);
        }
        for (List<LatLng> lanePoints in mappableTam.tollZonePolylinePoints) {
          Polyline<PolyLineHitValue> hitPoly = Polyline(
            points: lanePoints,
            color: Colors.white,
            strokeWidth: 2,
            pattern: StrokePattern.dashed(segments: [10, 10]),
            hitValue: (name: "TAM Toll Zone"),
          );
          polylines.add(hitPoly);
        }
        for (List<LatLng> lanePoints in mappableTam.approachPolylinePoints) {
          Polyline<PolyLineHitValue> hitPoly = Polyline(
            points: lanePoints,
            borderColor: Colors.green,
            color: Colors.green,
            borderStrokeWidth: 5,
            strokeWidth: 5,
            strokeCap: StrokeCap.square,
            hitValue: (name: "TAM Approach Zone"),
          );
          polylines.add(hitPoly);
        }
      }
    }
    return polylines;
  }

  List<Polygon<HitValue>> getPolygons() {
    DateTime drawTime = timingService.getTime();
    List<Polygon<HitValue>> polygons = [];

    List<DataFrameGeometry> dataFrames = timManager.getActiveTimGeometry(false);
    for (DataFrameGeometry frame in dataFrames) {
      TravelerDataFrame tdFrame = frame.frame;
      if (settingsController.latencyLoggingEnabled) {
        recordAndLogDraw("TIM", tdFrame, drawTime);
      }

      for (GeometryDirection geoDir in frame.geometry) {
        List<LatLng> polyPoints = geometryService.convertGeometryToLatLngList(geoDir.geometry);

        Polygon<HitValue> hitPoly = Polygon(
          points: polyPoints,
          borderColor: Colors.orangeAccent,
          color: const Color.fromARGB(128, 252, 173, 89),
          borderStrokeWidth: 1,
          hitValue: (frame: tdFrame,),
        );

        polygons.add(hitPoly);
      }
    }

    for (MappableTam mappableTam in tamManager.storedTams.values) {
      if (settingsController.latencyLoggingEnabled) {
        recordAndLogDraw("TAM", "TAM:${mappableTam.tam!.tollAdvInfo!.tollChargerInfo.tollPointId.tollPointID}", drawTime);
      }
      if (mappableTam.entireTollZoneBorder.isEmpty) {
        continue;
      }
      Polygon<HitValue> hitPoly = Polygon(
        points: mappableTam.entireTollZoneBorder,
        borderColor: Colors.white,
        borderStrokeWidth: 5,
        hitValue: null,
      );
      polygons.add(hitPoly);
    }

    return polygons;
  }

  addToTimLog(String action, String asn1) {
    if (currentPosition != null) {
      timDataQueue.addItem(
          "$action, ${timingService.getTime().millisecondsSinceEpoch}, ${currentPosition!.longitude}, ${currentPosition!.latitude}, ${currentPosition!.heading}, $asn1\n");
    } else {
      timDataQueue.addItem("$action, ${timingService.getTime().millisecondsSinceEpoch}, 0, 0, 0, $asn1\n");
    }
  }

  

  Future<bool> rotateAndUploadMessageLogs() async {
    loggingService.addToAppLog(
        "Rotating Log File. Current Time ${timingService.getTime()}");

    String recDataPath = recDataQueue.filePath;
    String pubDataPath = pubDataQueue.filePath;
    String timDataPath = timDataQueue.filePath;
    String? latencyDataPath = latencyDataQueue?.filePath;
    String? signatureTimingDataPath = signatureTimingDataQueue?.filePath;

    // Assigns new Data Queue objects for each log. Rotate before upload to ensure no data is lost
    createMessageDataQueues();

    loggingService.addToAppLog(
        "Log Rotation Complete. Current Time ${timingService.getTime()}");

    
    final results = await Future.wait<bool>([
      awsService.uploadFile(recDataPath, "subscribe/${settingsController.deviceID.value}"),
      awsService.uploadFile(pubDataPath, "publish/${settingsController.deviceID.value}"),
      awsService.uploadFile(timDataPath, "tim/${settingsController.deviceID.value}"),
      if (latencyDataPath != null)
        awsService.uploadFile(latencyDataPath, "latency/${settingsController.deviceID.value}"),
      if (signatureTimingDataPath != null)
        awsService.uploadFile(
            signatureTimingDataPath, "signature_timing/${settingsController.deviceID.value}"),
    ]);
    return results.every((success) => success);
    
  }

  String enumToString(Object o) => o.toString().split('.').last;

  double getHeightBottomDisplay(double screenHeight) {
    if (Platform.isAndroid || Platform.isIOS) {
      return screenHeight * 0.18;
    } else {
      switch (settingsController.iconSize.value) {
        case IconSize.small:
          return screenHeight * 0.12;
        case IconSize.medium:
          return screenHeight * 0.18;
        case IconSize.large:
          return screenHeight * 0.25;
        case IconSize.extraLarge:
          return screenHeight * 0.30;
      }
    }
  }

  double getMarkerSize() {
    if (Platform.isAndroid || Platform.isIOS) {
      return 60;
    } else {
      switch (settingsController.iconSize.value) {
        case IconSize.small:
          return 60;
        case IconSize.medium:
          return 80;
        case IconSize.large:
          return 100;
        case IconSize.extraLarge:
          return 130;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    double displayWidth = screenWidth(context);
    double displayHeight = screenHeight(context);
    heightBottomDisplay = getHeightBottomDisplay(displayHeight);
    markerSize = getMarkerSize();

    const String appTitle = "MAP";
    return Obx(() => Align(
        alignment: settingsController.screenLocation.value,
        child: SizedBox(
          width: displayWidth,
          height: displayHeight,
          child: Scaffold(
              appBar: AppBar(
                leading: IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () {
                      sendMessageTimer?.cancel();
                      uploadTimer?.cancel();
                      mqttAgents.disconnectAll();
                      Get.back();
                    }),
                title: const Text(appTitle),
                actions: <Widget>[
                  navigationMenu(context),
                ],
              ),
              body: showVehicleStats
                  ? Center(
                      child: Container(
                      width: displayWidth,
                      height: displayHeight,
                      color: Theme.of(context).dialogBackgroundColor,
                  child: Stack(alignment: AlignmentDirectional.topStart, children: [
                            Positioned(
                              top: 50,
                              child: Obx(() => vehicleStatsPage()),
                            ),
                            Align(
                              alignment: Alignment.topRight,
                              child: vehicleStatsBar(),
                            ),
                          ]),
                )
              )
                  : SafeArea(
                child: Stack(alignment: AlignmentDirectional.topStart, children: [
                            Center(child: map(context, _mapController)),
                            Align(
                                alignment: Alignment.topLeft,
                      child: configController.isVehicleConfig.value ? vehicleStatsBar() : Container()),
                            Positioned(
                              top: 60,
                              right: 0,
                              child: showLightText && nextLightText.isNotEmpty
                                  ? Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Container(
                                          width: displayWidth * 0.20,
                                          // height: screenHeight * 0.25,
                                          decoration: BoxDecoration(
                                  border: Border.all(color: Colors.yellow.shade600, width: 2.0), // Box border
                                  borderRadius: BorderRadius.circular(8.0), // Optional: Rounded corners
                                  color: Colors.grey.shade800, // Optional: Background color
                                          ),
                                child: Column(mainAxisSize: MainAxisSize.min, children: [
                                                Text("Current Light State",
                                      textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: (settingsController.iconSize.value == IconSize.extraLarge || settingsController.iconSize.value == IconSize.large) ? 32 : 14)),
                                                SizedBox(
                                      width: displayWidth * 0.15, height: displayHeight * 0.15, child: currentLightState),
                                  Text(nextLightText, textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: (settingsController.iconSize.value == IconSize.extraLarge || settingsController.iconSize.value == IconSize.large) ? 32 : 14)),
                                              ])))
                                  : (!showLightText && nextLightText.isNotEmpty)
                            ? SizedBox(width: (Platform.isAndroid || Platform.isIOS) ? displayWidth * 0.15 : displayWidth * 0.12, height: (Platform.isAndroid || Platform.isIOS) ? displayHeight * 0.15 : displayHeight * 0.4, child: currentLightState)
                                      : Container(),
                            ),
                            Positioned(
                      top: configController.isVehicleConfig.value ? 60 : 0,
                                child: Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        managementButtons(),
                                        verticalSpaceSmall,
                          settingsController.tollingEnabled.value ? fourTireButton() : Container(),
                          settingsController.tollingEnabled.value ? verticalSpaceSmall : Container(),
                                        configController.hasASiren()
                                            ? sirenButton()
                              : (configController.isVehicleConfig.value &&
                                      configController.selectedVehicle.value.classification == VehicleType.BUS)
                                                ? busWarningButton()
                                  : (configController.isVehicleConfig.value &&
                                          configController.selectedVehicle.value.classification ==
                                              VehicleType.ICE_CREAM_TRUCK)
                                                    ? iceCreamSongButton()
                                                    : Container(width: 60),
                                      ]),
                                )),
                            Align(
                                alignment: Alignment.bottomLeft,
                                child: SizedBox(
                                  height: heightBottomDisplay + 20,
                                  child: Row(children: [
                                    Expanded(
                            child: timsDisplay(heightBottomDisplay, displayWidth),
                                    ),
                          configController.isVehicleConfig.value ? speedMarker(heightBottomDisplay) : Container(),
                                  ]),
                                )),
                            Align(
                              alignment: Alignment.center,
                              child: showLoadingIcon
                                  ? const SpinKitSpinningLines(
                                      color: Colors.white,
                                      size: 140,
                                      lineWidth: 4,
                                    )
                                  : null,
                            )
                ]
              ),
            )
          ),
        )
    ));
  }

  Widget map(BuildContext context, MapController mapController) {
    return Obx(
      () => SizedBox(
        child: FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: LatLng(paramController.registrationLatitude.value,
                  paramController.registrationLongitude.value), //LatLng(, paramController.fakeLongitude.value),
              initialZoom: zoomLevel,
              onMapReady: () {
                // controller.mapController = mapController;
              },
              onPositionChanged: (position, hasGesture) {
                invalidateMarkerLayer();
                if (hasGesture && mounted) {
                  setState(() {
                    followUser = false;
                  });
                }
              },
              onTap: (tapPosition, point) {
                // Reset the polygons when clicking anywhere on the map

                if (mounted) {
                  setState(() {
                    _hoverGons = null;
                    _prevHitValues = null;
                  });
                }
              },
            ),
            children: [
              Text("${paramController.registrationLatitude.value}"),
              TileLayer(
                urlTemplate: 'https://api.mapbox.com/v4/{id}/{z}/{x}/{y}.png?access_token={accessToken}',
                additionalOptions: {
                  'accessToken': dotenv.env['MAPBOX_ACCESS_TOKEN']!,
                  'id': 'mapbox.satellite',
                },
              ),
              MouseRegion(
                hitTestBehavior: HitTestBehavior.deferToChild,
                cursor: SystemMouseCursors.click,
                onHover: (_) {
                  final hitValues = _hitNotifier.value?.hitValues.toList();
                  if (hitValues == null) {
                    return;
                  }

                  if (listEquals(hitValues, _prevHitValues)) return;
                  _prevHitValues = hitValues;

                  var polygons = Map.fromEntries(drawnPolygons.map((e) => MapEntry(e.hitValue, e)));

                  final hoverLines = hitValues.map((v) {
                    final original = polygons[v]!;

                    return Polygon<HitValue>(
                      points: original.points,
                      holePointsList: original.holePointsList,
                      color: Colors.transparent,
                      borderStrokeWidth: 15,
                      borderColor: Colors.green,
                      disableHolesBorder: original.disableHolesBorder,
                    );
                  }).toList();
                  if (mounted) {
                    setState(() => _hoverGons = hoverLines);
                  }
                },
                onExit: (_) {
                  if (mounted) {
                    setState(() {
                      _hoverGons = null;
                      _prevHitValues = null;
                    });
                  }
                },
                child: GestureDetector(
                  child: Stack(children: [
                    PolylineLayer<PolyLineHitValue>(
                      hitNotifier: _polyLineHitNotifier,
                      polylines: [...drawnPolylines],
                      simplificationTolerance: 0,
                    ),
                    PolygonLayer<HitValue>(
                      hitNotifier: _hitNotifier,
                      simplificationTolerance: 0,
                      polygons: [...drawnPolygons, ...?_hoverGons],
                    ),
                    MarkerLayer(
                      markers: drawnMarkers,
                      rotate: true,
                    ),
                  ]),
                ),
              )
            ]),
      ),
    );
  }

  Widget vehicleStatsBar() {
    return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [mediumGrey, lightGrey, Colors.white],
            stops: const [0, 0.2, 1],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.8),
              spreadRadius: 1,
              blurRadius: 5,
              offset: const Offset(-1, 3),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(children: [
            SizedBox(
              width: screenWidth(Get.context!) * 0.6,
              child: const AutoSizeTextWidget(
                text: "Vehicle Stats", style: TextStyle(color: Colors.black, fontSize: 20), maxLines: 1
              ),
            ),
            const Spacer(),
            IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: Icon(showVehicleStats ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, color: Colors.black),
                onPressed: () {
                  showVehicleStats = !showVehicleStats;
                })
          ]),
        ));
  }

  Widget managementButtons() {
    return Row(
      children: [
        Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(35.0),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.8),
                  spreadRadius: 1,
                  blurRadius: 5,
                  offset: const Offset(-1, 3),
                ),
              ],
            ),
            child: Column(children: [
              verticalSpaceSmall,
              ElevatedButton(
                onPressed: () {
                  updateConnectedStatus(ConnectedStatus.DISCONNECTED);
                  stopSendingBSM();
                  connectMqttAgents();
                  startSendingBSM();
                },
                style: ElevatedButton.styleFrom(
                  shape: const CircleBorder(),
                  padding: const EdgeInsets.all(10),
                  backgroundColor: connectedButtonColor,
                  foregroundColor: Colors.black,
                  shadowColor: Colors.black,
                  elevation: 4,
                ),
                child: const Icon(Icons.connect_without_contact_rounded, color: Colors.white),
              ),
              ElevatedButton(
                onPressed: () {
                  followUser = true;
                  _mapController.moveAndRotate(
                      getUserLocation(), _mapController.camera.zoom, _mapController.camera.rotation);
                },
                style: ElevatedButton.styleFrom(
                  shape: const CircleBorder(),
                  padding: const EdgeInsets.all(10),
                  backgroundColor: followUser ? Colors.green : Colors.blue,
                  foregroundColor: Colors.black,
                  shadowColor: Colors.black,
                  elevation: 4,
                ),
                child: const Icon(Icons.directions_car, color: Colors.white),
              ),
              ElevatedButton(
                onPressed: () async {
                  loggingService.addToAppLog("Upload Log Files");
                  final messageUploadSuccess =
                      await rotateAndUploadMessageLogs();
                  final appUploadSuccess =
                      await loggingService.rotateAndUploadAppLog(settingsController.deviceID.value);
                  final uploadSuccess =
                      messageUploadSuccess && appUploadSuccess;

                  if (!mounted) {
                    return;
                  }

                  toastification.show(
                    context: context,
                    type: uploadSuccess
                        ? ToastificationType.success
                        : ToastificationType.error,
                    style: ToastificationStyle.flatColored,
                    title: Text(uploadSuccess
                        ? "Log upload succeeded"
                        : "Log upload failed"),
                    alignment: Alignment.topCenter,
                    autoCloseDuration: const Duration(seconds: 5),
                    showProgressBar: false,
                    dragToClose: true,
                  );
                },
                style: ElevatedButton.styleFrom(
                  shape: const CircleBorder(),
                  padding: const EdgeInsets.all(10),
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.black,
                  shadowColor: Colors.black,
                  elevation: 4,
                ),
                child: const Icon(Icons.upload, color: Colors.white),
              ),
              verticalSpaceSmall,
            ])
        ),
        horizontalSpaceSmall,
        !(Platform.isAndroid || Platform.isIOS) ? Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: primaryColor,
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.8),
                          spreadRadius: 1,
                          blurRadius: 5,
                          offset: const Offset(-1, 3),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: () {
                        zoomLevel += 1;
                        _mapController.move(getUserLocation(), zoomLevel);
                      },
                    ),
                  ),
                  verticalSpaceSmall,
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: primaryColor,
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.8),
                          spreadRadius: 1,
                          blurRadius: 5,
                          offset: const Offset(-1, 3),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.remove),
                      onPressed: () {
                        zoomLevel -= 1;
                        _mapController.move(getUserLocation(), zoomLevel);
                      },
                    ),
                  )
                ],
        ) : Container(),
      ],
    );
  }

  Widget sirenButton() {
    return Obx(() => GestureDetector(
          onTap: () {
            if (configController.isSirenOn.value) {
              configController.stopSiren();
            } else {
              configController.startSiren();
            }
          },
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: lightGrey,
              shape: BoxShape.circle,
              border: Border.all(
                color: configController.isSirenOn.value ? Colors.red : mediumGrey,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.8),
                  spreadRadius: 1,
                  blurRadius: 5,
                  offset: const Offset(-1, 3),
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset(
                configController.isSirenOn.value
                    ? configController.images[configController.sirenPhotoIndex.value]
                    : "assets/images/Siren/siren_bw.png",
                fit: BoxFit.cover,
              ),
            ),
          ),
        ));
  }

  Widget fourTireButton() {
    return Obx(() => GestureDetector(
          onTap: () {
            configController.isFourTire.value = !configController.isFourTire.value;
            if (configController.isFourTire.value) {
              configController.tempEditSelectedVehicleType(VehicleType.LIGHT_TRUCK);
            } else {
              configController.returnToSelectedVehicleType();
              if (configController.selectedVehicle.value.classification == VehicleType.LIGHT_TRUCK) {
                configController.tempEditSelectedVehicleType(VehicleType.PASSENGER_VEHICLE);
              }
            }
            toastification.show(
              context: context,
              type: ToastificationType.info,
              style: ToastificationStyle.flatColored,
              title: Text("Switched to ${VehicleType.vehicleTypeToString(configController.selectedVehicle.value.classification)}"),
              alignment: Alignment.topCenter,
              autoCloseDuration: const Duration(seconds: 5),
              showProgressBar: false,
              dragToClose: true,
              icon: Icon(IconManager.getIconForBSM(configController.selectedVehicle.value.classification)),
              primaryColor: Theme.of(context).primaryColor,
            );
          },
          child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: lightGrey,
                shape: BoxShape.circle,
                border: Border.all(
                color: configController.isFourTire.value ? Colors.blue : Colors.green,
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.8),
                    spreadRadius: 1,
                    blurRadius: 5,
                    offset: const Offset(-1, 3),
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                IconManager.getIconForBSM(configController.selectedVehicle.value.classification),
                color: configController.isFourTire.value ? Colors.blue : Colors.green,
                  size: 30,
                ),
            )
          ),
        ));
  }

  Widget busWarningButton() {
    return Obx(() => GestureDetector(
          onTap: () {
            configController.isBusWarningOn.value = !configController.isBusWarningOn.value;
          },
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: lightGrey,
              shape: BoxShape.circle,
              border: Border.all(
                color: configController.isBusWarningOn.value ? Colors.orange : mediumGrey,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.8),
                  spreadRadius: 1,
                  blurRadius: 5,
                  offset: const Offset(-1, 3), // changes position of shadow
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset(
                configController.isBusWarningOn.value
                    ? "assets/images/Bus/bus_warning.png"
                    : "assets/images/Bus/bus_warning_bw.png",
                fit: BoxFit.cover,
              ),
            ),
          ),
        ));
  }

  Widget iceCreamSongButton() {
    return Obx(() => GestureDetector(
          onTap: () async {
            configController.isIceCreamSongOn.value = !configController.isIceCreamSongOn.value;
            if (configController.isIceCreamSongOn.value && settingsController.soundEffectsEnabled.value) {
              configController.playIceCreamSong();
            } else if (!configController.isIceCreamSongOn.value && settingsController.soundEffectsEnabled.value) {
              configController.stopIceCreamSong();
            }
          },
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: lightGrey,
              shape: BoxShape.circle,
              border: Border.all(
                color: configController.isIceCreamSongOn.value ? const Color.fromARGB(255, 255, 94, 148) : mediumGrey,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.8),
                  spreadRadius: 1,
                  blurRadius: 5,
                  offset: const Offset(-1, 3), // changes position of shadow
                ),
              ],
            ),
            child: Icon(
              configController.isIceCreamSongOn.value ? Icons.music_note : Icons.music_off,
              color: configController.isIceCreamSongOn.value ? const Color.fromARGB(255, 255, 94, 148) : mediumGrey,
              size: 30,
            ),
          ),
        ));
  }

  Widget speedMarker(double heightBottomDisplay) {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Container(
        width: heightBottomDisplay * (2/3),
        height: heightBottomDisplay,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: lightGrey,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.8),
              spreadRadius: 1,
              blurRadius: 5,
              offset: const Offset(-1, 3), // changes position of shadow
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
              width: (heightBottomDisplay * (2/3) - 16) * 0.8, // Constrain width
              height: heightBottomDisplay * 0.5, // Constrain height
              child: FittedBox(
                fit: BoxFit.contain,
                child: Stack(
                  children: [
                    // Outline layers
                    Text(
                      ((currentPosition?.speed ?? 0) * 2.23694).toStringAsFixed(0),
                      style: TextStyle(
                        fontSize: 52.0,
                        foreground: Paint()
                          ..style = PaintingStyle.stroke
                          ..strokeWidth = 3.0
                          ..color = primaryColor.withOpacity(0.5), // Outline color
                      ),
                    ),
                    // Main text
                    Text(
                      ((currentPosition?.speed ?? 0) * 2.23694).toStringAsFixed(0),
                      style: TextStyle(
                        fontSize: 52.0,
                        color: Colors.black, // Fill color
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: (heightBottomDisplay * (2/3) - 16) * 0.8, // Constrain width
              height: heightBottomDisplay * 0.3, // Constrain height
              child: FittedBox (
                  fit: BoxFit.contain,
                  child: Stack(
                    children: [
                      // Outline layers
                      Text(
                        "MPH",
                        style: TextStyle(
                          fontSize: 32.0,
                          foreground: Paint()
                            ..style = PaintingStyle.stroke
                            ..strokeWidth = 2.0
                        ..color = primaryColor.withOpacity(0.5), // Outline color
                        ),
                      ),
                      // Main text
                      const Text(
                        "MPH",
                        style: TextStyle(
                          fontSize: 32.0,
                          color: Colors.black, // Fill color
                        ),
                      ),
                    ],
                )
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget timsDisplay(double heightBottomDisplay, double screenWidth) {
    List<Widget> timIcons = [];
    final int maxTimsInRow = (screenWidth / (heightBottomDisplay / 2)).floor();
    for (ItisSequence sequence in showTims) {
      timIcons.add(Image(image: sequence.image));
    }
    if (timIcons.length <= maxTimsInRow) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: timIcons.map((icon) {
          // Dynamically calculate the size based on the number of icons
          double timsDisplayWidth = screenWidth - ((heightBottomDisplay * (2 / 3)) + 20);
          double iconSize = (timsDisplayWidth / timIcons.length) > heightBottomDisplay
                  ? heightBottomDisplay
                  : timsDisplayWidth / timIcons.length;
          return SizedBox(
            width: iconSize,
            height: iconSize,
            child: icon,
          );
        }).toList(),
      );
    } else {
      // Create a grid with 2 rows
      return GridView.count(
        shrinkWrap: true,
        crossAxisCount: maxTimsInRow,
        mainAxisSpacing: 8.0,
        crossAxisSpacing: 8.0,
        children: timIcons,
      );
    }
  }

  Widget vehicleStatsPage() {
    return Padding(
        padding: const EdgeInsets.all(12.0),
        child: (obdController.showOBDStats.value) ? obdStatsDisplay() : notConnectedToOBDPage());
  }

  Widget notConnectedToOBDPage() {
    return SizedBox(
      width: screenWidth(context),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          verticalSpaceMedium,
          Obx(() => obdConnecting.value
                ? const Column(children: [
                  Text("Connecting to OBD-II...", style: TextStyle(fontSize: 24)),
                    verticalSpaceLarge,
                    SpinKitSpinningLines(color: Colors.black, size: 90)
                  ])
              : (obdController.isRunningAsRoot && Platform.isLinux) || !Platform.isLinux
                    ? Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Column(
                          children: [
                            const Padding(
                              padding: EdgeInsets.all(8.0),
                              child: AutoSizeTextWidget(
                                text: "OBD-II Connection",
                              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                                maxLines: 1,
                              ),
                            ),
                            verticalSpaceSmall,
                            SizedBox(
                              child: ConstrainedBox(
                              constraints: BoxConstraints(maxHeight: screenHeight(Get.context!) * 0.5),
                                child: const SingleChildScrollView(
                                  child: Text(
                                    "1. Ensure your OBD-II device is powered on and in range.\n"
                                    "2. Pair the OBD-II device with your computer or mobile device via the native Bluetooth menu.\n"
                                    "3. Click the button below to connect.",
                                  ),
                                ),
                              ),
                            ),
                            verticalSpaceSmall,
                            ElevatedButton(
                              onPressed: () async {
                                if (Platform.isLinux) {
                                  await tryToConnectLinux();
                                } else {
                                  await tryToConnect();
                                }
                              },
                              child: const Text("Connect to OBD-II"),
                            ),
                          ],
                        ),
                      )
                    : const Padding(
                        padding: EdgeInsets.all(8.0),
                        child: Column(
                          children: [
                            Text(
                                "OBD-II Connection is only available when running as root. Please re-launch the app with root privileges.",
                              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                          ],
                        )),
          )
        ],
      ),
    );
  }

  Future<void> tryToConnect() async {
    bool successfulConnection = false;
    if (!obdController.bluetoothInitialized.value) {
      await obdController.initialize();
    }
    if (configController.selectedVehicle.value.obdIIBluetoothAddress != null) {
      obdConnecting.value = true;
      await obdController.connectToDevice(configController.selectedVehicle.value.obdIIBluetoothAddress!);

      if (obdController.isConnected.value) {
        successfulConnection = true;
        await obdController.startGettingData();
      }
    }
    if (!successfulConnection) {
      Device? device;

      device = await Get.dialog(bluetoothDialog());
      if (device != null) {
        obdConnecting.value = true;
        await obdController.connectToDevice(device.address);
        if (obdController.isConnected.value) {
          await obdController.startGettingData();
        }
      }
    }
    obdConnecting.value = false;
  }

  Future<void> tryToConnectLinux() async {
    bool successfulConnection = false;
    if (configController.selectedVehicle.value.obdIIBluetoothAddress != null) {
      obdConnecting.value = true;
      obdController.setupRfcomm(configController.selectedVehicle.value.obdIIBluetoothAddress!);
      // Wait for /dev/rfcomm0 to exist, then connect
      int maxWaitMs = 10000; // 10 seconds max
      int waited = 0;
      const int pollInterval = 200;
      while (!File('/dev/rfcomm0').existsSync() && waited < maxWaitMs) {
        await Future.delayed(const Duration(milliseconds: pollInterval));
        waited += pollInterval;
      }
      if (File('/dev/rfcomm0').existsSync()) {
        await obdController.connectToPort();
        // await Future.delayed(Duration(seconds: 2));
        // await obdController.startGettingDataLinux();
        // successfulConnection = true;
        int maxWaitMs = 2000; //2 seconds max
        int waited = 0;
        const int pollInterval = 100;
        while (!(obdController.port.isOpen) && waited < maxWaitMs) {
          await Future.delayed(const Duration(milliseconds: pollInterval));
          waited += pollInterval;
        }
        if (obdController.port.isOpen) {
          await obdController.startGettingDataLinux();
          successfulConnection = true;
        } else {
          loggingService.showError("Timeout waiting for serial port to open");
        }
      } else {
        // Handle timeout or error
        loggingService.showError("Timeout waiting for /dev/rfcomm0 to appear");
      }
    }
    if (!successfulConnection) {
      Device? device;

      device = await Get.dialog(bluetoothDialog());
      if (device != null) {
        obdConnecting.value = true;
        await obdController.setupRfcomm(device.address);
        int maxWaitMs = 10000; // 10 seconds max
        int waited = 0;
        const int pollInterval = 200;
        while (!File('/dev/rfcomm0').existsSync() && waited < maxWaitMs) {
          await Future.delayed(Duration(milliseconds: pollInterval));
          waited += pollInterval;
        }
        if (File('/dev/rfcomm0').existsSync()) {
          await obdController.connectToPort();
          int maxWaitMs = 2000; //2 seconds max
          int waited = 0;
          const int pollInterval = 100;
          while (!(obdController.port.isOpen) && waited < maxWaitMs) {
            await Future.delayed(const Duration(milliseconds: pollInterval));
            waited += pollInterval;
          }
          if (obdController.port.isOpen) {
            await obdController.startGettingDataLinux();
            successfulConnection = true;
          } else {
            loggingService.addToAppLog("Timeout waiting for serial port to open");
          }
        } else {
          loggingService.addToAppLog("Timeout waiting for /dev/rfcomm0 to appear");
        }
      }
      obdConnecting.value = false;
    }
    if (!successfulConnection) {
      toastification.show(
        context: Get.context!,
        title: const Text('Failed to connect to OBD-II device'),
        description: const Text(
          'Please ensure your OBD-II device is powered on, in range, and paired then try again.',
        ),
        type: ToastificationType.error,
        autoCloseDuration: const Duration(seconds: 5),
      );
    }
  }

  Widget obdStatsDisplay() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        verticalSpaceMedium,
        Obx(() => SizedBox(
              width: screenWidth(context) * 0.8,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Text(
                      "${obdController.vehicleInfo.value?['Year'] ?? ''} ${obdController.vehicleInfo.value?['Make'] ?? ''} ${obdController.vehicleInfo.value?['Model'] ?? ''}",
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      obdController.vehicleInfo.value?['Type'] ?? '',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ]),
            )),
        verticalSpaceMedium,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [speedDisplay(), rpmDisplay()],
          ),
        )
      ],
    );
  }

  Widget speedDisplay() {
    return Container(
        width: 175,
        height: 175,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [lightGrey, darkGrey],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.5),
              spreadRadius: 2,
              blurRadius: 7,
              offset: const Offset(0, 3), // changes position of shadow
            ),
          ],
        ),
        child: Center(
          child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [Colors.black, darkGrey, Colors.white],
                  stops: const [0.9, 0.98, 1],
                ),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: const BoxDecoration(
                    color: Colors.black,
                    shape: BoxShape.circle,
                  ),
                  child: Stack(children: [
                    const Align(
                      alignment: Alignment(0, 0.8),
                      child: Text("MPH", style: TextStyle(color: Colors.white, fontSize: 24)),
                    ),
                    Center(
                      child: Obx(() => Text(
                            "${obdController.speed.value.round()}",
                            style: TextStyle(
                              fontSize: 58.0,
                              foreground: Paint()
                                ..style = PaintingStyle.stroke
                                ..strokeWidth = 3.0
                                ..color = primaryColor, // Outline color
                            ),
                          )),
                    ),
                    Center(
                      child: Obx(() => Text(
                            "${obdController.speed.value.round()}",
                            style: const TextStyle(
                              fontSize: 58.0,
                              color: Colors.white, // Fill color
                            ),
                          )),
                    ),
                    speedArc(),
                  ]),
                ),
              )),
        ));
  }

  Widget rpmDisplay() {
    return Container(
        width: 175,
        height: 175,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [lightGrey, darkGrey],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.5),
              spreadRadius: 2,
              blurRadius: 7,
              offset: const Offset(0, 3), // changes position of shadow
            ),
          ],
        ),
        child: Center(
          child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [Colors.black, darkGrey, Colors.white],
                  stops: const [0.9, 0.98, 1],
                ),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: const BoxDecoration(
                    color: Colors.black,
                    shape: BoxShape.circle,
                  ),
                  child: Stack(children: [
                    const Align(
                      alignment: Alignment(0, 0.8),
                      child: Text("RPM", style: TextStyle(color: Colors.white, fontSize: 24)),
                    ),
                    Center(
                      child: Obx(() => Text(
                            "${obdController.rpm.value.round()}",
                            style: TextStyle(
                              fontSize: 40.0,
                              foreground: Paint()
                                ..style = PaintingStyle.stroke
                                ..strokeWidth = 3.0
                                ..color = primaryColor, // Outline color
                            ),
                          )),
                    ),
                    Center(
                      child: Obx(() => Text(
                            "${obdController.rpm.value.round()}",
                            style: const TextStyle(
                              fontSize: 40.0,
                              color: Colors.white, // Fill color
                            ),
                          )),
                    ),
                    rpmArc(),
                  ]),
                ),
              )),
        ));
  }

  Widget speedArc() {
    return Obx(() {
      final speed = obdController.speed.value;
      final percent = (speed / 200.0).clamp(0.0, 1.0);
      return CustomPaint(
        painter: ArcPainter(percent: percent, color: primaryColor),
        child: Container(
          width: 175,
          height: 175,
        ),
      );
    });
  }

  Widget rpmArc() {
    return Obx(() {
      final rpm = obdController.rpm.value;
      final percent = (rpm / 7000.0).clamp(0.0, 1.0);
      return CustomPaint(
        painter: ArcPainter(percent: percent, color: Colors.red),
        child: Container(
          width: 175,
          height: 175,
        ),
      );
    });
  }

  void _openTouchedGonsModal(
    String eventType,
    List<HitValue> tappedLines,
    LatLng coords,
  ) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'TIM Message',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemBuilder: (context, index) {
                  final tappedLineData = tappedLines[index];
                  TravelerDataFrame frame = tappedLineData.frame;
                  return FutureBuilder<ItisSequence>(
                      future: timManager.getItisRepresentationForDataFrame(tappedLineData.frame),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          // Show a loading indicator while waiting for the async call
                          return const ListTile(
                            leading: CircularProgressIndicator(),
                            title: Text("Loading..."),
                          );
                        } else if (snapshot.hasError) {
                          // Handle any errors that occurred during the async call
                          return ListTile(
                            leading: const Icon(Icons.error),
                            title: const Text("Error loading data"),
                            subtitle: Text(snapshot.error.toString()),
                          );
                        } else if (snapshot.hasData) {
                          // Show the actual data once it has been fetched
                          final ItisSequence sequence = snapshot.data!;
                          return ListTile(
                            leading: Image(image: sequence.image),
                            title: const Text("TIM Message"),
                            subtitle: Text(
                                "Description: ${sequence.description}\nStart Time: ${timManager.getTimStartTime(frame)}\n End Time: ${timManager.getTimEndTime(frame)}"),
                            dense: false,
                          );
                        }
                        // Default case: show nothing if there's no data
                        return const SizedBox.shrink();
                      });
                },
                itemCount: tappedLines.length,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    if (mounted) {
                      setState(() {
                        _hoverGons = null;
                        _prevHitValues = null;
                      });
                    }
                  },
                  child: const Text('Close'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}