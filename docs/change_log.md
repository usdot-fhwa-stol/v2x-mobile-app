# Changelog

## Version 113 (`12.0.0+113`) — 2026-12-16
### New Features
- Added MQTT 5 protocol support (`mqtt5_client`) for V3 Provider API brokers with improved disconnect diagnostics
- Added TLS support for API MQTT providers using the system trust store and an isolated security context (refusing unencrypted `wss` fallback and handling TLS handshake failures without blocking other agents or reconnects)
- Added ETX platform support to `ApiProviderAgent`, including automatic ETX registration, client certificate/CA handling, and deduplication against legacy ETX MQTT

### Fixes & Improvements
- Fixed an issue where API providers could publish the wrong message type to the wrong topic

## Version 112 (`12.8.2+112`) — 2026-12-15
### New Features
- Implemented V3 Provider API MQTT broker integration (`ApiProviderAgent`) to dynamically fetch broker configurations, message topics, and provider paths from the partner API with username/password authentication and per-provider toggles in Settings
- Implemented Remote GPS mode (`RemoteLocationService`), allowing users to select and follow a remote vehicle/device from the map page with persisted selection and an option to hide the remote vehicle in Settings
- Added design documentation for the V3 Provider API and Remote/Raven GPS sources

### Fixes & Improvements
- Fixed duplicate MQTT message handling after broker reconnects
- Fixed SDSM parsing bugs, MQTT wildcard topic handling, broker toggle state updates in Settings, and map reload stream crashes
- Disabled MQTT decode isolates on Linux for improved stability

## Version 110 (`12.7.0+110`) — 2026-11-25
### New Features
- Added a setting (and build-time environment visibility toggle) to enable or disable BSM/PSM message transmission, with confirmation prompts when used alongside ETX MQTT
- Added design documentation for configurable message sending

## Version 109 (`12.6.0+109`) — 2026-11-20
### New Features
- Added PC5 MQTT message sending support with updated BSM topic routing and shared ASN.1 message extraction

### Fixes & Improvements
- Removed duplicate options from the Settings menu

## Version 106 (`12.6.0+106`) — 2026-11-16
### New Features
- Offloaded MQTT message decoding and S3 log uploads to background Dart isolates and switched map rendering to a fixed render rate to handle high message loads
- Added configurable message latency tracking (enabled via environment variable) to record first-reception latency for incoming messages and TIMs
- Added an option to use GPS time instead of system time when transmitting BSM and PSM messages
- Added RTCM message type identification
- Added structured logging levels, timestamps, and device IDs to application and MQTT logs

### Fixes & Improvements
- Switched MQTT reconnects to a fixed retry rate and removed unnecessary ETX registration retries

## Version 105 (`12.5.4+105`) — 2026-09-08
Beltway Testing Updates
### New Features
- Added automatic retry for AWS S3 log file uploads
- Hardened GPSD service to reconnect automatically after interruptions
- Refactored position handling to `AugmentedPosition` to carry GPSD status strings and include GPS status in MQTT publish logs
- Added speed and heading accuracy fields to transmitted BSM messages
- Added an explicit `NOT_CHECKED` SCMS validation status for unchecked signatures

### Fixes & Improvements
- Improved MQTT reconnect behavior, reconnection attempt logging, and ping/pong tracking across reconnects

## Version 101 (`12.5.0+101`) — 2026-09-03
### New Features
- Added automatic reconnection for MQTT brokers and map protections to prevent crashes on internet loss
- Added Linux display settings for customizable map icon size, variable screen size, and screen alignment
- Added a unified global application logger and restructured app logs
- Added pop-up notifications when S3 log uploads succeed
- Added default broker settings in `.env` and restored Base URI and Device ID controls on the Settings page
- Added improved UI support for varying, large, and bold system text sizes along with scrollable permission dialogs
- Updated TIM manifest graphics and iOS app icon

### Fixes & Improvements
- Fixed SDSM timestamp decoding to use the message `DSecond` value
- Changed SPaT polylines from dotted to dashed patterns
- Added protections against malformed ETX protobufs, fixed MAP `layerType` decoding, and trimmed GPS coordinates to prevent precision overrun
- Temporarily disabled SCMS validation due to performance impact

## Version 87 (`12.2.0+87`) — 2026-05-22
### New Features
- Added Linux SCMS message signing support and updated ISS signing to the latest OmniTrust standard
- Updated TIM manifest, icons, and active time-window filtering to the April 2026 TIM Guidance, including ITSA-specific TIM messages
- Added build-time configuration to allow setting the ISS MQTT Broker URL in-app and enabled the ISS Broker by default
- Added unique crosswalk color rendering on the map, Android device ID support, and GPS logging

### Fixes & Improvements
- Filtered out the app's own transmitted PSM messages on receive
- Stopped rendering lane connections to remote intersections and fixed 2-point MAP lane width handling
- Added map page protections when navigating away before load completes and fixed iOS `shared_preferences` compatibility

## Version 83 (`12.1.8+83`) — 2026-05-06
### New Features
- Added Android 16 KB page-size compatibility (updated serial port integration)
- Added Static GPS mode for testing with a fixed latitude/longitude position
- Added modular UI build customization via environment variables (customizable app name, logo, app icon, and theme colors)
- Added an environment option to allow connecting to unsigned/insecure API endpoints
- Updated ISS MQTT broker configuration to load the broker URL from `.env` or secure storage

### Fixes & Improvements
- Fixed app crashes and SPaT light rendering when MAP messages omit egress lanes
- Added TIM polygon boundary validation before building map geometries

## Version 81 (`12.1.7+81`) — 2026-03-13
### New Features
- Rebranded the application, logo, documentation, and Linux build references from CV-MEC to V2X Mobile App
- Added iOS App Tracking Transparency permissions and removed external device references for iOS build compliance

## Version 80 (`12.1.6+80`) — 2026-02-09
5GAA V2X Tolling Demo Release
### New Features
- Added support for receiving and displaying TAM messages
- Added support for sending TUM messages (including `ackPolicy`-based automatic resend with sequence tracking and charge notice display)
- Added support for receiving TUMAck messages
- Updated TIM logic to download TIM message definitions from the partner API
- Updated the mobile application to load sample paths from the partner API
- Added configurable message send rate and ETX ACL compatibility
- Added iOS signing support via CocoaPods

### Fixes & Improvements
- Fixed TIM flickering, TIM expiration, path timing, path directionality, and `DDateTime` millisecond encoding

## Version 69 (`11.12.0+69`) — 2025-10-20
Plugfest Test Release
### New Features
- Added support for sending signed messages using the ISS SDK
- Added support for connecting to the ISS MQTT Broker
- Refactored the MQTT Broker system to use common logic for greater future extensibility
- Added GitHub Actions build packaging workflows

### Fixes & Improvements
- Fixed registration expiry handling and storage issues discovered during Atlanta testing

## Version 59 (`11.9.7+59`) — 2025-08-18
ITSWC Release Version
### New Features
- Added support for PSM messages and BSM Part II extensions
- Added data structures for SRM and SSM messages
- Added ability to connect to an OBD-II Bluetooth sensor (including Linux OBD-II support)
- Added ability to connect to an Ettifos OBU for GPS
- Added ability to connect to an Ettifos OBU for PC5 message forwarding
- Added ability to pull GPS data streams from a CradlePoint router
- Added support for Linux
- Added log rotation and location-based registration

### Fixes & Improvements
- Updated Android build toolchain, AWS S3 upload handling, SDSM geometry offsets, and general app performance optimizations

## Version 39 (`11.1.3+39`) — 2025-06-17
### New Features
- Upgraded SAE J2735 ASN.1 support from 2020 to 2024 (including SDSM support)

## Version 34 (`10.0.0+34`) — 2025-02-10
5GAA Release
### New Features
- Added support for receiving SPaT messages
- Added support for receiving MAP messages
- Added Countdown to Green graphic
- Fixed time synchronization issues by forcing V2X Mobile App to always use the AWS NTP Time Server

## Release 26 (`10.0.0+23` / `10.0.0+24`) — 2024-12-12
Interoperability Release
### New Features
- Added integrated system for encoding and decoding ASN.1 messages
- Added support for transmitting BSM messages
- Added support for receiving BSM messages
- Added support for receiving TIM messages

## Release 12
First delivered release of the V2X Mobile App application to Leidos. Added ability to connect to the Verizon IMP Service and log message latencies.