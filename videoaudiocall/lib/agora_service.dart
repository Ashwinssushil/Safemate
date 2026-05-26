import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AgoraService {
  late RtcEngine _engine;
  bool _isJoined = false;
  int? _remoteUid;
  static const String appId = "f0c6e374ee2448debb3e414a3a2fbd9c";
  static const String channelName = "Safemate";
  String? token;
  String? recordingResourceId; // To store the resource ID for recording
  String? recordingSid;        // To store the recording SID
  static const String customerId = "a2106a6e558b4d4ca641a8df0795dd33"; // From Agora Console
  static const String customerSecret = "52a91c9af4d148b7be7e65d1813b0a87"; // From Agora Console

  bool get isJoined => _isJoined;
  int? get remoteUid => _remoteUid;

  final VoidCallback onStateChange;

  AgoraService({required this.onStateChange});

  Future<void> _fetchToken() async {
    try {
      HttpClient client = HttpClient()
        ..badCertificateCallback = (X509Certificate cert, String host, int port) => true;

      final baseResponse = await (await client.getUrl(Uri.parse('https://raw.githubusercontent.com/Ashwinssushil/URL/main/url.txt'))).close();
      final baseUrl = await baseResponse.transform(utf8.decoder).join();

      if (baseResponse.statusCode == 200) {
        final completeUrl = '${baseUrl.trim()}/token?uid=0';
        final response = await (await client.getUrl(Uri.parse(completeUrl))).close();
        final jsonString = await response.transform(utf8.decoder).join();

        final jsonData = jsonDecode(jsonString);
        token = jsonData['token'];

        print('Token: $token....................................!');
      } else {
        print('GitHub error: ${baseResponse.statusCode}....................................!');
      }
    } catch (e) {
      print('Error: $e....................................!');
    }
  }

  Future<void> initialize() async {
    await _requestPermissions();
    _engine = createAgoraRtcEngine();
    await _engine.initialize(const RtcEngineContext(
      appId: appId,
      channelProfile: ChannelProfileType.channelProfileCommunication,
    ));

    _engine.registerEventHandler(
      RtcEngineEventHandler(
        onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
          _isJoined = true;
          _engine.muteLocalVideoStream(true);
          _engine.muteLocalAudioStream(true);
          onStateChange();
        },
        onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
          _remoteUid = remoteUid;
          onStateChange();
        },
        onUserOffline: (RtcConnection connection, int remoteUid, UserOfflineReasonType reason) {
          _remoteUid = null;
          onStateChange();
        },
        onUserMuteVideo: (RtcConnection connection, int remoteUid, bool muted) {
          if (remoteUid == 1 && !muted) {
            _engine.muteLocalVideoStream(false);
            _engine.muteLocalAudioStream(false);
          } else if (remoteUid == 1 && muted) {
            _engine.muteLocalVideoStream(true);
            _engine.muteLocalAudioStream(true);
          }
          onStateChange();
        },
      ),
    );

    await _engine.enableVideo();
  }

  Future<void> _requestPermissions() async {
    await [Permission.camera, Permission.microphone, Permission.phone, Permission.location].request();
  }

  Future<void> startEmergencyCall() async {
    if (token == null) {
      await _fetchToken();
    }
    if (token != null) {
      await _engine.joinChannel(
        token: token!,
        channelId: channelName,
        uid: 0,
        options: const ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          channelProfile: ChannelProfileType.channelProfileCommunication,
          publishCameraTrack: true,
          publishMicrophoneTrack: true,
          autoSubscribeVideo: true,
          autoSubscribeAudio: true,
        ),
      );
    } else {
      print("Token not available...................................!");
    }
  }

  Future<void> endEmergencyCall() async {
    await _engine.leaveChannel();
    _isJoined = false;
    _remoteUid = null;
    onStateChange();
  }

  Future<void> startRecording() async {
    if (!_isJoined || token == null) return;

    try {
      final String auth = base64Encode(utf8.encode('$customerId:$customerSecret'));
      final response = await http.post(
        Uri.parse('https://api.agora.io/v1/apps/$appId/cloud_recording/acquire'),
        headers: {
          'Authorization': 'Basic $auth',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'cname': channelName,
          'uid': '123456', // Unique UID for recording
          'clientRequest': {},
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        recordingResourceId = data['resourceId'];
        print('Resource ID acquired: $recordingResourceId');

        final startResponse = await http.post(
          Uri.parse('https://api.agora.io/v1/apps/$appId/cloud_recording/resourceid/$recordingResourceId/mode/mix/start'),
          headers: {
            'Authorization': 'Basic $auth',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'cname': channelName,
            'uid': '123456',
            'clientRequest': {
              'token': token,
              'recordingConfig': {
                'maxIdleTime': 30,
                'streamTypes': 2, // Audio + Video
                'channelType': 0,
              },
              // Omit storageConfig to rely on temporary storage
            },
          }),
        );

        if (startResponse.statusCode == 200) {
          final startData = jsonDecode(startResponse.body);
          recordingSid = startData['sid'];
          print('Recording started: SID = $recordingSid');
        } else {
          print('Failed to start recording: ${startResponse.body}');
        }
      } else {
        print('Failed to acquire resource: ${response.body}');
      }
    } catch (e) {
      print('Error starting recording: $e');
    }
  }

  Future<String?> stopRecording() async {
    if (recordingResourceId == null || recordingSid == null) {
      print('Cannot stop recording: resourceId or sid is null');
      return null;
    }

    try {
      final String auth = base64Encode(utf8.encode('$customerId:$customerSecret'));
      final response = await http.post(
        Uri.parse('https://api.agora.io/v1/apps/$appId/cloud_recording/resourceid/$recordingResourceId/sid/$recordingSid/mode/mix/stop'),
        headers: {
          'Authorization': 'Basic $auth',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'cname': channelName,
          'uid': '123456',
          'clientRequest': {},
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        // Agora returns a temporary file URL in the response
        final fileUrl = data['serverResponse']['fileList'][0]['fileName'];
        print('Recording stopped: Temporary File URL = $fileUrl');
        return fileUrl;
      } else {
        print('Failed to stop recording: ${response.body}');
      }
    } catch (e) {
      print('Error stopping recording: $e');
    }
    return null;
  }

  Future<void> uploadRecordingToFirebase(String fileUrl, String uid) async {
    try {
      // Download the file from Agora's temporary URL
      final response = await http.get(Uri.parse(fileUrl));
      if (response.statusCode == 200) {
        final bytes = response.bodyBytes;

        // Upload to Firebase Storage
        final storageRef = FirebaseStorage.instance
            .ref()
            .child('recordings/$uid/${DateTime.now().millisecondsSinceEpoch}.mp4');
        await storageRef.putData(bytes);
        final downloadUrl = await storageRef.getDownloadURL();
        print('Recording uploaded to Firebase: $downloadUrl');

        // Save metadata to Firestore
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('SOS')
            .doc('current')
            .collection('video')
            .doc('recording_$timestamp')
            .set({
          'url': downloadUrl,
          'Timestamp': FieldValue.serverTimestamp(),
        });
        print('Recording metadata saved to Firestore');
      } else {
        print('Failed to download recording from Agora: ${response.statusCode}');
      }
    } catch (e) {
      print('Error uploading to Firebase: $e');
    }
  }


  Widget buildRemoteVideoView() {
    if (_remoteUid != null) {
      return AgoraVideoView(
        controller: VideoViewController.remote(
          rtcEngine: _engine,
          canvas: VideoCanvas(uid: _remoteUid),
          connection: const RtcConnection(channelId: channelName),
        ),
      );
    }
    return Container();
  }

  Widget buildLocalVideoPreview() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 275,
        width: 175,
        child: AgoraVideoView(
          controller: VideoViewController(
            rtcEngine: _engine,
            canvas: const VideoCanvas(uid: 0),
          ),
        ),
      ),
    );
  }

  void dispose() {
    _engine.leaveChannel();
    _engine.release();
  }
}
// import 'package:agora_rtc_engine/agora_rtc_engine.dart';
// import 'package:flutter/material.dart';
// import 'package:permission_handler/permission_handler.dart';
// import 'package:http/http.dart' as http; // Add this import
// import 'dart:convert';
// import 'dart:io';
// import 'package:http/http.dart' as http;
//
// class AgoraService {
//   late RtcEngine _engine;
//   bool _isJoined = false;
//   int? _remoteUid;
//   static const String appId = "f0c6e374ee2448debb3e414a3a2fbd9c";
//   static const String channelName = "Safemate";
//   String? token;
//
//   bool get isJoined => _isJoined;
//   int? get remoteUid => _remoteUid;
//
//   final VoidCallback onStateChange;
//
//   AgoraService({required this.onStateChange});
//
//   Future<void> _fetchToken() async {
//     try {
//       HttpClient client = HttpClient()
//         ..badCertificateCallback = (X509Certificate cert, String host, int port) => true;
//
//       // Get base URL
//       final baseResponse = await (await client.getUrl(Uri.parse('https://raw.githubusercontent.com/Ashwinssushil/URL/main/url.txt'))).close();
//       final baseUrl = await baseResponse.transform(utf8.decoder).join();
//
//       if (baseResponse.statusCode == 200) {
//         // Combine URL and fetch content
//         final completeUrl = '${baseUrl.trim()}/token?uid=0';
//         final response = await (await client.getUrl(Uri.parse(completeUrl))).close();
//         final jsonString = await response.transform(utf8.decoder).join();
//
//         // Parse JSON and extract token value
//         final jsonData = jsonDecode(jsonString);
//         token = jsonData['token']; // This will store only the token value
//
//         print('Token: $token....................................!');
//       } else {
//         print('GitHub error: ${baseResponse.statusCode}....................................!');
//       }
//     } catch (e) {
//       print('Error: $e....................................!');
//     }
//   }
//
//   Future<void> initialize() async {
//     await _requestPermissions();
//     _engine = createAgoraRtcEngine();
//     await _engine.initialize(const RtcEngineContext(
//       appId: appId,
//       channelProfile: ChannelProfileType.channelProfileCommunication,
//     ));
//
//     _engine.registerEventHandler(
//       RtcEngineEventHandler(
//         onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
//           _isJoined = true;
//           _engine.muteLocalVideoStream(true);
//           _engine.muteLocalAudioStream(true);
//           onStateChange();
//         },
//         onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
//           _remoteUid = remoteUid;
//           onStateChange();
//         },
//         onUserOffline: (RtcConnection connection, int remoteUid, UserOfflineReasonType reason) {
//           _remoteUid = null;
//           onStateChange();
//         },
//         onUserMuteVideo: (RtcConnection connection, int remoteUid, bool muted) {
//           if (remoteUid == 1 && !muted) {
//             _engine.muteLocalVideoStream(false);
//             _engine.muteLocalAudioStream(false);
//           } else if (remoteUid == 1 && muted) {
//             _engine.muteLocalVideoStream(true);
//             _engine.muteLocalAudioStream(true);
//           }
//           onStateChange();
//         },
//       ),
//     );
//
//     await _engine.enableVideo();
//   }
//
//   Future<void> _requestPermissions() async {
//     await [Permission.camera, Permission.microphone, Permission.phone, Permission.location].request();
//   }
//
//   Future<void> startEmergencyCall() async {
//     if (token == null) {
//       await _fetchToken();
//     }
//     if (token != null) {
//       await _engine.joinChannel(
//         token: token!, // Use ! since we checked for null
//         channelId: channelName,
//         uid: 0,
//         options: const ChannelMediaOptions(
//           clientRoleType: ClientRoleType.clientRoleBroadcaster,
//           channelProfile: ChannelProfileType.channelProfileCommunication,
//           publishCameraTrack: true,
//           publishMicrophoneTrack: true,
//           autoSubscribeVideo: true,
//           autoSubscribeAudio: true,
//         ),
//       );
//     } else {
//       print("Token not available...................................!");
//     }
//   }
//
//   Future<void> endEmergencyCall() async {
//     await _engine.leaveChannel();
//     _isJoined = false;
//     _remoteUid = null;
//     onStateChange();
//   }
//
//   Widget buildRemoteVideoView() {
//     if (_remoteUid != null) {
//       return AgoraVideoView(
//         controller: VideoViewController.remote(
//           rtcEngine: _engine,
//           canvas: VideoCanvas(uid: _remoteUid),
//           connection: const RtcConnection(channelId: channelName),
//         ),
//       );
//     }
//     return Container();
//   }
//
//   Widget buildLocalVideoPreview() {
//     return ClipRRect(
//       borderRadius: BorderRadius.circular(20),
//       child: Container(
//         height: 275,
//         width: 175,
//         child: AgoraVideoView(
//           controller: VideoViewController(
//             rtcEngine: _engine,
//             canvas: const VideoCanvas(uid: 0),
//           ),
//         ),
//       ),
//     );
//   }
//
//   void dispose() {
//     _engine.leaveChannel();
//     _engine.release();
//   }
// }