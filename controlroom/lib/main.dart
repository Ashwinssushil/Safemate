import 'package:flutter/material.dart';
import 'control_room_app.dart';

void main() {
  runApp(ControlRoomApp());
}


// import 'package:flutter/material.dart';
// import 'package:agora_rtc_engine/agora_rtc_engine.dart';
// import 'package:permission_handler/permission_handler.dart';
// import 'dart:io';
// import 'dart:convert';
//
// void main() {
//   runApp(ControlRoomApp());
// }
//
// class ControlRoomApp extends StatelessWidget {
//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       home: ControlRoomScreen(),
//     );
//   }
// }
//
// class ControlRoomScreen extends StatefulWidget {
//   @override
//   _ControlRoomScreenState createState() => _ControlRoomScreenState();
// }
//
// class _ControlRoomScreenState extends State<ControlRoomScreen> {
//   late RtcEngine _engine;
//   bool _isJoined = false;
//   int? _selectedUid;
//   List<int> _userIds = [];
//   static const String appId = "f0c6e374ee2448debb3e414a3a2fbd9c";
//   static const String channelName = "Safemate";
//   String token = ""; // Changed to non-const as it will be fetched dynamically
//
//   @override
//   void initState() {
//     super.initState();
//     _initAgora();
//     _requestPermissions();
//     _fetchToken(); // Add token fetching in initState
//   }
//
//   Future<void> _requestPermissions() async {
//     await [Permission.camera, Permission.microphone].request();
//   }
//
//   Future<void> _fetchToken() async {
//     try {
//       HttpClient client = HttpClient()
//         ..badCertificateCallback = (X509Certificate cert, String host, int port) => true;
//
//       final baseResponse = await (await client.getUrl(Uri.parse('https://raw.githubusercontent.com/Ashwinssushil/URL/main/url.txt'))).close();
//       final baseUrl = await baseResponse.transform(utf8.decoder).join();
//
//       if (baseResponse.statusCode == 200) {
//         final completeUrl = '${baseUrl.trim()}/token?uid=0';
//         final response = await (await client.getUrl(Uri.parse(completeUrl))).close();
//         setState(() async {
//           token = await response.transform(utf8.decoder).join();
//         });
//         print('Token: $token....................................!');
//       } else {
//         print('GitHub error: ${baseResponse.statusCode}....................................!');
//       }
//     } catch (e) {
//       print('Error: $e....................................!');
//     }
//   }
//
//   Future<void> _initAgora() async {
//     _engine = createAgoraRtcEngine();
//     await _engine.initialize(const RtcEngineContext(
//       appId: appId,
//       channelProfile: ChannelProfileType.channelProfileCommunication,
//     ));
//
//     _engine.registerEventHandler(
//       RtcEngineEventHandler(
//         onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
//           setState(() {
//             _isJoined = true;
//           });
//           _engine.enableVideo();
//           _engine.enableAudio();
//           _engine.muteLocalVideoStream(true);
//           _engine.muteLocalAudioStream(true);
//           _engine.adjustPlaybackSignalVolume(0);
//         },
//         onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
//           setState(() {
//             if (!_userIds.contains(remoteUid)) {
//               _userIds.add(remoteUid);
//             }
//           });
//           _engine.muteRemoteVideoStream(uid: remoteUid, mute: true);
//           _engine.muteRemoteAudioStream(uid: remoteUid, mute: true);
//         },
//         onUserOffline: (RtcConnection connection, int remoteUid,
//             UserOfflineReasonType reason) {
//           setState(() {
//             _userIds.remove(remoteUid);
//             if (_selectedUid == remoteUid) {
//               _selectedUid = null;
//               _engine.muteLocalVideoStream(true);
//               _engine.muteLocalAudioStream(true);
//               _engine.adjustPlaybackSignalVolume(0);
//             }
//           });
//         },
//       ),
//     );
//   }
//
//   Future<void> _joinChannel() async {
//     if (token.isEmpty) {
//       await _fetchToken(); // Ensure token is fetched before joining
//     }
//     if (token.isNotEmpty) {
//       await _engine.joinChannel(
//         token: token,
//         channelId: channelName,
//         uid: 1,
//         options: const ChannelMediaOptions(
//           clientRoleType: ClientRoleType.clientRoleBroadcaster,
//           channelProfile: ChannelProfileType.channelProfileCommunication,
//           publishCameraTrack: true,
//           publishMicrophoneTrack: true,
//           autoSubscribeVideo: false,
//           autoSubscribeAudio: false,
//         ),
//       );
//     } else {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(content: Text('Failed to fetch token')),
//       );
//     }
//   }
//
//   // Rest of your code remains the same (leaveChannel, connectToUser, build, dispose methods)
//   Future<void> _leaveChannel() async {
//     await _engine.muteLocalVideoStream(true);
//     await _engine.muteLocalAudioStream(true);
//     await _engine.adjustPlaybackSignalVolume(0);
//     await _engine.leaveChannel();
//     setState(() {
//       _isJoined = false;
//       _selectedUid = null;
//       _userIds.clear();
//     });
//   }
//
//   void _connectToUser(int uid) async {
//     setState(() {
//       _selectedUid = uid;
//     });
//
//     await _engine.muteLocalVideoStream(false);
//     await _engine.muteLocalAudioStream(false);
//     await _engine.adjustPlaybackSignalVolume(100);
//
//     await _engine.muteRemoteVideoStream(uid: uid, mute: false);
//     await _engine.muteRemoteAudioStream(uid: uid, mute: false);
//
//     for (int otherUid in _userIds) {
//       if (otherUid != uid) {
//         await _engine.muteRemoteVideoStream(uid: otherUid, mute: true);
//         await _engine.muteRemoteAudioStream(uid: otherUid, mute: true);
//       }
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: Colors.white,
//       appBar: AppBar(title: const Text("Control Room")),
//       body: Column(
//         children: [
//           Expanded(
//             flex: 2,
//             child: _selectedUid != null
//                 ? AgoraVideoView(
//               controller: VideoViewController.remote(
//                 rtcEngine: _engine,
//                 canvas: VideoCanvas(uid: _selectedUid),
//                 connection: const RtcConnection(channelId: channelName),
//               ),
//             )
//                 : const Center(
//               child: Text(
//                 "Select a user to connect...",
//                 style: TextStyle(fontSize: 20, color: Colors.black),
//               ),
//             ),
//           ),
//           Expanded(
//             flex: 1,
//             child: _userIds.isEmpty
//                 ? const Center(
//               child: Text(
//                 "No users available",
//                 style: TextStyle(fontSize: 16, color: Colors.grey),
//               ),
//             )
//                 : ListView.builder(
//               itemCount: _userIds.length,
//               itemBuilder: (context, index) {
//                 final uid = _userIds[index];
//                 return ListTile(
//                   title: Text("User $uid"),
//                   tileColor: _selectedUid == uid ? Colors.grey[300] : null,
//                   onTap: () => _connectToUser(uid),
//                   trailing: Icon(
//                     _selectedUid == uid ? Icons.videocam : Icons.videocam_off,
//                     color: _selectedUid == uid ? Colors.green : Colors.red,
//                   ),
//                 );
//               },
//             ),
//           ),
//           Padding(
//             padding: const EdgeInsets.all(20.0),
//             child: ElevatedButton(
//               onPressed: _isJoined ? _leaveChannel : _joinChannel,
//               style: ElevatedButton.styleFrom(
//                 backgroundColor: Colors.redAccent.shade700,
//                 padding: const EdgeInsets.symmetric(horizontal: 60, vertical: 15),
//                 side: const BorderSide(color: Colors.white, width: 2.0),
//               ),
//               child: Text(
//                 _isJoined ? "End Session" : "Join Channel",
//                 style: const TextStyle(fontSize: 15, color: Colors.white),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
//
//   @override
//   void dispose() {
//     _engine.leaveChannel();
//     _engine.release();
//     super.dispose();
//   }
// }