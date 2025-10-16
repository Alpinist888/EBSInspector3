// @formatter:off

/*
DESIGN NOTES:
- Possible improvement to logic & efficiency by having a directive type in the dictionary?

DOCUMENTATION:
- EBExecute processes a directive, passed as a Map, for forms and repordrawMapts.
- For forms, the input widgets are generated (labels, textBoxes, etc)
- For reports, the PDF content is generated.
- This class implements the logic for:
  - Statements, such as <Define />, <if> and <repeat> are processed in this class.
  - Cursor moves are pro
*/

import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:translator/translator.dart';

//import 'package:geocoding/geocoding.dart';

//import '../codemirror_vm.dart' if (dart.library.js) '../codemirror.dart';
import '../../extensions.dart';
import '../Compiler/EBCompile.dart';
import '../Compiler/EBDictionary.dart';
import '../Compiler/EBPreprocess.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Database/EBCollection.dart';
import '../Database/EBDatabase.dart';
//import '../Database/EBDatabaseScripts.dart';
import '../Database/EBDatabaseScripts.dart';
import '../Database/EBImport.dart';
import '../Database/EBParseScripts.dart';
import '../Images/EBDraw.dart';
import '../Images/EBMarkup.dart';
import '../Images/EBMarkupMenu.dart';
import '../Other/EBAppController.dart';
import '../Other/EBFlutterTest.dart';
import '../Other/EBReport.dart';
import '../Other/EBReportViewer.dart';
import '../Other/EBRunCode.dart';
import '../Other/EBUtil.dart';
import '../form_control_widgets/button.dart';
import '../form_control_widgets/calendar_button.dart';
import '../form_control_widgets/checkbox.dart';
import '../form_control_widgets/combobox.dart';
import '../form_control_widgets/image_rotate.dart';
import '../form_control_widgets/image_upload.dart';
import '../form_control_widgets/image_widget.dart';
import '../form_control_widgets/label.dart';
import '../form_control_widgets/list.dart';
import '../form_control_widgets/lookup_button.dart';
import '../form_control_widgets/markdown_widget.dart';
import '../form_control_widgets/memo_control.dart';
import '../form_control_widgets/memo_display.dart';
import '../form_control_widgets/memo_options_button.dart';
import '../form_control_widgets/options_button.dart';
import '../form_control_widgets/pdf_viewer.dart';
import '../form_control_widgets/progress_bar.dart';
import '../form_control_widgets/progress_memo.dart';
import '../form_control_widgets/progress_message.dart';
import '../form_control_widgets/signature_button.dart';
import '../form_control_widgets/signature_clear_button.dart';
import '../form_control_widgets/textbox.dart';
import 'EBForm.dart';
import 'EBList.dart';
import 'EBTabBar.dart';
//import 'package:image_size_getter/image_size_getter.dart';

class EBExecute {
  static String? generationType; // "Form" or "Report"
  static late Map<String, dynamic> setValues;
  static bool ifCondition = false;
  static bool lastIfResult = false;
  static late Map<String, dynamic> pageSize;
  static late Map<String, dynamic> margins;
  static late Map<String, dynamic> indents;
  static late Map<String, dynamic> cursor;
  static late Map<String, dynamic> savedCursors;
  static Map<String, EBDirective> labelStyles = {};
  static late Map<String, EBDirective> defineDirectives;
  static String focusControlName = "";
  static late List<Widget> ctls;
  static EBDirectives onFormLoadDirectives = [];
  static EBDirectives onChangeDirectives = [];
  static EBDirectives beforeSaveDirectives = [];
  static EBDirectives afterSaveDirectives = [];
  static EBDirectives onAddDirectives = [];
  static bool generatingList = false;
  static EBDirective drawDirective = {};
  static EBDirective controlOptions = {};
  static EBDirectives generatedFormControlList = [];
  static var lastImageLocation = {"x": 0.0, "y": 0.0, "width": 6.0, "height": 4.0};
  static Map<String, dynamic> addLastRow = {};
  static EBCollection? addCollection;
  static Map<String, dynamic> formSettings = {};
  static double? renderingWidth = 4.0;
  static Map<String, List<dynamic>> calcSums = {};
  static Map<String, List<dynamic>> calcMult = {};
  static double? autoNewLine = 0.0;
  static late List<String> memoryTest;
  static bool traceMode = false;

  static void init() {
    pageSize = {"width": 8.5, "height": 11.0};
    margins = {"left": .5, "right": .5, "top": 1.1, "bottom": .5};
    indents = {"left": 0.0, "right": 0.0};
    cursor = {"x": margins["left"], "y": margins["top"]};
    savedCursors = {};
    labelStyles = {};
    setValues = {
      "labelfontname": "arial",
      "labelbold": true,
      "labelfontsize": 14.0,
      "labelfontcolor": "black",
      "labelalign": "left",
      "labelsabove": false,
      "labelsaboveoffset": .2,
      "labelsabovefontsize": 12.0,
      "numtext": "n",
      "numoffset": .23,
      "numfontsize": 10.0,
      "erroffset": .4,
      "errfontsize": 14.0
    };
    ctls = [];
    defineDirectives = {};

    // Get settings if Add or Edit form
    formSettings = {};
    setValues["reqdtext"] = "";
    setValues["numtext"] = "";
    if (EBForm.formState != "Display") {
      if (EBDatabase.collections.containsKey("Settings")) {
        final c = EBDatabase.collections["Settings"]!;
        for (Map<String, String?> row in c.rows) {
          if (row.containsKey("SettingName")) {
            if (row["SettingName"]!.toLowerCase() == "preferences") {
              setValues["reqdtext"] = (row["RequiredInputIndicator"] == "Yes") ? "r" : "";
              setValues["numtext"] = (row["NumericInputIndicator"] == "Yes") ? "n" : "";
            } else if (row["SettingName"]!.toLowerCase() == "formsettings") {
              formSettings = row;
            }
          }
        }
      }
    }
  }

  static Future<void> setOptionLists(EBDirectives directives) async {
    // Set option lists from collection fields - e.g. EBCollection.optionLists["Inspections"] = {"States": "NY,FL", "City"}
    // Clear the lists
    debugPrint("==== setOptionLists");
    for (String? key in EBDatabase.collectionList) {
      EBDatabase.collections[key]!.optionLists = {};
    }

    // Initialize the lists with the field names.
    for (EBDirective directive in directives) {
      if (directive.containsKey("options")) {
        debugPrint("---- ${directive["options"]}");
        if (directive["options"].contains(".")) {
          final List<String> vals = directive["options"].split(".");
          vals[0] = vals[0].toLowerCase();
          if (EBDatabase.collectionsByReference.containsKey(vals[0])) {
            final c = EBDatabase.collectionsByReference[vals[0]]!;
            c.optionLists[vals[1]] = [""];
          }
        }
      }
    }

    // Get the option values
    for (String? key in EBDatabase.collectionList) {
      final c = EBDatabase.collections[key]!;

      if (c.optionLists.isNotEmpty) {
        final rows = await c.getAllRows();

        for (var row in rows) {
          for (String? fld in c.optionLists.keys) {
            if (row[fld] != null) {
              if (!c.optionLists[fld].contains(row[fld])) {
                c.optionLists[fld].add(row[fld]);
                debugPrint("optionLists add $fld = ${row[fld]}");
              }
            }
          }
        }

        // Sort the options
        for (String? fld in c.optionLists.keys) {
          c.optionLists[fld].sort();
          //c.optionLists[fld] = c.optionLists[fld].toSet().toList();  // Remove duplicates and sort
        }
        //print("=== setOptions - value set ${c.collectionName} ${c.optionLists}");
      }
      //EBDatabase.collections[key].optionLists = {};
    }
  }

  static void delayBlocking(Duration duration) {
    final start = DateTime.now();
    while (DateTime.now().difference(start) < duration) {
      // Busy-waiting
    }
  }

  static void processFormDirectives(EBDirectives directives) {
    //static Future<void> processFormDirectives(EBDirectives directives) async {
    //if (EBForm.formState != "Display") setOptionLists(directives);

    generationType = "Form";

    //bool traceIt = false;
    for (var directive in directives as Iterable<Map<dynamic, dynamic>>) {
      if (traceMode && directive["action"] != "trace" && !directive["action"].startsWith("move")) {
        String msg = "${directive["dirnum"]}: ${directive["action"]}";
        if (directive.containsKey("data")) {
          msg += " data=${directive["data"]}";
          final String eval = EBDatabase.evaluate(directive["data"])!;
          if (eval != directive["data"]) msg += " Eval=$eval";
        }

        if (directive.containsKey("label")) {
          msg += " label=${directive["label"]}";
        }

        if (directive.containsKey("name")) {
          msg += " name=${directive["name"]}";
        }
        EBUtil.addBreadcrumb(msg);
      }

      //debugPrint("--- ${directive["action"]}");
      //await Future.delayed(Duration(milliseconds: 10));
      //delayBlocking(Duration(milliseconds: 100));
      final dirNum = 0;
      //debugPrint("$directive");
      //if (directive.containsKey("dirnum")) dirNum = directive["dirnum"];
      //debugPrint("-------");
      //print("-- $dirNum ${directive["action"]}");
      //if (traceIt) {
      //  // If last directive set tracing, then disable
      //  traceIt = false;f
      //  EBAppController.debugActive = false;
      //}

      if (directive["at"] != null) cursor["x"] = margins["left"] + indents["left"] + directive["at"];
      if (directive["action"].startsWith("db")) {
        EBDatabaseScripts.run([directive as EBDirective]);
        continue;
      }
      if (_processCommonDirective(directive)) continue;
      if (_processControlRenderingDirective(directive)) continue;
      print("EBForm: Invalid directive = $directive");
    }
  }

  // These directives set values only - cursor, define vars, etc -  and do not generate form controls
  static bool _processCommonDirective(directive) {
    switch (directive["action"].toLowerCase()) {
      case "dblistx":
        final c = EBDatabase.collections["test1"]!;

        // String collectionName = directive["collection"];
        // String headingRow = """
        //     <DrawLine  at=0 from=* to=6,0  lineWidth=1 lineColor=blue />
        //     <DrawLine  at=0 from=* to=0,.3 lineWidth=1 lineColor=blue />
        //     <DrawLine  at=2 from=* to=0,.3 lineWidth=1 lineColor=blue />
        //     <DrawLine  at=4 from=* to=0,.3 lineWidth=1 lineColor=blue />
        //     <DrawLine  at=6 from=* to=0,.3 lineWidth=1 lineColor=blue />
        //     <MoveDown .05/>
        //     <drawLabel at=0.1  data=" ProjectName" fontSize=12 bold />
        //     <drawLabel at=2.1  data=" ProjectNumber" fontSize=12 bold />
        //     <drawLabel at=4.1  data=" AssignedInspector" fontSize=12 bold/>
        //     <MoveDown .25 />
        // """;
        final String? collectionName = directive["collection"];
        final String title = directive["title"];
        final columnNames = <String>["TestID", "projectname", "projectnumber"];
        final columnWidth = 2.0;
        final totalWidth = columnWidth * columnNames.length;

        // Title Row
        var titleRow = "";
        if (title.isNotEmpty) {
          titleRow = "<DrawLine  at=0 from=* to=$totalWidth,0  lineWidth=1 lineColor=blue />\n";
          titleRow += "<DrawLine at=0 from=* to=0,.3 lineWidth=1 lineColor=blue />\n";
          titleRow += "<DrawLine at=$totalWidth from=* to=0,.3 lineWidth=1 lineColor=blue />\n";
          titleRow += "<MoveDown .05/>\n";
          titleRow += '<drawLabel at=0.1  data="$title" fontSize=12 bold />\n';
          titleRow += "<MoveDown .25/>\n";
        }
        //print(titleRow);

        // Heading row
        var headingRow = "<DrawLine  at=0 from=* to=$totalWidth,0  lineWidth=1 lineColor=blue />\n";
        var x = 0.0;
        for (var n = 0; n <= columnNames.length; n++) {
          headingRow += "<DrawLine  at=$x from=* to=0,.3 lineWidth=1 lineColor=blue />\n";
          x += columnWidth;
        }

        headingRow += "<MoveDown .05/>\n";
        for (var n = 0; n < columnNames.length; n++) {
          headingRow += '<drawLabel at=${n * 2}.1  data=" ${columnNames[n]}" fontSize=12 bold />\n';
        }
        headingRow += "<MoveDown .25/>\n";
        headingRow += "<DrawLine  at=0 from=* to=$totalWidth,0  lineWidth=1 lineColor=blue />\n";
        //print(headingRow);
        var dataRows = "";
        //   <repeat collection=Projects>
        //     <DrawLine  at=0 from=* to=6,0  lineWidth=1 lineColor=blue />
        //     <DrawLine  at=0 from=* to=0,.3 lineWidth=1 lineColor=blue />
        //     <DrawLine  at=2 from=* to=0,.3 lineWidth=1 lineColor=blue />
        //     <DrawLine  at=4 from=* to=0,.3 lineWidth=1 lineColor=blue />
        //     <DrawLine  at=6  from=* to=0,.3 lineWidth=1 lineColor=blue />
        //     <MoveDown .05/>
        //     <drawLabel at=0.1  data=project.ProjectName fontSize=12 />
        //     <drawLabel at=2.1  data=project.ProjectNumber fontSize=12 />
        //     <drawLabel at=4.1  data=project.AssignedInspector fontSize=12 />
        //     <MoveDown .25 />
        //   </repeat>
        //   <DrawLine  at=0 from=* to=6,0  lineWidth=1 lineColor=blue />
        //   <MoveDown 1/>
        // """;
        c.selectedRowKey = c.rows[0]["TestID"];
        dataRows += "<repeat collection=Tests>\n";
        dataRows += "  <DrawLine  at=0 from=* to=$totalWidth,0  lineWidth=1 lineColor=blue />\n";
        x = 0.0;
        for (var n = 0; n <= columnNames.length; n++) {
          dataRows += "  <DrawLine  at=$x from=* to=0,.3 lineWidth=1 lineColor=blue />\n";
          x += columnWidth;
        }
        dataRows += "<MoveDown .05/>\n";
        print("Collections = ${EBDatabase.collectionList}");
        String? val;
        for (var n = 0; n < columnNames.length; n++) {
          val = EBDatabase.evaluate("test.${columnNames[n]}");
          dataRows += '  <drawLabel at=${n * 2}.1  data="$val" fontSize=12 />\n';
        }
        dataRows += "  <MoveDown .25/>\n";
        dataRows += "</repeat>\n";
        dataRows += "<DrawLine  at=0 from=* to=$totalWidth,0  lineWidth=1 lineColor=blue />\n";
        dataRows += "<MoveDown 1/>\n";
        //print("====\n$dataRows");
        EBCompile.compileErrors = [];
        final compiled = EBCompile.compileSection(titleRow + headingRow + dataRows, "TestForm", "Form");
        processFormDirectives(compiled);
        break;

      case "set":
        // labelfontname, labelbold(l), labelfontsize(n), labelfontcolor, labelalign
        // labelsabove(l), labelsaboveoffset(n), labelsabovefontsize(n)
        // numtext, numoffset(n), numfontsize(n)
        // erroffset(n), errfontsize(n)
        // autoNewLine(l)

        // If the set directive has the phone attribute, then it is only executed if running on a phone

        if (directive.containsKey("editdisabled")) {
          EBForm.editDisabledSet = directive["editdisabled"];
        }
        if (directive.containsKey("autonewline")) {
          EBExecute.autoNewLine = directive["autonewline"];
        }
        var execute = true;
        if (directive.containsKey("phone")) {
          if (directive["phone"]) {
            execute = EBAppController.deviceWidth < 7;
          }
        }

        if (execute) {
          for (String key in directive.keys) {
            if (key == "phone" || key == "action") continue;
            setValues[key] = directive[key];
          }
        }
        break;

      case "setpagesize":
        pageSize = {"width": directive["width"], "height": directive["height"]};
        break;

      case "memorytest":
        EBExecute.memoryTest = [];
        debugPrint("${DateTime.now()}");
        for (var n = 1000; n < 1000 + directive["size"]; n++) {
          EBExecute.memoryTest.add("$n" * 250000); // 1mb
        }
        debugPrint("${DateTime.now()} Memory Test ${directive["size"] ~/ 1000}g");
        break;

      case "setmargins":
        if (directive.containsKey("left")) margins["left"] = directive["left"];
        if (directive.containsKey("right")) margins["right"] = directive["right"];
        if (directive.containsKey("top")) margins["top"] = directive["top"];
        if (directive.containsKey("bottom")) margins["bottom"] = directive["bottom"];
        break;

      case "setindent":
        if (directive.containsKey("left")) indents["left"] = directive["left"];
        if (directive.containsKey("right")) indents["right"] = directive["right"];
        break;

      case "setrowcolor":
        /* Revised 2024-03-17 to improved performance by using a single pass
          <if hasChildStatus=Initiated> <SetRowColor 255.253.153 />  </if>
          <if hasChildStatus=Approved>  <SetRowColor 86.250.77 />    </if>
          <if hasChildStatus=Resubmit>  <SetRowColor 249.167.167 />  </if>
          change to:
          <SetRowColor FromChildStatus="Initiated:255.253.153,Approved:86.250.77,Revise:249.167.167"/>
        */

        if (directive["color"].contains(":")) {
          final c = EBDatabase.collections["Projects"]!;
          if (c.isParent) {
            final List<String>? statusColors = directive["color"].split(",");
            final statusValues = <String>[];
            final colorValues = <String>[];
            for (String value in directive["color"].split(",")) {
              statusValues.add(value.split(":")[0]);
              colorValues.add(value.split(":")[1]);
            }

            var colorIndex = -1;
            for (var row in c.child!.rows) {
              if (row["ProjectID"] != c.selectedRow()["ProjectID"]) continue;
              if (!row.containsKey("Status")) continue;
              var index = 0;
              for (var status in statusValues) {
                if (row["Status"]!.toLowerCase() == status.toLowerCase()) {
                  colorIndex = max(colorIndex, index);
                }
                index += 1;
              }
            }
            if (colorIndex > -1) {
              EBList.rowColor = EBUtil.cvtColor(colorValues[colorIndex], 1);
            }
          }
        } else {
          EBList.rowColor = EBUtil.cvtColor(directive["color"], 1);
        }
        break;

      case "movetop":
        cursor = {"x": margins["left"] + indents["left"], "y": margins["top"]};
        //debugResult("cursor", cursor.toString());
        break;

      case "movebottom":
        cursor = {"x": margins["left"] + indents["left"], "y": pageSize["height"] - margins["bottom"]};
        //debugResult("cursor", cursor.toString());
        break;

      case "moveleft":
        if (directive.containsKey("distance")) {
          cursor["x"] -= directive["distance"];
        } else {
          cursor["x"] = margins["left"] + indents["left"];
        }
        //debugResult("cursor", cursor.toString());
        break;

      case "moveright":
        cursor["x"] += directive["distance"];
        //debugResult("cursor", cursor.toString());
        break;

      case "moveup":
        cursor["y"] -= directive["distance"];
        break;

      case "movedown":
        cursor["y"] += directive["distance"];
        //debugResult("cursor", cursor.toString());
        break;

      case "moveabsolute":
        cursor = {"x": directive["across"], "y": directive["down"]};
        //debugResult("cursor", cursor.toString());
        break;

      case "startnewline":
        debugPrint("=============== startNewLine not implemented in EBExecute");
        //cursor["y"] += directive['spacing'] * EBReport.lastLineHeight * 1.1;
        break;

      case "savecursor":
        savedCursors[directive["name"]] = Map.from(cursor);
        break;

      case "savemaxcursor":
        final String? name = directive["name"];
        if (!savedCursors.containsKey(name)) {
          savedCursors[name!] = {"x": 0.0, "y": 0.0};
        }
        if (cursor["y"] > savedCursors[name]["y"]) {
          savedCursors[name!] = Map.from(cursor);
        }
        break;

      case "restorecursor":
        final String? name = directive["name"];
        if (savedCursors.containsKey(name)) {
          cursor = Map.from(savedCursors[name]);
        } else {
          print("RestoreCursor error - invalid name = '$name'");
        }
        //debugResult("cursor", cursor.toString());
        break;

      case "define":
        String? val = "";
        if (directive.containsKey("value")) val += directive["value"];
        if (directive.containsKey("data")) val += EBDatabase.evaluate(directive["data"])!;
        if (directive.containsKey("prefix")) val = EBDatabase.evaluate(directive["prefix"])! + val;
        if (directive.containsKey("suffix")) val += EBDatabase.evaluate(directive["suffix"])!;
        if (directive.containsKey("add")) {
          val = (double.parse(val) + directive["add"]).toStringAsFixed(2);
        }

        String? name = "";
        if (directive.containsKey("name")) name = directive["name"];

        val = val.replaceAll("''", "'").replaceAll('""', '"').replaceAll("'", "%qt");
        val = val.replaceAll('"', "%dqt").replaceAll("–", "-").replaceAll("*cr*", "\n");

        if (directive.containsKey("evaluate")) {
          if (directive["evaluate"].isNotEmpty) {
            val = EBDatabase.evaluate(EBDatabase.defineVars[directive["evaluate"]]);
            val = EBDatabase.evaluate(val);
          }
        }

        if (name!.isNotEmpty) {
          EBDatabase.defineVars[name] = val;
        } else {
          print("**** Define error - no name provided $directive");
        }

        break;

      case "definememo":
        EBDatabase.defineMemos[directive["name"]] = directive["value"];
        break;

      case "definedirectives":
        defineDirectives[directive["name"].toLowerCase()] = directive["directives"];
        break;

      case "rundirectives":
        final directives = EBDatabase.getCollectionValue(directive["data"])!.removeComments();
        EBCompile.compileErrors = [];
        final compiled = EBCompile.compileSection(directives, "TestForm", "Form");

        if (EBCompile.compileErrors.isNotEmpty) {
          EBAppController.debugMessage = "";
          for (var err in EBCompile.compileErrors as Iterable<String>) {
            EBAppController.debugMessage += "$err\n";
          }
        } else {
          EBDatabase.run(compiled);
        }
        break;

      case "if":
        var execute = false;

        if (directive.containsKey("istest")) {
          execute = EBDatabase.defineVars["#RunningDevTools#"] == "Yes";
        } else if (directive.containsKey("isnottest")) {
          execute = EBDatabase.defineVars["#RunningDevTools#"] == "No";
        } else if (directive["displayform"]) {
          execute = (EBForm.formState == "Display");
        } else if (directive["form"]) {
          execute = true;
        } else if (directive["report"]) {
          execute = false;
        } else if (directive["addform"]) {
          execute = (EBForm.formState == "Add");
        } else if (directive["editform"]) {
          execute = (EBForm.formState == "Edit");
        } else if (directive["listedit"]) {
          execute = EBAppController.inListEditMode;
        } else if (directive.containsKey("empty")) {
          execute = EBDatabase.evaluate(directive["empty"])!.isEmpty;
        } else if (directive.containsKey("notempty")) {
          execute = EBDatabase.evaluate(directive["notempty"])!.isNotEmpty;
        } else if (directive.containsKey("developer")) {
          execute = !kReleaseMode;
        } else if (directive.containsKey("developermode")) {
          execute = EBAppController.developerMode;
        } else if (directive.containsKey("online")) {
          execute = EBDatabase.online;
        } else if (directive.containsKey("offline")) {
          execute = !EBDatabase.online;
        } else if (directive.containsKey("web")) {
          execute = kIsWeb;
        } else if (directive.containsKey("mobile")) {
          execute = !kIsWeb;
        } else if (directive.containsKey("devicedatabaseexists")) {
          if (!kIsWeb) {
            //execute = await EBDatabase.sqfLite.exists();
          }
        } else if (directive.containsKey("haschildstatus")) {
          execute = false;
          final String? requiredStatus = directive["haschildstatus"].toLowerCase();
          final c = EBDatabase.collections["Projects"]!;
          if (c.isParent) {
            for (var row in c.child!.rows) {
              if (row["ProjectID"] != c.selectedRow()["ProjectID"]) continue;
              if (row.containsKey("Status")) {
                if (row["Status"]!.toLowerCase() == requiredStatus) {
                  execute = true;
                  break;
                }
              }
            }
          }

          // <SetRowColor StatusColors="Initiated"
        } else if (directive.containsKey("condition")) {
          final String exp = directive["condition"];
          String operator;
          if (exp.contains("!=")) {
            operator = "!=";
          } else if (exp.contains("=")) {
            operator = "=";
          } else {
            print("Invalid condition expression = $exp");
            break;
          }

          String? val1 = exp.split(operator)[0];
          String? val2 = exp.split(operator)[1];

          val1 = EBDatabase.evaluate(val1);
          val2 = EBDatabase.evaluate(val2);

          execute = (operator == "=" && val1 == val2) || (operator == "!=" && val1 != val2);

          //} else if (directive.contains("usergroup")) {
          //  execute = (directive["usergroup"].toLowerCase() == EBAuth.userGroup.toLowerCase());
        } else if (directive["phone"]) {
          execute = EBAppController.isPhone;

          // This needs to be re-designed, since notPhone is true by default.
        } else if (directive["notphone"]) {
          execute = !EBAppController.isPhone;
        } else if (directive["urlaccount"].isNotEmpty) {
          execute = (EBDatabase.defineVars["#URLAccount#"] == directive["urlparameter"].toLowerCase);
        } else if (directive.containsKey("pendingofflineupdates")) {
          debugPrint("if pendingOfflineUpdates ${directive["pendingofflineupdates"]}");
        } else if (directive.containsKey("offlinedatabaseexists")) {
          debugPrint("if offlineDatabaseExists ${directive["offlinedatabaseexists"]}");
        } else {
          print("EBForm - Invalid if statement = $directive");
        }

        lastIfResult = execute;
        if (execute) processFormDirectives(directive["directives"]);
        break;

      case "else":
        if (!lastIfResult) processFormDirectives(directive["directives"]);
        break;

      case "keeptogether":
        processFormDirectives(directive["directives"]);
        break;

      case "setvar":
        EBForm.varValue = double.parse(directive["value"]);
        break;

      case "incvar":
        EBForm.varValue += 1.0;
        break;

      case "setcondition":
        ifCondition = true;
        break;

      case "clearcondition":
        ifCondition = false;
        break;

      case "repeat":
        var repeatCount = 0;

        if (directive.containsKey("collection")) {
          final repeatCollection = EBDatabase.collections[directive["collection"]]!;
          final forExpression = directive.containsKey("for") && directive["collection"] == "Photos";
          final selectedSave = repeatCollection.selectedRowKey;
          EBDirectives repeatRows = [];

          // If child collection, include only child rows
          if (repeatCollection.isChild) {
            final parentKeyName = repeatCollection.parent!.keyName;
            final parentKeyValue = repeatCollection.parent!.selectedRowKey;

            for (EBDirective row in repeatCollection.rows) {
              if (row[parentKeyName] == parentKeyValue) {
                if (forExpression && row.containsKey("Used")) {
                  if (row["Used"] != "Yes") continue;
                }
                repeatRows.add(row);
              }
            }
          } else {
            repeatRows = repeatCollection.rows;
          }

          // Sort repeat rows if sort field provided
          var sortField = repeatCollection.sequence;
          if (directive["sort"].isNotEmpty) sortField = directive["sort"];
          if (sortField!.isNotEmpty) {
            String? sortField = directive["sort"];
            if (directive["sort"].toLowerCase().endsWith("(desc)")) {
              sortField = sortField!.substring(0, sortField.length - 6);
              repeatRows = repeatRows.sortByPropertyDesc(sortField);
            } else {
              repeatRows = repeatRows.sortByProperty(sortField!);
            }
          }

          for (Map<String, dynamic> repeatRow in repeatRows) {
            EBDatabase.defineVars["#RepeatCount#"] = repeatCount.toString();
            EBDatabase.defineVars["#RepeatCount1#"] = (repeatCount + 1).toString();
            if (repeatCount > directive["max"]) break;
            repeatCollection.selectedRowKey = repeatRow[repeatCollection.keyName];

            //for (Map repeatDir in directive["directives"]) {
            processFormDirectives(directive["directives"]);
            //}
            repeatCount += 1;
          }
          repeatCollection.selectedRowKey = selectedSave;
        } else if (directive.containsKey("count")) {
          var repeatDirectives = <EBDirective>[];

          for (var repeatCount = 1; repeatCount <= directive["count"]; repeatCount++) {
            repeatDirectives = [];
            final repeatString = "$repeatCount";
            for (EBDirective dir in directive["directives"]) {
              final dir2 = EBDirective.from(dir);

              for (var key in dir2.keys) {
                if (dir2[key] is String) {
                  dir2[key] = dir2[key].replaceAll("#RepeatCount#", repeatString);
                }
              }
              repeatDirectives.add(dir2);
            }
            processFormDirectives(repeatDirectives);
          }
        } else if (directive["name"].isNotEmpty) {
          final name = "#${directive["name"].trim()}#";
          final List<String> values = directive["values"].split(",");
          var repeatCount = 0;
          for (var value in values as Iterable<String>) {
            repeatCount += 1;
            EBDatabase.defineVars["#RepeatCount#"] = repeatCount.toString();
            EBDatabase.defineVars[name] = value.trim();
            processFormDirectives(directive["directives"]);
          }
        } else if (directive["csv"].isNotEmpty) {
          final List<String> csvValues = EBDatabase.evaluate(directive["csv"])!.split(",");
          for (var csvItem in csvValues as Iterable<String>) {
            if (csvItem.trim().isNotEmpty) {
              //EBDatabase.defineVars["#csvItem#"] = csvItem.trim();

              // Deep copy directives and replace #csvItem#
              final directives2 = <EBDirective>[];
              EBDirective dir2;
              for (EBDirective dir in directive["directives"]) {
                dir2 = Map.from(dir);
                if (dir2.containsKey("name")) {
                  dir2["name"] = dir["name"].replaceAll("#csvItem#", csvItem);
                }
                if (dir2.containsKey("data")) {
                  dir2["data"] = dir["data"].replaceAll("#csvItem#", csvItem);
                }
                directives2.add(dir2);
              }
              processFormDirectives(directives2);
            }
          }
        } else if (directive["csv2"].isNotEmpty) {
          final List<String> csv2Values = EBDatabase.evaluate(directive["csv2"])!.split(",");
          for (var csv2Item in csv2Values as Iterable<String>) {
            if (csv2Item.trim().isNotEmpty) {
              //EBDatabase.defineVars["#csvItem#"] = csvItem.trim();

              // Deep copy directives and replace #csvItem#
              final directives2 = <EBDirective>[];
              EBDirective dir2;
              for (EBDirective dir in directive["directives"]) {
                dir2 = Map.from(dir);
                if (dir2.containsKey("name")) {
                  dir2["name"] = dir["name"].replaceAll("#csv2Item#", csv2Item);
                }
                if (dir2.containsKey("data")) {
                  dir2["data"] = dir["data"].replaceAll("#csv2Item#", csv2Item);
                }
                directives2.add(dir2);
              }
              processFormDirectives(directives2);
            }
          }
        } else if (directive["memolines"].isNotEmpty) {
          final List<String> memoLines = EBDatabase.evaluate(directive["memolines"])!.split("\n");
          var repeatCount = 0;
          for (var memoLine in memoLines as Iterable<String>) {
            if (memoLine.trim().isNotEmpty) {
              repeatCount += 1;

              // Deep copy directives and replace #memoLine#
              final directives2 = <EBDirective>[];

              EBDirective dir2;
              for (EBDirective dir in directive["directives"]) {
                EBDatabase.defineVars["#RepeatCount#"] = repeatCount.toString();
                dir2 = Map.from(dir);
                if (dir2.containsKey("name")) {
                  dir2["name"] = dir["name"].replaceAll("#memoLine#", memoLine);
                }
                if (dir2.containsKey("data")) {
                  dir2["data"] = dir["data"].replaceAll("#memoLine#", memoLine);
                }
                if (dir2.containsKey("condition")) {
                  dir2["condition"] = dir["condition"].replaceAll("#memoLine#", memoLine);
                }
                directives2.add(dir2);
              }
              processFormDirectives(directives2);
            }
          }
        } else if (directive["memolines2"].isNotEmpty) {
          final List<String> memoLines = EBDatabase.evaluate(directive["memolines2"])!.split("\n");
          for (var memoLine2 in memoLines as Iterable<String>) {
            if (memoLine2.trim().isNotEmpty) {
              // Deep copy directives and replace #memoLine#
              final directives2 = <EBDirective>[];
              EBDirective dir2;
              for (EBDirective dir in directive["directives"]) {
                dir2 = Map.from(dir);
                if (dir2.containsKey("name")) {
                  dir2["name"] = dir["name"].replaceAll("#memoLine#", memoLine2);
                }
                if (dir2.containsKey("data")) {
                  dir2["data"] = dir["data"].replaceAll("#memoLine#", memoLine2);
                }
                directives2.add(dir2);
              }
              processFormDirectives(directives2);
            }
          }
        } else if (directive["rowkeys"].isNotEmpty) {
          String? keysString = directive["rowkeys"];
          keysString = EBDatabase.evaluate("$keysString.replaceSpecialChars");
          final List<String> rowKeys = keysString!.split(",");

          final origRowKeys = <String, String>{};
          if (rowKeys.isNotEmpty) {
            // Create mapping from the modified row keys to the original values for the labels on the form
            final orig = EBDatabase.evaluate(directive["rowkeys"])!.split(",");
            for (var i = 0; i < orig.length; i++) {
              origRowKeys[rowKeys[i]] = orig[i];
            }
          }

          var repeatDirectives = <EBDirective>[];
          for (var rowKey in rowKeys as Iterable<String>) {
            repeatDirectives = [];
            for (EBDirective dir in directive["directives"]) {
              final dir2 = EBDirective.from(dir);
              for (var key in dir2.keys) {
                if (dir2[key] is String) {
                  dir2[key] = dir2[key].replaceAll("#RowKey#", rowKey);
                  dir2[key] = dir2[key].replaceAll("#OrigKey#", origRowKeys[rowKey]);
                }
              }
              repeatDirectives.add(dir2);
            }
            processFormDirectives(repeatDirectives);
          }
        }
        break;

      case "setcontrol":
        final String? fieldName = directive["name"];
        final value = "";
        if (directive.containsKey("nextwithfilter")) {
          final String? filterField = directive["nextwithfilter"];
          final filterValue = EBForm.get(filterField);
          final c = EBDatabase.collections[EBForm.activeCollectionName]!;
          EBForm.formData[fieldName!] = c.nextWithFilter(fieldName, filterField, filterValue);
        } else {
          EBForm.formData[directive["name"]] = EBDatabase.evaluate(directive["data"]);
        }
        break;

      case "saveform":
        // Save Photos rows for selected project
        debugPrint("Save");
        break;

      case "restoreform":
        debugPrint("Restore");
        break;

      case "disableform":
        String sep = "=";
        if (directive["condition"].contains("!=")) sep = "!=";

        final String leftExpr = EBDatabase.evaluate(directive["condition"].split(sep)[0].trim())!;
        String rightExpr = "Yes";
        if (leftExpr.toLowerCase() != "yes") rightExpr = EBDatabase.evaluate(directive["condition"].split(sep)[1].trim())!;
        if (sep == "=") {
          EBForm.editDisabledSet = (leftExpr.toLowerCase() == rightExpr.toLowerCase());
        } else {
          EBForm.editDisabledSet = (leftExpr.toLowerCase() != rightExpr.toLowerCase());
        }

        //  debugPrint("'${directive["condition"]}'   Left=$leftExpr  Right=$rightExpr  disable=${EBForm.editDisabledSet}");
        break;

      case "sendemail":
        Future.delayed(const Duration(milliseconds: 5000), () {
          debugPrint("===== Send Email");
        });

        break;

      case "adddirective":
        EBDictionary.dictionary["Form"]![directive["directivename"].toLowerCase()] = {};
        EBDictionary.dictionary["Form"]![directive["directivename"].toLowerCase()]![directive["attrname"].toLowerCase()] = directive["attrvalue"];
        break;

      case "runtests":
        final c = EBDatabase.collections["Tests"]!;
        if (c.selectedRowKey!.isEmpty) break;

        void runTest() {
          EBForm.testResults = "";
          EBForm.testErrorCount = 0;
          final testID = c.selectedRow()["TestID"]!;
          if (testID.isEmpty) return;
          var directives = c.selectedRow()["TestScript"]!;
          if (directives.isEmpty) return;
          directives = directives.removeComments();

          EBCompile.compileErrors = [];
          final compiled = EBCompile.compileSection(directives, "TestForm", "Form");

          if (EBCompile.compileErrors.isNotEmpty) {
            for (var err in EBCompile.compileErrors as Iterable<String>) {
              if (err.isNotEmpty) {
                EBForm.testResults += "Compile error: $err\n";
              }
            }
          } else {
            processFormDirectives(compiled);
          }
          var errCount = "-";
          if (EBForm.testErrorCount > 0) errCount = "${EBForm.testErrorCount}";
          c.update({"TestID": testID, "TestResults": EBForm.testResults, "TestErrorCount": errCount});
        }

        if (directive["all"]) {
          final saveKey = c.selectedRowKey;
          for (EBDirective row in c.rows) {
            c.selectedRowKey = row["TestID"];
            runTest();
          }
          c.selectedRowKey = saveKey;
        } else {
          runTest();
        }

        break;

      case "test":
        final result = EBDatabase.evaluate(directive["test"]);
        final expect = EBDatabase.evaluate(directive["expect"]);
        EBForm.testResults += "${directive["name"]}: result=$result,  expect=$expect   ${(result == expect) ? "Ok" : "Error"}\n";
        if (result != expect) EBForm.testErrorCount += 1;
        break;

      case "trace":
        if (directive.containsKey("createlog")) {
          String msg = "Generated by createLog directive";
          if (directive.containsKey("message")) msg = directive["message"];
          EBUtil.createLogEntry(msg);
          break;
        }

        if (directive.containsKey("message")) {
          EBUtil.directiveAddBreadcrumb(EBDatabase.evaluate(directive["message"])!);
        }
        if (directive.containsKey("on")) {
          traceMode = true;
        }
        if (directive.containsKey("off")) {
          traceMode = false;
        }
        break;

      case "setphotogroups":
        if (!EBDatabase.collectionList.contains(directive["collection"])) {
          debugPrint("Invalid collection name in setPhotoGroups");
        } else {
          final groups = EBDatabase.evaluate(directive["source"])!; // Memo with a line for each group name
          final groupsWithNumericPrefix = [];
          var groupNumber = 0;
          EBDatabase.collections[directive["collection"]]!.groupNames = {};
          final c = EBDatabase.collections[directive["collection"]]!;
          for (var line in groups.split("\n")) {
            line = line.replaceAll(",", "").trim();
            groupNumber += 1;
            groupsWithNumericPrefix.add("$groupNumber $line");
            c.groupNames[groupNumber] = line;
          }
          c.groupsOverride = groupsWithNumericPrefix.join(",");
        }
        break;

      case "execute":
        processFormDirectives(EBAppController.compiledTemplate[directive["section"]]!);
        break;

      case "onchange":
        onChangeDirectives = directive["directives"];
        break;

      case "onformload":
        if (EBForm.formState != "Display") onFormLoadDirectives = directive["directives"];
        break;

      case "beforesave":
        if (EBForm.formState != "Display") beforeSaveDirectives = directive["directives"];
        break;

      case "aftersave":
        if (EBForm.formState != "Display") afterSaveDirectives = directive["directives"];
        break;

      case "onadd":
        //if (EBForm.formState != "Display") onAddDirectives = directive["directives"];
        onAddDirectives = directive["directives"];
        break;

      case "print":
        print(EBDatabase.evaluate(directive["data"]));
        break;

      case "printcompiled":
        print("${directive["directives"]}");
        break;

      case "ebs2import":
        // Run from the sysAdmin template form
        // Uses the sysAdmin selected Templates collection row to drive the import.
        EBImport.run(directive);
        break;

      case "runparseprocedure":
        var execute = true;
        EBDirectives? compiled;
        if (directive.containsKey("directives")) {
          compiled = directive["directives"];
        } else if (directive.containsKey("memo")) {
          var source = EBForm.formData[directive["memo"]]!;
          source = source.removeComments();
          EBCompile.compileErrors = [];
          compiled = EBCompile.compileSection(source, "TestForm", "Form");

          if (EBCompile.compileErrors.isNotEmpty) {
            EBAppController.debugMessage = "";
            for (var err in EBCompile.compileErrors as Iterable<String>) {
              EBAppController.debugMessage += "$err\n";
            }
            print("*** Errors");
            break;
          }
        } else {
          print("*** runParseProcedure must have enclosed directives or a memo attribute");
          execute = false;
        }
        final p = EBParseScripts();
        if (execute) p.run(compiled!);
        break;

      case "rundatabasescript":
        debugPrint("EBExecute.runDatabaseScript has been moved into button widget");
        // bool execute = true;
        // EBLirectiveList compiled;
        // if (directive.containsKey("directives")) {
        //   compiled = directive["directives"];
        // } else if (directive.containsKey("memo")) {
        //   String source = EBForm.formData[directive["memo"]];
        //   if (source == null) source = "";
        //   source = source.removeComments();
        //   EBCompile.compileErrors = [];
        //   compiled = EBCompile.compileSection(source, "TestForm", "Form");

        //   if (EBCompile.compileErrors.length > 0) {
        //     EBAppController.debugMessage = "";
        //     for (String err in EBCompile.compileErrors) {
        //       EBAppController.debugMessage += "$err\n";
        //     }
        //     print("*** Errors");
        //     break;
        //   }
        // } else {
        //   print("*** runDatabaseScript must have enclosed directives or a memo attribute");
        //   execute = false;
        // }
        // EBDatabaseScripts d = EBDatabaseScripts();
        // debugPrint("222 $execute");
        // if (execute) await d.run(compiled);
        break;

      case "script":
        break;

      case "recover": // Recover data from transactions
        final dbName = EBForm.formData["DatabaseName"];
        final collectionName = EBForm.formData["CollectionName"]!.toLowerCase();
        final keyValue = EBForm.formData["KeyValue"];
        final decoded = jsonDecode(EBForm.formData["Data"]!);
        final recoverRow = <String, String?>{};
        for (String key in decoded.keys) {
          recoverRow[key] = decoded[key];
        }
        print(recoverRow);
        //List<Map> decoded = (jsonDecode(EBForm.formData["Data"]) as List<dynamic>).cast<Map>();

        CollectionReference<EBDirective> fsRestore;
        fsRestore = FirebaseFirestore.instance.collection("appData").doc(dbName).collection(collectionName);
        fsRestore.doc(keyValue).set(recoverRow);
        break;

      case "generatephrases":
        var sectionAdded = false;
        var sectionKeyNumber = 0;
        final sections = EBDatabase.collections["AppSections"];
        final phrases = EBDatabase.collections["Phrases"];
        //await sections.clear();
        //await phrases.clear();
        for (var appSection in EBAppController.compiledTemplate.keys) {
          if (appSection == "Database") continue;
          sectionAdded = false;
          var valSection = appSection;
          if (appSection.endsWith("SplitView")) valSection = "SplitView";
          if (appSection.endsWith("List")) valSection = "List";
          if (appSection.endsWith("Form")) valSection = "Form";
          if (appSection.endsWith("Report")) valSection = "Report";

          for (var dir in EBAppController.compiledTemplate[appSection]!) {
            final String? action = dir["action"];
            var actionSection = valSection;
            if (!EBDictionary.dictionary[valSection]!.containsKey(action)) actionSection = "Shared";
            final valCodes = EBDictionary.dictionary[actionSection]![action];
            for (String? attrName in dir.keys) {
              if (attrName == "action") continue;
              if (attrName == "directives") continue;
              if (valCodes![attrName]!.startsWith("\$")) {
                if (!sectionAdded) {
                  sections!.add({"SectionName": appSection});
                  sectionAdded = true;
                  sectionKeyNumber += 1;
                }
                phrases!.add({"AppSectionID": "A$sectionKeyNumber", "Phrase": dir[attrName]});
              }
            }
          }
        }
        break;

      case "translate":
        final translator = GoogleTranslator();
        final phrases = EBDatabase.collections["Phrases"]!;
        for (var row in phrases.rows) {
          print(row["Phrase"]);
          //row["Slovenia"] = row["Phrase"];

          translator.translate(row["Phrase"]!, to: 'sl').then((result) async {
            row["Slovenia"] = result.toString();
            await phrases.update(row);
          });
        }
        break;

      case "debug":
        EBAppController.debugMode = directive["active"];
        EBAppController.debugMode = directive["active"];
        if (directive["start"]) EBAppController.debugActive = true;
        if (directive["stop"]) EBAppController.debugActive = false;
        if (directive["clear"]) {
          EBAppController.debugMessage = "";
          EBAppController.expectValues = {};
        }
        if (EBAppController.debugActive) {
          if (directive["message"].length > 0) debugMessage(directive["message"]);
          if (directive["watch"].length > 0) {
            EBAppController.debugWatchList = {};
            for (String varName in directive["watch"].split(",")) {
              EBAppController.debugWatchList[varName] = "Not defined";
            }
          }
        }
        break;

      case "expect":
        for (String key in directive.keys) {
          if (key == "action") continue;
          EBAppController.expectValues[key] = directive[key];
        }
        break;

      // // Using the Future API
      // translator
      //     .translate(input, to: 'sl')
      //     .then((result) => print("Source: $input\nTranslated: $result"));
      //
      // // Passing the translation to a variable
      // var translation = await translator
      //     .translate("I would buy a car, if I had money.", from: 'en', to: 'sl');  //hy
      // print("Test Translation $translation");

      case "translateclear":
        print("translateClear");
        final sections = EBDatabase.collections["AppSections"]!;
        final phrases = EBDatabase.collections["Phrases"]!;
        sections.clear();
        phrases.clear();
        break;

      default:
        return false;
        break;
    }
    return true;
  }

  // These directives generate the form control widgets, adding to ctls[]
  static bool _processControlRenderingDirective(directive) {
    String? action = directive["action"].toLowerCase();
    if (action == "drawtext") {
      directive["action"] = "drawlabel";
      action = "drawlabel";
    }
    if (["drawline", "drawarrow", "drawcircle", "drawrect", "drawbox", "drawpolygon", "drawphotolocn", "drawsymbol"].contains(action)) {
      action = "drawxxxx";
    }

    switch (action) {
      case "drawlabel":
        diagnostics("drawLabel", "data=${directive["data"]} evaluated=${EBDatabase.evaluate(directive["data"])}");
        String? text = directive["label"] + directive["data"];
        text = EBDatabase.evaluate(directive["prefix"])! + EBDatabase.evaluate(text)! + EBDatabase.evaluate(directive["suffix"])!;
        if (directive.containsKey("rightalign")) {
          if (directive["rightalign"]) {
            cursor["x"] = EBExecute.renderingWidth! - directive["width"];
          }
        }
        // The directive is passed as the style argument, since the style attributes have been copied, or possibly overridden
        ctls.add(Label(x: cursor["x"], y: cursor["y"], text: text, style: directive));
        if (EBExecute.autoNewLine! > 0) {
          cursor["x"] = margins["left"] + indents["left"];
          cursor["y"] += EBExecute.autoNewLine;
        } else {
          cursor["x"] += directive["width"];
        }
        break;

      case "calc":
        if (directive.containsKey("sum")) {
          if (directive["sum"].isNotEmpty) {
            calcSums[directive["result"]] = directive["sum"].split(",");
          }
        }
        if (directive.containsKey("multiply")) {
          if (directive["multiply"].isNotEmpty) {
            calcMult[directive["result"]] = directive["multiply"].split(",");
          }
        }
        break;

      case "drawtextbox":
        // Test for placing textBox inside a Container that shrinks based on screen size
        // Widget text1 = Padding(
        //     padding: EdgeInsets.only(left: 3.0  * 72, top: 0.0 * 72),
        //     child: Text("aaa"));
        // Widget text2 = Padding(
        //     padding: EdgeInsets.only(left: 3.5  * 72, top: 0.0 * 72),
        //     child: Text("bbb"));

        // Widget testWidget =
        //   Padding(
        //     padding: EdgeInsets.only(left: 5.0  * 72, top: 1.0 * 72),
        //     child: Stack(children: [text1, text2]));

        // ctls.add(testWidget);

        String name = directive["name"];
        if (name.contains("#")) name = EBDatabase.evaluate(name)!;
        String? value = "";
        if (directive["hidden"]) break;
        var setDefaults = false;
        if (EBForm.formState == "Add") setDefaults = true;
        if (EBForm.formState == "Edit" && EBForm.get(name)!.isEmpty && directive["reqd"]) setDefaults = true;
        if (EBAuth.templateName == "authenticate" || EBAuth.templateName == "offlineLaunch") setDefaults = true;
        if (setDefaults) {
          if (EBForm.errorFound) {
            value = EBForm.get(name);
          } else if (directive.containsKey("default")) {
            final c = EBDatabase.collections[EBForm.collectionName];
            String defaultValue = directive["default"].toLowerCase();
            if (defaultValue.startsWith("next") && defaultValue.contains("(")) defaultValue = "nextWithFilter";

            switch (defaultValue) {
              case "next":
                value = c!.next(name);
                break;

              case "insert":
                if (c!.selectedRowKey!.isNotEmpty) {
                  if (c.selectedRow().containsKey("@Seq")) {
                    value = c.selectedRow()["@Seq"];
                    if ("$value".length > 4) {
                      final next = int.parse(value!.substring(4)) + 1;
                      if (next < 10) {
                        value = "${value.substring(0, 4)}0$next";
                      } else {
                        value = "${value.substring(0, 4)}$next";
                      }
                    } else {
                      value = "${value!}01";
                    }
                  }
                }
                break;

              case "last":
                value = c!.last(name);
                break;

              case "selected":
                value = c!.selectedRow()[name];
                break;

              case "today":
                value = DateFormat(EBAuth.dateFormat).format(DateTime.now());
                break;

              case "month":
                value = DateFormat('MMM yyyy').format(DateTime.now());
                break;

              case "now":
                value = DateFormat('hh:mm a').format(DateTime.now());
                break;

              default:
                value = EBDatabase.evaluate(directive["default"]);
            }
          } else {
            value = "";
          }
          // Check that the default hasn't already been set
          // This was added due to iPhone defect - defaults were applied on option select.
          // 2023-02-13 This code was commented out. Uncommented to resolve the RW problem with the refreshOnChange value not displayed.
          if (EBForm.formData.containsKey(name)) {
            if (EBForm.formData[name]!.isNotEmpty) {
              value = EBForm.formData[name];
            }
          }
        } else {
          value = EBForm.get(name);
          if (name.startsWith("#") && name.endsWith("#")) {
            value = EBDatabase.defineVars[name];
          }
        }

        // Apply Settings:
        // - If there is no setting, then create using attributes in the directive
        // - If there is a setting, then use it
        if (EBForm.formState != "Display" && directive["fromsettings"]) {
          final ctlName = name;
          if (formSettings.containsKey("${ctlName}Reqd")) directive["reqd"] = (formSettings["${ctlName}Reqd"] == "Yes");
          if (formSettings.containsKey("${ctlName}Numeric")) directive["numeric"] = (formSettings["${ctlName}Numeric"] == "Yes");
          if (formSettings.containsKey("${ctlName}Calendar")) directive["calendar"] = (formSettings["${ctlName}Calendar"] == "Yes");
        }

        value ??= "";
        EBForm.formData[name] ??= value;
        // if (value.toLowerCase() == "authcode") {
        //   final pref = await SharedPreferences.getInstance();
        //   value = pref.getString('authCode');
        // }

        // Label position
        final double x = cursor["x"];
        double y = cursor["y"];

        // Input control position
        var x2 = x + directive["labelwidth"];
        var y2 = y - .1;
        double? xAdjust = directive["labelwidth"] + directive["width"] + 0.2;

        final EBDirective labelStyle = {};
        if (setValues["labelsabove"]) {
          x2 = x;
          y2 = y;
          y = y2 - setValues["labelsaboveoffset"];
          xAdjust = directive["width"] + setValues["labelsaboveoffset"];
          labelStyle["fontname"] = setValues["labelfontname"];
          labelStyle["bold"] = setValues["labelbold"];
          labelStyle["fontsize"] = setValues["labelsabovefontsize"];
          labelStyle["fontcolor"] = setValues["labelfontcolor"];
          labelStyle["align"] = "left";
        } else {
          labelStyle["fontname"] = setValues["labelfontname"];
          labelStyle["bold"] = setValues["labelbold"];
          labelStyle["fontsize"] = setValues["labelfontsize"];
          labelStyle["fontcolor"] = setValues["labelfontcolor"];
          labelStyle["align"] = setValues["labelalign"];
        }
        if (directive.containsKey("options")) xAdjust = xAdjust! + 0.2;

        // Add label widget
        ctls.add(Label(x: x, y: y, text: directive["label"], style: labelStyle));

        // The textBox is disabled for 1) Display form, 2) A selectOnly options list, 3) disabled=Yes, or 4) allowEdit=No
        var disabled = EBForm.formState == "Display" || directive["selectonly"] || directive["disabled"];
        if (directive.containsKey("allowedit") && !disabled) disabled = !directive["allowedit"];

        var hasOptions = false;
        var hasLookup = false;
        String? optionsList = "";
        // If there is an options attribute, it isn't displayed if 1) The form is in display mode, or
        //    2) The control is disabled with the disabled or allowEdit attribute
        var showOptionsButton = false;
        if (directive.containsKey("options")) {
          if (directive["options"] != "-" && directive["options"].isNotEmpty) {
            showOptionsButton = true;
            hasOptions = true;
          }
        }
        if (directive.containsKey("lookup")) {
          if (directive["lookup"].isNotEmpty) {
            showOptionsButton = true;
            hasLookup = true;
          }
        }

        if (EBForm.formState == "Display") showOptionsButton = false;
        if (directive["disabled"]) showOptionsButton = false;
        if (directive.containsKey("allowedit")) {
          if (!directive["allowedit"]) showOptionsButton = false;
        }
        if (showOptionsButton) {
          if (name.endsWith("ID")) {
            final parent = EBDatabase.collections[EBForm.collectionName]!.parent!;
            final String? fieldName = directive["options"];
            optionsList = "only ";
            var comma = "";
            for (var row in parent.rows) {
              optionsList = optionsList! + comma + row[fieldName]!;
              comma = ",";
            }
          } else if (hasLookup) {
            optionsList = directive["lookup"];
          } else {
            optionsList = directive["options"];
          }
        }

        ctls.add(Textbox(x: x2, y: y2, text: value, directive: directive));

        // Add buttons for options list, calendar and settings editor
        // Add "num" indicator for numeric inputs.
        if (EBForm.formState != "Display") {
          if (hasOptions) {
            ctls.add(OptionsButton(x: x2 + directive["width"], y: y2, directive: directive));
          } else if (hasLookup) {
            ctls.add(LookupButton(x: x2 + directive["width"], y: y2, directive: directive));
          } else if (directive["calendar"]) {
            ctls.add(CalendarButton(x: x2 + directive["width"], y: y2 + .05, directive: directive));
          }
          if (directive["validation"].toLowerCase() == "reqd") directive["reqd"] = true;
          if (directive["numeric"] || directive["reqd"]) {
            final EBDirective numStyle = {"fontname": "Arial", "bold": false, "fontsize": setValues["numfontsize"], "fontcolor": "black", "align": "left"};
            final String? text = (directive["numeric"] ? setValues["numtext"] : "") + (directive["reqd"] ? setValues["reqdtext"] : "");
            ctls.add(Label(x: x2 + directive["width"] + .05, y: y2 + setValues["numoffset"], text: text, style: numStyle));
          }
          // Settings edit button - display to left of textBox
          if (EBDatabase.evaluate("settings.preferences.AllowControlSettingsEdit") == "Yes" && directive["fromsettings"]) {
            // List<Widget> popupControls = [];
            // Map style = {"fontcolor": "Black", "fontsize": 16.0, "align": "Left", "bold": false};
            // String name = directive["name"];
            // bool reqdValue = (EBDatabase.evaluate("settings.FormSettings.${name + "Reqd"}") == "Yes");
            // bool numericValue = (EBDatabase.evaluate("settings.FormSettings.${name + "Numeric"}") == "Yes");
            // bool calendarValue = (EBDatabase.evaluate("settings.FormSettings.${name + "Calendar"}") == "Yes");
            // popupControls.add(Label(.2, 0.1, "Required?", style));
            // popupControls.add(checkBox,(1.5, 0.2, reqdValue, name + "Reqd", false, true));
            // y += .4;
            // popupControls.add(Label(.2, 0.5, "Numeric", style));
            // popupControls.add(checkBox(1.5, 0.6, numericValue, name + "Numeric", false, true));
            // y += .4;
            // popupControls.add(Label(.2, 0.9, "Calendar?", style));
            // popupControls.add(checkBox(1.5, 1.0, calendarValue, name + "Calendar", false, true));
            // y += .4;
            // //popupControls.add(memoControl(0, 1.5, 4.0, 6.0, "1\n2\n", "SelectList", false, false));
            // double x3 = x2 + directive["width"] + .05;
            // if (hasOptions) x3 += .1;
            // if (directive["calendar"]) x3 += .25;
            // ctls.add(popupForm(x: x3, y: y2 + .05, popupControls: popupControls));
          }
          if (EBForm.errorMessages.containsKey(name)) {
            final EBDirective errStyle = {"fontname": "Arial", "bold": false, "fontsize": setValues["errfontsize"], "fontcolor": "red", "align": "left"};
            ctls.add(Label(x: x2 + .1, y: y2 + setValues["erroffset"], text: EBForm.errorMessages[name], style: errStyle));
          }
        }

        if (directive["reqd"] && EBForm.formState != "Display") {
          EBForm.reqdInputs[name] = true;
        }

        if (EBExecute.autoNewLine! > 0) {
          debugPrint("==== autoNewLine ${EBExecute.autoNewLine}");
          cursor["x"] = margins["left"] + indents["left"];
          cursor["y"] += EBExecute.autoNewLine;
        } else {
          if (hasOptions || directive["calendar"]) xAdjust = xAdjust! + .35;
          cursor["x"] += xAdjust;
        }
        break;

      case "drawcheckbox":
        if (directive["hidden"]) break;
        final bool updateDatabase = directive["updatedatabase"];
        var updateCollectionName = "";
        String? updateKeyValue = "";
        var checked = false;
        var disabled = true;
        String? name;
        String? clear;
        if (updateDatabase) {
          if (directive["name"] == "@Expanded") {
            if (EBForm.collectionName != null) {
              if (!EBDatabase.collections.containsKey(EBForm.collectionName)) {
                throw Exception('Collection ${EBForm.collectionName} not found');
              }
              final collectionName = EBDatabase.collections[EBForm.collectionName]!.collectionName;
              name = "${EBDatabase.collections[collectionName]!.selectedRowKey!}_@Expanded";
              checked = EBDatabase.collections[collectionName]!.selectedRow()["@Expanded"] == "Yes";
              disabled = EBAppController.inModal;
            }
          } else {
            // Checkbox in EBList
            name = directive["name"];
            if (name!.contains("#")) name = EBDatabase.evaluate(name);
            updateCollectionName = EBDatabase.defaultCollectionName;
            final c = EBDatabase.collections[updateCollectionName]!;
            updateKeyValue = c.selectedRowKey;
            checked = (c.selectedRow()[name] == "Yes");
            disabled = EBAppController.inModal;
          }
        } else {
          name = directive["name"];
          if (name!.contains("#")) {
            name = EBDatabase.evaluate(name);
            if (!EBForm.formData.containsKey(name)) EBForm.formData[name!] = "No";
          }
          clear = directive["clear"];
          if (clear!.contains("#")) {
            clear = EBDatabase.evaluate(clear);
          }
          var setDefaults = false;
          if (EBForm.formState == "Add") setDefaults = true;
          //if (EBForm.formState == "Edit" && EBForm.get(directive["name"]).isEmpty && directive["reqd"]) setDefaults = true;
          if (EBAuth.templateName == "authenticate" || EBAuth.templateName == "offlineLaunch") setDefaults = true;
          if (setDefaults) {
            checked = false;
            if (directive.containsKey("default")) {
              var defaultValue = EBDatabase.evaluate(directive["default"])!;
              defaultValue = defaultValue.toLowerCase();
              checked = defaultValue == "yes" || defaultValue == "true" || defaultValue == "on";
              EBForm.formData[name!] = checked ? "Yes" : "No";
            }
          } else {
            checked = (EBForm.get(name) == "Yes");
          }
          disabled = (EBForm.formState == "Display");
        }
        if (directive["disabled"]) disabled = true;
        ctls.add(CheckBox(
            x: cursor["x"],
            y: cursor["y"],
            value: checked,
            name: name,
            disabled: disabled,
            updateDatabase: updateDatabase,
            updateCollectionName: updateCollectionName,
            updateKeyValue: updateKeyValue,
            clear: clear));
        break;

      case "drawmemocontrol":
        if (directive["hidden"]) break;
        String name = directive["name"];
        if (name.contains("#")) name = EBDatabase.evaluate(name)!;
        String? value = "";
        if (EBForm.formState == "Add") {
          if (EBForm.errorFound) {
            value = EBForm.get(name);
          } else if (directive.containsKey("default")) {
            if (directive["default"].toLowerCase() == "last") {
              final c = EBDatabase.collections[EBForm.collectionName]!;
              value = c.last(name);
            } else {
              //value = EBDatabase.evaluate(directive["default"]);
              if (EBForm.formData.containsKey(name)) {
                if (EBForm.formData[name]!.isEmpty) {
                  value = EBDatabase.evaluate(directive["default"]);
                } else {
                  value = EBForm.formData[name];
                }
              }
            }
          }
        } else {
          value = EBForm.get(name);
        }

        if (EBForm.formState == "Display" && directive["displayasmarkdown"]) {
          ctls.add(MarkDownWidget(x: cursor["x"], y: cursor["y"], width: directive["width"], height: directive["height"], text: value));
          break;
        }

        value ??= "";
        EBForm.formData[name] = value;

        // Label position
        final double x = cursor["x"];
        double y = cursor["y"];

        // Input control position
        var x2 = x + directive["labelwidth"];
        var y2 = y - .1;
        double? xAdjust = directive["labelwidth"] + directive["width"] + 0.2;
        double xOptions;

        final EBDirective labelStyle = {};
        if (setValues["labelsabove"]) {
          x2 = x;
          y2 = y;
          y = y2 - setValues["labelsaboveoffset"];
          xAdjust = directive["width"] + setValues["labelsaboveoffset"];
          labelStyle["fontname"] = setValues["labelfontname"];
          labelStyle["bold"] = setValues["labelbold"];
          labelStyle["fontsize"] = setValues["labelsabovefontsize"];
          labelStyle["fontcolor"] = setValues["labelfontcolor"];
          labelStyle["align"] = "left";
          xOptions = x + directive["width"];
        } else {
          labelStyle["fontname"] = setValues["labelfontname"];
          labelStyle["bold"] = setValues["labelbold"];
          labelStyle["fontsize"] = setValues["labelfontsize"];
          labelStyle["fontcolor"] = setValues["labelfontcolor"];
          labelStyle["align"] = setValues["labelalign"];
          xOptions = x + directive["labelwidth"] + directive["width"];
        }

        // Add label widget
        ctls.add(Label(x: x, y: y, text: directive["label"], style: labelStyle));
        final double? memoLeft = cursor["x"] + directive["labelwidth"];

        // if (directive["usecodemirror"]) {
        //   ctls.add(codeMirrorControl(cursor["x"] + directive["labelwidth"], cursor["y"], directive["width"], directive["height"], value, directive["name"],
        //       EBForm.formState == "Display", directive["name"] == focusControlName));
        // } else {
        var disabled = (EBForm.formState == "Display");
        if (directive["disabled"]) disabled = true;
        //ctls.add(HtmlEditor(initialContent:"abc", onChanged:null));

        ctls.add(MemoControl(
            x: x2,
            y: y2,
            width: directive["width"],
            height: directive["height"],
            text: value,
            fontSize: directive["fontsize"],
            name: name,
            disabled: disabled,
            isFocus: directive["name"] == focusControlName,
            noCaps: directive["nocapitalization"],
            html: directive["html"],
            spellcheck: directive["spellcheck"]));
        //}

        // Add Memo select if options provided
        var hasOptions = false;
        if (directive.containsKey("options")) {
          directive["options"] = directive["options"].trim();
          if (directive["options"] != "-" && directive["options"].length > 0) hasOptions = true;
        }

        if (EBForm.formState != "Display" && hasOptions) {
          ctls.add(MemoOptionsButton(x: xOptions, y: y2, directive: directive));
        }

        if (EBForm.formState != "Display") {
          if (EBForm.errorMessages.containsKey(name)) {
            final EBDirective errStyle = {"fontname": "Arial", "bold": false, "fontsize": setValues["errfontsize"], "fontcolor": "red", "align": "left"};
            ctls.add(Label(x: x2 + .1, y: y2 + directive["height"], text: EBForm.errorMessages[name], style: errStyle));
          }
        }

        if (directive["reqd"] && EBForm.formState != "Display") {
          EBForm.reqdInputs[name] = true;
        }
        if (EBExecute.autoNewLine! > 0) {
          cursor["x"] = margins["left"] + indents["left"];
          cursor["y"] += directive["height"] + EBExecute.autoNewLine - 0.4; // autoNewLine is the advance for a textBox with is .4" high
        }
        break;

      case "drawmemo":
        final text = EBDatabase.evaluate(directive["data"]);
        ctls.add(MemoDisplay(x: cursor["x"], y: cursor["y"], width: directive["width"], height: directive["height"], text: text, directive: directive));
        break;

      case "drawbutton":
        //if (EBForm.formState != "Display" || generatingList) ctls.add(button(cursor["x"], cursor["y"], directive));
        ctls.add(Button(x: cursor["x"], y: cursor["y"], directive: directive));
        break;

      case "drawimage":
        String? url = "";
        if (directive.containsKey("name")) {
          url = EBForm.get(directive["name"]);
        } else if (directive.containsKey("data")) {
          url = EBDatabase.evaluate(directive["data"]);
        } else {
          break;
        }

        double width = directive["width"];
        width = min(width, EBAppController.formWidth! - cursor["x"] - .5);
        double height = directive["height"];
        var imageWidth = 640.0;
        var imageHeight = 480.0;
        var imageRotate = 0;
        if (url!.startsWith("size:")) {
          url = url.substring(5);
          final iPt = url.indexOf(";");
          final size = url.substring(0, iPt);
          imageWidth = double.parse(size.split(",")[0]);
          imageHeight = double.parse(size.split(",")[1]);
          if (size.split(",").length == 3) imageRotate = int.parse(size.split(",")[2]);
          url = url.substring(iPt + 1);
        }

        final imgAspect = imageHeight / imageWidth;
        final allocatedAspect = height / width;
        double renderedHeight;
        double renderedWidth;
        if (allocatedAspect > imgAspect) {
          // Reduce height
          renderedHeight = width * imgAspect;
          renderedWidth = width;
        } else {
          // Reduce width
          renderedWidth = height / imgAspect;
          renderedHeight = height;
        }

        // ---- If image hasn't been uploaded, display "No Image Uploaded"
        // if (!directive.containsKey("width")) {
        //   width = EBAppController.formWidth / 72.0 - cursor["x"] - margins["right"];
        //   if (width > directive["maxwidth"]) width = directive["maxwidth"];
        //   height = 99.0; // Height is set based on width
        //
        // } else {
        //   width = directive["width"];
        //   height = directive["height"];
        // }

        // Add the upload icon
        if (!generatingList) {
          if (directive["allowupload"] && cursor["x"] < .5) cursor["x"] = .5; // Move cursor right is there is not enough room for the upload icon
          if (directive["allowupload"] && EBForm.formState != "Display") {
            String resolution = directive["resolution"];
            String? compressRequired = "Yes";
            if (directive.containsKey("compress")) {
              if (directive["compress"].isNotEmpty) {
                compressRequired = directive["compress"]; // Yes, No or field name
              }
            }

            if (resolution.isEmpty) resolution = EBDatabase.evaluate("settings.preferences.PhotoResolution")!;
            if (directive.containsKey("hires")) {
              if (directive["hires"]) resolution = EBDatabase.evaluate("settings.preferences.PhotoResolutionHigh")!;
            }
            final double? x = cursor["x"] - .5;
            final double? y = cursor["y"];

            double yNext;
            if (kIsWeb) {
              ctls.add(ImageUpload(x: x, y: y, type: "Upload", name: directive["name"], resolution: resolution, compressRequired: compressRequired));
              yNext = y! + .5;
            } else {
              ctls.add(ImageUpload(x: x, y: y, type: "Import", name: directive["name"], resolution: resolution, compressRequired: compressRequired));
              ctls.add(ImageUpload(x: x, y: y! + .5, type: "Camera", name: directive["name"], resolution: resolution, compressRequired: compressRequired));
              yNext = y + 1;
            }
            bool? rotateButton = false;
            if (directive.containsKey("rotate")) {
              rotateButton = directive["rotate"];
            }
            if (rotateButton!) {
              ctls.add(ImageRotate(x: x, y: yNext, name: directive["name"]));
            }
          }
        }
        // Add the signature buttons
        if (directive.containsKey("signature") && EBForm.formState != "Display") {
          if (directive["signature"]) {
            final double x = cursor["x"] + renderedWidth + .2;
            final double y = cursor["y"];
            ctls.add(SignatureButton(x: x, y: y, directive: directive));
            if (EBForm.formState != "Add") {
              if (EBForm.formData.containsKey(directive["name"])) {
                if (EBForm.formData[directive["name"]]!.isNotEmpty) {
                  ctls.add(SignatureClearButton(x: x + 1.2, y: y, directive: directive));
                }
              }
            }
          }
        }

        if (url.isNotEmpty) {
          ctls.add(ImageWidget(
              url: url,
              x: cursor["x"] + directive["labelwidth"],
              y: cursor["y"],
              height: renderedHeight * 72.0,
              width: renderedWidth * 72.0,
              rotate: imageRotate,
              directive: directive));
        } else {
          // No image present - Draw a box with "No Image" text.
          if (width > 5.0) width = 8.0;
          height = width * .6;
          final drawBox = <String, dynamic>{};
          drawBox["action"] = "drawrect";
          drawBox["from"] = "${cursor["x"]},${cursor["y"]}";
          drawBox["to"] = "${cursor["x"] + width},${cursor["y"] + height}";
          drawBox["linewidth"] = 4.0;
          drawBox["linecolor"] = "Gray";
          drawBox["fillcolor"] = "240.240.240";
          drawBox["opacity"] = .5;
          final d = EBDraw();
          d.directives = [drawBox];
          d.setPoints();
          if (EBForm.formState != "Add") {
            // The box causes disables form controls - reason unknown.
            //ctls.add(CustomPaint(size: Size(1200, 1200), painter: FormPainter2(d)));
          }
          final double? x = cursor["x"] + width / 2 - 1.0;
          final double? y = cursor["y"] + height / 2 - .5;
          var displayNoImageMessage = true;
          if (directive.containsKey("signature")) {
            displayNoImageMessage = !directive["signature"];
            cursor["x"] += directive["width"];
          }
          if (displayNoImageMessage) ctls.add(Label(x: x, y: y, text: "No Image Uploaded", style: EBCompile.labelStyles["defaultlabelstyle"]));
        }

        width = width * 72.0;
        height = height * 72.0;

        //cursor["y"] += height/ 72.0 + .2;

        // Widget imageWidget = image(url, cursor["x"] + directive["labelwidth"], cursor["y"], height, width, directive["opacity"]);
        // bool zoom = true;
        // zoom = false;
        // final transformationController = TransformationController();
        // if (zoom) {
        //   ctls.add(
        //     InteractiveViewer(
        //         minScale: 1,
        //         maxScale: 10,
        //         transformationController: transformationController,
        //         child: imageWidget,
        //         onInteractionEnd: (details) {
        //           final scale = transformationController.value.getMaxScaleOnAxis();
        //         },
        //       onInteractionUpdate: (details) {
        //         final scale = transformationController.value.getMaxScaleOnAxis();
        //       },
        //     ),
        //   );
        //
        // } else {
        //  ctls.add(imageWidget);
        //}

        final prevLocn = <String, double>{"x": cursor["x"], "y": cursor["y"], "width": renderedWidth, "height": renderedHeight};
        //print(prevLocn);
        // Map newLocn = lastImageLocation;

        // print("===== Prev lastImageLocation = $prevLocn");
        // print("----- New  lastImageLocation = $newLocn");
        lastImageLocation = prevLocn;
        cursor["y"] += renderedHeight + .1;
        break;

      case "drawcombobox":
        void onSelect(String text) {
          EBForm.formData[directive["name"]] = text;
        }
        final List<String> optionsList = directive["options"].split(",");
        var currentValue = EBForm.get(directive["name"]);
        if (!optionsList.contains(currentValue)) currentValue = optionsList[0];
        ctls.add(ComboBox(cursor["x"], cursor["y"], optionsList, currentValue, onSelect));
        break;

      case "drawmap":

        /// print("---- EBExecute.DrawMap");
        //ctls.add(EBMap(cursor["x"], cursor["y"], directive));
        //ctls.add(EBMap(cursor["x"], cursor["y"], directive));
        break;

      case "drawchart":
        // final s = EBStorage();
        // final account = EBDatabase.evaluate(directive["account"]);
        // ctls.add(
        //     MetricsChart(type: directive["type"], account: account, x: cursor["x"], y: cursor["y"], width: directive["width"], height: directive["height"]));
        // // Cursor is updated in EBChart
        break;

      case "progressbar":
        String name = directive["name"];
        if (name.contains("#")) name = EBDatabase.evaluate(directive["name"])!;
        ctls.add(progressBar(cursor["x"], cursor["y"], name, directive["width"], directive["height"]));
        break;

      case "progressmessage":
        // The directive is passed as the style argument, since the style attributes have been copied, or possibly overridden
        final name = EBDatabase.evaluate(directive["name"]);
        ctls.add(ProgressMessage(cursor["x"], cursor["y"], name, directive["data"], directive));
        //cursor["x"] += directive["width"];
        break;

      case "progressmemo":
        // The directive is passed as the style argument, since the style attributes have been copied, or possibly overridden
        ctls.add(ProgressMemo(cursor["x"], cursor["y"], directive));
        //cursor["x"] += directive["width"];
        break;

      case "drawtabbar":
        final Widget c = Text("Test");
        final tabs = <String>[]; //directive["tabs"].split(",");
        final contentWidgets = <Widget>[];

        // Generate the content widgets in contentWidgets[]
        // processFormDirectives adds widgets to ctls[], which is saved and then restored.

        final ctlsSave = List<Widget>.from(ctls);
        for (EBDirective tabDirective in directive["directives"]) {
          tabs.add(tabDirective["title"]);

          ctls = [];
          processFormDirectives(tabDirective["directives"]);
          final Widget w = Stack(children: ctls);
          contentWidgets.add(w);
        }
        ctls = ctlsSave;

        ctls.add(
            EBTabBar(tabNames: tabs, contentWidgets: contentWidgets, x: cursor["x"], y: cursor["y"], width: directive["width"], height: directive["height"]));
        break;

      case "drawmarkdown":
        final text = EBDatabase.evaluate(directive["data"]);
        ctls.add(MarkDownWidget(x: cursor["x"], y: cursor["y"], width: directive["width"], height: directive["height"], text: text));
        break;

      case "drawsourcememos":
        final data = EBDatabase.evaluate(directive["data"])!;
        final EBDirective srcStyle = {"fontname": "Arial", "bold": true, "fontsize": 14.0, "fontcolor": "Black", "align": "left"};
        double? x = cursor["x"];
        double? y = cursor["y"];
        final n = 0;
        var w = 8.0;
        for (var line in data.split("\n")) {
          if (line.trim().isEmpty) continue;
          final text = EBDatabase.evaluate("sourceFile.$line");

          ctls.add(Label(x: x! + .1, y: y, text: "$line:", style: srcStyle));
          y = y! + .25;

          ctls.add(MemoDisplay(x: x, y: y, width: w, height: directive["height"], text: text, directive: directive));
          y -= .25;
          x += w + .2;
          w = 4.0;
        }
        break;

      case "clearcontrols":
        // Clear values from named controls, ignoring case
        for (String ctl in directive["names"].split(",")) {
          for (String? key in EBForm.formData.keys) {
            if (ctl.toLowerCase() == key!.toLowerCase()) {
              EBForm.formData[key] = "";
            }
          }
        }
        appController.reloadApp();
        break;

      case "drawxxxx": // Processes drawline, drawarrow, drawcircle, drawrect, drrawBox, drawpolygon, drawphotolocn, drawSymbol
        final drawDirective = EBDirective.from(directive);

        if (directive["from"] == "*") {
          // from=* is used to position relative to the cursor.
          drawDirective["from"] = "${cursor["x"]},${cursor["y"]}";
          final width = double.parse(directive["to"].split(",")[0]);
          final height = double.parse(directive["to"].split(",")[1]);
          drawDirective["to"] = "${cursor["x"] + width},${cursor["y"] + height}";
        }
        if (directive["action"] == "drawbox") {
          drawDirective["action"] = "drawrect";
          drawDirective["from"] = "${cursor["x"]},${cursor["y"]}";
          drawDirective["to"] = "${cursor["x"] + directive["width"]},${cursor["y"] + directive["height"]}";
        }

        if (directive["action"] == "drawphotolocn") {
          if (directive.containsKey("colorset")) {
            final List<String> colorSet = EBDatabase.evaluate(directive["colorset"])!.split("/");
            if (colorSet.length == 2) {
              drawDirective["fontcolor"] = colorSet[0];
              drawDirective["fillcolor"] = colorSet[1];
            }
          }
        }
        final d = EBDraw();
        d.directives = [drawDirective];
        d.setPoints();
        final double canvasWidth = (cursor["x"] + drawDirective["width"]) * 72.0;
        final double canvasHeight = (cursor["y"] + drawDirective["height"]) * 72.0;
        // ctls.add(CustomPaint(size: Size(1600, 1200), painter: FormPainter2(d)));
        ctls.add(CustomPaint(size: Size(canvasWidth, canvasHeight), painter: FormPainter2(d)));
        break;

      case "drawphotolocns":
        // ----- Get child rows
        final collection = EBDatabase.collections[directive["collection"]]!;
        String? currentInspectionNumber;
        if (directive["currentinspectiononly"]) {
          currentInspectionNumber = EBDatabase.collections["Inspections"]!.selectedRow()["InspectionNumber"];
        }

        String? parentKeyName, parentKeyValue, selectedRowKeySave, fieldName, matchVal;
        List<Map<String, String?>>? photoRows = [];

        if (collection.isChild) {
          parentKeyName = collection.parent!.keyName;
          parentKeyValue = collection.parent!.selectedRowKey;
          for (Map<String, dynamic> row in collection.rows) {
            if (row["Used"] == "No") continue;
            if (row[parentKeyName] == parentKeyValue) {
              if (directive["currentinspectiononly"]) {
                if (row["InspectionNumber"] == currentInspectionNumber) {
                  photoRows.add(row as Map<String, String?>);
                }
              } else {
                photoRows.add(row as Map<String, String?>);
              }
            }
          }
        } else {
          photoRows = collection.rows;
        }

        // ----- Sort on @Seq
        photoRows = photoRows.sortByProperty("@Seq").cast();
        selectedRowKeySave = collection.selectedRowKey;

        // drawPhotoLocn directives are generated for each row in the source collection.
        // The text, location and direction are obtained from the PhotoNumber, PhotoLocation and PhotoDirection values in each row.
        // If these are not defined, then the photoLocn is placed on the left side of the image for placement.

        var markupDirectives = <EBDirective>[];
        double? nextMissingLocation = cursor["y"] + 60;
        for (var row in photoRows) {
          if (directive["currentphotoonly"]) {
            if (row["PhotoID"] != collection.selectedRowKey) continue;
          }
          if (directive["filter"].length > 0) {
            final List<String> parts = directive["filter"].split("=");
            if (parts.length == 2) {
              if (row[parts[0]] != parts[1]) continue;
            }
          }
          if (row["Used"] != "Yes") continue;
          final dir = EBDirective.from(directive);
          dir["action"] = "drawphotolocn";

          if (dir["colormacro"].isNotEmpty) {
            var colorMacro = "?${row["PhotoType"]};${EBDatabase.evaluate(directive["colormacro"])!}";
            if (EBAuth.templateName!.startsWith("mte") || EBAuth.templateName!.startsWith("nrh") || EBAuth.templateName!.startsWith("bha")) {
              colorMacro = "?${row["@GroupNumber"]};${EBDatabase.evaluate(directive["colormacro"])!}";
            } else if (EBAuth.templateName == "pretium") {
              colorMacro = "?${row["Priority"]};${EBDatabase.evaluate(directive["colormacro"])!}";
            } else if (EBAuth.templateName!.startsWith("pacint")) {
              colorMacro = "?${row["@DisplayInGroupNumber"]};${EBDatabase.evaluate(directive["colormacro"])!}";
            } else if (EBAuth.templateName == "apex") {
              colorMacro = "?${row["PhotoType"]};${EBDatabase.evaluate(directive["colormacro"])!}";
            }

            final colorSet = EBDatabase.evaluate(colorMacro)!;
            if (colorSet.contains("/")) {
              dir["fontcolor"] = colorSet.split("/")[0];
              dir["fillcolor"] = colorSet.split("/")[1];
            }
          }

          // ----- Get the text from PhotoNumber, location and direction from the Photos row
          // ----- If directive has a numberingField then this overrides PhotoNumber
          dir["text"] = "";
          if (!directive["nolabels"]) {
            dir["text"] = (directive["numberingfield"].length > 0) ? row[dir["numberingfield"]] : row["PhotoNumber"];
          }

          // ----- Photos that have not been positioned are displayed along the left side.
          String? location;
          double direction;
          var missing = false;
          if (!row.containsKey("PhotoLocation")) {
            row["PhotoLocation"] = "";
            missing = true;
          }

          if (row["PhotoLocation"] == null) missing = true;
          if (row["PhotoLocation"]!.isEmpty) missing = true;

          if (!row.containsKey("PhotoDirection")) {
            row["PhotoDirection"] = "";
            missing = true;
          }

          if (row["PhotoDirection"] == null) missing = true;
          if (row["PhotoDirection"]!.isEmpty) missing = true;

          // If the photo location is < 80 then it is an unplaced photo.
          if (!missing && row.containsKey("PhotoLocation")) {
            if (row["PhotoLocation"]!.isNotEmpty) {
              if (double.parse(row["PhotoLocation"]!.split(",")[0]) < 26) missing = true; // was < 40
            }
          }
          if (missing) {
            location = "25,$nextMissingLocation";
            direction = 90;
            nextMissingLocation = nextMissingLocation! + 50;
            if (!kIsWeb) nextMissingLocation += 25;
          } else {
            location = row["PhotoLocation"];
            direction = double.parse(row["PhotoDirection"]!);
          }

          dir["location"] = location;
          dir["direction"] = direction;
          dir["sourcecollection"] = directive["collection"];
          dir["id"] = row[EBDatabase.collections[directive["collection"]]!.keyName];

          // Test code for Corbett custom photoLocns
          // dir["action"] = "drawrect";
          // dir["from"] = location; //"10,10";
          // dir["fixedsize"] = true;
          // double x = double.parse(location.split(",")[0]) + 30.0;
          // double y = double.parse(location.split(",")[1]) + 30.0;
          // dir["to"] = "${x.toStringAsFixed(0)},${y.toStringAsFixed(0)}";

          //
          markupDirectives.add(dir);
        }

        markupDirectives = EBUtil.scaleToMarkup(markupDirectives, lastImageLocation["width"]);
        bool? viewOnly = (EBForm.formState == "Display");
        if (directive.containsKey("viewonly")) {
          viewOnly = directive["viewonly"];
        }
        if (directive.containsKey("allowedit")) {
          viewOnly = !directive["allowedit"];
        }
        ctls.add(EBMarkup(
          x: lastImageLocation["x"]! * 72.0,
          y: lastImageLocation["y"]! * 72.0,
          width: lastImageLocation["width"]! * 72.0,
          height: lastImageLocation["height"]! * 72.0,
          directives: markupDirectives,
          viewOnly: viewOnly,
        ));
        break;

      case "savemarkup":
        EBForm.formData[directive["name"]] = json.encode(directive["directives"]);
        break;

      case "drawmarkupmenu":
        final String? imageName = directive["image"];
        final imagePresent = EBDatabase.evaluate(imageName)!.isImage();

        if (EBForm.formState != "Display" && imagePresent) {
          if (EBForm.formData.containsKey(directive["name"])) {
            if (EBForm.formData[directive["name"]]!.startsWith("v02.")) {
              EBForm.formData[directive["name"]] = "";
            }
          }
          ctls.add(MarkupMenu(
              x: cursor["x"] * 72,
              y: cursor["y"] * 72,
              width: directive["width"] * 72,
              height: directive["height"] * 72,
              buttonWidth: directive["buttonwidth"],
              spacing: directive["spacing"] * 72,
              menuDirectives: directive["directives"],
              name: directive["name"]));
        }
        cursor["y"] += directive["height"] + .2;
        break;

      case "drawmarkup":
        String? markupString = "";
        var markupDirectives = <EBDirective>[];
        String? sourceName = "";

        bool? viewOnly;
        if (directive.containsKey("directives")) {
          markupString = "x";
          markupDirectives = directive["directives"];
          viewOnly = true;
        } else if (directive.containsKey("name")) {
          sourceName = directive["name"];

          if (EBForm.formState == "Add") {
            if (directive.containsKey("default")) {
              if (directive["default"].toLowerCase() == "last") {
                final c = EBDatabase.collections[EBForm.collectionName]!;
                markupString = c.last(sourceName);
                EBForm.formData[sourceName!] = markupString;
              }
            }
          }
          //} else {
          // Display or Edit
          if (EBForm.formData.containsKey(sourceName)) {
            markupString = EBForm.formData[sourceName];
          }
          //}

          if (markupString!.startsWith("v02.")) break;
          markupDirectives = EBUtil.decodeJson(markupString);
          viewOnly = false;
        } else if (directive.containsKey("data")) {
          sourceName = "";
          markupString = EBDatabase.evaluate(directive["data"]);
          markupDirectives = EBUtil.decodeJson(markupString!);
          viewOnly = true;
        }

        if (markupString.startsWith("v02.")) break;
        if (markupString == "[]") break;
        if (markupString.isEmpty) break;

        if (EBForm.formState == "Display") viewOnly = true;

        double? x, y, width, height;
        if (directive["aligntoimage"]) {
          x = lastImageLocation["x"];
          y = lastImageLocation["y"];
          width = lastImageLocation["width"];
          height = lastImageLocation["height"];
        } else {
          x = cursor["x"];
          y = cursor["y"];
          width = directive["width"];
          height = directive["height"];
        }
        {}

        //if (markupString.isNotEmpty)
        // if (markupDirectives.length == 2) {
        //   print("---- BEFORE: Location & radius: ${markupDirectives[1]["location"]}  ${markupDirectives[1]["radius"]}");
        // }
        //if (markupDirectives["action"] == "drawphotolocn") double radiusSave = markupDirectives["radius"]
        markupDirectives = EBUtil.scaleToMarkup(markupDirectives, width);
        // if (markupDirectives.length == 2) {
        //   print("---- AFTER: Location & radius: ${markupDirectives[1]["location"]}  ${markupDirectives[1]["radius"]}");
        // }
        ctls.add(EBMarkup(
          x: x! * 72.0,
          y: y! * 72.0,
          width: width! * 72.0,
          height: height! * 72.0,
          directives: markupDirectives,
          viewOnly: viewOnly,
          sourceName: sourceName,
        ));
        //}
        break;

      case "formsettingssection":
        // only used in drawSettingsForm
        break;

      case "drawlist":
        final c = EBDatabase.collections[directive["collection"]];

        // If this is a grid, then calculate the list width from column widths.
        var totalWidth = 0.0;
        final EBDirectives columnDirectives = directive["directives"];

        for (Map<String, dynamic> dir in columnDirectives) {
          if (dir["action"] == "column") {
            for (EBDirective dir2 in dir["directives"]) {
              totalWidth += dir2["width"];
            }
          }
        }
        double? listWidth = directive["width"];
        if (totalWidth > 0) listWidth = totalWidth;

        ctls.add(Padding(
            padding: EdgeInsets.only(left: cursor["x"] * 72.0, top: cursor["y"] * 72.0),
            child: SizedBox(width: listWidth! * 72.0, height: directive["height"] * 72.0, child: ListWidget(x: 1.0, y: 2.0))));

        // ctls.add(
        //     Padding(
        //         padding: EdgeInsets.only(left:cursor["x"] * 72.0, top: cursor["y"] * 72.0),
        //         child: SizedBox(
        //             width: listWidth * 72.0,
        //             height: directive["height"] * 72.0,
        //             child: EBList(title: directive["title"], width: listWidth, rowHeight: directive["rowheight"], collection: c, directives:directive["directives"],
        //                 sortField: directive["sort"], edit: directive["edit"], add: directive["add"], allowRowMove: directive["allowrowmove"], addWithImage: false,
        //                 showAllRows: directive["showallrows"], filterOnUserGroup: directive["filteronusergroup"], rowColor: directive["rowcolor"])
        //         )
        //     )
        // );
        cursor["y"] += directive["height"] + .2;
        break;

      case "drawwidget":
        String name = directive["name"];
        if (name.contains("#")) name = EBDatabase.evaluate(directive["name"])!;
        ctls.add(EBFlutterTest.testWidget(cursor["x"], cursor["y"], directive["width"], directive["height"], name));
        break;

      case "drawform":
        final double? x = cursor["x"] * 72.0;
        final double? y = cursor["y"] * 72.0;
        final double? w = directive["width"];

        if (!EBForm.formData.containsKey("Directives")) break;
        var directives = EBForm.formData["Directives"]!;

        directives = EBPreprocess.mergeIncludes(directives);
        directives = EBPreprocess.replaceDefineDirectives(directives);
        directives = directives.removeComments();

        if (directives.trim().isEmpty) break;
        // Add directives to reset margins, indent and cursor so that drawReport is positioned correctly in dirTests Both tests.
        directives += "\n<SetMargins left=.5 right=.5 top=.5 bottom=.5 />\n<SetIndent left=0 right=0/>\n<MoveTop />";

        //directives = await EBPreprocess.mergeIncludes(directives);
        EBCompile.compileErrors = [];
        final compiled = EBCompile.compileSection(directives, "TestForm", "Form");

        if (EBCompile.compileErrors.isNotEmpty) {
          EBAppController.debugMessage = "";
          for (var err in EBCompile.compileErrors as Iterable<String>) {
            EBAppController.debugMessage += "$err\n";
          }
          break;
        }

        // Save form controls
        final ctlSave = List<Widget>.from(ctls);
        ctls = [];

        cursor = {"x": .2, "y": 0.2};
        processFormDirectives(compiled);

        cursor = {"x": .2, "y": 0.2};
        final generatedCtls = List<Widget>.from(ctls);
        ctls = List.from(ctlSave);
        ctls.add(Padding(
            padding: EdgeInsets.only(left: x!, top: y!),
            //padding: EdgeInsets.only(left: 755.0, top: 65.0),
            child: SizedBox(width: directive["width"] * 72.0, height: directive["height"] * 72.0, child: Stack(children: generatedCtls))));
        break;

      case "drawsavedpdf": // Was drawsavedPDF - revised Aug 5 2025
        String reportName = "";
        reportName = directive["reportname"];
        reportName = EBDatabase.evaluate(reportName)!;
        if (reportName.isEmpty) {
          reportName = "_pdf${EBDatabase.collections["ReportViewers"]!.selectedRow()["ReportID"]}.pdf";
        }

        if (reportName.isNotEmpty) {
          ctls.add(Padding(
              padding: EdgeInsets.only(left: cursor["x"] * 72.0, top: cursor["y"] * 72.0),
              child: SizedBox(
                  width: directive["width"] * 72.0,
                  height: directive["height"] * 72.0,
                  child: EBReportViewer(templateName: "InspectionReport", savedReportName: reportName))));
        }
        break;

      case "drawpdfviewer":
        // Demo of a widget that displays a button with an event that displays a pop-up.
        //ctls.add(CalendarButton(x: cursor["x"], y: cursor["y"], directive: {"Name": "PDFName"}));

        // Required:
        // Use user: demo2, password: test. Upload and display are at bottom of project form.
        // The directive is: 	<drawSavedPDF at=0 text="Specifications" width=3  data=project.PDFLink />
        // Width is the length of the link, with the text (Specifications), left justified.

        final String text = EBDatabase.evaluate(directive["text"])!;
        final double width = directive["width"];
        final double height = directive["height"];
        final String url = EBDatabase.evaluate(directive["data"])!;

        // ctls.add(PdfDisplayLink(text: directive["te"], data: directive["data"]
        final Widget pdfViewerWidget = PDFViewer(x: cursor["x"], y: cursor["y"], text: text, width: width, height: height, url: url);
        //ctls.add(SizedBox(width: 180, height: 180, child: pdfViewerWidget));
        ctls.add(pdfViewerWidget);
        break;

      case "drawreport":
        // drawReport is used in devTools and dirTests.
        //  - devTools:  <drawReport  />                      - Source obtained from template section. Template name from devProject.TemplateName, section from devTests.TemplateSection
        //  - dirTests:  <drawReport source=ctl.Directives /> - Source obtained from memo.

        var reportSetupLines = "";
        String? testLines = "";

        // Check for "All" request in devTools - to run full report
        var runFullReport = false;
        if (EBForm.formData.containsKey("TemplateSection")) {
          if (EBForm.formData["TemplateSection"] == "All") {
            runFullReport = true;
          }
        }
        if (EBDatabase.collections.containsKey("DirTests")) {
          // dirTests - directives in memo
          if (directive["source"].isNotEmpty) {
            final String? sourceName = directive["source"].replaceAll("ctl.", "");
            testLines = EBForm.formData[sourceName];
          }
        } else if (runFullReport) {
          EBDatabase.defineVars["#RunningTest#"] = "No";
          String? templateSource = "";
          final selectedTemplateName = EBDatabase.collections["DevProjects"]!.selectedRow()["TemplateName"];

          for (var row in EBDatabase.collections["Templates"]!.rows) {
            if (row["TemplateID"] == selectedTemplateName) {
              templateSource = row["devSource"];
              break;
            }
          }

          final iStart = templateSource!.indexOf("<InspectionReport>");
          testLines = templateSource.substring(iStart + 19);
          final iEnd = testLines.indexOf("</InspectionReport>");
          testLines = testLines.substring(0, iEnd);
        } else {
          // devTools - directives obtained from template
          String? templateSource = "";
          final selectedTemplateName = EBDatabase.collections["DevProjects"]!.selectedRow()["TemplateName"];

          for (var row in EBDatabase.collections["Templates"]!.rows) {
            if (row["TemplateID"] == selectedTemplateName) {
              templateSource = row["devSource"];
              break;
            }
          }

          // Load Test Section from template
          // If section name is "All" then load all lines in <InspectionReport>
          testLines = "";
          String sectionName;
          final requestedSectionName = EBForm.formData["TemplateSection"];
          var inReportSetup = false;
          var inTestSection = false;
          var testSectionFound = false;
          //print("============ drawReport $requestedSectionName ${templateSource.length}");

          for (var line in templateSource!.split("\n")) {
            if (line.trim().isEmpty) continue;
            if (line.startsWith("// EditorSection")) {
              sectionName = line.substring(17).trim();
              if (sectionName == "ReportSetup") {
                inReportSetup = true;
                if (requestedSectionName == "ReportSetup") testSectionFound = true;
                continue;
              } else if (sectionName == requestedSectionName) {
                inTestSection = true;
                testSectionFound = true;
                continue;
              }
            } else if (line.startsWith("// EndEditorSection")) {
              inReportSetup = false;
              inTestSection = false;
              if (testSectionFound) break;
            } else if (inReportSetup) {
              reportSetupLines += "$line\n";
            } else if (inTestSection) {
              testLines = "${testLines!}$line\n";
            }
          }

          if (!testSectionFound) break;
          var beforeDirectives = "";
          var afterDirectives = "";
          if (EBForm.formData.containsKey("BeforeDirectives")) beforeDirectives = "${EBForm.formData["BeforeDirectives"]!}\n";
          if (EBForm.formData.containsKey("AfterDirectives")) afterDirectives = "${EBForm.formData["AfterDirectives"]!}\n";
          testLines = reportSetupLines + beforeDirectives + testLines! + afterDirectives;
        }
        // Compile testLines
        testLines = EBPreprocess.mergeIncludes(testLines!);
        testLines = EBPreprocess.replaceDefineDirectives(testLines);
        testLines = testLines.removeComments();
        EBCompile.compileErrors = [];
        final compiled = EBCompile.compileSection(testLines, "TestReport", "Report");
        if (EBCompile.compileErrors.isNotEmpty) {
          EBAppController.debugMessage = "";
          for (var err in EBCompile.compileErrors as Iterable<String>) {
            EBAppController.debugMessage += "$err\n";
          }
          break;
        } else {
          print("=== No compile errors");
        }
        EBAppController.debugMessage = "No compile errors.\n";
        final Widget reportWidget = EBReport(templateName: "InspectionReport", directives: compiled);

        if (EBDatabase.collections.containsKey("Projects")) {
          if (EBDatabase.collections["Projects"]!.rows.isNotEmpty) {
            EBDatabase.collections["Projects"]!.selectedRowKey = EBDatabase.collections["Projects"]!.rows[0]["ProjectID"];
          }
        }
        if (EBDatabase.collections.containsKey("Inspections")) {
          if (EBDatabase.collections["Inspections"]!.rows.isNotEmpty) {
            EBDatabase.collections["Inspections"]!.selectedRowKey = EBDatabase.collections["Inspections"]!.rows[0]["InspectionID"];
          }
        }
        ctls.add(Padding(
            padding: EdgeInsets.only(left: cursor["x"] * 72.0, top: cursor["y"] * 72.0),
            child: SizedBox(width: directive["width"] * 72.0, height: directive["height"] * 72.0, child: reportWidget)));
        //appController.reloadApp();
        break;

      case "compileandrun":
        final testDirectives = EBDatabase.getCollectionValue(directive["source"])!.removeComments();
        final testType = EBDatabase.getCollectionValue(directive["type"]);
        EBCompile.compileErrors = [];
        EBCompile.compileSection(testDirectives, "TestForm", "Form");

        EBAppController.debugMessage = "";
        if (EBCompile.compileErrors.isNotEmpty) {
          for (var err in EBCompile.compileErrors as Iterable<String>) {
            EBAppController.debugMessage += "$err\n";
          }
        } else {
          final combinedDirectives = "${EBAppController.sectionSource["TestForm"]!}\n$testDirectives";
          EBCompile.compileErrors = [];
          EBAppController.compiledTemplate["TestForm"] = EBCompile.compileSection(combinedDirectives, "TestForm", "Form");
        }
        break;

      case "showcompiled":
        // print("COMPILED DIRECTIVES:");
        // for (EBDirective dir in directive["directives"]) {
        //   dir.remove("includeinsettingsform");
        //   dir.remove("allowblock");
        //   print("--- $dir");
        // }
        // processFormDirectives(directive["directives"]);
        String s = "";
        for (EBDirective dir in directive["directives"]) {
          dir.remove("includeinsettingsform");
          dir.remove("allowblock");
          s += "$dir\n";
        }
        EBForm.formData["Test1"] = s;
        break;

      case "drawsettingsform":
        print("Draw Settings");
        double y = directive["startrow"];
        final checked = true;
        final disabled = (EBForm.formState == "Display");
        final EBDirective style1 = {"fontcolor": "Black", "fontsize": 24.0, "align": "Left", "bold": true};
        final EBDirective style2 = {"fontcolor": "Black", "fontsize": 20.0, "align": "Left", "bold": true};
        final EBDirective style3 = {"fontcolor": "Black", "fontsize": 16.0, "align": "Left", "bold": true};
        final EBDirective style4 = {"fontcolor": "Black", "fontsize": 16.0, "align": "Left", "bold": false};
        final controlNames = <String>["ProjectName", "ClientName", "Address1", "Address2"];

        // Heading lines
        ctls.add(Label(x: directive["column1"], y: y, text: "Form Settings", style: style1));
        y += .6;

        for (String? cName in EBDatabase.collectionList) {
          if (cName == "Settings") continue;
          if (cName == "Templates") continue;
          final formName = "${cName!.substring(0, cName.length - 1).proper()}Form";
          var blockDirectives = <EBDirective>[];
          if (EBAppController.compiledTemplate.containsKey(formName)) {
            ctls.add(Label(x: directive["column1"], y: y, text: "$formName:".replaceAll("Form", " form"), style: style2));
            ctls.add(Label(x: directive["column2"], y: y, text: "Required?", style: style3));
            ctls.add(Label(x: directive["column3"], y: y, text: "Numeric?", style: style3));
            ctls.add(Label(x: directive["column4"], y: y, text: "Calendar?", style: style3));
            y += .5;
            final template = EBAppController.compiledTemplate[formName]!;
            for (final dir1 in template) {
              if (dir1["action"] == "if") {
                blockDirectives = dir1["directives"];
              } else {
                blockDirectives = [dir1];
              }

              for (EBDirective dir in blockDirectives) {
                final String? action = dir["action"];

                // Section heading lines can be defined using:
                //   <FormSettingsSection text="Heading text />
                //   <drawLabel label="Heading Text" includeInSettingsForm />
                //
                String? text = "";
                if (action == "formsettingssection") {
                  text = dir["text"];
                } else if (action == "drawlabel" && dir["includeinsettingsform"]) {
                  text = EBDatabase.evaluate(dir["label"]);
                }

                if (text!.isNotEmpty) {
                  y += .1;
                  ctls.add(Label(x: directive["column1"] + .2, y: y, text: text, style: style3));
                  y += .38;
                } else if (dir["action"] == "drawtextbox") {
                  if (dir["fromsettings"]) {
                    final String? desc = dir.containsKey("label") ? dir["label"] : dir["name"];
                    final String name = dir["name"];
                    ctls.add(Label(x: directive["column1"] + .2, y: y, text: desc, style: style4));
                    y += .1;
                    ctls.add(CheckBox(
                        x: directive["column2"],
                        y: y,
                        value: EBForm.formData["${name}Reqd"] == "Yes",
                        name: "${name}Reqd",
                        disabled: disabled,
                        updateDatabase: false,
                        updateCollectionName: "",
                        updateKeyValue: "",
                        clear: ""));
                    ctls.add(CheckBox(
                        x: directive["column3"],
                        y: y,
                        value: EBForm.formData["${name}Numeric"] == "Yes",
                        name: "${name}Numeric",
                        disabled: disabled,
                        updateDatabase: false,
                        updateCollectionName: "",
                        updateKeyValue: "",
                        clear: ""));
                    ctls.add(CheckBox(
                        x: directive["column4"],
                        y: y,
                        value: EBForm.formData["${name}Calendar"] == "Yes",
                        name: "${name}Calendar",
                        disabled: disabled,
                        updateDatabase: false,
                        updateCollectionName: "",
                        updateKeyValue: "",
                        clear: ""));
                    //ctls.add(CheckBox(directive["column2"], y, EBForm.formData[name + "Reqd"] == "Yes",     name + "Reqd",     disabled, false,  "",  ""));
                    //ctls.add(CheckBox(directive["column3"], y, EBForm.formData[name + "Numeric"] == "Yes",  name + "Numeric",  disabled, false, "", ""));
                    //ctls.add(CheckBox(directive["column4"], y, EBForm.formData[name + "Calendar"] == "Yes", name + "Calendar", disabled, false, "", ""));

                    y += .28;
                  }
                }
              }
            }
            y += .1;
          }
        }
        ctls.add(Label(x: .5, y: y + 2, text: ".", style: style1));
        break;

      case "dartcode":
        EBDatabase.collections["SourceFiles"]!.update({"SourceFileID": "S1", "Code": directive["code"]});
        //test1("");
        break;

      case "appreload":
        appController.reloadApp();
        break;

      case "createsettingsmenu":
        if (EBDatabase.collections.containsKey("Settings")) {
          final keys = <String?>[];
          for (var row in EBDatabase.collections["Settings"]!.rows) {
            keys.add(row["SettingID"]);
          }
          if (!keys.contains(directive["settingid"])) {
            EBDatabase.collections["Settings"]!.add({"SettingID": directive["settingid"], "SettingName": directive["settingname"]});
          }
        }
        break;

      default:
        return false;
    }
    return true;
  }

  static Future<void> executeOnFormLoadDirectives() async {
    for (var directive in onFormLoadDirectives as Iterable<Map<dynamic, dynamic>>) {
      _processCommonDirective(directive);
    }
  }

  static Future<void> executeBeforeSaveDirectives() async {
    for (var directive in beforeSaveDirectives as Iterable<Map<dynamic, dynamic>>) {
      if (directive["action"] == "geocode") {
        //if (!kIsWeb) {
        // Comments out 2023-06-25 = Crashes on bad/ incomplete address
        //List<Location> locations = await locationFromAddress("${EBDatabase.evaluate(directive["address"])}");
        //EBForm.formData[directive["name"]] = "${locations[0].latitude.toStringAsFixed(5)},${locations[0].longitude.toStringAsFixed(5)}";
        //print("GeoCode ${EBDatabase.evaluate(directive["address"])} to ${directive["name"]}\n${EBForm.formData[directive["name"]]}");
        //}
      } else {
        _processCommonDirective(directive);
      }
    }
  }

  static Future<void> executeAfterSaveDirectives() async {
    for (var directive in afterSaveDirectives as Iterable<Map<dynamic, dynamic>>) {
      if (directive["action"] == "loadwithfilters") {
        //await EBDatabase.loadWithFilters();
        debugPrint("loadWithFilters commented out");
      } else if (directive["action"] == "runcode") {
        await EBRunCode.run(directive["name"]);
      } else {
        _processCommonDirective(directive);
      }
    }
  }

  static void executeOnChangeDirectives() {
    for (var directive in EBExecute.onChangeDirectives as Iterable) {
      if (_processCommonDirective(directive)) continue;
      if (_processControlRenderingDirective(directive)) continue;
    }
  }

  static Future<void> executeOnAddDirectives(collection, lastRow) async {
    addLastRow = lastRow;
    addCollection = collection;
    for (EBDirective directive in onAddDirectives) {
      if (directive["action"] == "copyphotos") {
        // String parentKeyName = addCollection.keyName;
        // String sourceParentValue = addLastRow[parentKeyName]; // The last row before the row was added
        // String targetParentValue = addCollection.selectedRowKey;
        // if (sourceParentValue == null) continue;

        String? type = directive["type"]; // None, Last or All
        type = EBDatabase.evaluate(type);

        if (directive["condition"].isNotEmpty) {
          // Implemented for NRH, but replaced with the type option
          final String condition = directive["condition"];
          if (condition.contains("=")) {
            final fieldName = condition.split("=")[0];
            final value = condition.split("=")[1];
            var copyPrevString = EBForm.formData["CopyPreviousPhotos"];
            copyPrevString ??= "";
            final copyPrev = (copyPrevString == "Yes");
            if (!copyPrev) return;
          }
        }
        String? filterFieldName = "";
        if (directive.containsKey("filter")) {
          filterFieldName = directive["filter"];
        }
        String? exclude = "";
        if (directive.containsKey("exclude")) {
          exclude = directive["exclude"];
        }
        String? prefix = "";
        if (directive.containsKey("prefix")) {
          prefix = directive["prefix"];
        }

        String? selectedGroups = "";
        if (directive.containsKey("selectedgroups")) {
          selectedGroups = directive["selectedgroups"];
        }

        bool? setUsed = true;
        if (directive.containsKey("setused")) {
          setUsed = directive["setused"];
        }

        await addCollection!.copyPhotos(type!, filterFieldName, exclude, prefix, selectedGroups, setUsed);
      } else if (directive["action"] == "runcode") {
        await EBRunCode.run(directive["name"]);
      } else {
        print("*** Invalid onAdd directive: $directive");
      }
    }
  }
}
