import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

class LocationService {
  final String phoneNumber;
  final String name;
  final String uid;

  LocationService({required this.phoneNumber, required this.name, required this.uid});

  Future<void> requestLocationPermission() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        print("Location permission denied........................................!");
        return;
      }
    }
    if (permission == LocationPermission.deniedForever) {
      print("Location permissions are permanently denied........................................!");
      return;
    }
  }

  Future<void> getUserLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      print("Location services are disabled........................................!");
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      print("Location permissions not granted........................................!");
      return;
    }

    Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);

    FirebaseFirestore firestore = FirebaseFirestore.instance;
    await firestore
        .collection('users')
        .doc(uid)
        .collection('SOS')
        .doc('current') // Fixed document ID 'current'
        .set({
      "Timestamp": FieldValue.serverTimestamp(),
      "Latitude": position.latitude,
      "Longitude": position.longitude,
      "PhoneNumber": phoneNumber,
    }).then((_) {
      print("Location saved to SOS/current document........................................!");
    }).catchError((error) {
      print("Error saving location: $error........................................!");
    });
  }
}