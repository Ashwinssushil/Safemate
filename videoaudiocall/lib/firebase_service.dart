import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;


Future<void> uploadRecordingToFirebase(String fileUrl, String uid) async {
  try {
    // Download the file from Agora's temporary URL
    final response = await http.get(Uri.parse(fileUrl));
    if (response.statusCode == 200) {
      final bytes = response.bodyBytes;

      // Upload to Firebase Storage
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('recordings/$uid/${DateTime.now().millisecondsSinceEpoch}.mp4.............................................!');
      await storageRef.putData(bytes);
      final downloadUrl = await storageRef.getDownloadURL();
      print('Recording uploaded to Firebase: $downloadUrl...................................................!');

      // Save the recording metadata in the SOS/video subcollection
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('SOS')
          .doc('current') // Reference the SOS subcollection
          .collection('video') // Create/access the video subcollection
          .doc('recording_$timestamp') // New document ID
          .set({
        'url': downloadUrl,
        'Timestamp': FieldValue.serverTimestamp(),
      });
      print('Recording metadata saved to Firestore under SOS/current/video/recording_$timestamp......................................!');
    } else {
      print('Failed to download recording: ${response.statusCode}..............................................!');
    }
  } catch (e) {
    print('Error uploading to Firebase: $e...................................!');
  }
}