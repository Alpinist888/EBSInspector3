import 'dart:async';
import 'dart:convert';
import 'dart:math';
//import 'dart:html';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as im;
import 'package:parse_server_sdk/parse_server_sdk.dart';

import '../Compiler/EBTypes.dart';
import '../Images/EBStorage.dart';
import 'EBAuth.dart';
import 'EBDatabaseProcedures.dart';

// ============= Parse classes EBAccountImages, EBProject, EBInspection and EBPhoto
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

im.DecodeInfo? getImageSize(Uint8List image) {
  final decoder = im.findDecoderForData(image);
  if (decoder == null) {
    return null;
  }
  return decoder.startDecode(image);
}

class EBParse {
  String? templateName;
  bool importArchived = false;
  bool createAreas = false;
  String projectNumbers = "";
  String projectNames = "";
  String projectFieldsNotUsed = "";
  String requiredArchivedProjects = "";
  String? selectedProjectNumbers = "";
  String? selectedProjectNames = "";
  List<Map<String, String?>> projects = [];
  List<Map<String, String?>> inspections = [];
  List<Map<String, String>> areas = [];
  List<Map<String, String?>> photos = [];
  List<String>? imageList;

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

  String? getUrl(var obj) {
    String? result = "";
    if (obj.containsKey("image")) result = obj["image"].url;
    return result;
  }

  Future<void> load(String? templateID) async {
    // 2022 Q4 Evals
    final imageSizes = <String, String>{};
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
    Map<String, String?> photo;
    var nProjects = 0;
    var nInspections = 0;
    var nPhotos = 0;
    final nTotalPhotos = 0;
    final queryBuilder1 = QueryBuilder<EBProject>(EBProject());
    queryBuilder1.setLimit(9999);
    queryBuilder1.whereEqualTo("TemplateID", templateID);
    if (!importArchived) queryBuilder1.whereNotEqualTo("Archived", "Yes");
    queryBuilder1.whereNotEqualTo("Deleted", "Yes");
    final response1 = await queryBuilder1.query();
    var n = 0;
    var nTotal = 0;

    for (var proj in response1.results!) {
      debugPrint("-- Project = ${proj["ProjectName"]}");
      n += 1;
      nTotal += 1;
      project = cvtXmlData(proj["xmlData"]);
      if (selectedProjectNumbers!.isNotEmpty) {
        if (!selectedProjectNumbers!.split(",").contains(project["ProjectNumber"])) continue;
      }
      if (selectedProjectNames!.isNotEmpty) {
        if (!selectedProjectNames!.split(",").contains(project["ProjectName"])) continue;
      }
      if (!project.containsKey("AssignedRep")) project["AssignedRep"] = "";
      //if (project["AssignedRep"].trim().isEmpty) continue;

      // RAM - Publix Evals - 2022 Q4 Evals only
      if (templateName == "roofassetPublixEval") {
        if (project.containsKey("ProjectName")) {
          if (project["ProjectName"] != "2022 Q4 Evals") continue;
        }
      }

      //if (project["ProjectName"] != "Jackson Middle School") continue;

      var archived = "No";
      if (proj.containsKey("Archived")) {
        if (proj["Archived"] == "Yes") archived = "Yes";
      }
      project["Archived"] = archived;
      if (project["Archived"] == null) project["Archived"] = "No";
      if (project["Archived"] == "Yes") continue;
      nProjects += 1;

      if (n % 100 == 0) {
        n = 0;
        print("${DateTime.now()} $nTotal projects");
      }
      project["ProjectID"] = proj.objectId;
      project["url"] = getUrl(proj);
      if (projectFieldsNotUsed.isNotEmpty) {
        for (var fld in projectFieldsNotUsed.split(",")) {
          project.remove(fld);
        }
      }
      if (!project.containsKey("RoofPlanMarkup")) project["RoofPlanMarkup"] = "";
      if (project["RoofPlanMarkup"]!.length <= 15) project["RoofPlanMarkup"] = "";
      if (project["RoofPlanMarkup"]!.isNotEmpty) {
        //print("======================= ${project["RoofPlanMarkup"]}");
        cvtMarkup(project, "RoofPlanMarkup");
      }

      projects.add(project);
      if (project.containsKey("RoofPlanMarkup")) {
        if (project["RoofPlanMarkup"]!.length > 15) {
          //print("========================= project.RoofPlanMarkup = ${project["RoofPlanMarkup"]} ${project["ProjectName"]}");
        }
      }

      // Get matching inspections
      final queryBuilder2 = QueryBuilder<EBInspection>(EBInspection());
      queryBuilder2.setLimit(9999);
      queryBuilder2.whereEqualTo("ParentID", project["ProjectID"]);
      queryBuilder2.whereNotEqualTo("Deleted", "Yes");
      final response2 = await queryBuilder2.query();
      if (response2.results == null) continue;
      nInspections = 0;
      for (var ins in response2.results!) {
        debugPrint("---- Inspection ${ins["InspectionNumber"]}");
        nInspections += 1;
        inspection = cvtXmlData(ins["xmlData"]);
        inspection["InspectionID"] = ins.objectId;
        inspection["ProjectID"] = ins["ParentID"];
        inspection["url"] = getUrl(ins);
        inspection.remove("ParentID");
        // inspections.add(inspection);
        if (!inspection.containsKey("RoofPlanMarkup")) inspection["RoofPlanMarkup"] = "";
        if (inspection["RoofPlanMarkup"]!.length == 15) inspection["RoofPlanMarkup"] = "";
        if (inspection["RoofPlanMarkup"]!.isNotEmpty) {
          cvtMarkup(inspection, "RoofPlanMarkup");
        }
        inspections.add(inspection);

        // Get matching photos
        final queryBuilder3 = QueryBuilder<EBPhoto>(EBPhoto());
        queryBuilder3.setLimit(9999);
        queryBuilder3.whereEqualTo("ParentID", inspection["InspectionID"]);
        queryBuilder3.orderByAscending("Seq");
        final response3 = await queryBuilder3.query();
        if (response3.results == null) continue;

        String lastAreaID;
        var lastGroup = "1";
        String? desc;

        for (var ph in response3.results!) {
          debugPrint("------ ${ph["PhotoID"]} ${ph["CellIdentifier"]} ${ph["PhotoNumber"]}");
          nPhotos += 1;
          photo = cvtXmlData(ph["xmlData"]);

          if (photo["FileName"] == null) photo["FileName"] = "";
          photo["PhotoID"] = ph.objectId;
          photo["InspectionID"] = ph["ParentID"];
          photo["@Seq"] = ph["Seq"].toString().padLeft(4, "0");
          if (!photo.containsKey("CellIdentifier")) {
            print("=== Invalid CellIdentifier in $photo");
            continue;
          }

          // Fixed photo group import
          // Set @DisplayInGroupNumber and Remove photo group rows
          ///print("--- ${photo["CellIdentifier"]}");
          if (photo["CellIdentifier"] == "GroupCell") {
            desc = photo["Description"];
            if (desc == "PROGRESS") {
              lastGroup = "1";
            } else if (desc == "ACTION ITEMS") {
              lastGroup = "2";
            } else if (desc == "OUTSTANDING ITEMS") {
              lastGroup = "3";
            } else if (desc == "COMPLETED ITEMS") {
              lastGroup = "4";
            } else {
              print("====== Invalid Desc = $desc");
              lastGroup = "1";
            }

            ///print("---- lastGroup set to $lastGroup");
          } else {
            photo["url"] = getUrl(ph);
            photo["@DisplayInGroupNumber"] = lastGroup;
            var g = photo["PhotoGroupNumber"];
            if (g != "1" && g != "2" && g != "3" && g != "4") g = "1";
            photo["@GroupNumber"] = g;
            photo.remove("CellIdentifier");
            photo.remove("PhotoGroupNumber");

            if (!photo.containsKey("Markup")) photo["Markup"] = "";
            if (photo["Markup"]!.length <= 15) photo["Markup"] = "";
            if (photo["Markup"]!.isNotEmpty) {
              //print("====== cvtMarkup ${project["ProjectName"]}  ${inspection["InspectionNumber"]}  ${photo["PhotoNumber"]}");
              cvtMarkup(photo, "Markup");
              //print(">>>>>> Converted: ${photo["Markup"]}");
            }

            if (photo.containsKey("Markup")) {
              //if (photo["Markup"].length > 15) print("-- photo.Markup = ${photo["Markup"]} ${project["ProjectName"]}");
            }

            if (!photo.containsKey("MapLocn")) photo["MapLocn"] = "";
            if (photo["MapLocn"]!.length <= 15) photo["MapLocn"] = "";

            //print("------ photo.MapLocn = ${photo["MapLocn"]}}");
            cvtPhotoLocnMarkup(photo);
            //print(">>>>>> ${photo["PhotoLocation"]}  ${photo["PhotoDirection"]}");

            photo.remove("MapLocn");
            photos.add(photo);

            //photo["Markup"] = ""; // No markup in bha
            //print("---- Seq=${photo["@Seq"]} DisplayInGroup=$lastGroup GroupNumber=${photo["@GroupNumber"]} PhotoNumber = ${photo["PhotoNumber"]}");
          }
        }
      }
    }
  }

  Future<void> transferAccountImages(String? accountID, String? templateName) async {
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

    final queryBuilder = QueryBuilder<EBAccountImages>(EBAccountImages());
    queryBuilder.setLimit(100);
    queryBuilder.whereEqualTo("AccountID", accountID);
    final response = await queryBuilder.query();
    var n = 0;
    Uint8List image;
    EBAuth.databaseName = templateName;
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
        print("Transferring $fn...");
        url = row["image"].url;
        final response = await http.get(Uri.parse(url!));
        image = response.bodyBytes;
        storageURL = await s.saveToOnline(image, fn);

        final info = getImageSize(image);
        rows.add({"ImageID": "I$n", "FileName": fn, "url": storageURL});
      } else {
        print("Skipped ${row["FileName"]}");
      }
    }
    await EBDatabaseProcedures.createFirestoreCollection(templateName, "accountimages", "ImageID", rows);
  }

  void cvtMarkup(Map<String, String?> row, String? fieldName) {
    // Sample EBS2 formats for MTE progress markups.
    //   v02.00 05400498SquareFill,Current 247,48;495,48;495,72;247,72
    //   v02.00 05400377RectFill,Yellow 243,218;421,218;421,145;430,145;430,228;243,228
    //   v02.00 05400377RectFill,Yellow 243,218;421,218;421,145;430,145;430,228;243,228//SquareFill,Yellow 302,141;357,141;357,153;302,153
    //   v02.00 05400372PolygonFill,Current 0,113;418,119;418,100;452,99;450,254;536,254;536,318;0,360
    var trace = false;
    if (row[fieldName] == "v02.00 05400405Arrow,Red 472,206;334,273//Arrow,Red 76,128;186,169//Arrow,Red 383,347;224,328//Arrow,Red 394,60") {
      trace = true;
    }
    if (trace) print("====== cvtMarkup $fieldName ${row[fieldName]}");
    Map<String, dynamic> styles;

    // RAM
    styles = {};
    //print("cvtMarkup for $templateName $fieldName");
    templateName = "aquacoast2";
    if (templateName!.startsWith("roofasset")) {
      //                      lineWidth, lineColor, fillColor, transparent?
      styles["Urgent"] = [1.0, "Black", "Red", "Yes"];
      styles["Maintenance"] = [1.0, "Black", "Blue", "Yes"];
      styles["Info"] = [1.0, "Black", "Yellow", "Yes"];
      styles["Yellow"] = [7.0, "Blue", "Yellow", "No"];
      styles["Progress"] = [1.0, "Black", "Yellow", "Yes"];
      styles["Outline"] = [8.0, "Blue", "Clear", "Yes"];
      styles["Blue"] = [2.0, "Black", "Blue", "Yes"];
      styles["Red"] = [2.0, "Black", "Red", "Yes"];
      styles["Green"] = [2.0, "Black", "Green", "Yes"];
    } else if (templateName == "mte") {
      //                  lineWidth, lineColor, fillColor, transparent?
      styles["Red"] = [1.0, "Blue", "Red", "Yes"];
      styles["Green"] = [1.0, "Blue", "Green", "Yes"];
      styles["Yellow"] = [1.0, "Black", "Yellow", "Yes"];
      styles["Black"] = [1.0, "Black", "Black", "Yes"];
      styles["Pattern"] = [1.0, "Black", "Black", "Yes"];
      styles["Previous"] = [1.0, "Black", "Green", "Yes"];
      styles["Current"] = [1.0, "Black", "Yellow", "Yes"];
    } else if (templateName == "ild") {
      //                      lineWidth, lineColor, fillColor, transparent?
      //print("-- Setting style for ild");
      styles["Urgent"] = [1, "Black", "Red", "Yes"];
      styles["Maintenance"] = [1, "Black", "Blue", "Yes"];
      styles["Info"] = [1, "Black", "Yellow", "Yes"];
      styles["Yellow"] = [7, "Blue", "Yellow", "No"];
      styles["Progress"] = [1, "Black", "Yellow", "Yes"];
      styles["Outline"] = [8, "Blue", "Clear", "Yes"];
      styles["Blue"] = [2, "Black", "Blue", "Yes"];
      styles["Red"] = [2, "Black", "Red", "Yes"];
      styles["Green"] = [2, "Black", "Green", "Yes"];
    } else if (templateName == "aquacoast2") {
      //                      lineWidth, lineColor, fillColor, transparent?
      styles["Red"] = [1.0, "Blue", "Red", "Yes"];
      styles["Green"] = [1.0, "Blue", "Green", "Yes"];
      styles["Yellow"] = [1.0, "Black", "Yellow", "Yes"];
      styles["Black"] = [1.0, "Black", "Black", "Yes"];
      styles["Blue"] = [1.0, "Black", "Blue", "Yes"];
      styles["White"] = [1.0, "Black", "White", "Yes"];
      styles["Progress"] = [1.0, "Black", "Yellow", "Yes"];
    }

    EBDirectives result;
    String? markup;

    if (!row.containsKey(fieldName)) return;
    if (row[fieldName]!.isEmpty) return;
    if (row[fieldName]!.length < 16) return;
    markup = row[fieldName];

    result = [];
    markup = markup!.substring(7);
    final width = int.parse(markup.substring(0, 4));
    final height = int.parse(markup.substring(4, 8));

    markup = markup.substring(8);
    final List<String> markups = markup.split("//");
    final directives = <EBDirective>[];
    List<String> style = [];

    //v02.00 05400405Arrow,Urgent 441,112;335,137//Arrow,Urgent 302,353;303,255
    var n = 0;
    for (markup in markups as Iterable<String>) {
      n += 1;
      final firstPart = markup.split(" ")[0];
      final objectType = firstPart.split(",")[0];
      final styleName = firstPart.split(",")[1];
      style = styles[styleName];
      if (markup.length == firstPart.length) continue;
      if (markup.length <= firstPart.length + 1) continue;
      final List<String> points = markup.substring(firstPart.length + 1).split(";");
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
          result.add({"action": "drawline", "from": "$x1,$y1", "to": "$x2,$y2", "linewidth": 1.0, "linecolor": "Black", "fillcolor": "yellow", "opacity": 1.0});
        } else {
          final dir = <String, dynamic>{"action": "drawarrow", "from": "$x1,$y1", "to": "$x2,$y2"};
          //dir["style"] = "${styleName}_Markup";
          dir["linewidth"] = 2.0; //double.parse(style[0]) * 2.0;
          dir["linecolor"] = style[2];
          dir["fillcolor"] = style[2];
          dir["opacity"] = 1.0;
          dir["arrowlength"] = 10.0; //10.0;
          dir["arrowindent"] = 3.0; //3.0;
          dir["arrowwidth"] = 4.0; //4.0;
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
        result.add({"action": "drawrect", "from": "$x1,$y1", "to": "$x2,$y2", "linewidth": 1.0, "linecolor": style[1], "fillcolor": style[2], "opacity": .5});
      } else if (objectType == "PolygonFill") {
        final scaledPoints = <String>[];
        for (var point in points as Iterable<String>) {
          //print("==== $point $scale $width");
          x = ((int.parse(point.split(",")[0])) * scale).round();
          y = ((int.parse(point.split(",")[1])) * scale).round();
          scaledPoints.add("$x,$y");
          //print("---- $x,$y");
        }
        result.add({"action": "drawpolygon", "points": scaledPoints.join(";"), "linewidth": 1.0, "linecolor": style[1], "fillcolor": style[2], "opacity": .5});
      } else if (objectType == "CircleFill") {
        final String right = points[1]; // The second points indicates the radius.
        x1 = ((int.parse(points[0].split(",")[0])) * scale).round();
        y1 = ((int.parse(points[0].split(",")[1])) * scale).round();
        x2 = ((int.parse(points[1].split(",")[0])) * scale).round();
        final radius = 36; //(int.parse(right.split(",")[0]) - x1) * scale.round();
        result.add(
            {"action": "drawcircle", "center": "$x1,$y1", "radius": radius, "linewidth": 1.0, "linecolor": style[1], "fillcolor": style[2], "opacity": 1.0});
      }
    }
    row[fieldName!] = json.encode(result);
    //print("+++ Markup saved to $fieldName\n .  ${row[fieldName]}");
  }

  void cvtPhotoLocnMarkup(Map<String, String?> row) {
    // This function converts the EBS2 MapLocn field to fields PhotoLocation and PhotoDirection
    String? markup;
    if (!row.containsKey("MapLocn")) return;
    if (!row["MapLocn"]!.startsWith("v02.00 ")) return;
    if (row["MapLocn"]!.length < 24) return;

    markup = row["MapLocn"];
    // "v02.00 06480589PhotoLocn,129 90,453";

    markup = markup!.substring(7);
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
  }
}
