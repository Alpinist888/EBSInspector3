import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../extensions.dart';
import '../Database/EBAuth.dart';
import '../Database/EBCollection.dart';
import '../Database/EBDatabase.dart';
import '../Images/EBStorage.dart';
//import '../Offline/EBOffline.dart';
import '../Other/EBUtil.dart';
import 'EBMessage.dart';

class EBUpload {
  EBUpload();

  EBMessage m = EBMessage();
  EBStorage s = EBStorage();
  List<String> uploadIDs = [];
  Map<String, String?> project = {};
  int nInspections = 0;
  int nPhotos = 0;
  int nImages = 0;
  int lastSyncTimestamp = 0;

  Future<bool> upload() async {
    if (EBDatabase.online) {
      m.logMsg("*** Upload must be run on a device ***");
      return true;
    }

    await EBDatabase.authenticateFirestore();

    try {
      lastSyncTimestamp = int.parse(EBDatabase.pref!.getString("lastSyncTimestamp")!);
    } catch (e) {
      lastSyncTimestamp = 0;
    }

    //try {
    final EBCollection projects = EBDatabase.collections["Projects"]!;
    m.logMsg("Uploading projects...");

    for (int nProject = 0; nProject < projects.rows.length; nProject++) {
      project = projects.rows[nProject];

      m.startProgressMessages();
      await saveToOnline(projects, project);

      nInspections = 0;
      nPhotos = 0;
      nImages = 0;

      await uploadChildDocs(projects, project);
    }

    return true;
    //} catch (e) {
    //  print('Error on EBUpload.upload() ${e.toString()}');
    //  return false;
    //}
  }

  Future<bool> uploadChildDocs(EBCollection parent, Map<String, String?> parentDoc) async {
    //try {
    final String childCollectionName = parent.child!.collectionName;

    final children = EBDatabase.collections[childCollectionName]!.rows.where(
      (child) => child[parent.keyName!] == parentDoc[parent.keyName],
    );

    for (var childDoc in children) {
      await saveToOnline(parent.child!, childDoc);
      if (parent.child!.isParent) {
        await uploadChildDocs(parent.child!, childDoc);
      }
    }

    return true;
    //} catch (e) {
    //  print('Error on EBUpload.uploadChildDocs() ${e.toString()}');
    //  return false;
    //}
  }

  Future<bool> saveToOnline(EBCollection collection, Map<String, String?> doc) async {
    //try {
    if (doc.containsKey("SyncReqd")) {
      if (doc["SyncReqd"] == "Yes") {
        if (collection.collectionName == "Inspections") nInspections += 1;
        if (collection.collectionName == "Photos") nPhotos += 1;
        final String countMsg = "$nInspections inspections, $nPhotos photos, $nImages images";
        m.updateProgress("Uploading project ${project["ProjectNumber"]} ${project["ProjectName"]} $countMsg");

        await uploadPhotos(collection, doc);
        final collectionName = collection.collectionName.toLowerCase();
        final keyName = collection.keyName;

        final fsCollection = FirebaseFirestore.instance.collection("appData").doc(EBAuth.templateName).collection(collectionName);
        final docRef = fsCollection.doc(doc[keyName]);
        final snapshot = await docRef.get();

        if (snapshot.exists) {
          final existingData = snapshot.data();
          if (!existingData!.containsKey("@Timestamp")) existingData["@Timestamp"] = "0";
          final onlineTimestamp = existingData["@Timestamp"] ?? 0;
          String adminLog = "";
          if (existingData.containsKey("AdminSyncLog")) adminLog = existingData["AdminSyncLog"];

          // Check if changes have been made online, and report collision if found.
          final String dt1 = EBUtil.dateFromTimestamp("$onlineTimestamp");
          final String dt2 = EBUtil.dateFromTimestamp("$lastSyncTimestamp");
          // m.logMsg("Checking $collectionName $onlineTimestamp $dt1 after $dt2  ${onlineTimestamp is int}");
          if (int.parse(onlineTimestamp) > lastSyncTimestamp) {
            final String msg = "*** Admin changes made to $collectionName at ${EBUtil.dateFromTimestamp("$onlineTimestamp")}";
            m.logMsg(msg);

            final String time = DateFormat('MMM dd - hh:mm a').format(DateTime.now()).replaceAll(' AM', 'am').replaceAll(' PM', 'pm');
            adminLog += msg;
            doc["AdminSyncLog"] = adminLog;
          }
        }
        doc["@Timestamp"] = "${EBUtil.timeStamp()}";
        await docRef.set(doc, SetOptions(merge: true));

        // final fsCollection = FirebaseFirestore.instance.collection("appData").doc(EBAuth.templateName).collection(collectionName);
        // await fsCollection.doc(doc[keyName]).set(doc, SetOptions(merge: true));
        await collection.clearSyncReqd(doc);
        uploadIDs.add(collection.keyName!);
      }
    }

    return true;
    //} catch (e) {
    //  print('Error on EBUpload.saveToOnline() ${e.toString()}');
    //  return false;
    //}
  }

  // Upload added images, and set URL in the doc and offline.
  Future<void> uploadPhotos(EBCollection collection, Map<String, String?> doc) async {
    var fileName = '';

    late Uint8List imageData;
    for (String key in doc.keys) {
      if (doc[key]!.contains("PendingUpload:")) {
        fileName = doc[key]!.filenameFromUrl();
        //var getError = false;
        //try {
        imageData = await s.getFromDevicePhotos(fileName);
        //} catch (e, s) {
        //  m.logMsg("*** Error reading photo $fileName");
        //  m.logMsg("*** ${EBOffline().findPhoto(fileName)}");
        //  m.logMsg("Error: $e");
        //  m.logMsg("Trace: $s");
        //  getError = true;
        //}

        //if (!getError) {
        //  try {
        final url = await s.saveToOnline(imageData, fileName);
        final iPt = doc[key]!.indexOf(";");
        doc[key] = "${doc[key]!.substring(0, iPt)};$url";
        nImages += 1;
        //} catch (e, s) {
        //    m.logMsg("*** Error saving photo $fileName");
        //    m.logMsg("*** ${EBOffline().findPhoto(fileName)}");
        //    m.logMsg("Error: $e");
        //    m.logMsg("Trace: $s");
        //  }
        //}
      }
    }
  }

  // <sync  filter='AssignedRep=#FullName'  deleteUnassigned />

  Future<void> deleteUnassigned(directive) async {
    m.logMsg("Checking for unassigned projects");
    if (!directive.containsKey("filter")) {
      m.logMsg("Missing filter- delete Unassigned not done");
      return;
    }

    // Get filter fieldName and value

    final String filter = directive["filter"]!;
    if (!filter.contains("=")) {
      m.logMsg("Invalid filter = '$filter' mist contain '='");
      return;
    }

    final String? fieldName = EBDatabase.evaluate(filter.split("=")[0]);
    final String? value = EBDatabase.evaluate(filter.split("=")[1]);
    m.logMsg("Filter = $fieldName = $value");

    final fsProjects = FirebaseFirestore.instance.collection("appData").doc(EBAuth.templateName).collection("projects");
    final EBCollection projects = EBDatabase.collections["Projects"]!;
    final userFullName = EBAuth.userCredentials["FullName"];

    for (int n = 0; n < projects.rows.length; n++) {
      final Map<String, String?> deviceProject = projects.rows[n];

      final docSnapshot = await fsProjects.doc(deviceProject["ProjectID"]).get();
      if (docSnapshot.exists) {
        if (docSnapshot.data()![fieldName] != value) {
          m.logMsg("Deleting project ${deviceProject["ProjectNumber"]} ${deviceProject["ProjectName"]}");
          m.logMsg(userFullName!.isEmpty ? "- Unassigned" : "Re-Assigned to ${deviceProject[fieldName]}");
          await projects.delete(deviceProject);
        }
      }
    }
  }
}
