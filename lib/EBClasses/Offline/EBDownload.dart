// Pseudo code:
//  - Get list of images on device
//  - Query Assigned
//  - for each project
//    - Add images
//    - Add project if missing or SyncReqd
//    - Download child docs & images.
//  - downloadMissingPhotos

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:pool/pool.dart';

import '../../extensions.dart';
import '../Database/EBAuth.dart';
import '../Database/EBCollection.dart';
import '../Database/EBDatabase.dart';
import '../Images/EBStorage.dart';
import '../Other/EBUtil.dart';
import 'EBMessage.dart';

class EBDownload {
  EBDownload();

  EBMessage m = EBMessage();
  EBStorage s = EBStorage();
  List<String> uploadIDs = [];
  Map<String, String> project = {};
  int nProject = 0;
  int nInspections = 0;
  int nPhotos = 0;
  int nImages = 0;
  bool errorFound = false;

  List<String> photosOffline = [];
  List<String> missingImageNames = [];
  int lastSyncTimestamp = 0;

  Future<bool> download(Map<String, dynamic> directive) async {
    if (EBDatabase.online) {
      m.logMsg("*** Download must be run from device ***");
      return true;
    }
    try {
      lastSyncTimestamp = int.parse(EBDatabase.pref!.getString("lastSyncTimestamp")!);
    } catch (e) {
      lastSyncTimestamp = 0;
    }

    m.logMsg("Last Sync was run at ${EBUtil.dateFromTimestamp("$lastSyncTimestamp")}");

    m.logMsg("Getting list of images...");
    photosOffline = await s.getPhotoListFromDevice();
    m.logMsg("There are ${photosOffline.length} images on your device");

    await EBDatabase.authenticateFirestore();
    final EBCollection projects = EBDatabase.collections["Projects"]!;
    final template = FirebaseFirestore.instance.collection("appData").doc(EBAuth.templateName);
    final fsProjects = template.collection("projects");
    //final fsProjects = template.collection("projects");

    var query = fsProjects.limit(9999);
    // Apply filter if provided  i.e.  filter='AssignedRep=#FullName#' for ILD
    if (directive["filter"]!.isNotEmpty) {
      final String filter = directive["filter"]!;
      if (!filter.contains("=")) {
        m.logMsg("Invalid filter = $filter");
        return true;
      }
      final String? fieldName = EBDatabase.evaluate(filter.split("=")[0]);
      final String? value = EBDatabase.evaluate(filter.split("=")[1]);
      m.logMsg("Filter = $fieldName = $value");
      query = query.where(fieldName!, isEqualTo: value);
    }

    //query = query.where("AssignedRep", isEqualTo: EBAuth.userCredentials["FullName"]);

    await query.get().then((querySnapshot) async {
      for (var doc in querySnapshot.docs) {
        m.startProgressMessages();
        project = {};
        for (var key in doc.data().keys) {
          project[key] = doc.data()[key];
        }

        nInspections = 0;
        nPhotos = 0;
        nImages = 0;

        // Download if not on device, or revised since last download
        bool downloaded = false;

        // Don't download documents just uploaded.
        if (!uploadIDs.contains(project["ProjectID"])) {
          project["SyncReqd"] = "No";
          if (!projects.exists(project["ProjectID"]!)) {
            await projects.add(project);
            downloaded = true;
          } else {
            if (isAfterLastSync(project)) {
              await projects.update(project);
              downloaded = true;
            }
          }
        }

        if (downloaded) {
          nProject += 1;
          final String countMsg = "$nInspections inspections, $nPhotos photos";
          final String msg = "Downloading project $nProject of ${querySnapshot.docs.length} ${project["ProjectNumber"]} ${project["ProjectName"]}: $countMsg";
          m.updateProgress(msg);
          addToMissingImageNames(project);
        }

        await downloadChildDocs(projects, project);
        // await downloadMissingPhotos();
      }
      await downloadMissingPhotos();
    });

    // ===== Download settings
    final EBCollection settings = EBDatabase.collections["Settings"]!;
    final fsSettings = FirebaseFirestore.instance.collection("appData").doc(EBAuth.templateName).collection("settings");
    final query2 = fsSettings.limit(9999);

    await query2.get().then((querySnapshot) async {
      m.startProgressMessages();
      for (var doc in querySnapshot.docs) {
        final Map<String, String> setting = {};
        for (var key in doc.data().keys) {
          setting[key] = doc.data()[key];
        }

        // Download if not on device, or revised after last sync
        bool downloaded = false;
        // Don't download documents just uploaded.
        if (!uploadIDs.contains(setting["SettingID"])) {
          setting["SyncReqd"] = "No";
          if (!settings.exists(setting["SettingID"]!)) {
            await settings.add(setting);
            downloaded = true;
          } else {
            if (isAfterLastSync(setting)) {
              await settings.update(setting);
              downloaded = true;
            }
          }
        }

        if (downloaded) {
          addToMissingImageNames(setting);
        }

        await downloadMissingPhotos();
      }
      await EBDatabase.pref!.setString("lastSyncTimestamp", "${EBUtil.timeStamp()}");
    });

    return false;
  }

  Future<bool> downloadChildDocs(EBCollection parent, Map<String, String> parentDoc) async {
    final String childCollectionName = parent.child!.collectionName.toLowerCase();
    final fsChild = FirebaseFirestore.instance.collection("appData").doc(EBAuth.templateName).collection(childCollectionName);

    var query = fsChild.limit(9999);
    query = query.where(parent.keyName!, isEqualTo: parentDoc[parent.keyName]);

    Map<String, String> childRow = {};

    await query.get().then((querySnapshot) async {
      for (var childDoc in querySnapshot.docs) {
        childRow = {};
        for (var key in childDoc.data().keys) {
          childRow[key] = childDoc.data()[key];
        }

        final childKey = childRow[parent.child!.keyName];

        // Download if not on device, or SyncReqd
        bool downloaded = false;

        // Don't download documents just uploaded.
        if (!uploadIDs.contains(childKey)) {
          childRow["SyncReqd"] = "No";
          if (!parent.child!.exists(childKey!)) {
            await parent.child!.add(childRow);
            downloaded = true;
          } else {
            if (isAfterLastSync(childRow)) {
              await parent.child!.update(childRow);
              downloaded = true;
            }
          }
        }

        if (downloaded) {
          if (parent.child!.collectionName == "Inspections") nInspections += 1;
          if (parent.child!.collectionName == "Photos") nPhotos += 1;
          final String countMsg = "$nInspections inspections, $nPhotos photos";
          final String msg = "Downloading project ${project["ProjectNumber"]} ${project["ProjectName"]}: $countMsg";
          m.updateProgress(msg);

          final String name = parent.child!.collectionName;
          addToMissingImageNames(childRow);
        }

        if (parent.child!.isParent) {
          await downloadChildDocs(parent.child!, childRow);
        }
      }
    });

    return false;
  }

  void addToMissingImageNames(Map<String, String> doc) {
    for (String key in doc.keys) {
      if (doc[key]!.isImage()) {
        final fileName = doc[key]!.filenameFromUrl();
        if (!missingImageNames.contains(fileName)) {
          if (!photosOffline.contains(fileName)) {
            missingImageNames.add(fileName);
          }
        }
      }
    }
  }

  Future<bool> downloadMissingPhotos() async {
    m.startProgressMessages();
    // bool getError = false;
    // bool errorFound = false;
    final int nMissing = missingImageNames.length;
    if (nMissing == 0) return false;

    //int nErrors = 0;
    var completedDownloads = 0;
    final pool = Pool(50);
    final List<Future<void>> downloadFutures = [];

    for (String name in missingImageNames) {
      downloadFutures.add(pool.withResource(() async {
        Uint8List? imageData;
        nImages += 1;
        m.updateProgress("Downloading image $nImages of ${missingImageNames.length}");
        //getError = false;

        //try {
        imageData = await s.getFromOnline(name);
        //} catch (e, s) {
        //  m.logMsg("*** Error reading online photo $name");
        //  m.logMsg("Error: $e");
        //  m.logMsg("Trace: $s");
        //
        if (imageData != null) {
          await s.saveToDevicePhotos(imageData, name);
        }

        completedDownloads++;
      }));
    }

    await Future.wait(downloadFutures).catchError((e) {
      m.logMsg("Error during Future.wait: $e");
      errorFound = true;
      return [];
    });

    missingImageNames = [];
    m.logMsg("Image download batch finished. Total images processed: $completedDownloads");
    return errorFound;
  }

  bool isAfterLastSync(Map<String, String> doc) {
    int docTimestamp = 0;
    if (doc.containsKey("@Timestamp")) {
      docTimestamp = int.parse(doc["@Timestamp"]!);
    }
    return docTimestamp > lastSyncTimestamp;
  }
}
