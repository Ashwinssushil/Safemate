import 'package:flutter/material.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'agora_service.dart';

class ControlRoomScreen extends StatefulWidget {
  @override
  _ControlRoomScreenState createState() => _ControlRoomScreenState();
}

class _ControlRoomScreenState extends State<ControlRoomScreen> {
  late final AgoraService _agoraService;
  bool _isJoined = false;
  int? _selectedUid;
  List<int> _userIds = [];

  @override
  void initState() {
    super.initState();
    _agoraService = AgoraService(
      onJoinSuccess: () => setState(() => _isJoined = true),
      onUserJoined: (uid) => setState(() {
        if (!_userIds.contains(uid)) _userIds.add(uid);
      }),
      onUserOffline: (uid) => setState(() {
        _userIds.remove(uid);
        if (_selectedUid == uid) {
          _selectedUid = null;
        }
      }),
    );
    _agoraService.initialize();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text("Control Room")),
      body: Column(
        children: [
          Expanded(
            flex: 2,
            child: _selectedUid != null
                ? AgoraVideoView(
              controller: VideoViewController.remote(
                rtcEngine: _agoraService.engine,
                canvas: VideoCanvas(uid: _selectedUid),
                connection: RtcConnection(channelId: AgoraService.channelName),
              ),
            )
                : const Center(
              child: Text(
                "Select a user to connect...",
                style: TextStyle(fontSize: 20, color: Colors.black),
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: _userIds.isEmpty
                ? const Center(
              child: Text(
                "No users available",
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            )
                : ListView.builder(
              itemCount: _userIds.length,
              itemBuilder: (context, index) {
                final uid = _userIds[index];
                return ListTile(
                  title: Text("User $uid"),
                  tileColor: _selectedUid == uid ? Colors.grey[300] : null,
                  onTap: () => _agoraService.connectToUser(uid, () {
                    setState(() => _selectedUid = uid);
                  }),
                  trailing: Icon(
                    _selectedUid == uid ? Icons.videocam : Icons.videocam_off,
                    color: _selectedUid == uid ? Colors.green : Colors.red,
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: ElevatedButton(
              onPressed: _isJoined
                  ? () => _agoraService.leaveChannel(() {
                setState(() {
                  _isJoined = false;
                  _selectedUid = null;
                  _userIds.clear();
                });
              })
                  : () => _agoraService.joinChannel(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent.shade700,
                padding: const EdgeInsets.symmetric(horizontal: 60, vertical: 15),
                side: const BorderSide(color: Colors.white, width: 2.0),
              ),
              child: Text(
                _isJoined ? "End Session" : "Join Channel",
                style: const TextStyle(fontSize: 15, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _agoraService.dispose();
    super.dispose();
  }
}