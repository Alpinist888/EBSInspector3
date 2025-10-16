// firstRun must be set true for a new import, and then set false for re-runs

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as im;
//import 'package:image_size_getter/image_size_getter.dart';
import 'package:parse_server_sdk/parse_server_sdk.dart';

import '../Compiler/EBTypes.dart';
import '../Images/EBStorage.dart';
import '../Other/EBAppController.dart';
import 'EBCollection.dart';
import 'EBDatabase.dart';
import 'EBDatabaseProcedures.dart';

class EBAccountImages extends ParseObject implements ParseCloneable {
  EBAccountImages() : super(_keyTableName);
  EBAccountImages.clone() : this();
  @override
  EBAccountImages clone(Map<String, dynamic> map) => EBAccountImages.clone()..fromJson(map);
  static const String _keyTableName = 'EBAccountImages';
  static const String keyName = 'objectId';
  String? get name => get<String>(keyName);
  set name(String? name) => set<String?>(keyName, name);
}

class EBProject extends ParseObject implements ParseCloneable {
  EBProject() : super(_keyTableName);
  EBProject.clone() : this();
  @override
  EBProject clone(Map<String, dynamic> map) => EBProject.clone()..fromJson(map);
  static const String _keyTableName = 'EBProject';
  static const String keyName = 'objectId';
  String? get name => get<String>(keyName);
  set name(String? name) => set<String?>(keyName, name);
}

class EBInspection extends ParseObject implements ParseCloneable {
  EBInspection() : super(_keyTableName);
  EBInspection.clone() : this();
  @override
  EBInspection clone(Map<String, dynamic> map) => EBInspection.clone()..fromJson(map);
  static const String _keyTableName = 'EBInspection';
  static const String keyName = 'objectId';
  String? get name => get<String>(keyName);
  set name(String? name) => set<String?>(keyName, name);
}

class EBPhoto extends ParseObject implements ParseCloneable {
  EBPhoto() : super(_keyTableName);
  EBPhoto.clone() : this();
  @override
  EBPhoto clone(Map<String, dynamic> map) => EBPhoto.clone()..fromJson(map);
  static const String _keyTableName = 'EBPhoto';
  static const String keyName = 'objectId';
  String? get name => get<String>(keyName);
  set name(String? name) => set<String?>(keyName, name);
}

class EBParseScripts {
  bool? trace = false;
  String logMessage = "";
  String? parseID = "";
  String? database = "";
  late List<Map<String, String?>> loadFilters;
  late List<String> onlineFilenames;
  Map<String, String>? urlList = {};
  bool onlineFilenamesLoaded = false;
  int? loadMax = 9999;

  void chkImportString(s) {
    var err = "";
    if (s.contains("*cr*")) err += "*cr* ";
    if (s.contains("*qt*")) err += "*qt* ";
    if (s.contains("*dqt*")) err += "*dqt* ";
    if (s.contains("%lt")) err += "%lt ";
    if (s.contains("%gt")) err += "%gt ";
    if (s.contains("%eq")) err += "%eq ";
    if (s.contains("%qt")) err += "%qt ";
    if (s.contains("%dqt")) err += "%dq ";
    if (s.contains("%cr")) err += "%cr ";
    if (s.contains("*pt*")) err += "*pt* ";
    if (s.contains("(null)")) {
      s = s.replaceAll("(null)", "");
    } //err += "(null) ";};
    if (s.contains("%20")) {
      s = s.replaceAll("%20", " ");
    } //err += " ";};
    if (s.contains("''")) {
      s = s.replaceAll("''", "'");
    } //err += "''";};
    if (s.contains("`")) err += "`";
    if (s.contains("'")) {
      s = s.replaceAll("'", "%qt");
    }
    if (s.contains('"')) {
      s = s.replaceAll("''", "%dqt");
    }
    if (err.isNotEmpty) print("================ Error = $err");
  }

  Map<String, String?> cvtXmlData(xml) {
    xml = xml.substring(1).trim();
    // Remove extra spaces found in ILD group rows
    xml = xml.replaceAll("' />\n <", "' />\n<").replaceAll("' />\n <", "' />\n<");
    final row = <String, String?>{};
    String? fieldName, fieldValue;
    List<String> parts = [];
    final List<String> fields = xml.split(" />\n<");
    if (fields.isNotEmpty) {
      fields[fields.length - 1] = fields[fields.length - 1].replaceAll(" />", "");
    }

    for (var n = 0; n < fields.length; n++) {
      parts = fields[n].split(" value='");
      fieldName = parts[0].trim();
      if (fieldName.length < 2) {
        print("******** Error $n ${fields[n]}");
        continue;
      }
      fieldValue = parts[1].substring(0, parts[1].length - 1).trim();
      chkImportString(fieldValue);
      row[fieldName] = fieldValue.toString();
    }
    return row;
  }

  void logMsg(String? msg) {
    var time = "${DateTime.now()}".substring(11);
    time = time.substring(0, time.indexOf("."));
    logMessage += "$time $msg\n";
    EBAppController.progressStreamControllers["ParseScriptLog"]!.add(logMessage);
  }

  void updateProgress(String msg) {
    // This function replaces the last line in the log with a revised progress message.
    // Remove last progress message
    final progressMessageList = logMessage.split("\n");
    progressMessageList.removeLast(); // Since the last lines ends with \n, there is an extra line in the list.
    progressMessageList.removeLast();
    logMessage = "${progressMessageList.join("\n")}\n";
    // Add new progress message
    logMsg(msg);
  }

  Future<void> loadOnlineFilenames() async {
    if (!onlineFilenamesLoaded) {
      EBStorage.bucketName = database;
      final s = EBStorage();
      onlineFilenames = await s.getFileListFromOnline();
      onlineFilenamesLoaded = true;
    }
  }

  Future<void> loadUrlList() async {
    urlList = {};
    EBStorage.bucketName = database;
    final s = EBStorage();
    var temp = "";
    if (!(await s.existsOnline("_urlList.txt"))) {
      urlList = {};
      return;
    }
    try {
      temp = await s.getTextFromOnline("_urlList.txt");
    } catch (e) {
      temp = "";
      logMsg("*** File _urlList.txt not found $e ***");
    }

    if (temp.isNotEmpty) {
      try {
        urlList = Map<String, String>.from(json.decode(temp));
        logMsg("# URLs loaded = ${urlList!.length}");
      } catch (e) {
        logMsg("*** loadUrlList() - JSON decode error $e ***");
        logMsg(temp);
        logMsg("");
      }
    }
  }

  Future<void> run(EBDirectives directives) async {
    var pSetDone = false;
    var terminated = false;
    bool pSetOkay() {
      if (!pSetDone) {
        logMsg("*** pSet directive required - procedure terminated ***");
      }
      terminated = !pSetDone;
      return pSetDone;
    }

    loadFilters = [];
    for (var directive in directives) {
      if (directive["action"] == "pexit") break;
      trace = false;
      if (directive.containsKey("trace")) trace = directive["trace"];
      switch (directive["action"]) {
        case "pset":
          parseID = directive["parseid"];
          database = directive["database"];
          pSetDone = true;
          onlineFilenamesLoaded = false;
          onlineFilenames = [];
          break;

        case "ploadfilter":
          // For ILD:  <pFilter field=ProjectNumber equalTo=ild/>
          loadFilters.add({"field": directive["field"], "equalTo": directive["equalto"]});
          logMsg("Filter added:  ${directive["field"]} = ${directive["equalto"]}");
          break;

        case "ploadmax":
          loadMax = directive["max"];
          break;

        case "pclearfilters":
          loadFilters = [];
          break;

        case "pload":
          if (pSetOkay()) await load(directive);
          break;

        case "pconvertphotogroups":
          if (pSetOkay()) convertPhotoGroups(directive["groups"]);
          break;

        case "puploadimages":
          if (pSetOkay()) await uploadImages(directive["field"]);
          break;

        case "pconvertmarkup":
          if (pSetOkay()) await convertMarkup(directive["field"]);
          break;

        case "pconvertphotolocns":
          if (pSetOkay()) convertPhotoLocns();
          break;

        case "pseturls":
          if (pSetOkay()) await setURLs(directive["field"]);
          break;

        case "pcheckurllist":
          await checkURLList();
          break;

        case "pupdateurllist":
          await updateURLList();
          break;

        case "pcreatefirestore":
          // Remove url field
          if (EBDatabase.collections.containsKey("Projects")) {
            final EBCollection projects = EBDatabase.collections["Projects"]!;
            logMsg("Setting ${projects.rows.length} Projects image sizes...");
            for (int nRow = 0; nRow < projects.rows.length; nRow++) {
              projects.rows[nRow].remove("url");

              for (int nRow = 0; nRow < projects.rows.length; nRow++) {
                projects.rows[nRow].remove("url");
                projects.selectedRowKey = projects.rows[nRow]["ProjectID"];
                await projects.setImageSize();
                projects.rows[nRow]["MarkupColor"] = "Red";
              }
            }
          }
          if (EBDatabase.collections.containsKey("Inspections")) {
            final EBCollection inspections = EBDatabase.collections["Inspections"]!;
            logMsg("Setting ${inspections.rows.length} Inspections image sizes...");
            for (int nRow = 0; nRow < inspections.rows.length; nRow++) {
              inspections.rows[nRow].remove("url");
              if (database!.startsWith("eleblanc") || database!.startsWith("roof1")) {
                if (inspections.rows[nRow].containsKey("RoofPlanImage")) {
                  inspections.rows[nRow].remove("RoofPlanImage");
                }
              }
              inspections.selectedRowKey = inspections.rows[nRow]["InspectionID"];
              await inspections.setImageSize();
              inspections.rows[nRow]["MarkupColor"] = "Red";
            }
          }
          if (EBDatabase.collections.containsKey("Photos")) {
            final EBCollection photos = EBDatabase.collections["Photos"]!;
            logMsg("Setting ${photos.rows.length} Photos image sizes...");
            for (int nRow = 0; nRow < photos.rows.length; nRow++) {
              photos.rows[nRow].remove("url");
              //photos.selectedRowKey = photos.rows[nRow]["PhotoID"];
              //await photos.setImageSize();
              photos.rows[nRow]["MarkupColor"] = "Red";
            }
          }

          final bool? createAreas = directive["createareas"];
          if (pSetOkay()) {
            final bool noProjects = directive["noprojects"];
            logMsg("Deleting Firestore collections...");
            if (!noProjects) await EBDatabaseProcedures.deleteFirestoreCollection(database, "projects");
            await EBDatabaseProcedures.deleteFirestoreCollection(database, "inspections");
            if (createAreas!) {
              await EBDatabaseProcedures.deleteFirestoreCollection(database, "areas");
            }
            await EBDatabaseProcedures.deleteFirestoreCollection(database, "photos");

            // Create collections
            if (!noProjects) {
              await EBDatabaseProcedures.createFirestoreCollection(database, "projects", "ProjectID", EBDatabase.collections["Projects"]!.rows);
            }
            await EBDatabaseProcedures.createFirestoreCollection(database, "inspections", "InspectionID", EBDatabase.collections["Inspections"]!.rows);
            if (createAreas) {
              await EBDatabaseProcedures.createFirestoreCollection(database, "areas", "AreaID", EBDatabase.collections["Areas"]!.rows);
            }
            await EBDatabaseProcedures.createFirestoreCollection(database, "photos", "PhotoID", EBDatabase.collections["Photos"]!.rows);

            var msg = "Collections created in $database:";
            if (!noProjects) msg += " ${EBDatabase.collections["Projects"]!.rows.length} projects,";
            msg += " ${EBDatabase.collections["Inspections"]!.rows.length} inspections,";
            if (createAreas) msg += " ${EBDatabase.collections["Areas"]!.rows.length} areas,";
            msg += " ${EBDatabase.collections["Photos"]!.rows.length} photos";
            logMsg(msg);
          }
          break;

        case "pupdatefirestore":
          if (pSetOkay()) {
            final bool noProjects = directive["noprojects"];
            if (!noProjects) {
              final fsProjects = FirebaseFirestore.instance.collection("appData").doc(database).collection("projects");
              for (var row in EBDatabase.collections["Projects"]!.rows) {
                await fsProjects.doc(row["ProjectID"]).set(row);
              }
            }

            final fsInspections = FirebaseFirestore.instance.collection("appData").doc(database).collection("inspections");
            for (var row in EBDatabase.collections["Inspections"]!.rows) {
              await fsInspections.doc(row["InspectionID"]).set(row);
            }

            final fsPhotos = FirebaseFirestore.instance.collection("appData").doc(database).collection("photos");
            for (var row in EBDatabase.collections["Photos"]!.rows) {
              await fsPhotos.doc(row["PhotoID"]).set(row);
            }

            var msg = "Collections updated in $database:";
            if (!noProjects) msg += " ${EBDatabase.collections["Projects"]!.rows.length} projects,";
            msg += " ${EBDatabase.collections["Inspections"]!.rows.length} inspections,";
            msg += " ${EBDatabase.collections["Photos"]!.rows.length} photos";
            logMsg(msg);
          }
          break;

        case "pmessage":
          logMsg(directive["message"]);
          break;

        case "puploadacctimages":
          if (pSetOkay()) {
            await uploadAccountImages(directive);
          }
          break;

        case "pexpect":
          final String? expected = directive["projects"];
          var result = "";
          var first = true;
          for (var project in EBDatabase.collections["Projects"]!.rows) {
            if (!first) result += ",";
            first = false;
            result += project["ProjectName"]!;
          }
          if (result != expected) {
            logMsg("*** Test error ***\n  Expected = $expected\n  Result       = $result");
          }
          break;

        case "plist":
          await pList(directive);
          break;

        case "pdeletestoragefiles":
          if (pSetOkay()) {
            EBStorage.bucketName = database;
            await loadOnlineFilenames();
            final bool? noWait = directive["nowait"];
            final nFileCount = onlineFilenames.length;
            if (nFileCount == 0) {
              logMsg("There are no Storage files to delete.");
            } else {
              logMsg("Deleting $nFileCount Storage files.");
              logMsg(""); // Row for progress messages
              final s = EBStorage();
              var n = 0;
              for (var fn in onlineFilenames) {
                n += 1;
                if (!fn.toLowerCase().contains("logo")) {
                  if (noWait!) {
                    unawaited(s.deleteOnline(fn));
                  } else {
                    await s.deleteOnline(fn);
                  }
                  updateProgress("    Deleting #$n of $nFileCount - $fn");
                }
              }
              onlineFilenames = await s.getFileListFromOnline();
            }
          }
          break;

        default:
          print("*** Invalid RunParseProcedure directive=$directive ***");
      }
      if (terminated) break;
    }
    logMsg("Parse Import completed.");
  }

  // ============================================ load()

  String? getUrl(var obj) {
    String? result = "";
    if (obj.containsKey("image")) result = obj["image"].url;
    return result;
  }

  Future<void> load(EBDirective directive) async {
    final bool? projectsOnly = directive["projectsonly"];
    final bool? inspectionsOnly = directive["inspectionsonly"];
    final bool? createAreas = directive["createareas"];

    logMsg("Loading Parse data...");
    EBDatabase.collections["Projects"]!.rows = [];
    EBDatabase.collections["Inspections"]!.rows = [];
    EBDatabase.collections["Photos"]!.rows = [];
    await Parse().initialize(
      "a3PjngX9q2BLbHsjCsfRtCb9GLewJtu15bSTFZEu",
      "https://parseapi.back4app.com/",
      clientKey: "i61ijd2XqxAoUHRV8JHpT9VIzXG2FXgoDqqHrnLc",
      debug: false,
      autoSendSessionId: true,
      registeredSubClassMap: <String, ParseObjectConstructor>{
        'EBProject': EBProject.new,
        'EBInspection': EBInspection.new,
        'EBPhoto': EBPhoto.new,
      },
    );

    Map<String, String?> project;
    Map<String, String?> inspection;
    Map<String, String?> area;
    Map<String, String?> photo;
    var nProjects = 0;
    var nInspections = 0;
    final nAreas = 0;
    var nPhotos = 0;
    final nTotalPhotos = 0;
    final queryBuilder1 = QueryBuilder<EBProject>(EBProject());
    queryBuilder1.setLimit(9999);
    queryBuilder1.whereEqualTo("TemplateID", parseID);
    queryBuilder1.whereNotEqualTo("Archived", "Yes");
    queryBuilder1.whereNotEqualTo("Deleted", "Yes");
    final response1 = await queryBuilder1.query();
    var n = 0;
    String? url;
    final nProjectCount = response1.results!.length;

    for (var proj in response1.results!) {
      n += 1;
      project = cvtXmlData(proj["xmlData"]);
      if (trace!) logMsg("Data convert trace:\nxmlData=\n${proj["xmlData"]}\nEBS3 project=\n$project\n");

      var archived = "No";
      if (proj.containsKey("Archived")) {
        if (proj["Archived"] == "Yes") archived = "Yes";
      }
      project["Archived"] = archived;
      if (project["Archived"] == null) project["Archived"] = "No";
      if (project["Archived"] == "Yes") continue;

      var matches = loadFilters.isEmpty; // If there are no filters, then all rows match

      for (var filter in loadFilters) {
        if (filter["equalTo"]!.toLowerCase() == "ild") {
          var nProj = 0;
          try {
            nProj = int.parse(project["ProjectNumber"]!.replaceAll("-", ""));
          } catch (e) {
            debugPrint("*** Invalid or missing project # '${project["ProjectNumber"]}' for ${project["ProjectName"]} $e - Not imported ***");
            //logMsg("*** Invalid or missing project # '${project["ProjectNumber"]}' for ${project["ProjectName"]} $e - Not imported ***");
            //logMsg("");
            continue;
          }

          //List<int> nProjs = [205810,205895,206013,206081,216689,216319,216634,216389,216766,216852,216431,216281];
          final nProjs = <int>[205810, 205895, 206013, 206081, 216689, 216319, 216634, 216389, 216431, 216281];
          if (nProj >= 216728 || nProjs.contains(nProj)) matches = true;
          //if (nProj >= 227014) matches = false;
          //if (nProj >= 237309) matches = false; // 589/ 1170/ 3092/ 58077
          //if (nProj >= 237618) matches = false; // 900/  +311
          //if (nProj >= 237820) matches = false; // 23-7900  +202
          // 24-8130  +310  +512
        } else {
          if (project[filter["field"]] == filter["equalTo"]) {
            matches = true;
            break;
          }
        }
      }
      if (!matches) continue;
      nProjects += 1;
      await Future.delayed(Duration(milliseconds: 200));
      updateProgress("Loading project #$nProjects of $nProjectCount:  ${project["ProjectName"]}");
      project["ProjectID"] = proj.objectId;
      url = getUrl(proj);
      if (url!.isNotEmpty) project["url"] = url;
      project.remove("Status");
      EBDatabase.collections["Projects"]!.rows.add(project);
      if (nProjects == loadMax) break;
      if (projectsOnly!) continue;

      // ---- Get matching inspections
      final queryBuilder2 = QueryBuilder<EBInspection>(EBInspection());
      queryBuilder2.setLimit(9999);
      queryBuilder2.whereEqualTo("ParentID", project["ProjectID"]);
      queryBuilder2.whereNotEqualTo("Deleted", "Yes");
      final response2 = await queryBuilder2.query();
      if (response2.results == null) continue;
      nInspections = 0;
      for (var ins in response2.results!) {
        nInspections += 1;
        inspection = cvtXmlData(ins["xmlData"]);
        inspection["InspectionID"] = ins.objectId;
        inspection["ProjectID"] = ins["ParentID"];

        // Set InspectionStatus for ILD
        if (inspection.containsKey("BreachCount")) {
          inspection["InspectionStatus"] = "Sent";
        }
        url = getUrl(ins);
        if (url!.isNotEmpty) inspection["url"] = url;
        EBDatabase.collections["Inspections"]!.rows.add(inspection);
        if (inspectionsOnly!) continue;

        // -------- Get matching photos
        final queryBuilder3 = QueryBuilder<EBPhoto>(EBPhoto());
        queryBuilder3.setLimit(9999);
        queryBuilder3.whereEqualTo("ParentID", inspection["InspectionID"]);
        queryBuilder3.orderByAscending("Seq");
        final response3 = await queryBuilder3.query();
        if (response3.results == null) continue;

        String? lastAreaID = "";
        for (var ph in response3.results!) {
          nPhotos += 1;
          photo = cvtXmlData(ph["xmlData"]);
          photo["PhotoID"] = ph.objectId;
          photo["@Seq"] = ph["Seq"].toString().padLeft(4, "0");
          if (createAreas!) {
            if (photo["CellIdentifier"] == "GroupCell") {
              area = {};
              area["AreaID"] = photo["PhotoID"];
              area["InspectionID"] = inspection["InspectionID"];
              area["AreaName"] = photo["Description"];
              area["SectionNumber"] = photo["SectionNumber"];
              area["AreaDescription"] = photo["AreaDescription"];
              area["MeasuringPoint1"] = photo["MeasuringPoint1"];
              area["MeasuringPoint2"] = photo["MeasuringPoint2"];

              area.remove("CellIdentifier");
              EBDatabase.collections["Areas"]!.rows.add(area);
              lastAreaID = area["AreaID"];
            } else {
              photo["AreaID"] = lastAreaID;
              photo.remove("CellIdentifier");
              url = getUrl(ph);
              if (url!.isNotEmpty) {
                photo["url"] = url;
              }
              EBDatabase.collections["Photos"]!.rows.add(photo);
            }
          } else {
            photo["InspectionID"] = inspection["InspectionID"];
            photo.remove("CellIdentifier");
            photo.remove("PhotoGroupNumber");
            url = getUrl(ph);
            if (url!.isNotEmpty) {
              photo["url"] = url;
            }
            EBDatabase.collections["Photos"]!.rows.add(photo);
          }
        }
      }
    }
    var msg = "Load completed:";
    msg += " ${EBDatabase.collections["Projects"]!.rows.length} projects,";
    msg += " ${EBDatabase.collections["Inspections"]!.rows.length} inspections,";
    if (createAreas!) msg += " ${EBDatabase.collections["Areas"]!.rows.length} areas,";
    msg += " ${EBDatabase.collections["Photos"]!.rows.length} photos";
    logMsg(msg);
  }

  // ============================================ convertPhotoGroups()
  void convertPhotoGroups(String? groupNames) {
    logMsg("Converting photo groups:");
    logMsg("  - $groupNames");
    logMsg(""); // Line for progress messages.
    var nPhoto = 0;
    final deleteRows = <int>[];
    //int seq = 0;
    var lastGroup = "1";
    for (var photo in EBDatabase.collections["Photos"]!.rows) {
      //logMsg("    === Processing ${photo["Seq"]} ${photo["CellIdentifier"]}");
      nPhoto += 1;

      if (!photo.containsKey("CellIdentifier")) {
        logMsg("   *** Invalid CellIdentifier in $photo ***");
        logMsg("");
        continue;
      }

      // Fixed photo group import
      var found = false;
      if (photo["CellIdentifier"] == "GroupCell") {
        final thisGroup = photo["Description"];
        var nGroup = 0;
        for (var groupName in groupNames!.split(",")) {
          nGroup += 1;
          // PROGRESS,ACTION ITEMS,OUTSTANDING ITEMS,COMPLETED ITEMS") {
          if (thisGroup!.toLowerCase() == groupName.toLowerCase()) {
            lastGroup = "$nGroup";
            found = true;
          }
        }
        if (!found) {
          logMsg("   *** Invalid Group Name = $thisGroup ***");
          logMsg("");
          lastGroup = "1";
        } else {
          //logMsg("   #$nPhoto. Group set to $thisGroup");
        }
        deleteRows.add(nPhoto);
      } else if (photo["CellIdentifier"] == "PhotoCell") {
        photo["@DisplayInGroupNumber"] = lastGroup;
        var g = photo["PhotoGroupNumber"];
        if (g != "1" && g != "2" && g != "3" && g != "4") g = "1";
        photo["@GroupNumber"] = g;
        //seq += 1;
        //photo["@Seq"] = seq.toString().padLeft(4, "0");
        photo.remove("CellIdentifier");
        photo.remove("PhotoGroupNumber");
        //photo.remove("Seq");
        updateProgress("    $nPhoto. Photo group set to $lastGroup");
      } else {
        logMsg("   *** Invalid CellIdentifer = ${photo["CellIdentifier"]}");
        logMsg("");
      }
    }
    //logMsg("   deleteRows = $deleteRows");
    //logMsg("   # of photos before deletes = ${EBDatabase.collections["Photos"].rows.length}");
    //logMsg("    Delete rows = $deleteRows");
    for (var n = deleteRows.length - 1; n >= 0; n--) {
      //logMsg("    Deleting ${deleteRows[n]}");
      EBDatabase.collections["Photos"]!.rows.removeAt(deleteRows[n] - 1); // n is 1 based. removeAt is 0 based.
    }
    //logMsg("   # of photos after deletes = ${EBDatabase.collections["Photos"].rows.length}");
    logMsg("    Photo groups created.");
  }

  // ============================================ uploadImages()
  Future<void> uploadImages(String field) async {
    var collectionName = field.split(".")[0];
    collectionName = EBDatabase.collectionsByReference[collectionName]!.collectionName;
    final keyName = EBDatabase.collections[collectionName]!.keyName;
    final fieldName = field.split(".")[1];
    EBStorage.bucketName = database;
    await loadOnlineFilenames();
    logMsg("# online files = ${onlineFilenames.length}");
    final s = EBStorage();

    // Load _urlList.txt and create _urlListBack.txt
    await loadUrlList(); // Crashes if no _urlList.txt file present
    await s.saveTextToOnline(json.encode(urlList), "_urlListBackup.txt");

    var nImages = 0;
    var nNew = 0;
    var nPrev = 0;
    var nMissing = 0;
    String storageName;
    String storageURL = "";

    // Get number of images and number of uploads required
    for (var row in EBDatabase.collections[collectionName]!.rows) {
      if (row.containsKey(fieldName)) {
        nImages += 1;
      }
    }

    logMsg("Uploading $nImages images for $field to $database...");
    if (nImages > 0) {
      logMsg("    # online files = ${onlineFilenames.length}");
      logMsg("    # urls in _urlList.txt = ${urlList!.keys.length}");
      logMsg(""); // Row for progress messages.

      String? url;
      Uint8List image;
      var n = 0;
      String type = "x";
      for (var row in EBDatabase.collections[collectionName]!.rows) {
        if (row.containsKey(fieldName)) {
          storageName = "${row[keyName]}.jpg";

          n += 1;
          url = row["url"] ?? "";

          try {
            // Three scenarios:
            //  - Not online - Upload and add to urlList
            //  - Online and in urlList - Set storageURL from URL list.
            //  - Online and not in urlList - Get the URL, add to urlList and set storageURL

            if (!onlineFilenames.contains(storageName)) {
              final response = await http.get(Uri.parse(url));
              image = response.bodyBytes;
              storageURL = await s.saveToOnline(image, storageName);
              onlineFilenames.add(storageName);
              urlList![storageName] = storageURL;
              nNew += 1;
              type = "1";
            } else if (urlList!.containsKey(storageName)) {
              storageURL = urlList![storageName]!;
              nPrev += 1;
              type = "2";
            } else {
              storageURL = await s.getDownloadURL(storageName);
              nMissing += 1;
              type = "3";
            }

            urlList![storageName] = storageURL;
            updateProgress("    Uploading #$n of $nImages - $storageName ($nNew new, $nPrev previous, $nMissing missing)");
          } catch (e) {
            logMsg("$n. $storageName *** Error $e ***");
            logMsg("");
          }
          row[fieldName] = storageURL;
          row.remove("url");
        }
      }
      // Update _urlList.txt
      await s.saveTextToOnline(json.encode(urlList), "_urlList.txt");
      logMsg("    _urlList.txt saved. ${urlList!.keys.length} URLs");
      if (!onlineFilenames.contains("_urlList.txt")) onlineFilenames.add("_urlList.txt");
    }

    logMsg("Upload completed");
  }

  // ============================================ convertMarkup()
  Future<void> convertMarkup(String field) async {
    // Sample EBS2 formats for MTE progress markups.
    //   v02.00 05400498SquareFill,Current 247,48;495,48;495,72;247,72
    //   v02.00 05400377RectFill,Yellow 243,218;421,218;421,145;430,145;430,228;243,228
    //   v02.00 05400377RectFill,Yellow 243,218;421,218;421,145;430,145;430,228;243,228//SquareFill,Yellow 302,141;357,141;357,153;302,153
    //   v02.00 05400372PolygonFill,Current 0,113;418,119;418,100;452,99;450,254;536,254;536,318;0,360

    var collectionName = field.split(".")[0];
    collectionName = EBDatabase.collectionsByReference[collectionName]!.collectionName;
    final fieldName = field.split(".")[1];

    // MRGNB
    final Map<String, List<dynamic>> styles = {};
    // styles["Progress"] = [4.0, "Red", "230.230.230", "Yes"];
    // styles["Red"] = [1.0, "Blue", "Red", "Yes"];
    // styles["Green"] = [1.0, "Blue", "Green", "Yes"];
    // styles["Yellow"] = [7.0, "Black", "Yellow", "Yes"];
    // styles["Black"] = [1.0, "Black", "Black", "Yes"];
    // styles["Pattern"] = [1.0, "Black", "Black", "Yes"];
    // styles["Urgent"] = [1.0, "Black", "Red", "Yes"];

    //print("cvtMarkup for $templateName $fieldName");
    // String templateName = "bha";
    // if (templateName.startsWith("roofasset")) {
    //                      lineWidth, lineColor, fillColor, transparent?
    // styles["Urgent"] = [1.0, "Black", "Red", "Yes"];
    // styles["Maintenance"] = [1.0, "Black", "Blue", "Yes"];
    // styles["Info"] = [1.0, "Black", "Yellow", "Yes"];
    // styles["Yellow"] = [7.0, "Blue", "Yellow", "No"];
    // styles["Progress"] = [1.0, "Black", "Yellow", "Yes"];
    // styles["Outline"] = [8.0, "Blue", "Clear", "Yes"];
    // styles["Blue"] = [2.0, "Black", "Blue", "Yes"];
    // styles["Red"] = [2.0, "Black", "Red", "Yes"];
    // styles["Green"] = [2.0, "Black", "Green", "Yes"];
    // } else if (templateName == "mte") {
    //   //                  lineWidth, lineColor, fillColor, transparent?
    //   styles["Red"] = [1.0, "Blue", "Red", "Yes"];
    //   styles["Green"] = [1.0, "Blue", "Green", "Yes"];
    //   styles["Yellow"] = [1.0, "Black", "Yellow", "Yes"];
    //   styles["Black"] = [1.0, "Black", "Black", "Yes"];
    //   styles["Pattern"] = [1.0, "Black", "Black", "Yes"];
    //   styles["Previous"] = [1.0, "Black", "Green", "Yes"];
    //   styles["Current"] = [1.0, "Black", "Yellow", "Yes"];
    // } else if (templateName == "ild") {
    //   //                      lineWidth, lineColor, fillColor, transparent?

    //   //print("-- Setting style for ild");
    // styles["Urgent"] = [1, "Black", "Red", "Yes"];
    // styles["Maintenance"] = [1, "Black", "Blue", "Yes"];
    // styles["Info"] = [1, "Black", "Yellow", "Yes"];
    // styles["Yellow"] = [7, "Blue", "Yellow", "No"];
    // styles["Progress"] = [1, "Black", "Yellow", "Yes"];
    // styles["Outline"] = [8, "Blue", "Clear", "Yes"];
    // styles["Blue"] = [2, "Black", "Blue", "Yes"];
    // styles["Red"] = [2, "Black", "Red", "Yes"];
    // styles["Green"] = [2, "Black", "Green", "Yes"];
    // // }

    // Jocelyn    lineWidth, lineColor, fillColor, Transparent, fillPattern, textColor, selectorColor

    styles["Completed"] = [1, "Black", "Green", "Yes"];
    styles["Insulated"] = [1, "Black", "LightGray", "Yes"];
    styles["Other"] = [1, "Black", "Purple", "Yes"];
    styles["Yellow"] = [1, "Black", "Yellow", "Yes"];
    styles["Progress"] = [1, "Black", "Yellow", "Yes"];
    styles["Outline"] = [8, "Blue", "Blue", "Yes"];
    styles["Blue"] = [4, "Blue", "Blue", "Yes"];
    styles["Urgent"] = [1, "Black", "Red", "Yes"];
    styles["Arial10"] = [2, "Clear", "Clear", "Yes"];
    styles["Arial14"] = [2, "Clear", "Clear", "Yes"];
    styles["Arial20"] = [2, "Clear", "Clear", "Yes"];
//EndEditRegion DrawingStyles

    String markup = "";
    List<Map<String, dynamic>> result;
    logMsg("Converting markup for $field...");
    for (var row in EBDatabase.collections[collectionName]!.rows) {
      if (!row.containsKey(fieldName)) continue;
      if (row[fieldName]!.isEmpty) continue;
      if (row[fieldName]!.length < 16) {
        row[fieldName] = "";
        await EBDatabase.collections[collectionName]!.update(Map.from(row));
        continue;
      }
      markup = row[fieldName]!;

      result = [];

      ///debugPrint("===== Markup = $markup"); // V02.00 05400405Polygon,Outline
      markup = markup.substring(7); // 05400405Polygon,Outline
      final width = int.parse(markup.substring(0, 4)); // 540
      final height = int.parse(markup.substring(4, 8)); // 405

      markup = markup.substring(8); // Polygon,Outline
      final List<String> markups = markup.split("//"); // ["Polygon,Outline"]
      final directives = <EBDirective>[];
      List<dynamic> style = [];

      //v02.00 05400405Arrow,Urgent 441,112;335,137//Arrow,Urgent 302,353;303,255
      var n = 0;
      //for (markup in markups as Iterable<String>) {
      ///debugPrint("----- $markups");
      for (markup in markups) {
        n += 1;

        ///debugPrint("--- $n $markup");
        final firstPart = markup.split(" ")[0]; // Polygon,Outline
        final objectType = firstPart.split(",")[0]; // Polygon
        String styleName = "";
        if (firstPart.split(",").length < 2) {
          //logMsg("Invalid markup = $markup");
          debugPrint("Invalid markup $markup");
          //continue;
          styleName = "Yellow";
        } else {
          styleName = firstPart.split(",")[1];
        }
        if (!styles.containsKey(styleName)) {
          logMsg("Invalid style '$markup'");
          logMsg("Must be in '$styles'");
          debugPrint("Invalid style '$styleName'");
          debugPrint("Must be in '$styles'");
          continue;
        }
        style = styles[styleName]!;
        if (markup.length == firstPart.length) continue;
        if (markup.length <= firstPart.length + 1) continue;

        ///debugPrint("=== Markup='$markup' FirstPart='$firstPart' ${firstPart.length}");
        final List<String> points = markup.substring(firstPart.length + 1).split(";");

        ///debugPrint("--- points = '$points'");
        if (points.isEmpty) continue;
        int x, y, x1, y1, x2, y2;
        final scale = 1000.0 / width;

        if (objectType == "Line" || objectType == "Arrow") {
          if (points.length < 2) continue;
          x1 = (double.parse(points[0].split(",")[0]) * scale).round();
          y1 = (double.parse(points[0].split(",")[1]) * scale).round();
          x2 = (double.parse(points[1].split(",")[0]) * scale).round();
          y2 = (double.parse(points[1].split(",")[1]) * scale).round();
          if (objectType == "Line") {
            result.add({
              "action": "drawline",
              "from": "$x1,$y1",
              "to": "$x2,$y2",
              "linewidth": 1.0,
              "linecolor": "Black",
              "fillcolor": "yellow",
              "opacity": style[3] == "Yes" ? 0.5 : 1.0
            });
          } else {
            final dir = <String, dynamic>{"action": "drawarrow", "from": "$x1,$y1", "to": "$x2,$y2"};
            //dir["style"] = "${styleName}_Markup";
            dir["linewidth"] = 2.0; //double.parse(style[0]) * 2.0;
            dir["linecolor"] = style[2];
            dir["fillcolor"] = style[2];
            dir["opacity"] = style[3] == "Yes" ? 0.5 : 1.0;
            dir["arrowlength"] = 10.0;
            dir["arrowindent"] = 3.0;
            dir["arrowwidth"] = 4.0;
            result.add(dir);
          }
        } else if (objectType == "SquareFill" || objectType == "RectFill") {
          // Set the upper left and lower right positions
          x1 = width;
          y1 = height;
          x2 = 0;
          y2 = 0;
          for (var point in points as Iterable<String>) {
            x = int.parse(point.split(",")[0]);
            y = int.parse(point.split(",")[1]);
            x1 = min(x1, x);
            y1 = min(y1, y);
            x2 = max(x2, x);
            y2 = max(y2, y);
          }
          x1 = (x1 * scale).round();
          y1 = (y1 * scale).round();
          x2 = (x2 * scale).round();
          y2 = (y2 * scale).round();
          result.add({
            "action": "drawrect",
            "from": "$x1,$y1",
            "to": "$x2,$y2",
            "linewidth": style[0],
            "linecolor": style[1],
            "fillcolor": style[2],
            "opacity": style[3] == "Yes" ? 0.5 : 1.0
          });
        } else if (objectType == "PolygonFill") {
          final scaledPoints = <String>[];
          for (var point in points as Iterable<String>) {
            //print("==== $point $scale $width");
            x = ((int.parse(point.split(",")[0])) * scale).round();
            y = ((int.parse(point.split(",")[1])) * scale).round();
            scaledPoints.add("$x,$y");
            //print("---- $x,$y");
          }
          result.add({
            "action": "drawpolygon",
            "points": scaledPoints.join(";"),
            "linewidth": style[0],
            "linecolor": style[1],
            "fillcolor": style[2],
            "opacity": style[3] == "Yes" ? 0.5 : 1.0
          });
        } else if (objectType == "CircleFill") {
          if (points.length == 2) {
            final String right = points[1]; // The second point indicates the radius.
            x1 = ((int.parse(points[0].split(",")[0])) * scale).round();
            y1 = ((int.parse(points[0].split(",")[1])) * scale).round();
            x2 = ((int.parse(points[1].split(",")[0])) * scale).round();
            final radius = (x2 - x1).round(); //36; //(int.parse(right.split(",")[0]) - x1) * scale.round();
            result.add({
              "action": "drawcircle",
              "center": "$x1,$y1",
              "radius": radius,
              "linewidth": 2.0,
              "linecolor": style[1],
              "fillcolor": style[2],
              "opacity": style[3] == "Yes" ? 0.5 : 1.0
            });
          }
        }
      }
      row[fieldName] = json.encode(result);
      await EBDatabase.collections[collectionName]!.update(Map.from(row));
    }
  }

  // ============================================ convertPhotoLocns()
  void convertPhotoLocns() {
    logMsg("Convert PhotoLocns...");
    logMsg(""); // Progress message row
    var n = 0;
    for (var row in EBDatabase.collections["Photos"]!.rows) {
      // This function converts the EBS2 MapLocn field to fields PhotoLocation and PhotoDirection
      String? markup;
      if (!row.containsKey("MapLocn")) {
        markup = "";
      } else if (!row["MapLocn"]!.startsWith("v02.00 ")) {
        markup = "";
      } else if (row["MapLocn"]!.length < 24) {
        markup = "";
      } else {
        markup = row["MapLocn"];
      }

      if (markup!.isNotEmpty) {
        final markupOriginal = markup;
        // "v02.00 06480589PhotoLocn,129 90,453";

        markup = markup.substring(7);
        // "06480589PhotoLocn,129 90,453";

        final width = int.parse(markup.substring(0, 4));
        final height = int.parse(markup.substring(4, 8));
        markup = markup.substring(8);
        // "PhotoLocn,129 90,453";

        final firstPart = markup.split(" ")[0];
        final secondPart = markup.split(" ")[1];
        // "PhotoLocn,129"

        final objectType = firstPart.split(",")[0];
        // "PhotoLocn

        final direction = firstPart.split(",")[1];
        // "129"

        final scale = 1000 / width;
        final x = (double.parse(secondPart.split(",")[0]) * scale).toStringAsFixed(0);
        final y = (double.parse(secondPart.split(",")[1]) * scale).toStringAsFixed(0);

        if (objectType == "PhotoLocn") {
          row["PhotoDirection"] = direction;
          row["PhotoLocation"] = "$x,$y";
        }
        row.remove("MapLocn");
        n += 1;
        updateProgress("    #$n. Converting $markupOriginal");
      }
    }
    logMsg("    UpdatePhotoLocns completed.");
  }

  // ============================================ setURLs()
  // This method sets image files to their Storage URLs, using _urlList.txt
  // Changes are made to in-memory collections.
  Future<void> setURLs(String field) async {
    var collectionName = field.split(".")[0];
    collectionName = EBDatabase.collectionsByReference[collectionName]!.collectionName;
    final keyName = EBDatabase.collections[collectionName]!.keyName;
    final fieldName = field.split(".")[1];
    logMsg("Setting URLs for $field...");

    // This method sets the URLs for image fields using the _urlList.txt file created when photos are uploaded.
    // Changes are in-memory only.
    // Get existing _urlList.txt
    EBStorage.bucketName = database;
    final s = EBStorage();
    String? storageName;
    String key;
    logMsg("$storageName");
    await loadUrlList();
    logMsg("Loaded ${urlList!.length}");
    //if (urlList.length > 0) {
    logMsg(""); // Row for progress messages
    var n = 0;
    for (var row in EBDatabase.collections[collectionName]!.rows) {
      if (row.containsKey(fieldName)) {
        n += 1;
        storageName = "${row[keyName]}.jpg";
        if (urlList!.containsKey(storageName)) {
          row[fieldName] = urlList![storageName];

          // Add the size: pref
          // final imageSize = ImageSizeGetter.getSize(MemoryInput(imageData));
          // final imageWidth = imageSize.width.toDouble();
          // final imageHeight = imageSize.height.toDouble();
          // final url2 = "size:$imageWidth,$imageHeight;PendingUpload:$fileName";

          if (row.containsKey("url")) row.remove("url");
          updateProgress("    #$n. setURL $storageName");
        } else {
          logMsg("     #$n. setURL $storageName *** Missing in _urlList.txt");
          logMsg("");
        }
      }
    }
    // } else {
    //   logMsg("There are no URLs in _urlList.txt");
    // }
  }

// ============================================ checkURLList()
  Future<void> checkURLList() async {
    logMsg("Checking URLList against Storage files...");

    EBStorage.bucketName = database;
    await loadUrlList();
    logMsg("    # urls in _urlList.txt = ${urlList!.keys.length}");
    await loadOnlineFilenames();
    logMsg("    # Storage files = ${onlineFilenames.length}");

    var n = 0;
    for (var fn in onlineFilenames) {
      if (fn.endsWith(".png")) continue; // AccountImage files are not in _urlList.txt
      if (fn.startsWith("_url")) continue;
      if (fn.length != 14) continue;
      if (!urlList!.containsKey(fn)) {
        n += 1;
        logMsg("    #$n. Missing $fn");
      }
    }
    if (n == 0) {
      logMsg("    No missing URLs.");
    }
  }

// ============================================ updateURLList()
  Future<void> updateURLList() async {
    logMsg("Updating URLList from $database Storage files...");

    EBStorage.bucketName = database;
    await loadUrlList();
    logMsg("    # urls in _urlList.txt = ${urlList!.keys.length}");
    await loadOnlineFilenames();
    logMsg("    # Storage files = ${onlineFilenames.length}");

    final nRequired = onlineFilenames.length;
    var n = 0;
    String storageUrl;

    final s = EBStorage();
    print("Starting");
    for (var fn in onlineFilenames) {
      n += 1;
      if (fn.endsWith(".png")) continue; // AccountImage files are not in _urlList.txt
      if (fn.startsWith("_url")) continue;
      if (fn.length != 14) continue;
      if (!urlList!.containsKey(fn)) {
        storageUrl = await s.getDownloadURL(fn);
        urlList![fn] = storageUrl;
        updateProgress("    $n of $nRequired added. $fn");
      }
    }
    // Update _urlList.txt
    await s.saveTextToOnline(json.encode(urlList), "_urlList.txt");
    logMsg("    _urlList.txt saved. ${urlList!.keys.length} URLs");
    if (!onlineFilenames.contains("_urlList.txt")) onlineFilenames.add("_urlList.txt");
  }

  im.DecodeInfo? getImageSize(Uint8List image) {
    final decoder = im.findDecoderForData(image);
    if (decoder == null) {
      return null;
    }
    return decoder.startDecode(image);
  }

  // ============================================ uploadAccountImages()
  Future<void> uploadAccountImages(EBDirective directive) async {
    logMsg("Importing AccountImages to $database...");

    await Parse().initialize(
      "a3PjngX9q2BLbHsjCsfRtCb9GLewJtu15bSTFZEu",
      "https://parseapi.back4app.com/",
      clientKey: "i61ijd2XqxAoUHRV8JHpT9VIzXG2FXgoDqqHrnLc",
      debug: false,
      autoSendSessionId: true,
      registeredSubClassMap: <String, ParseObjectConstructor>{
        'EBAccountImages': EBAccountImages.new,
      },
    );

    final queryBuilder = QueryBuilder<EBAccountImages>(EBAccountImages());
    queryBuilder.setLimit(100);
    queryBuilder.whereEqualTo("AccountID", "TWCMmCwh3m");
    //queryBuilder.whereEqualTo("AccountID", directive["parseid"]);
    final response = await queryBuilder.query();
    var n = 0;
    Uint8List image;
    EBStorage.bucketName = database;
    final s = EBStorage();
    String storageURL;
    final rows = <Map<String, String>>[];
    int width;
    int height;
    String? url;
    for (var row in response.results!) {
      final String fn = row["FileName"];
      if (fn.endsWith(".jpg") || fn.endsWith(".png")) {
        n += 1;
        logMsg("Transferring $fn...");
        url = row["image"].url;
        final response = await http.get(Uri.parse(url!));
        image = response.bodyBytes;
        storageURL = await s.saveToOnline(image, fn);

        final info = getImageSize(image)!;
        storageURL = "size:${info.width},${info.height};$storageURL";
        rows.add({"ImageID": "I$n", "FileName": fn, "url": storageURL});
      } else {
        logMsg("Skipped ${row["FileName"]}");
      }
    }
    await EBDatabaseProcedures.createFirestoreCollection(database, "accountimages", "ImageID", rows);
    logMsg("AccountImage transfer completed.");
  }

  Future<void> pList(EBDirective directive) async {
    //<pList projects(=), photos(=), storageFiles(l=No), urlList(l=No), markup(=), firestore(=), sqfLite(=) />
    if (directive["projects"] == null) directive["projects"] = "";
    if (directive["photos"] == null) directive["photos"] == "";
    if (directive["markup"] == null) directive["markup"] = "";

    if (directive["projects"].length > 0) {
      var msg = "PROJECTS:\n";
      if (directive["projects"].toLowerCase() == "all") {
        for (var project in EBDatabase.collections["Projects"]!.rows) {
          msg += "      $project\n";
        }
      } else {
        final List<String> fields = directive["projects"].split(",");
        for (var project in EBDatabase.collections["Projects"]!.rows) {
          var sRow = "";
          var first = true;
          for (var fld in fields as Iterable<String>) {
            if (!first) sRow += ",";
            first = false;
            sRow += "$fld: ${project[fld]}";
          }
          msg += "      $sRow\n";
        }
      }
      logMsg(msg);
    }

    if (directive["photos"].length > 0) {
      var msg = "PHOTOS:\n";
      if (directive["photos"].toLowerCase() == "all") {
        for (var photo in EBDatabase.collections["Photos"]!.rows) {
          msg += "      $photo\n";
        }
        logMsg(msg);
      } else {
        final List<String> fields = directive["photos"].split(",");
        String? value;
        for (var photo in EBDatabase.collections["Photos"]!.rows) {
          var sRow = "";
          var first = true;
          for (var fld in fields as Iterable<String>) {
            if (!first) sRow += ",";
            first = false;
            value = photo[fld];
            if (value != null) value = value.replaceAll("https://firebasestorage.googleapis.com/v0/b/ebs-inspector-2.appspot.com/o/", "");
            sRow += "$fld: $value";
          }
          msg += "      $sRow\n";
        }
        logMsg(msg);
      }
    }

    if (directive["storage"]) {
      EBStorage.bucketName = database;
      final s = EBStorage();
      await loadOnlineFilenames();
      var msg = "STORAGE FILES:\n";
      if (onlineFilenames.isEmpty) {
        msg += "    No files present.";
      } else {
        for (var fn in onlineFilenames) {
          msg += "      $fn\n";
        }
      }
      logMsg(msg);
    }

    if (directive["urllist"]) {
      EBStorage.bucketName = database;
      var msg = "_URLLIST.TXT:\n";
      final s = EBStorage();
      String? url;
      await loadUrlList();
      if (urlList!.isNotEmpty) {
        for (var key in urlList!.keys) {
          logMsg(key);
          url = urlList![key]!.replaceAll("https://firebasestorage.googleapis.com/v0/b/ebs-inspector-2.appspot.com/o/", "");
          url = url.replaceAll("alt=media&", "");
          if (url.length > 70) url = url.substring(0, 70);
          msg += "      $key: $url\n";
        }
      } else {
        msg += "    _urlList.txt does not exist.";
      }
      logMsg(msg);
    }

    if (directive["markup"].length > 0) {
      final String markupField = directive["markup"];
      var collectionName = markupField.split(".")[0];
      collectionName = EBDatabase.collectionsByReference[collectionName]!.collectionName;
      final fieldName = markupField.split(".")[1];
      String? markup;
      var msg = "MARKUP FIELD ${directive["markup"]}\n";
      var n = 0;
      for (var row in EBDatabase.collections[collectionName]!.rows) {
        if (row.containsKey(fieldName)) {
          markup = row[fieldName];
          if (markup!.startsWith("v02.00") && markup.length < 16) markup = "";
          if (markup.isNotEmpty) {
            n += 1;
            msg += "    #$n. $markup\n";
          }
        }
      }
      if (n == 0) msg += "    No markup.";
      logMsg(msg);
    }
  }
}
