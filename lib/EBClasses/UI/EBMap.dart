// import 'dart:async';
// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
// import '../Database/EBDatabase.dart';
// import '../Other/EBAppController.dart';
// import '../Other/EBUtil.dart';
// import 'EBForm.dart';

// class EBMap extends StatefulWidget {
//   //const EBMap({Key key}) : super(key: key);
//   EBMap(this.x, this.y, this.directive);
//   final double x;
//   final double y;
//   final EBDirective directive;

//   @override
//   State<EBMap> createState() => EBMapState();
// }

// class EBMapState extends State<EBMap> {
//   GoogleMapController _controller;
//   CameraPosition _cp;
//   Set<Marker> _markers;

//   List<Marker> _getMarkers(EBDirective directive) {
//     List<Marker> markers = [];
//     double mLat;
//     double mLng;
//     InfoWindow iw;
//     BitmapDescriptor bm;

//     if (directive["marker"].isNotEmpty) {
//       //   String center = EBDatabase.evaluate(directive["center"]);
//       //   if (!center.contains(".")) center = "45,-94";
//       //   double lat = double.parse(center.split(",")[0]);
//       //   double lng = double.parse(center.split(",")[1]);
//       //   String zoomString = EBDatabase.evaluate(directive["zoom"]);
//       //   double zoom = (zoomString.isEmpty? 12.0: double.parse(zoomString));
//       //   CameraPosition cp = CameraPosition(target: LatLng(lat, lng), zoom: zoom);
//       //   List<Marker> markers = EBMarkers.getMarkers(directive);

//       // String center
//       // double mLat = double.parse(inspection["LatLng"].split(",")[0]);
//       // double mLng = double.parse(inspection["LatLng"].split(",")[1]);
//       // InfoWindow iw = InfoWindow(title: "${inspection["City"]}", snippet: "${inspection["PropertyAddress"]}<br />Status: ${inspection["Status"]}");
//       // BitmapDescriptor bm = EBMapMarker.white;
//       // markers.add(Marker(markerId: MarkerId(EBUtil.generateKey()), position: LatLng(mLat, mLng), infoWindow: iw, icon: bm));
//       return markers;
//     }

//     if (directive["markers"].isEmpty) {
//       return [];
//     }

//     String mapType = EBForm.formData["MapType"];
//     mapType = "Inspection Status";

//     if (mapType == "Inspection Status") {
//       int n = 0;
//       String parentKey = EBDatabase.collections["Projects"].selectedRowKey;
//       for (Map<String, String> inspection in EBDatabase.collections["Inspections"].rows) {
//         if (inspection["ProjectID"] != parentKey) continue;
//         if (!inspection.containsKey("LatLng")) continue;
//         if (inspection["LatLng"].isEmpty) continue;
//         n += 1;
//         mLat = double.parse(inspection["LatLng"].split(",")[0]);
//         mLng = double.parse(inspection["LatLng"].split(",")[1]);
//         iw = InfoWindow(title: "${inspection["City"]}", snippet: "<p style='color:blue;'>${inspection["PropertyAddress"]}<br />Status: ${inspection["Status"]}</p>");
//         bm = EBMapMarker.white;
//         if (inspection.containsKey("Status")) {
//           if (inspection["Status"] == "Assigned") bm = EBMapMarker.yellow;
//           if (inspection["Status"] == "UnderRevision") bm = EBMapMarker.red;
//           if (inspection["Status"] == "Completed") bm = EBMapMarker.green;
//         }
//         //markers.add(Marker(markerId: MarkerId("source$n"), position: LatLng(mLat, mLng), infoWindow: iw, icon: bm));
//         markers.add(Marker(markerId: MarkerId(EBUtil.generateKey()), position: LatLng(mLat, mLng), infoWindow: iw, icon: bm));
//       }
//     } else if (mapType == "Inspection Results") {
//       int n = 0;
//       String parentKey = EBDatabase.collections["Projects"].selectedRowKey;
//       for (Map<String, String> inspection in EBDatabase.collections["Inspections"].rows) {
//         if (inspection["ProjectID"] != parentKey) continue;
//         if (!inspection.containsKey("LatLng")) continue;
//         if (inspection["LatLng"].isEmpty) continue;
//         n += 1;
//         mLat = double.parse(inspection["LatLng"].split(",")[0]);
//         mLng = double.parse(inspection["LatLng"].split(",")[1]);
//         iw = InfoWindow(title: "${inspection["City"]}", snippet: "${inspection["PropertyAddress"]}<br />Status: ${inspection["Status"]}");

//         bool urgentRepairs = false;
//         bool preventativeRepairs = false;
//         for (Map<String, String> photo in EBDatabase.collections["Photos"].rows) {
//           if (photo["InspectionID"] != inspection["InspectionID"]) continue;
//           if (photo.containsKey("RepairUrgency")) {
//             if (photo["RepairUrgency"] == "Urgent") urgentRepairs = true;
//             if (photo["RepairUrgency"] == "Preventative") preventativeRepairs = true;
//           }
//         }

//         bm = EBMapMarker.white;
//         if (urgentRepairs) {
//           bm = EBMapMarker.red;
//         } else if (preventativeRepairs) {
//           bm = EBMapMarker.orange;
//         } else {
//           bm = EBMapMarker.white;
//         }
//         markers.add(Marker(markerId: MarkerId(EBUtil.generateKey()), position: LatLng(mLat, mLng), infoWindow: iw, icon: bm));
//       }
//     } else if (mapType == "Condition Ratings") {
//       int n = 0;
//       String parentKey = EBDatabase.collections["Projects"].selectedRowKey;
//       String rating;
//       for (Map<String, String> inspection in EBDatabase.collections["Inspections"].rows) {
//         if (inspection["ProjectID"] != parentKey) continue;
//         if (!inspection.containsKey("LatLng")) continue;
//         if (inspection["LatLng"].isEmpty) continue;

//         n += 1;
//         mLat = double.parse(inspection["LatLng"].split(",")[0]);
//         mLng = double.parse(inspection["LatLng"].split(",")[1]);
//         rating = "${inspection["ConditionRating"]}";
//         if (rating == "null") rating = "Not entered";
//         iw = InfoWindow(title: "${inspection["City"]}", snippet: "${inspection["PropertyAddress"]}<br />Condition Rating: $rating");
//         bm = EBMapMarker.white;
//         if (inspection.containsKey("ConditionRating")) {
//           if (inspection["ConditionRating"] == "Good") bm = EBMapMarker.green;
//           if (inspection["ConditionRating"] == "Fair") bm = EBMapMarker.orange;
//           if (inspection["ConditionRating"] == "Poor") bm = EBMapMarker.red;
//         }
//         markers.add(Marker(markerId: MarkerId(EBUtil.generateKey()), position: LatLng(mLat, mLng), infoWindow: iw, icon: bm));
//       }
//     } else if (mapType == "Repair Status") {
//       int n = 0;
//       String parentKey = EBDatabase.collections["Projects"].selectedRowKey;
//       for (Map<String, String> inspection in EBDatabase.collections["Inspections"].rows) {
//         if (inspection["ProjectID"] != parentKey) continue;
//         if (!inspection.containsKey("LatLng")) continue;
//         if (inspection["LatLng"].isEmpty) continue;
//         n += 1;
//         mLat = double.parse(inspection["LatLng"].split(",")[0]);
//         mLng = double.parse(inspection["LatLng"].split(",")[1]);
//         iw = InfoWindow(title: "${inspection["City"]}", snippet: "${inspection["PropertyAddress"]}<br />Status: ${inspection["Status"]}");
//         bool pending = true;
//         bool assigned = false;
//         bool accepted = false;
//         bool completed = false;
//         bool disputed = false;
//         bool approved = false;
//         bool paid = false;

//         for (Map<String, String> photo in EBDatabase.collections["Photos"].rows) {
//           if (photo["InspectionID"] != inspection["InspectionID"]) continue;
//           if (!photo.containsKey("RepairStatus")) continue;
//           if (photo["RepairStatus"] == "Paid") {
//             paid = true;
//           } else if (photo["RepairStatus"] == "Approved") {
//             disputed = true;
//           } else if (photo["RepairStatus"] == "Disputed") {
//             disputed = true;
//           } else if (photo["RepairStatus"] == "Completed") {
//             completed = true;
//           } else if (photo["RepairStatus"] == "Accepted") {
//             accepted = true;
//           } else if (photo["RepairStatus"] == "Assigned") {
//             assigned = true;
//           } else {
//             pending = true;
//           }
//         }

//         bm = EBMapMarker.white;
//         if (pending) {
//           bm = EBMapMarker.white;
//         } else if (assigned) {
//           bm = EBMapMarker.yellow;
//         } else if (accepted) {
//           bm = EBMapMarker.orange;
//         } else if (completed) {
//           bm = EBMapMarker.blue;
//         } else if (disputed) {
//           bm = EBMapMarker.red;
//         } else if (approved) {
//           bm = EBMapMarker.lightgreen;
//         } else if (paid) {
//           bm = EBMapMarker.green;
//         } else {
//           print("*** Error ***");
//         }
//         markers.add(Marker(markerId: MarkerId(EBUtil.generateKey()), position: LatLng(mLat, mLng), infoWindow: iw, icon: bm));
//       }
//     } else if (mapType == "Assign Inspections") {
//       int n = 0;
//       String parentKey = EBDatabase.collections["Projects"].selectedRowKey;
//       for (Map<String, String> inspection in EBDatabase.collections["Inspections"].rows) {
//         if (inspection["ProjectID"] != parentKey) continue;
//         if (!inspection.containsKey("LatLng")) continue;
//         if (inspection["LatLng"].isEmpty) continue;
//         n += 1;
//         mLat = double.parse(inspection["LatLng"].split(",")[0]);
//         mLng = double.parse(inspection["LatLng"].split(",")[1]);
//         iw = InfoWindow(title: "${inspection["City"]}", snippet: "${inspection["PropertyAddress"]}<br />Status: ${inspection["Status"]}");
//         bm = EBMapMarker.white;
//         if (inspection.containsKey("Status")) {
//           if (inspection["Status"] != "Pending") bm = EBMapMarker.green;
//         }
//         final rowID = inspection["InspectionID"];
//         markers.add(Marker(
//             markerId: MarkerId(EBUtil.generateKey()),
//             position: LatLng(mLat, mLng),
//             infoWindow: iw,
//             icon: bm,
//             onTap: () async {
//               for (Map<String, String> ins in EBDatabase.collections["Inspections"].rows) {
//                 if (ins["InspectionID"] == rowID) {
//                   String newStatus = ins["Status"];
//                   if (ins["Status"] == "Pending") newStatus = "Assigned";
//                   if (ins["Status"] == "Assigned") newStatus = "Pending";
//                   if (newStatus.isNotEmpty) {
//                     ins["Status"] = newStatus;
//                     await EBDatabase.collections["Inspections"].update(ins);
//                   }
//                   //appController.reloadApp();
//                 }
//               }
//             }));
//       }
//     } else if (mapType == "Assign Repairs") {
//       String assignedContractor = EBDatabase.collections["Projects"].selectedRow()["AssignedContractor"];
//       int n = 0;
//       String parentKey = EBDatabase.collections["Projects"].selectedRowKey;
//       for (Map<String, String> inspection in EBDatabase.collections["Inspections"].rows) {
//         if (inspection["ProjectID"] != parentKey) continue;
//         if (!inspection.containsKey("LatLng")) continue;
//         if (inspection["LatLng"].isEmpty) continue;
//         n += 1;
//         mLat = double.parse(inspection["LatLng"].split(",")[0]);
//         mLng = double.parse(inspection["LatLng"].split(",")[1]);
//         iw = InfoWindow(title: "${inspection["City"]}", snippet: "${inspection["PropertyAddress"]}<br />Status: ${inspection["Status"]}");
//         final rowID = inspection["InspectionID"];
//         bool match = false;
//         int n2 = 0;
//         for (Map<String, String> photo in EBDatabase.collections["Photos"].rows) {
//           n2 += 1;
//           if (photo["InspectionID"] != rowID) continue;
//           if (!photo.containsKey("AssignedContractor")) continue;
//           if (photo["AssignedContractor"] == assignedContractor) match = true;
//         }
//         bm = EBMapMarker.white;
//         if (match) bm = EBMapMarker.green;

//         markers.add(Marker(
//             markerId: MarkerId(EBUtil.generateKey()),
//             position: LatLng(mLat, mLng),
//             infoWindow: iw,
//             icon: bm,
//             onTap: () async {
//               int n = 0;
//               for (Map<String, String> ins in EBDatabase.collections["Inspections"].rows) {
//                 n += 1;
//                 if (ins["InspectionID"] != parentKey) continue;
//                 int n2 = 0;
//                 for (Map<String, String> ph in EBDatabase.collections["Photos"].rows) {
//                   n2 += 1;
//                   if (ph["InspectionID"] != rowID) continue;
//                   if (!ph.containsKey("AssignedContractor")) continue;
//                   ph["AssignedContractor"] = assignedContractor;
//                   await EBDatabase.collections["Photos"].update(ph);
//                 }
//                 //appController.reloadApp();
//               }
//             }));
//       }
//     }
//     return markers;
//   }

//   CameraPosition _getCP(EBDirective directive) {
//     String center = EBDatabase.evaluate(directive["center"]);
//     if (!center.contains(".")) center = "45,-94";
//     double lat = double.parse(center.split(",")[0]);
//     double lng = double.parse(center.split(",")[1]);
//     String zoomString = EBDatabase.evaluate(directive["zoom"]);
//     double zoom = (zoomString.isEmpty? 12.0: double.parse(zoomString));
//     return CameraPosition(target: LatLng(lat, lng), zoom: zoom);
//   }

//   @override
//   void initState() {
//     super.initState();
//   }

//   @override
//   void didUpdateWidget(oldWidget) {
//     _controller.animateCamera(CameraUpdate.newCameraPosition(
//       _getCP(widget.directive),
//     ));

//     super.didUpdateWidget(oldWidget);
//   }

//   @override
//   void dispose() {
//     _controller.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     _cp = _getCP(widget.directive);
//     bool _viewOnly = (EBForm.formState == "Display");
//     if (widget.directive["viewonly"]) _viewOnly = true;
//     List<Marker> markers = _getMarkers(widget.directive);
//     _markers = Set<Marker>.of(markers);
//     return Padding(
//       padding: EdgeInsets.only(left: widget.x * 72, top: widget.y * 72),
//       child: SizedBox(
//         width: widget.directive["width"] * 72,
//         height: widget.directive["height"] * 72,
//         child: GoogleMap(
//           mapType: MapType.terrain,
//           zoomControlsEnabled: !_viewOnly,
//           scrollGesturesEnabled: !_viewOnly,
//           initialCameraPosition: _cp,
//           markers: _markers,
//           onMapCreated: (mapController) {
//             _controller = mapController;
//           },
//           onCameraMove: (position) {
//             LatLng center = position.target;
//             double zoom = position.zoom;
//             EBForm.formData["LatLng"] = "${center.latitude},${center.longitude}";
//             EBForm.formData["ZoomLevel"] = "$zoom";
//           },
//           onCameraIdle: () {
//             //widget.onUpdatedPosition?.call(cp, zoom);
//           },
//         ),
//       ),
//     );
//   }
// }

// mixin EBMapMarker {
//   static Future<void> init() async {
//     _white = await _make('map_marker_white.png');
//     _yellow = await _make('map_marker_yellow.png');
//     _blue = await _make('map_marker_blue.png');
//     _red = await _make('map_marker_red.png');
//     _orange = await _make('map_marker_orange.png');
//     _green = await _make('map_marker_green.png');
//     _lightgreen = await _make('map_marker_lightgreen.png');
//   }

//   static Future<BitmapDescriptor> _make(String asset) async {
//     final marker = await rootBundle.load('assets/images/$asset');
//     final bitmap = marker.buffer.asUint8List(marker.offsetInBytes, marker.lengthInBytes);
//     return BitmapDescriptor.fromBytes(bitmap);
//   }

//   static BitmapDescriptor _white;
//   static BitmapDescriptor get white => _white;

//   static BitmapDescriptor _yellow;
//   static BitmapDescriptor get yellow => _yellow;

//   static BitmapDescriptor _blue;
//   static BitmapDescriptor get blue => _blue;

//   static BitmapDescriptor _red;
//   static BitmapDescriptor get red => _red;

//   static BitmapDescriptor _orange;
//   static BitmapDescriptor get orange => _orange;

//   static BitmapDescriptor _green;
//   static BitmapDescriptor get green => _green;

//   static BitmapDescriptor _lightgreen;
//   static BitmapDescriptor get lightgreen => _lightgreen;
// }
