// EBOffline.dart
//  This class processes directives that support offline use:
//  - dbDownload
//  - dySync
//  - dbMode
//  - dbStats
//  - dbLog
//  - dbDeviceFolder
//
// These directives are invoked from drawButton
//   <drawButton .... offlineScript >
//     <dbDownload ... />
//   </drawButton>

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../extensions.dart';
import '../Compiler/EBCompile.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Database/EBCollection.dart';
import '../Database/EBDatabase.dart';
import '../Images/EBStorage.dart';
import '../Other/EBAppController.dart';
import '../Other/EBUtil.dart';
import '../UI/EBForm.dart';
import 'EBDownload.dart';
import 'EBInitialize.dart';
import 'EBMessage.dart';
import 'EBOnlineMessage.dart';
import 'EBSqfLite.dart';
import 'EBUpload.dart';

class EBOffline {
  EBOffline();

  static Map<String, List<Map<String, String?>>> onlineCollections = {};
  final EBMessage m = EBMessage();
  final EBSqfLite sqf = EBSqfLite();
  EBOnlineMessage o = EBOnlineMessage();
  EBStorage s = EBStorage();

  static Future<bool> onlineExists(String collectionName, String keyValue) async {
    final fsCollection = FirebaseFirestore.instance.collection("appData").doc(EBAuth.templateName).collection(collectionName.toLowerCase());
    final docRef = fsCollection.doc(keyValue);
    final docSnapshot = await docRef.get(GetOptions(source: Source.server)); // Fetch metadata only
    return docSnapshot.exists;
  }

  static Future<void> loadOnlineCollection(String collectionName) async {
    // onlineCollections is used in Sync download and deleteUnassigned
    final EBCollection c = EBDatabase.collections[collectionName]!;

    onlineCollections[collectionName] = [];
    // This is used when the Projects collection is filtered, such as ILD filtering to AssignedRep
    Map<String, String?> row;
    final fsCollection = FirebaseFirestore.instance.collection("appData").doc(EBAuth.templateName).collection(collectionName.toLowerCase());
    var query = fsCollection.limit(9999);

    // If there are no filters, load all documents
    EBDatabase.isFiltered = false;
    if (EBDatabase.collections.containsKey("Projects")) {
      if (EBDatabase.collections["Projects"]!.filterDirectives.isNotEmpty) {
        EBDatabase.isFiltered = true;
      }
    }
    if (!EBDatabase.isFiltered) {
      // No filters - Load all documents
      await query.get().then((querySnapshot) {
        for (var doc in querySnapshot.docs) {
          row = {};
          for (var key in doc.data().keys) {
            row[key] = doc.data()[key];
          }
          onlineCollections[collectionName]!.add(row);
        }
      });
      return;
    }

    // Load filtered collections
    if (!c.isChild) {
      if (collectionName == "Projects") {
        // Add Projects filters to the query
        String fieldName;
        String equalTo;
        for (EBDirective directive in c.filterDirectives) {
          fieldName = "";
          if (directive.containsKey("field")) fieldName = directive["field"];
          if (fieldName.isNotEmpty) {
            equalTo = EBDatabase.evaluate(directive["equalto"])!;
            if (equalTo.isNotEmpty) {
              query = query.where(fieldName, isEqualTo: equalTo);
            }
          }
        }
      }

      await query.get().then((querySnapshot) {
        for (var doc in querySnapshot.docs) {
          row = {};
          for (var key in doc.data().keys) {
            row[key] = doc.data()[key];
          }
          onlineCollections[collectionName]!.add(row);
        }
      });
    } else {
      // child collection - Query rows for each parent
      for (Map<String, String?> parentRow in c.parent!.rows) {
        final query = fsCollection.where(c.parent!.keyName!, isEqualTo: parentRow[c.parent!.keyName]);

        await query.get().then((querySnapshot) {
          for (var doc in querySnapshot.docs) {
            row = {};
            for (var key in doc.data().keys) {
              row[key] = doc.data()[key];
            }
            onlineCollections[collectionName]!.add(row);
          }
        });
      }
    }
  }

  String findPhoto(String photoName) {
    // findPhoto(name) returns a photo's project name, inspection number and photo number
    // Used in error messages.
    var desc = "";
    for (var photo in EBDatabase.collections["Photos"]!.rows) {
      if (photo["FileName"]!.filenameFromUrl() == photoName) {
        for (var inspection in EBDatabase.collections["Inspections"]!.rows) {
          if (inspection["InspectionID"] == photo["InspectionID"]) {
            for (var project in EBDatabase.collections["Projects"]!.rows) {
              if (project["ProjectID"] == inspection["ProjectID"]) {
                desc = "${project["ProjectName"]} - ${inspection["InspectionNumber"]} - ${photo["PhotoNumber"]}";
                return desc;
              }
            }
          }
        }
      }
    }
    return "";
  }

  // dbLoadOffline() - Loads the database from sqfLite tables
  Future<void> dbLoadOffline() async {
    m.logMsg("Loading from device database:");
    for (String? collectionName in EBDatabase.collectionList) {
      EBDatabase.collections[collectionName]!.rows = await EBDatabase.sqfLite.queryAllExceptDeleted(collectionName);
      m.logMsg("  - ${EBDatabase.collections[collectionName]!.rows.length} $collectionName documents loaded");
    }
    appController.reloadApp();
  }

  Future<void> addToActiveSyncs() async {
    // Updates settings.Offline document
    // - Adds current user to ActiveSyncs that is displayed at top of Admin menu.
    // - Adds current user to Admin sync log that has start and end time for each sync.

    final String userName = EBAuth.userCredentials["FullName"]!;
    final fsCollection = FirebaseFirestore.instance.collection("appData").doc(EBAuth.templateName).collection("settings");

    final docRef = fsCollection.doc("S5");

    final docSnapshot = await docRef.get();

    if (!docSnapshot.exists) {
      print("Offline document does not exist.");
      return;
    }

    final data = docSnapshot.data()!;
    final currentSyncs = (data["ActiveSyncs"] ?? "") as String;

    final syncList = currentSyncs.split(",").map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final Map<String, String> updatedDoc = {};
    if (!syncList.contains(userName)) {
      syncList.add(userName);
      final updatedSyncs = syncList.join(", ");
      updatedDoc["ActiveSyncs"] = updatedSyncs;
    }

    String adminLog = (data["AdminSyncLog"] ?? "") as String;
    final String time = DateFormat('MMM dd - hh:mm a').format(DateTime.now()).replaceAll(' AM', 'am').replaceAll(' PM', 'pm');
    adminLog += "$time  Sync Started by $userName\n";
    updatedDoc["AdminSyncLog"] = adminLog;
    await docRef.set(updatedDoc, SetOptions(merge: true));
  }

  Future<void> removeFromActiveSyncs() async {
    final String userName = EBAuth.userCredentials["FullName"]!;
    final fsCollection = FirebaseFirestore.instance.collection("appData").doc(EBAuth.templateName).collection("settings");

    final docRef = fsCollection.doc("S5");

    final docSnapshot = await docRef.get();

    if (!docSnapshot.exists) {
      print("Offline document does not exist.");
      return;
    }

    final data = docSnapshot.data()!;
    final currentSyncs = (data["ActiveSyncs"] ?? "") as String;
    final syncList = currentSyncs.split(",").map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final Map<String, String> updatedDoc = {};

    if (syncList.contains(userName)) {
      syncList.remove(userName);
      final updatedSyncs = syncList.join(", ");
      updatedDoc["ActiveSyncs"] = updatedSyncs;
    }

    String adminLog = (data["AdminSyncLog"] ?? "") as String;
    final String time = DateFormat('MMM dd - hh:mm a').format(DateTime.now()).replaceAll(' AM', 'am').replaceAll(' PM', 'pm');
    adminLog += "$time  Sync Completed by $userName\n";
    updatedDoc["AdminSyncLog"] = adminLog;
    await docRef.set(updatedDoc, SetOptions(merge: true));
  }

  Future<void> run(script) async {
    try {
      await run2(script);
    } catch (e, stackTrace) {
      m.logMsg("*** Error During Offline operation");
      m.logMsg("Error: $e");
      m.logMsg("Trace: $stackTrace");
      m.logMsg("This may be due to connection loss");
      m.logMsg("Please re-try.  If the problem persists, please contact:");
      m.logMsg("support@ebusiness-Solutions.ca or 905-510-4780");
    }
  }

  Future<void> run2(script) async {
    // List<Map<String, String>>
    EBMessage.o = o;

    for (var directive in script as Iterable) {
      switch (directive["action"]) {
        case "dbdevicefolder":
          var folder = EBDatabase.deviceDocuments;
          folder = folder.replaceAll("Devices/", "Devices/\n    ");
          folder = folder.replaceAll("data/Containers/Data/Application/", "\n    data/Containers/Data/Application/\n    ");
          m.logMsg("dbDeviceFolder:\n    $folder");
          break;

        case "dbmessage":
          m.logMsg(directive["message"]);
          break;

        case "dbofflineinitialize":
          m.logMsg("Initializing device database...");
          final EBInitialize init = EBInitialize();
          init.m = m;
          init.s = s;
          await init.initialize();
          await dbLoadOffline();
          m.logMsg("Initialize completed.");
          break;

        case "dbsync":
          await addToActiveSyncs();

          // Upload

          m.logMsg("Upload started");
          final EBUpload upload = EBUpload();
          upload.m = m;
          upload.s = s;
          await upload.upload();
          m.logMsg("Upload completed");

          // Download
          m.logMsg("Download started");
          final EBDownload dl = EBDownload();
          dl.m = m;
          dl.s = s;
          dl.uploadIDs = upload.uploadIDs;
          await dl.download(directive);
          m.logMsg("Download completed");
          await removeFromActiveSyncs();
          break;

        case "dbupload":
          m.logMsg("Upload started");
          final EBUpload upload = EBUpload();
          upload.m = m;
          upload.s = s;
          await upload.upload();
          m.logMsg("Upload completed.");
          break;

        case "dbdownload":
          m.logMsg("Download started");
          final EBDownload dl = EBDownload();
          dl.m = m;
          dl.s = s;
          await dl.download(directive);
          break;

        case "dbdownloadtemplates":
          m.logMsg("Downloading template...");
          final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(EBAuth.templateName);
          final templateDoc = await fsTemplate.get();
          String templateSource = templateDoc.data()![EBAuth.templateSourceField]!;

          m.logMsg("Compiling template...");
          final compileOkay = await EBCompile.compile(templateSource);
          if (!compileOkay) {
            String msg = "Compile errors in template ${EBAuth.templateName} Build ${EBAuth.buildNumber}:\n";
            var nErr = 0;
            for (var err in EBCompile.compileErrors as Iterable<String>) {
              if (err.isNotEmpty) {
                nErr += 1;
                if (nErr < 11) msg += "${err.replaceAll("---", "").replaceAll(" ***", "")}\n";
              }
            }
            msg += "\nPlease contact support@eBusiness-Solutions.ca or (905) 510-4780\n";
            m.logMsg(msg);
          } else {
            await s.saveToDeviceTemplates(templateSource, "${EBAuth.templateName}.template");
            final fsTemplate = FirebaseFirestore.instance.collection("templates").doc("offlineLaunch");
            final templateDoc = await fsTemplate.get();
            templateSource = templateDoc.data()![EBAuth.templateSourceField];
            await s.saveToDeviceTemplates(templateSource, "offlineLaunch.template");

            await s.saveToDeviceTemplates(EBDatabase.templatesForIncludes["components"]!, "components.template");
            m.logMsg("Template saved");
          }
          break;

        case "dbdeleteunassigned":
          m.logMsg("Delete Unassigned started");
          final EBUpload upload = EBUpload();
          upload.m = m;
          upload.s = s;
          await upload.deleteUnassigned(directive);
          m.logMsg("Delete Unassigned completed.");
          break;

          // m.logMsg("Checking for re-assigned projects");

          // String fld = "AssignedRep";
          // if (directive["assignedfield"]!.isNotEmpty) {
          //   fld = EBDatabase.evaluate(directive["assignedfield"])!;
          // }

          // final fsProjects = FirebaseFirestore.instance.collection("appData").doc(EBAuth.templateName).collection("projects");

          // final EBCollection projects = EBDatabase.collections["Projects"]!;
          // final userFullName = EBAuth.userCredentials["FullName"];

          // for (int n = 0; n < projects.rows.length; n++) {
          //   // Device project
          //   final Map<String, String?> deviceProject = projects.rows[n];

          //   // FS project
          //   String currentAssignment = "";
          //   final docSnapshot = await fsProjects.doc(deviceProject["ProjectID"]).get();
          //   if (docSnapshot.exists) {
          //     final firestoreProject = docSnapshot.data();
          //     currentAssignment = firestoreProject![fld];
          //   }

          //   if (currentAssignment != userFullName) {
          //     m.logMsg("Deleting project ${deviceProject["ProjectNumber"]} ${deviceProject["ProjectName"]}");
          //     m.logMsg(userFullName!.isEmpty ? "- Unassigned" : "Re-Assigned to ${deviceProject[fld]}");
          //     await projects.delete(deviceProject);
          //   }
          // }
          break;

        case "dbmode":
          if (directive["online"]) {
            final isConnected = await EBUtil.isConnected();
            if (!isConnected) {
              m.logMsg("Internet connection required.");
              return;
            }
            await EBDatabase.pref!.setString("online", "Yes");
            m.logMsg("Please close, re-launch and login.");
          } else if (directive["offline"]) {
            for (String? collectionName in EBDatabase.collectionList) {
              EBDatabase.collections[collectionName]!.fsCollection = null;
            }
            await FirebaseFirestore.instance.terminate();
            EBDatabase.online = false;
            await EBDatabase.pref!.setString("online", "No");
            await dbLoadOffline();

            // Initiate template change listener
            await EBDatabase.authenticateFirestore();
            await appController.init();
          }
          break;

        case "dbofflineclear":
          final template = FirebaseFirestore.instance.collection("appData").doc(EBAuth.templateName);
          final EBCollection projects = EBDatabase.collections["Projects"]!;
          Map<String, String?> project = {};

          for (int n = projects.rows.length - 1; n >= 0; n--) {
            project = projects.rows[n];
            m.logMsg("Deleting project ${project["ProjectName"]}");

            // Set Firestore project.Offline to No.
            await template
                .collection("projects")
                .doc(project["ProjectID"])
                .set({"Offline": "No", "LockedBy": "", "LockedByDateTime": ""}, SetOptions(merge: true));

            // Delete the project and child docs.
            await projects.delete(projects.rows[n]);
          }
          m.logMsg("Projects deleted");
          break;

        case "uploadpdf":
          final Uint8List? pdfBytes = await EBUtil.pickPdfForUpload();
          final String fileName = "_${EBUtil.generateKey()}.pdf";
          if (pdfBytes!.isNotEmpty) {
            final url = await s.saveToOnline(pdfBytes, fileName);
            EBForm.formData[directive["name"]] = url;
          }
          break;

        default:
          m.logMsg("Invalid directive");
      }
    }
  }
}
