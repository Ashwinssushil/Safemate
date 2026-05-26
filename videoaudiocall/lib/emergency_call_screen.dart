import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'agora_service.dart';
import 'location_service.dart';
import 'register.dart';
import 'firebase_service.dart'; // Import if you created a separate file

class EmergencyCallScreen extends StatefulWidget {
  final String uid;

  const EmergencyCallScreen({super.key, required this.uid});

  @override
  _EmergencyCallScreenState createState() => _EmergencyCallScreenState();
}

class _EmergencyCallScreenState extends State<EmergencyCallScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late AgoraService _agoraService;
  late LocationService _locationService;
  bool _isCallInitiated = false;
  String? _phoneNumber;
  String? _name;
  bool _isDataLoaded = false;

  @override
  void initState() {
    super.initState();
    _agoraService = AgoraService(
      onStateChange: () => setState(() {}),
    );
    _controller = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    );
    _fetchUserDataAndInitialize();
    _agoraService.initialize();
  }

  Future<void> _fetchUserDataAndInitialize() async {
    try {
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.uid)
          .get();
      if (userDoc.exists) {
        _phoneNumber = userDoc['phone'];
        _name = userDoc['name'];
      }

      DocumentSnapshot otherDoc = await FirebaseFirestore.instance
          .collection('other_project_users')
          .doc('someUserId')
          .get();
      if (otherDoc.exists) {
        String otherPhoneNumber = otherDoc['phoneNumber'];
        if (_phoneNumber != otherPhoneNumber) {
          print("Phone numbers don't match! Syncing...");
          _phoneNumber = otherPhoneNumber;
          await FirebaseFirestore.instance.collection('users').doc(widget.uid).update({
            'phone': _phoneNumber,
          });
        }
      }

      _locationService = LocationService(
        phoneNumber: _phoneNumber!,
        name: _name!,
        uid: widget.uid,
      );
      await _locationService.requestLocationPermission();
      setState(() => _isDataLoaded = true);
    } catch (e) {
      print("Error fetching user data: $e");
    }
  }

  void _declineCall() {
    _agoraService.endEmergencyCall();
    setState(() {
      _isCallInitiated = false;
    });
  }

  void _startCallAndRecording() async {
    setState(() {
      _isCallInitiated = true;
    });
    debugPrint("Starting emergency call, saving location, and recording...");
    await _locationService.getUserLocation();
    await _agoraService.startEmergencyCall();
    await _agoraService.startRecording();
  }



  void _logout() async {
    await FirebaseAuth.instance.signOut();
    debugPrint("User signed out");
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const RegisterScreen()),
    );
  }

  void _endCallAndRecording() async {
    try {
      final fileUrl = await _agoraService.stopRecording();
      if (fileUrl != null) {
        print('File URL received: $fileUrl');
        await uploadRecordingToFirebase(fileUrl, widget.uid);
      } else {
        print('No file URL returned from stopRecording');
      }
      _agoraService.endEmergencyCall();
    } catch (e) {
      print('Error in endCallAndRecording: $e');
    }
    setState(() => _isCallInitiated = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: !_isCallInitiated
          ? AppBar(
        backgroundColor: Colors.redAccent.shade700,
        actions: [
          GestureDetector(
            onTap: _logout,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Text(
                    'Logout',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    Icons.logout,
                    color: Colors.white,
                    size: 30,
                  ),
                ],
              ),
            ),
          ),
        ],
      )
          : null,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.redAccent.shade700, Colors.redAccent.shade700],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Stack(
          children: [
            if (_isCallInitiated && _agoraService.remoteUid == null) ...[
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      "Connecting to control room...",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "User ID: ${widget.uid}",
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: ElevatedButton(
                    onPressed: _declineCall,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent.shade700,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 30,
                        vertical: 15,
                      ),
                      side: const BorderSide(
                        color: Colors.white,
                        width: 2.0,
                      ),
                    ),
                    child: const Icon(
                      Icons.call_end,
                      size: 30,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
            if (_agoraService.remoteUid != null)
              _agoraService.buildRemoteVideoView(),
            if (_agoraService.remoteUid != null)
              Positioned(
                top: 30,
                left: 20,
                child: _agoraService.buildLocalVideoPreview(),
              ),
            if (_agoraService.remoteUid != null)
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: ElevatedButton(
                    onPressed: _endCallAndRecording,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent.shade700,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 30,
                        vertical: 15,
                      ),
                      side: const BorderSide(
                        color: Colors.white,
                        width: 2.0,
                      ),
                    ),
                    child: const Icon(
                      Icons.call_end,
                      size: 30,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            if (!_isCallInitiated)
              _isDataLoaded
                  ? Center(
                child: GestureDetector(
                  onTap: _startCallAndRecording,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.redAccent.shade100.withOpacity(0.8),
                          blurRadius: 50,
                          spreadRadius: 20,
                        ),
                      ],
                    ),
                    child: Container(
                      height: 300,
                      width: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.red.shade700,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.red.shade300.withOpacity(0.8),
                            blurRadius: 30,
                            spreadRadius: 10,
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Text(
                          "SOS",
                          style: TextStyle(
                            fontSize: 80,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            shadows: [
                              Shadow(
                                blurRadius: 20,
                                color: Colors.black26,
                                offset: Offset(2, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              )
                  : const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _agoraService.dispose();
    _controller.dispose();
    super.dispose();
  }
}
// import 'package:flutter/material.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'agora_service.dart';
// import 'location_service.dart';
// import 'register.dart';
//
// class EmergencyCallScreen extends StatefulWidget {
//   final String uid;
//
//   const EmergencyCallScreen({super.key, required this.uid});
//
//   @override
//   _EmergencyCallScreenState createState() => _EmergencyCallScreenState();
// }
//
// class _EmergencyCallScreenState extends State<EmergencyCallScreen>
//     with SingleTickerProviderStateMixin {
//   late AnimationController _controller;
//   late AgoraService _agoraService;
//   late LocationService _locationService;
//   bool _isCallInitiated = false;
//   String? _phoneNumber;
//   String? _name;
//   bool _isDataLoaded = false; // Flag to track if data is loaded
//
//   @override
//   void initState() {
//     super.initState();
//     _agoraService = AgoraService(
//       onStateChange: () => setState(() {}),
//     );
//     _controller = AnimationController(
//       duration: const Duration(seconds: 3),
//       vsync: this,
//     );
//     _fetchUserDataAndInitialize();
//     _agoraService.initialize();
//   }
//
//   Future<void> _fetchUserDataAndInitialize() async {
//     try {
//       DocumentSnapshot userDoc = await FirebaseFirestore.instance
//           .collection('users')
//           .doc(widget.uid)
//           .get();
//       if (userDoc.exists) {
//         _phoneNumber = userDoc['phone'];
//         _name = userDoc['name'];
//         _locationService = LocationService(
//           phoneNumber: _phoneNumber!,
//           name: _name!,
//           uid: widget.uid,
//         );
//         await _locationService.requestLocationPermission();
//         setState(() {
//           _isDataLoaded = true; // Mark data as loaded
//         });
//       } else {
//         print("User data not found for UID: ${widget.uid}");
//         // Optionally, show an error message to the user
//       }
//     } catch (e) {
//       print("Error fetching user data: $e");
//       // Optionally, show an error message to the user
//     }
//   }
//
//   void _declineCall() {
//     _agoraService.endEmergencyCall();
//     setState(() {
//       _isCallInitiated = false;
//     });
//   }
//
//   void _endCall() {
//     _agoraService.endEmergencyCall();
//     setState(() {
//       _isCallInitiated = false;
//     });
//   }
//
//   void _logout() async {
//     await FirebaseAuth.instance.signOut();
//     debugPrint("User signed out");
//     Navigator.pushReplacement(
//       context,
//       MaterialPageRoute(builder: (context) => const RegisterScreen()),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: !_isCallInitiated
//           ? AppBar(
//         backgroundColor: Colors.redAccent.shade700,
//         actions: [
//           GestureDetector(
//             onTap: _logout,
//             child: Padding(
//               padding: const EdgeInsets.symmetric(horizontal: 10.0),
//               child: Row(
//                 mainAxisSize: MainAxisSize.min,
//                 children: const [
//                   Text(
//                     'Logout',
//                     style: TextStyle(
//                       color: Colors.white,
//                       fontSize: 20,
//                     ),
//                   ),
//                   SizedBox(width: 4),
//                   Icon(
//                     Icons.logout,
//                     color: Colors.white,
//                     size: 30,
//                   ),
//                 ],
//               ),
//             ),
//           ),
//         ],
//       )
//           : null,
//       body: Container(
//         decoration: BoxDecoration(
//           gradient: LinearGradient(
//             colors: [Colors.redAccent.shade700, Colors.redAccent.shade700],
//             begin: Alignment.topCenter,
//             end: Alignment.bottomCenter,
//           ),
//         ),
//         child: Stack(
//           children: [
//             if (_isCallInitiated && _agoraService.remoteUid == null) ...[
//               Center(
//                 child: Column(
//                   mainAxisAlignment: MainAxisAlignment.center,
//                   children: [
//                     const Text(
//                       "Connecting to control room...",
//                       style: TextStyle(
//                         color: Colors.white,
//                         fontSize: 20,
//                       ),
//                     ),
//                     const SizedBox(height: 10),
//                     Text(
//                       "User ID: ${widget.uid}",
//                       style: const TextStyle(
//                         color: Colors.white70,
//                         fontSize: 16,
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//               Align(
//                 alignment: Alignment.bottomCenter,
//                 child: Padding(
//                   padding: const EdgeInsets.all(20.0),
//                   child: ElevatedButton(
//                     onPressed: _declineCall,
//                     style: ElevatedButton.styleFrom(
//                       backgroundColor: Colors.redAccent.shade700,
//                       padding: const EdgeInsets.symmetric(
//                         horizontal: 30,
//                         vertical: 15,
//                       ),
//                       side: const BorderSide(
//                         color: Colors.white,
//                         width: 2.0,
//                       ),
//                     ),
//                     child: const Icon(
//                       Icons.call_end,
//                       size: 30,
//                       color: Colors.white,
//                     ),
//                   ),
//                 ),
//               ),
//             ],
//             if (_agoraService.remoteUid != null)
//               _agoraService.buildRemoteVideoView(),
//             if (_agoraService.remoteUid != null)
//               Positioned(
//                 top: 30,
//                 left: 20,
//                 child: _agoraService.buildLocalVideoPreview(),
//               ),
//             if (_agoraService.remoteUid != null)
//               Align(
//                 alignment: Alignment.bottomCenter,
//                 child: Padding(
//                   padding: const EdgeInsets.all(20.0),
//                   child: ElevatedButton(
//                     onPressed: _endCall,
//                     style: ElevatedButton.styleFrom(
//                       backgroundColor: Colors.redAccent.shade700,
//                       padding: const EdgeInsets.symmetric(
//                         horizontal: 30,
//                         vertical: 15,
//                       ),
//                       side: const BorderSide(
//                         color: Colors.white,
//                         width: 2.0,
//                       ),
//                     ),
//                     child: const Icon(
//                       Icons.call_end,
//                       size: 30,
//                       color: Colors.white,
//                     ),
//                   ),
//                 ),
//               ),
//             if (!_isCallInitiated)
//               _isDataLoaded
//                   ? Center(
//                 child: GestureDetector(
//                   onTap: () async {
//                     setState(() {
//                       _isCallInitiated = true;
//                     });
//                     debugPrint("Starting emergency call and saving location...");
//                     await _locationService.getUserLocation(); // Save location to SOS subcollection
//                     _agoraService.startEmergencyCall();
//                   },
//                   child: Container(
//                     decoration: BoxDecoration(
//                       shape: BoxShape.circle,
//                       boxShadow: [
//                         BoxShadow(
//                           color: Colors.redAccent.shade100.withOpacity(0.8),
//                           blurRadius: 50,
//                           spreadRadius: 20,
//                         ),
//                       ],
//                     ),
//                     child: Container(
//                       height: 300,
//                       width: 300,
//                       decoration: BoxDecoration(
//                         shape: BoxShape.circle,
//                         color: Colors.red.shade700,
//                         boxShadow: [
//                           BoxShadow(
//                             color: Colors.red.shade300.withOpacity(0.8),
//                             blurRadius: 30,
//                             spreadRadius: 10,
//                           ),
//                         ],
//                       ),
//                       child: const Center(
//                         child: Text(
//                           "SOS",
//                           style: TextStyle(
//                             fontSize: 80,
//                             fontWeight: FontWeight.bold,
//                             color: Colors.white,
//                             shadows: [
//                               Shadow(
//                                 blurRadius: 20,
//                                 color: Colors.black26,
//                                 offset: Offset(2, 2),
//                               ),
//                             ],
//                           ),
//                         ),
//                       ),
//                     ),
//                   ),
//                 ),
//               )
//                   : const Center(
//                 child: CircularProgressIndicator(
//                   valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
//                 ),
//               ),
//           ],
//         ),
//       ),
//     );
//   }
//
//   @override
//   void dispose() {
//     _agoraService.dispose();
//     _controller.dispose();
//     super.dispose();
//   }
// }