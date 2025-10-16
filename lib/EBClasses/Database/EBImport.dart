// @formatter:off
/*
 EBS2 Imports are done in 4 steps:
  - Parse classes are imported into Firestore collections, with url field added.
  - Missing photos are uploaded to Google Storage.
  - Missing URLs are set with size.
  - EBS2 markups are converted.
 The last 3 steps are driven by, and update the Firestore collections, and can be re-run.
*/

import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../Compiler/EBTypes.dart';
import '../Images/EBStorage.dart';
import 'EBDatabase.dart';
import 'EBDatabaseProcedures.dart';
import 'EBParse.dart';

class EBImport {
  // getMTEMarkup removed 2022-09-25. On backup if required.

  static Future<void> run(EBDirective directive) async {
    final importRow = EBDatabase.collections["Imports"]!.selectedRow();
    final notes = importRow["Notes"]!;

    if (notes.toLowerCase().startsWith("multiple")) {
      final selSave = EBDatabase.collections["EBImports"]!.selectedRowKey;
      final templatePrefix = importRow["TemplateName"];
      final List<String> parts = notes.split("\n");
      for (var part in parts as Iterable<String>) {
        if (part.startsWith("multiple")) continue;
        for (var row in EBDatabase.collections["Imports"]!.rows) {
          if (row["TemplateName"] == templatePrefix! + part) {
            print("--- $part found");
            EBDatabase.collections["Imports"]!.selectedRowKey = row["ImportID"];
            await run2(directive);
            continue;
          }
        }
      }
      EBDatabase.collections["EBImports"]!.selectedRowKey = selSave;
    } else {
      await run2(directive);
    }
  }

  static Future<void> run2(EBDirective directive) async {
    switch (directive["type"].toLowerCase()) {
      case "importcollections":
        await importCollections(directive);
        break;

      case "uploadimages":
        await uploadImages(directive);
        break;

      case "createurllist":
        await createUrlList(directive);
        break;

      case "seturls":
        await setURLs(directive);
        break;

      case "uploadaccountimages":
        await importAccountImages(directive);
        break;
    }
  }

  static Future<void> importCollections(EBDirective directive) async {
    // Revise to use selected row
    // Buttons from Display only
    final importRow = EBDatabase.collections["Imports"]!.selectedRow();
    final templateName = importRow["TemplateName"];
    final parseAccountID = importRow["ParseAccountID"];
    final parseTemplateID = importRow["ParseTemplateID"];

    // Image and markup field names
    final projectImageName = importRow["ProjectImageName"];
    final projectMarkupName = importRow["ProjectMarkupName"];
    final inspectionImageName = importRow["InspectionImageName"];
    final inspectionMarkupName = importRow["InspectionMarkupName"];
    final photoImageName = importRow["PhotoImageName"];
    final photoMarkupName = importRow["PhotoMarkupName"];

    // Import options
    final createProjects = (importRow["CreateProjects"] == "Yes");
    final createAreas = (importRow["CreateAreas"] == "Yes");
    final updateOnly = (importRow["UpdateOnly"] == "Yes");
    final photoLocns = (importRow["PhotoLocns"] == "Yes");

    final p = EBParse();
    p.templateName = importRow["TemplateName"];
    p.importArchived = importRow["ImportArchived"] == "Yes";
    p.createAreas = createAreas;
    p.projectFieldsNotUsed = "ProposalNumber,ProposalDate,SqFt,SqFtToDate,Membrane,Retest,VMG,VMGShipped,Status,LastVisit,";
    p.projectFieldsNotUsed += "Report,ProgressInvoice,ProgressInvoicePaid,FinalInvoice,FinalInvoicePaid,BriefNotes,InspectorNotes";
    if (!importRow.containsKey("ProjectNumbers")) importRow["ProjectNumbers"] = "";
    p.selectedProjectNumbers = importRow["ProjectNumbers"];
    if (!importRow.containsKey("ProjectNames")) importRow["ProjectNames"] = "";
    p.selectedProjectNames = importRow["ProjectNames"];

    // Check settings
    if (updateOnly) {
      log("*** Update only is not implemented");
      return;
    }
    if (updateOnly && p.selectedProjectNumbers!.isEmpty && p.selectedProjectNames!.isEmpty) {
      log("*** Missing project numbers or names for UpdateOnly");
      return;
    }

    if (p.selectedProjectNumbers!.isNotEmpty && p.selectedProjectNames!.isNotEmpty) {
      log("*** Enter update project numbers OR project names");
      return;
    }

    if (projectMarkupName!.isNotEmpty && projectImageName!.isEmpty) {
      log("*** Project Markup name defined without Project Image name ***");
      return;
    }

    if (photoMarkupName!.isNotEmpty && photoImageName!.isEmpty) {
      log("*** Photo Markup name defined without Photo Image name ***");
      return;
    }

    if (projectImageName!.isNotEmpty && !createProjects) {
      log("*** Project Image name entered when project create not selected ***");
      return;
    }

    if (updateOnly && templateName != "mte") {
      log("*** Update is implemented for mte only");
      return;
    }

    log("${DateTime.now()} Importing Collections for $templateName...");

    final n = 0;
    if (!updateOnly) {
      // Delete collections
      log("${DateTime.now()} Deleting collections...");
      if (createProjects) await EBDatabaseProcedures.deleteFirestoreCollection(templateName, "projects");
      await EBDatabaseProcedures.deleteFirestoreCollection(templateName, "inspections");
      if (createAreas) await EBDatabaseProcedures.deleteFirestoreCollection(templateName, "areas");
      await EBDatabaseProcedures.deleteFirestoreCollection(templateName, "photos");
    }

    // ----- Load Parse data into memory
    log("${DateTime.now()} Loading Parse data...");
    await p.load(parseTemplateID);

    var areasMsg = "";
    if (createAreas) areasMsg = "# areas=${p.areas.length}";
    final msg = "# projects=${p.projects.length}  # inspections=${p.inspections.length}  $areasMsg  # photos=${p.photos.length}";
    log("${DateTime.now()} Parse data loaded $msg");

    if (updateOnly) {
      // *** Not implemented
      // log("Updating $templateName database with projects ${p.selectedProjectNumbers}${p.selectedProjectNames}");
      // CollectionReference<EBDirective> fsProjects, fsInspections, fsPhotos;

      // log("${DateTime.now()} Adding ${p.projects.length} projects...");
      // fsProjects = FirebaseFirestore.instance.collection("appData").doc(templateName).collection("projects");
      // for (Map<String, String> row in p.projects) {
      //   fsProjects.doc(row["ProjectID"]).set(row);
      // }

      // log("${DateTime.now()} Adding ${p.inspections.length} inspections...");
      // fsInspections = FirebaseFirestore.instance.collection("appData").doc(templateName).collection("inspections");
      // for (Map<String, String> row in p.inspections) {
      //   fsInspections.doc(row["InspectionID"]).set(row);
      // }

      // log("${DateTime.now()} Adding ${p.photos.length} photos...");
      // fsPhotos = FirebaseFirestore.instance.collection("appData").doc(templateName).collection("photos");

      // String lastGroup = "";
      // for (Map<String, String> row in p.photos) {
      //   log(row);
      //   // Set @DisplayInGroupNumber and Remove photo group rows
      //   if (row["CellIdentifier"] == "GroupCell") {
      //     lastGroup = row["Description"].leadingDigits().toString();
      //   } else {
      //     row["@DisplayInGroupNumber"] = lastGroup;
      //     row["@GroupNumber"] = row["PhotoGroupNumber"];
      //     row.remove("CellIdentifier");
      //     row.remove("PhotoGroupNumber");
      //     row.remove("MapLocn");
      //     row.remove("Markup");
      //     fsPhotos.doc(row["PhotoID"]).set(row);
      //   }
      // }
    } else {
      if (createProjects) log("${DateTime.now()} Saving ${p.projects.length} projects...");
      if (createProjects) await EBDatabaseProcedures.createFirestoreCollection(templateName, "projects", "ProjectID", p.projects);

      log("${DateTime.now()} Saving ${p.inspections.length} inspections projects...");
      await EBDatabaseProcedures.createFirestoreCollection(templateName, "inspections", "InspectionID", p.inspections);

      if (createAreas) log("${DateTime.now()} Saving ${p.areas.length} areas...");
      if (createAreas) await EBDatabaseProcedures.createFirestoreCollection(templateName, "areas", "AreaID", p.areas);

      log("${DateTime.now()} Saving ${p.photos.length} photos...");
      await EBDatabaseProcedures.createFirestoreCollection(templateName, "photos", "PhotoID", p.photos);
      // int n = 0;
      // for (Map<String, String> row in p.photos) {
      //   print("--- $n. ${row["Markup"]}");
      // }
    }
    log("${DateTime.now()} Import completed.\n\n");
  }

  static Future<void> uploadImages(EBDirective directive) async {
    final importRow = EBDatabase.collections["Imports"]!.selectedRow();
    final dbName = importRow["TemplateName"];
    log("${DateTime.now()} Uploading missing images for $dbName");

    // Get list of online files
    log("${DateTime.now()} Getting list of online files...");

    EBStorage.bucketName = dbName;
    final s = EBStorage();
    var onlineFilenames = <String>[];
    onlineFilenames = await s.getFileListFromOnline();
    log("${DateTime.now()} # online files = ${onlineFilenames.length}");

    // Load _urlList.txt and create _urlListBack.txt
    final firstRun = true;
    Map<String, dynamic> urlList = {};
    if (!firstRun) {
      final temp = await s.getTextFromOnline("_urlList.txt");
      //urlList = json.decode(temp);
      urlList = Map<String, String>.from(json.decode(temp));
      log("${DateTime.now()} Loaded ${urlList.keys.length} URLs from _urlList.txt");

      await s.saveTextToOnline(json.encode(urlList), "_urlListBackup.txt");
      log("${DateTime.now()} _urlListBackup.txt created.");
    }
    CollectionReference<EBDirective> fsProjects;
    fsProjects = FirebaseFirestore.instance.collection("appData").doc(dbName).collection("projects");
    final missingNames = <String, String?>{};

    log("${DateTime.now()} Getting Projects image names...");
    // ======================================================
    String? storageName;
    Map<String, String?> row;
    // int n1 = 0;
    // await fsProjects.get().then((QuerySnapshot querySnapshot) {
    //   querySnapshot.docs.forEach((doc) {
    //     Map d = doc.data();
    //     row = {};
    //     for (String key in d.keys) {
    //       row[key] = d[key];
    //     }
    //     if (row.containsKey("RoofPlanImage")) {
    //       if (row["RoofPlanImage"].isNotEmpty) {
    //         storageName = row["ProjectID"] + ".jpg";
    //         if (!onlineFilenames.contains(storageName)) {
    //           n1 += 1;
    //           missingNames[storageName] = row["url"];
    //         }
    //       }
    //     }
    //   });
    // });
    // log("${DateTime.now()} $n1 Project images require upload");

    log("${DateTime.now()} Getting inspections image names...");
    // ============================================================
    CollectionReference<EBDirective> fsInspections;
    fsInspections = FirebaseFirestore.instance.collection("appData").doc(dbName).collection("inspections");
    var n2 = 0;
    await fsInspections.get().then((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        final d = doc.data();
        row = {};
        for (var key in d.keys) {
          row[key] = d[key];
        }
        if (row.containsKey("RoofPlanImage")) {
          if (row["RoofPlanImage"]!.isNotEmpty) {
            storageName = "${row["InspectionID"]!}.jpg";
            if (!onlineFilenames.contains(storageName)) {
              n2 += 1;
              missingNames[storageName!] = row["url"];
            }
          }
        }
      }
    });
    log("${DateTime.now()} $n2 Inspection images require upload");

    log("${DateTime.now()} Getting photos image names...");
    CollectionReference<EBDirective> fsPhotos;
    fsPhotos = FirebaseFirestore.instance.collection("appData").doc(dbName).collection("photos");
    var n3 = 0;
    await fsPhotos.get().then((QuerySnapshot querySnapshot) {
      for (var doc in querySnapshot.docs) {
        storageName = doc["PhotoID"] + ".jpg";
        if (!onlineFilenames.contains(storageName)) {
          n3 += 1;
          missingNames[storageName!] = doc["url"];
        }
      }
    });
    log("${DateTime.now()} $n3 Photo images require upload");

    // Upload missing images
    final nImages = missingNames.keys.length;
    if (nImages > 0) {
      log("${DateTime.now()} Uploading $nImages images...");
      String? url;
      Uint8List image;
      var n = 0;
      for (String name in missingNames.keys) {
        n += 1;

        url = missingNames[name];
        if (url == null) {
          log("${DateTime.now()} $n. $name is null");
          continue;
        }
        if (url.startsWith("size:")) {
          log("${DateTime.now()} $n. $name has Size");
          final iPt = url.indexOf(";");
          url = url.substring(iPt + 1);
        }
        log("${DateTime.now()} $n. Uploading $name");
        try {
          final response = await http.get(Uri.parse(url));
          image = response.bodyBytes;
          await s.saveToOnline(image, name);
          urlList[name] = url;
        } catch (e) {
          log("${DateTime.now()} $n. $name error $e");
        }
      }
    } else {
      log("${DateTime.now()} There are no missing images.");
    }

    // Update _urlList.txt
    if (nImages > 0) {
      log("${DateTime.now()} Saving ${urlList.keys.length} URLs to _urlList.txt");
      await s.saveTextToOnline(json.encode(urlList), "_urlList.txt");
      log("${DateTime.now()} _urlList.txt updated.");
    }
    log("${DateTime.now()} Missing image upload completed.");
  }

  static Future<void> createUrlList(EBDirective directive) async {
    // This method creates a Map of URLs for all photos in Google Storage
    // The Map is saved as a JSON string in file _urlList.txt in the account's Storage folder.
    // The previous _urlList.txt file is backed up as _urlListBackup.txt
    // It takes ~1 hour per 10,000 photos, and can be run incrementally.
    // And nMax is set to the number of URLs to be creating, including the loaded URLs from _urlList.txt
    // The urlList is then used in the setURL method

    // Load list of online files
    final importRow = EBDatabase.collections["Imports"]!.selectedRow();
    final dbName = importRow["TemplateName"];
    EBStorage.bucketName = dbName;
    final s = EBStorage();
    log("${DateTime.now()} Updating _urlList.txt...");
    log("${DateTime.now()} Getting list of online files...");
    final onlineFilenames = await s.getFileListFromOnline();
    log("${DateTime.now()} # online files = ${onlineFilenames.length}");
    String url;

    // Get existing _urlList.txt & create _urlListBackup.txt
    Map<String, String> urlList = {};
    final temp = await s.getTextFromOnline("_urlList.txt");
    //urlList = json.decode(temp);
    urlList = Map<String, String>.from(json.decode(temp));
    log("${DateTime.now()} Loaded ${urlList.keys.length} URLs");

    await s.saveTextToOnline(json.encode(urlList), "_urlListBackup.txt");
    log("${DateTime.now()} _urlListBackup.txt created.");

    var n = 0;
    final nMax = 200000; // Maximum number of URLs created, including previous values.
    for (var name in onlineFilenames) {
      n += 1;
      if (!urlList.containsKey(name)) {
        url = await s.getDownloadURL(name);
        urlList[name] = url;
      }
      if (n % 100 == 0) log("${DateTime.now()} $n. $name");
      if (n >= nMax) break;
    }
    // Save URLList to Storage
    log("${DateTime.now()} Saving ${urlList.keys.length} URLs to _urlList.txt");
    await s.saveTextToOnline(json.encode(urlList), "_urlList.txt");
    log("${DateTime.now()} Save completed.");
  }

  static Future<void> setURLs(EBDirective directive) async {
    // This method sets the URLs for inspection.SiteImage and photo.FileName using the _urlList.txt file created above.
    // Large Photos collections can crash this method.  Running under IOS simulator seems to be more successful.
    // Revisions may be required to allow partial/ incremental execution.
    final importRow = EBDatabase.collections["Imports"]!.selectedRow();
    final dbName = importRow["TemplateName"];

    // Get existing _urlList.txt
    EBStorage.bucketName = dbName;
    final s = EBStorage();
    final temp = await s.getTextFromOnline("_urlList.txt");
    final Map<String, String> urlList = Map<String, String>.from(json.decode(temp));
    log("${DateTime.now()} Loaded ${urlList.keys.length} URLs from _urlList.txt");

    String storageName;
    String? key;
    String? url;
    Map<String, String?> row;
    var rows = <Map<String, String?>>[];

    // ===== Get List of missing project site plan URLs
    CollectionReference<EBDirective> fsProjects;
    fsProjects = FirebaseFirestore.instance.collection("appData").doc(dbName).collection("projects");
    log("${DateTime.now()} Setting project Site Plan URLs...");
    var n = 0;
    await fsProjects.get().then((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        final d = doc.data();
        row = {};
        for (var key in d.keys) {
          row[key] = d[key];
        }
        if (row.containsKey("RoofPlanImage")) {
          url = row["RoofPlanImage"];
          //if ((url.isNotEmpty && !url.startsWith("http") && !url.startsWith("size")) || url.length == 0) {
          rows.add(row);
          //}
        }
      }
    });

    // ===== Update missing project Site Plan URLs
    n = 0;
    var nRows = rows.length;
    if (nRows > 0) {
      log("${DateTime.now()} Setting $nRows project.RoofPlanImage URLs...");
      for (row in rows) {
        n += 1;
        key = row["ProjectID"];
        storageName = "$key.jpg";
        row["RoofPlanImage"] = urlList[storageName];
        await fsProjects.doc(key).set(row);
        log("${DateTime.now()} $n. $storageName");
      }
    } else {
      log("${DateTime.now()} There are no missing project.SiteImage URLs");
    }

    // ===== Get List of missing inspection site plan URLs
    CollectionReference<EBDirective> fsInspections;
    fsInspections = FirebaseFirestore.instance.collection("appData").doc(dbName).collection("inspections");
    log("${DateTime.now()} Setting inspection Site Plan URLs...");
    n = 0;
    await fsInspections.get().then((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        final d = doc.data();
        row = {};
        for (var key in d.keys) {
          row[key] = d[key];
        }
        if (row.containsKey("RoofPlanImage")) {
          url = row["RoofPlanImage"];
          //if ((url.isNotEmpty && !url.startsWith("http") && !url.startsWith("size")) || url.length == 0) {
          rows.add(row);
          //}
        }
      }
    });

    // ===== Update missing inspection Site Plan URLs
    n = 0;
    nRows = rows.length;
    if (nRows > 0) {
      log("${DateTime.now()} Setting $nRows inspection.RoofPlanImage URLs...");
      for (row in rows) {
        n += 1;
        key = row["InspectionID"];
        storageName = "$key.jpg";
        row["RoofPlanImage"] = urlList[storageName];
        await fsInspections.doc(key).set(row);
        log("${DateTime.now()} $n. $storageName");
      }
    } else {
      log("${DateTime.now()} There are no missing inspection.RoofPlanImage URLs");
    }

    // ===== Get List of missing photo URLs
    rows = [];
    log("${DateTime.now()} Setting photo.FileName URLs...");
    CollectionReference<EBDirective> fsPhotos;
    fsPhotos = FirebaseFirestore.instance.collection("appData").doc(dbName).collection("photos");

    n = 0;
    await fsPhotos.get().then((QuerySnapshot querySnapshot) {
      log("${DateTime.now()} Loaded ${querySnapshot.docs.length} photos");
      final temp = [];
      for (var doc in querySnapshot.docs) {
        final d = doc.data() as Map<dynamic, dynamic>;
        row = {};
        for (var key in d.keys as Iterable<String>) {
          row[key] = d[key];
        }
        url = row["FileName"];
        url ??= "";
        // For some strange reason isNotEmpty on a 0 length string returns false ???
        //if ((url.isNotEmpty && !url.startsWith("http") && !url.startsWith("size")) || url.length == 0) {
        rows.add(row);
        //} else {
        //  print("===== Not added '$url' .  ${url.isNotEmpty}   ${url.length}");
        //}
      }
    });
    // ===== Update missing Photo URLs
    n = 0;
    nRows = rows.length;
    if (nRows > 0) {
      log("${DateTime.now()} Setting $nRows photo.FileName URLs...");
      for (row in rows) {
        n += 1;
        key = row["PhotoID"];
        storageName = "$key.jpg";
        row["FileName"] = urlList[storageName];
        await fsPhotos.doc(key).set(row);
        //if (n % 100 == 0) log("${DateTime.now()} $n. $storageName");
        log("${DateTime.now()} $n. $storageName");
      }
    } else {
      log("${DateTime.now()} There are no missing photo.FileName URLs");
    }
    log("${DateTime.now()} setURL completed.");
  }

  static Future<void> importAccountImages(EBDirective directive) async {
    final importRow = EBDatabase.collections["Imports"]!.selectedRow();
    final templateName = importRow["TemplateName"];
    final parseAccountID = importRow["ParseAccountID"];
    log("${DateTime.now()} Deleting $templateName.AccountImages...");
    await EBDatabaseProcedures.deleteFirestoreCollection(templateName, "accountimages");

    log("${DateTime.now()} Importing AccountImages to $templateName from Parse AccountID $parseAccountID...");
    final p = EBParse();
    await p.transferAccountImages(parseAccountID, templateName);
    log("${DateTime.now()} AccountImage completed.");
  }
}
