import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../extensions.dart';
import '../Database/EBAuth.dart';
import '../Database/EBCollection.dart';
import '../Database/EBDatabase.dart';
import '../Images/EBStorage.dart';
import '../Other/EBAppController.dart';
import 'EBMessage.dart';
import 'EBSqfLite.dart';

class EBInitialize {
  EBInitialize();
  EBMessage m = EBMessage();
  EBStorage s = EBStorage();
  EBSqfLite sqf = EBSqfLite();
  List<String> photosOffline = [];
  List<String> missingImageNames = [];

  Future<bool> initialize() async {
    if (!EBDatabase.online) {
      m.logMsg("*** Download must be run online ***");
      return true;
    }

    photosOffline = await s.getPhotoListFromDevice();

    // Download templates
    m.logMsg("Download template...");
    final fsTemplate = FirebaseFirestore.instance.collection("templates").doc("offlineLaunch");
    final templateDoc = await fsTemplate.get();
    final String templateSource = templateDoc.data()![EBAuth.templateSourceField];
    await s.saveToDeviceTemplates(templateSource, "offlineLaunch.template");
    await s.saveToDeviceTemplates(EBAppController.templateSource!, "${EBAuth.templateName}.template");
    await s.saveToDeviceTemplates(EBDatabase.templatesForIncludes["components"]!, "components.template");

    // Create sqfLite tables and download Settings
    m.logMsg("Creating device database...");
    sqf = EBDatabase.sqfLite;
    await sqf.create();
    var nSettings = 0;
    final nRows = EBDatabase.collections["Settings"]!.rows.length;
    m.startProgressMessages();

    for (Map<String, String?> row in EBDatabase.collections["Settings"]!.rows) {
      nSettings += 1;
      m.updateProgress("Downloading Settings ($nSettings of $nRows).");
      addToMissingImageNames(row);

      await EBDatabase.sqfLite.load("Settings", row);
    }
    await downloadMissingPhotos();

    // Save Config & preferences & switch to offline
    final config = <String, dynamic>{};
    config["userCredentials"] = json.encode(EBAuth.userCredentials);
    config["accountName"] = EBAuth.accountName;
    config["userGroup"] = EBAuth.userGroup;
    config["templateName"] = EBAuth.templateName;
    config["bucketName"] = EBStorage.bucketName;
    config["useGrids"] = EBAuth.useGrids ? "Yes" : "No";
    config["authorizedCollections"] = json.encode(EBAuth.authorizedCollections);
    config["authorizedMenuItems"] = json.encode(EBAuth.authorizedMenuItems);
    config["online"] = EBDatabase.online ? "Yes" : "No";
    config["defineVars"] = json.encode(EBDatabase.defineVars);
    await s.saveToDeviceConfig(json.encode(config), "${EBAuth.templateName!}.config");

    // Close Firestore collections
    for (String collectionName in EBDatabase.collectionList) {
      final EBCollection c = EBDatabase.collections[collectionName]!;
      for (var listener in c.firestoreListeners) {
        await listener.cancel();
      }
      EBDatabase.collections[collectionName]!.fsCollection = null;
    }
    await FirebaseFirestore.instance.terminate();

    // Switch to Offline
    EBDatabase.online = false;
    await EBDatabase.pref!.setString("online", "No");
    return false;
  }

  void addToMissingImageNames(Map<String, String?> doc) {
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
    //bool getError = false;
    //bool errorFound = false;
    final int nMissing = missingImageNames.length;
    if (nMissing == 0) return false;

    Uint8List? imageData;
    //int nErrors = 0;
    int nImages = 0;
    for (String name in missingImageNames) {
      nImages += 1;
      m.updateProgress("Downloading image $nImages of ${missingImageNames.length}");
      // getError = false;

      //try {
      imageData = await s.getFromOnline(name);
      //} catch (e, s) {
      //  m.logMsg("*** Error reading online photo $name");
      //  m.logMsg("Error: $e");
      //  m.logMsg("Trace: $s");
      //  nErrors += 1;
      //  getError = true;
      //  errorFound = true;
      //  m.logMsg("==== Read error during photo download");
      //}

      //if (!getError) {
      //try {
      await s.saveToDevicePhotos(imageData!, name);
      //} catch (e, s) {
      //  m.logMsg("*** Error saving photo $name to device");
      //  m.logMsg("Error: $e");
      //  m.logMsg("Trace: $s");
      //  nErrors += 1;
      //  errorFound = true;
      //  m.logMsg("==== Save error during photo download");
      //}
    }
    //if (nErrors > 10) break;
    //}
    missingImageNames = [];
    return false; //errorFound;
  }
}
