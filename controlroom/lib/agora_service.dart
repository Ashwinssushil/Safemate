import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'token_service.dart';

class AgoraService {
  late final RtcEngine _engine;
  static const String appId = "f0c6e374ee2448debb3e414a3a2fbd9c";
  static const String channelName = "Safemate";
  final TokenService _tokenService = TokenService();
  String _token = "";

  final VoidCallback onJoinSuccess;
  final Function(int) onUserJoined;
  final Function(int) onUserOffline;

  RtcEngine get engine => _engine;

  AgoraService({
    required this.onJoinSuccess,
    required this.onUserJoined,
    required this.onUserOffline,
  });

  Future<void> initialize() async {
    await _requestPermissions();
    _engine = createAgoraRtcEngine();
    await _engine.initialize(const RtcEngineContext(
      appId: appId,
      channelProfile: ChannelProfileType.channelProfileCommunication,
    ));

    _engine.registerEventHandler(
      RtcEngineEventHandler(
        onJoinChannelSuccess: (connection, elapsed) {
          onJoinSuccess();
          _engine.enableVideo();
          _engine.enableAudio();
          _engine.muteLocalVideoStream(true);
          _engine.muteLocalAudioStream(true);
          _engine.adjustPlaybackSignalVolume(0);
        },
        onUserJoined: (connection, remoteUid, elapsed) {
          onUserJoined(remoteUid);
          _engine.muteRemoteVideoStream(uid: remoteUid, mute: true);
          _engine.muteRemoteAudioStream(uid: remoteUid, mute: true);
        },
        onUserOffline: (connection, remoteUid, reason) {
          onUserOffline(remoteUid);
        },
      ),
    );
  }

  Future<void> _requestPermissions() async {
    await [Permission.camera, Permission.microphone].request();
  }

  Future<void> joinChannel(BuildContext context) async {
    if (_token.isEmpty) {
      try {
        _token = await _tokenService.fetchToken(); // Note: fetchToken() not _fetchToken()
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to fetch token: $e')),
        );
        return; // Exit if token fetch fails
      }
    }

    if (_token.isNotEmpty) {
      try {
        await _engine.joinChannel(
          token: _token,
          channelId: channelName,
          uid: 1,
          options: const ChannelMediaOptions(
            clientRoleType: ClientRoleType.clientRoleBroadcaster,
            channelProfile: ChannelProfileType.channelProfileCommunication,
            publishCameraTrack: true,
            publishMicrophoneTrack: true,
            autoSubscribeVideo: false,
            autoSubscribeAudio: false,
          ),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to join channel: $e')),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Token is empty')),
      );
    }
  }

  Future<void> leaveChannel(VoidCallback onLeave) async {
    await _engine.muteLocalVideoStream(true);
    await _engine.muteLocalAudioStream(true);
    await _engine.adjustPlaybackSignalVolume(0);
    await _engine.leaveChannel();
    onLeave();
  }

  Future<void> connectToUser(int uid, VoidCallback onConnected) async {
    await _engine.muteLocalVideoStream(false);
    await _engine.muteLocalAudioStream(false);
    await _engine.adjustPlaybackSignalVolume(100);
    await _engine.muteRemoteVideoStream(uid: uid, mute: false);
    await _engine.muteRemoteAudioStream(uid: uid, mute: false);
    onConnected();
  }

  void dispose() {
    _engine.leaveChannel();
    _engine.release();
  }
}