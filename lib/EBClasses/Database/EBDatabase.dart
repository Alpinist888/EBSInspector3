// @formatter:off

import 'dart:async';
import 'dart:core';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:firebase_core/firebase_core.dart' as firebase_core;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:validators/validators.dart';

import '../../extensions.dart';
import '../../firebase_options.dart';
//import '../../widgets/progress.dart';
import '../../widgets/progress.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBCollection.dart';
import '../Offline/EBSqfLite.dart';
import '../Other/EBAppController.dart';
import '../Other/EBReport.dart';
import '../Other/EBUtil.dart';
import '../UI/EBAppMenu2.dart';
import '../UI/EBForm.dart';
import 'EBAuth.dart';
import 'EBDatabaseScripts.dart';

class EBDatabase {
  // PROPERTIES:
  // -----------

  //static String databaseMode = "Demo";
  static bool online = true;
  static bool firestoreAuthenticated = false;
  static EBSqfLite sqfLite = EBSqfLite();
  //static String databaseName = "";
  static bool testMode = false; // Sequential primary keys are generated in testMode (versus 10 character random keys)
  static List<String>? collectionNames; // NOT IMPLEMENTED. Used by EBCompile to validate collection references - before collections has been set.
  static Map<String, List<String>>? fieldNames; // NOT IMPLEMENTED. Used by EBCompile to validate field names.
  static Map<String, EBCollection> collections = {};
  static Map<String, EBCollection?> collectionsByReference = {};
  static List<String> collectionList = [];

  static Map<String, String?> defineVars = {
    "#Year#": "${DateTime.now().year}",
    "#test#": "1",
    "#RunningTest#": "No",
    "#ShortName#": ""
  }; // Can be double, i.e. pageNumber
  static Map<String, String?> defineMemos = {};
  static String defaultCollectionName = ""; // This is used in EBList to allow field reference without the collection name. Bad design... To be removed.
  static bool processingMergeExpression = false;
  static String useCollection = "";
  static late EBCollection dbCollection;
  static String dbFields = "";
  static bool trace = false;
  static List<String> stackVals = [];
  static String deviceDocuments = "";
  static Map<String, Uint8List?> preloadedImages = {};
  static late CollectionReference<EBDirective> fsTransactions;
  static SharedPreferences? pref;
  static Map<String, String?> templatesForIncludes = {};
  static EBDatabaseScripts scriptObj = EBDatabaseScripts();
  static Map<String, String> traceValues = {};
  static bool isFiltered = false;
  static bool usingListeners = true; // Listeners are used if Projects are not filtered

  // METHODS:
  // --------
  //  initialize()
  //  list(collectionName)
  //  evaluate(collection.fieldName)

  static Future<bool> authenticateFirestore() async {
    await firebase_core.Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    try {
      final res = await firebase_auth.FirebaseAuth.instance.signInWithEmailAndPassword(email: "jmaybee@ebusiness-solutions.ca", password: "MayaMaya123");
      EBDatabase.firestoreAuthenticated = true;
      return true;
    } catch (e) {
      print("Firestore authentication failed.  $e");
      return false;
    }
  }

  static Future<void> signOutFirestore() async {
    await firebase_auth.FirebaseAuth.instance.signOut();
    EBDatabase.firestoreAuthenticated = false;
  }

  static Future<void> initialize(EBDirectives dbDirectives) async {
    collections = {};
    collectionList = [];
    collectionsByReference = {};
    final dbSave = EBAuth.templateName;
    for (var directive in dbDirectives) {
      final String? collectionName = directive["name"];
      if (EBAuth.authorizedCollections.isNotEmpty) {
        if (EBAuth.authorizedCollections[0] != "All") {
          if (!EBAuth.authorizedCollections.contains(collectionName)) continue;
        }
      }
      EBDatabase.createCollection(directive);
    }
  }

  static void createCollection(EBDirective directive) {
    final String collectionName = directive["name"];

    // These validations are only required for test scripts that don't use compiled directives
    if (directive["parent"] == null) directive["parent"] = "";
    if (directive["keyprefix"] == null) directive["keyprefix"] = directive["name"].substring(0, 1);
    if (directive["sequence"] == null) directive["sequence"] = "";
    if (directive["selected"] == null) directive["selected"] = "";
    if (directive["from"] == null) directive["from"] = "";
    if (directive["database"] == null) directive["database"] = "";
    if (directive["groups"] == null) directive["groups"] = "";

    if (directive["parent"] != "") {
      if (!collections.containsKey(directive["parent"])) {
        print(directive);
        print("*** EBDatabase.initialize() error - Invalid parent name = '${directive["parent"]}'");
        print(EBDatabase.collectionList);
        return;
      }

      collections[collectionName] = EBCollection(
          collectionName: collectionName,
          keyName: directive["key"],
          keyPrefix: directive["keyprefix"],
          sequence: directive["sequence"],
          parent: collections[directive["parent"]],
          selected: directive["selected"],
          from: directive["from"],
          database: directive["database"],
          groups: directive["groups"],
          logFile: directive["logfile"],
          onlineOnly: directive["onlineonly"] == "Yes");
    } else {
      collections[collectionName] = EBCollection(
          collectionName: collectionName,
          keyName: directive["key"],
          keyPrefix: directive["keyprefix"],
          sequence: directive["sequence"],
          selected: directive["selected"],
          from: directive["from"],
          database: directive["database"],
          groups: directive["groups"],
          logFile: directive["logfile"],
          onlineOnly: directive["onlineonly"]);
    }

    collections[collectionName]!.filterDirectives = [];
    if (directive.containsKey("directives")) {
      for (EBDirective enclosedDirective in directive["directives"]) {
        if (enclosedDirective["action"] == "filter") collections[collectionName]!.filterDirectives.add(enclosedDirective);
      }
    }

    final refName = collectionName.substring(0, collectionName.length - 1).toLowerCase();
    collectionsByReference[refName] = collections[collectionName];
    collectionList.add(collectionName);
    collections[collectionName]!.selectedRowKey = "";
  }

  static Future<void> load() async {
    // This is used for online loading from Firestore.
    // Loading from sqfLite tables is done in EBOffline.dbLoadOffline()

    String msg = "Loading ";

    usingListeners = true;
    isFiltered = false;
    if (EBDatabase.collections.containsKey("Projects")) {
      isFiltered = EBDatabase.collections["Projects"]!.filterDirectives.isNotEmpty;
      usingListeners = !isFiltered;
    }

    // Initiate progress widget
    final progressValue = StreamController<double>();
    final progressMessage = StreamController<Widget>();
    final progressFinal = Completer<void>();

    unawaited(progress(
      context: EBAppController.context!,
      title: const Text("Loading database"),
      value: progressValue.stream,
      message: progressMessage.stream,
      result: progressFinal.future,
    ));
    progressValue.add(1);
    int nCollection = 0;

    for (String collectionName in collectionList) {
      nCollection += 1;
      progressMessage.add(Text(collectionName));
      progressValue.add(nCollection / collectionList.length);

      // Don't load ODL collections - If the collection is the ODL collection or it's child (On Demand Loading)
      if (EBAuth.ondemandLoading!.isNotEmpty) {
        final EBCollection c = EBDatabase.collections[collectionName]!;
        if (c.isChild) {
          if (c.parent!.collectionName == EBAuth.ondemandLoading) {
            c.parent!.parent!.childOndemandLoading = true;
            continue;
          }
        }
        if (EBAuth.ondemandLoading == collectionName) {
          c.parent!.childOndemandLoading = true;
          continue;
        }
      }
      final EBCollection c = EBDatabase.collections[collectionName]!;
      c.rows.clear();

      // Check that filters are only applied to Projects collection
      if (c.filterDirectives.isNotEmpty) {
        if (collectionName != "Projects") {
          msg += "*** Filters are only allowed on Projects ***";
          c.filterDirectives = [];
        }
      }

      final String msgStart = msg;

      final DateTime startTime = DateTime.now();
      int rowCount = 0;
      if (!isFiltered) {
        final query = await EBDatabase.collections[collectionName]!.fsCollection!.count().get();
        rowCount = query.count!;

        List<String> shardChars = [];
        if (rowCount > 50000) {
          shardChars = "0369CFILORUXadgjmpsvy{".split('');
        } else if (rowCount > 9000) {
          shardChars = "05AFKPUZejot{".split('');
        } else {
          shardChars = "0{".split('');
        }
        for (int n = 0; n < shardChars.length - 1; n++) {
          await c.loadAndListen(shardChars[n], shardChars[n + 1], "");
          final nLoaded = EBDatabase.collections[collectionName]!.rows.length;
          EBAuth.displayProgress("$msgStart, $nLoaded ${c.collectionName}");
        }
      } else {
        // Filtered
        await c.loadFiltered();
        if (c.rows.length == 9999) {
          EBAuth.displayProgress("$msgStart, Max rows exceeded for ${c.collectionName}");
        }
      }

      final DateTime endTime = DateTime.now();
      final String nSeconds = "${endTime.difference(startTime).inSeconds}";

      if (msg != "Loading ") msg += ", ";
      final nLoaded = EBDatabase.collections[collectionName]!.rows.length;
      msg += "$nLoaded ${c.collectionName}";
      //if (!kReleaseMode) {
      //  msg += " ($nSeconds)";
      //}
      // Check document count if not filtered
      if (!isFiltered && collectionName != "Accounts" && collectionName != "Users") {
        if (nLoaded != rowCount) {
          msg += ", Missing = ${rowCount - nLoaded}";
        }
      }

      EBAuth.displayProgress(msg);
    }

    progressFinal.complete();
    msg += ". Completed.";
    await Future.delayed(Duration(seconds: 2));
    EBAuth.displayProgress(msg);

    EBAppMenu2.selectedItem = 0;
    await appController.init();
  }

  static bool loadAppData(String source) {
    // String name
    bool firstLine;
    List<String> names; // Column (field) names
    List<int> nameStart; // Column start positions
    List<int> nameEnd; // Column end positions
    List<String> sectionLines;

    final sectionContent = EBUtil.sectionsFromString(source);

    for (String? collectionName in sectionContent.keys) {
      EBDatabase.collections[collectionName]!.rows = [];
      sectionLines = sectionContent[collectionName]!.split("\n");

      if (sectionLines[sectionLines.length - 1].trim().isEmpty) sectionLines.removeLast();

      firstLine = true;
      names = [];
      nameStart = [];
      nameEnd = [];

      for (var line in sectionLines as Iterable<String>) {
        if (line.trim().isEmpty) continue;
        if (firstLine) {
          // --- First non-comment row contains field names
          firstLine = false;
          names = line.split(" ");
          names.removeWhere((item) => item == "");

          var iName = 0;
          for (var name in names as Iterable<String>) {
            nameStart.add(line.indexOf(name));
            if (iName > 0) {
              nameEnd.add(nameStart[iName]);
            }
            iName += 1;
          }
          nameEnd.add(line.length - 1);
        } else {
          // --- Data row - add to collection
          line += " " * 100;
          String value;
          final row = <String, String>{};
          for (var j = 0; j < names.length; j++) {
            if (j == names.length - 1) nameEnd[j] = line.length;
            value = line.substring(nameStart[j], nameEnd[j]).trim();
            row[names[j]] = value;
            if (value.toLowerCase().endsWith(".jpg") || value.toLowerCase().endsWith(".png")) {
              //images[value] = (await rootBundle.load("assets/images/$value")).buffer.asUint8List();
            }
          }
          EBDatabase.collections[collectionName]!.add(row);
        }
      }
    }
    return true;
  }

  static Future<void> generateTestRows() async {
    final p = collections["Projects"]!;
    final i = collections["Inspections"];
    final ph = collections["Photos"];
    final iInspectionID = 100;
    final iStore = 100;
    final iPhoto = 100;
    final markup = <String, dynamic>{"action": "drawline", "lineWidth": 2};
    final row = <String, dynamic>{"ProjectID": "P4", "markup": markup};
    await p.addBulk({});

    // 100 projects x 30 = 3,000 inspections x 30 photos = 90,000 photos
    // for (int iProject = 10; iProject< 20; iProject++) {
    //   p.addBulk({"ProjectID": "P$iProject", "ProjectName": "Proj $iProject"});
    //   print("===== Project P$iProject");
    //   for (int iIns = 1; iIns <= 30; iIns++) {
    //     i.addBulk({"ProjectID": "P$iProject", "InspectionID": "I$iInspectionID", "StoreNumber":"$iStore", "StoreName": ""});
    //     iInspectionID += 1;
    //     iStore += 1;
    //     for (int iPh = 1; iPh <= 30; iPh++) {
    //       ph.addBulk({"PhotoID": "PH$iPhoto", "InspectionID": "I$iInspectionID", "PhotoNumber": "$iPhoto", "Comments": "asd asd asd asd asd asd asd asd asd asd"});
    //       iPhoto += 1;
    //     }
    //   }
    // }

    // EBCollection q = collections["Quotes"];
    // EBCollection i = collections["Items"];
    //
    // int iItem = 100;
    //
    // // 100 quotes x 100 items = 10,000 inspections x 30 photos = 90,000 photos
    // for (int iQuote = 10; iQuote <= 30; iQuote++) {
    //   q.addBulk({"QuoteID": "Q$iQuote", "QuoteNumber": "$iQuote", "ClientName": "Client $iQuote"});
    //   print("===== Quote Q$iQuote");
    //
    //   for (int j = 1; j <= 100; j++) {
    //     i.addBulk({"ItemID": "I$iItem", "QuoteID": "Q$iQuote", "Item":"$iItem", "ItemNumber": "$iItem", "ItemName": "Item $iItem", "Cost": "\$10"});
    //     iItem += 1;
    //   }
    // }
  }

  // getDataValue tests:

  // <print data="=====Starting" />
  // <print data=project.ProjectName />
  // <print data=project.ProjectName.toLowerCase />
  // <print data="Project = #project.ProjectName#" />
  // <print data="Project(lc)= #project.ProjectName.toLowerCase#" />
  // <print data="Tech reps= #settings.options.Technicians#" />
  // <print data=#var1# />
  // <Define name=#var1# value="This is var1" />
  // <print data=#var1# />
  // <print data=#var1#.toLowerCase />
  // <Define name=#var2# value="This is var2" />
  // <print data="Two vars #var1# and #var2#" />
  // <print data="#var1# and #var2#" />
  // <define name=#UsePlural# value=Yes />
  // <print data="The #inspection/inspections# #was/were# completed." />
  // <define name=#UsePlural# value=No />
  // <print data="The #inspection/inspections# #was/were# completed." />

  // getCollectionValue was added 2021-10-22 to solve a problem in devTools, where #vars# were replaced in the retrieved source memo.
  // (which is a requirement in ILD).
  // This code is duplicated from getDataValue, so re-factoring/ redesign is required.
  // Perhaps there should be an option to allow/ disable the second-level replaces.

  static String? getCollectionValue(String s) {
    //  Reference prefixes (project.ProjectName)
    //  ----------------------------------------
    //
    // The reference can be:
    //   - A field on the current form - ctl.FieldName or form.FieldName
    //   - A reference to the select row in a collection - project.Field, inspection.FieldName
    //   - A reference to a row in the Settings collection using the primary key - settings.preference.FieldName
    //
    String? result = "";
    final parts = s.split(".");

    if (parts.length == 1 && defaultCollectionName.isNotEmpty) {
      // --- collection reference using default collection name
      final rows = collections[defaultCollectionName]!.selectedRow();
      if (rows.isNotEmpty) {
        if (rows.containsKey(s)) {
          result = rows[s];
          result ??= "";
          debugPrint("----- EBDatabase.getCollectionValue  defaultCollectionName applied  $s");
        }
      }
    } else if (parts.length == 2 && !["jpg", "jpeg", "png"].contains(parts[1].toLowerCase())) {
      // --- collection prefix referencing selected row  - project.ProjectName
      final String refValue = parts[0].toLowerCase();
      final String fieldName = parts[1];

      if (refValue == "ctl" || refValue == "form") {
        result = EBForm.get(fieldName);
      } else {
        EBCollection? c;
        EBDirective selectedRow;
        if (EBDatabase.collectionsByReference.containsKey(refValue)) {
          c = collectionsByReference[refValue];
          selectedRow = EBDatabase.collectionsByReference[refValue]!.selectedRow();

          if (selectedRow.containsKey(fieldName)) {
            result = selectedRow[fieldName];
          } else if (fieldName.toLowerCase() == "count") {
            result = EBDatabase.collectionsByReference[refValue]!.rows.length.toString();
          } else if (fieldName.toLowerCase() == "childcount") {
            var iCount = 0;
            if (c!.isParent) {
              for (EBDirective childRow in c.child!.rows) {
                if (childRow[c.keyName] == c.selectedRow()[c.keyName]) iCount += 1;
              }
            }

            result = iCount.toString();
          } else if (fieldName.toLowerCase() == "grandchildcount") {
            var iCount = 0;
            if (c!.isParent) {
              if (c.child!.isParent) {
                // Get the child keys
                final childKeys = <String?>[];
                for (EBDirective childRow in c.child!.rows) {
                  if (childRow[c.keyName] == c.selectedRow()[c.keyName]) {
                    childKeys.add(childRow[c.child!.keyName]);
                  }
                }
                // Count grandChild rows that match one of the child keys
                for (EBDirective grandChildRow in c.child!.child!.rows) {
                  if (childKeys.contains(grandChildRow[c.child!.keyName])) iCount += 1;
                }
              }
            }
            result = iCount.toString();
          } else {
            result = "";
          }
        }
      }
    }
    return result;
  }

  static void saveSelectedRowKeys() {
    for (String? collectionName in EBDatabase.collectionList) {
      EBDatabase.collections[collectionName]!.savedSelectedRowKey = EBDatabase.collections[collectionName]!.selectedRowKey;
    }
  }

  static void restoreSelectedRowKeys() {
    for (String? collectionName in EBDatabase.collectionList) {
      EBDatabase.collections[collectionName]!.selectedRowKey = EBDatabase.collections[collectionName]!.savedSelectedRowKey;
    }
  }

  static String evaluateCalc(String s) {
    var result = "";
    final expr = s.toLowerCase().replaceAll("calc.", "");

    switch (expr) {
      case "numberofaddedphotos":
        result = "0.0"; //0"${sql.nAddedPhotos}";
        break;

      case "numberofaddedinspections":
        result = "0.0"; //${sql.nAddedInspections}";
        break;

      default:
    }

    return result;
  }

  static String? evaluate(String? s) {
    //debugPrint("=== evaluate $s");
    // This method converts expressions, such as data attributes, into values:
    //   #vars# such as #PageNumber#, #var# and <Define ... /> vars
    //   ? Expressions
    //   Data references, such as project.ProjectName
    //   Settings references, such as setting.Memos.SummaryMemo
    //   Modifiers, such as toLowerCase and toInt
    if (s == null) return "";
    if (s.isEmpty) return "";
    if (s.toLowerCase().startsWith("calc.")) {
      return evaluateCalc(s);
    }

    // if (s.toLowerCase() == "debug.output") {
    //   return EBAppController.debugMessage;
    // }

    if (s.toLowerCase().startsWith("sourcefile.") && s.split(".").length > 2) {
      final parts = s.split(".");
      final fileName = parts[1];
      //return "file=${parts[1]}  case=${parts[2]}";
      final c = EBDatabase.collections["SourceFiles"]!;

      // Get the source file
      var result = "";
      String? sourceLines = "";
      for (EBDirective row in c.rows) {
        if (row["Name"].toLowerCase() == parts[1].toLowerCase()) {
          sourceLines = row["Code"];
          break;
        }
      }
      if (sourceLines == "") return "";

      var found = false;
      if (parts.length == 3) {
        // data=source.FileName.case
        final String caseName = parts[2];
        for (var line in sourceLines!.split("\n")) {
          if (found) {
            if (line.trim().startsWith("break;")) return result;
            result += "$line\n";
          } else if (line.toLowerCase().contains('case "$caseName"'.toLowerCase())) {
            found = true;
          }
        }
        return "";
      }

      var found1 = false;
      var found2 = false;
      if (parts.length == 4) {
        // data=source.FileName.method.case
        final String methodName = parts[2];
        final String caseName = parts[3];

        for (var line in sourceLines!.split("\n")) {
          if (found1) {
            if (found2) {
              if (line.trim().startsWith("break;")) return result;
              result += "$line\n";
            } else if (line.toLowerCase().contains('case "$caseName"'.toLowerCase())) {
              found2 = true;
            }
          } else if (line.toLowerCase().contains("$methodName(".toLowerCase())) {
            found1 = true;
          }
        }
      }

      return "";
      // String src = EBDatabase.collections["SourceFiles"].selectedRow()["Code"];
      // int n = 0;
      // String result = "";
      // for (String line in src.split("\n")) {
      //   n += 1;
      //   if (n > 5) break;
      //   result += "$line\n";
      // }
      // return result;
    }

    // --- Remove modifiers
    var toLowerCase = false;
    var formatInt = false;
    var formatPaddedInt = false;
    var combineLines = false;
    var replaceSpecialChars = false;
    var getNext = false;
    var getLast = false;
    var sortDate = false;
    var commaDate = false;
    var extractImageName = false;
    var extractFirstLine = false;
    var extractDay = false;
    var extractMonth = false;
    var extractMonthNumber = false;
    var extractYear = false;
    var timestamp = false;
    var toFullMonth = false;
    var createList = false;

    if (s.toLowerCase().startsWith("accountimage.")) {
      final fileName = s.substring(13).toLowerCase();
      for (var row in collections["AccountImages"]!.rows) {
        if (row["FileName"]!.toLowerCase() == fileName) {
          return row["url"];
        }
      }
      return "";
    } else if (s.toLowerCase().startsWith("accountimages.")) {
      final fileName = s.substring(14).toLowerCase();

      for (var row in collections["AccountImages"]!.rows) {
        if (row["FileName"]!.toLowerCase() == fileName) {
          return row["url"];
        }
      }
      return "";
    } else if (s.toLowerCase().startsWith("user.")) {
      final key = s.substring(5);
      if (EBAuth.userCredentials.containsKey(key)) {
        s = EBAuth.userCredentials[key];
      }
    } else if (s.trim().toLowerCase().endsWith(".tolowercase")) {
      s = s.trim();
      toLowerCase = true;
      s = s.substring(0, s.length - 12);
    } else if (s.toLowerCase().endsWith(".int")) {
      formatInt = true;
      s = s.substring(0, s.length - 4);
    } else if (s.toLowerCase().endsWith(".paddedint")) {
      formatPaddedInt = true;
      s = s.substring(0, s.length - 10);
    } else if (s.toLowerCase().endsWith(".combinelines")) {
      combineLines = true;
      s = s.substring(0, s.length - 13);
    } else if (s.toLowerCase().endsWith(".replacespecialchars")) {
      replaceSpecialChars = true;
      s = s.substring(0, s.length - 20);
    } else if (s.toLowerCase().endsWith(".next")) {
      s = s.substring(0, s.length - 5);
      getNext = true;
    } else if (s.toLowerCase().endsWith(".last")) {
      s = s.substring(0, s.length - 5);
      getLast = true;
    } else if (s.toLowerCase().endsWith(".sortdate")) {
      s = s.substring(0, s.length - 9);
      sortDate = true;
    } else if (s.toLowerCase().endsWith(".commadate")) {
      s = s.substring(0, s.length - 10);
      commaDate = true;
    } else if (s.toLowerCase().endsWith(".tofullmonth")) {
      s = s.substring(0, s.length - 12);
      toFullMonth = true;
    } else if (s.toLowerCase().endsWith(".imagename")) {
      s = s.substring(0, s.length - 10);
      extractImageName = true;
    } else if (s.toLowerCase().endsWith(".firstline")) {
      s = s.substring(0, s.length - 10);
      extractFirstLine = true;
    } else if (s.toLowerCase().endsWith(".day")) {
      s = s.substring(0, s.length - 4);
      extractDay = true;
    } else if (s.toLowerCase().endsWith(".month")) {
      s = s.substring(0, s.length - 6);
      extractMonth = true;
    } else if (s.toLowerCase().endsWith(".monthnumber")) {
      s = s.substring(0, s.length - 12);
      extractMonthNumber = true;
    } else if (s.toLowerCase().endsWith(".year")) {
      s = s.substring(0, s.length - 5);
      extractYear = true;
    } else if (s.toLowerCase().endsWith(".timestamp")) {
      s = s.substring(0, s.length - 10);
      timestamp = true;
    } else if (s.toLowerCase().endsWith(".list")) {
      s = s.substring(0, s.length - 5);
      createList = true;
    }

    // replace #ShortName# - Used for user-specific field references.
    if (EBDatabase.defineVars.containsKey("#ShortName#")) {
      s = s!.replaceAll("#ShortName#", EBDatabase.defineVars["#ShortName#"]!);
    }

    var result = s!;

    if (result.startsWith("?") && result.contains(";")) {
      // ?exp;Pre-Roof:Start-Up;Start-Up:Pre-Cap;Pre-Cap:Final;Final:Final;else:Pre-Roof
      final parts = s.trim().split(";");
      final testValue = evaluate(parts[0].substring(1))!.toLowerCase();
      var found = false;
      for (var i = 1; i < parts.length; i++) {
        final matchTest = parts[i].split(":")[0].toLowerCase();
        if (matchTest == testValue) {
          result = parts[i].split(":")[1];
          found = true;
          break;
        }
      }
      if (!found) {
        if (parts.last.split(":")[0].toLowerCase() == "else") {
          result = parts.last.split(":")[1];
        }
      }
    } else if (s.startsWith("?") && s.split(":").length == 2) {
      // ?#UserGroup#=Admin,ProjectManager:enabled/disabled

      final parts = s.trim().split(":");
      final exp = parts[0].toLowerCase().trim();
      var result = parts[1];
      var operator = "";
      if (exp.contains("!=")) {
        operator = "!=";
      } else if (exp.contains("=")) {
        operator = "=";
      }

      String? val1 = exp.split(operator)[0];
      String? val2 = exp.split(operator)[1];

      val1 = EBDatabase.evaluate(val1);
      val2 = EBDatabase.evaluate(val2);

      final val2List = val2!.split(",");
      final matches = (operator == "=" && val2List.contains(val1)) || (operator == "!=" && !val2List.contains(val1));

      final results = result.split("/");
      result = matches ? results[0] : results[1];
    }

    // #vars# - either from <Defines ...>   or as a plural operator such as #was/were# that uses #UsePluralForm# to set value
    if (s.startsWith("#") && s.endsWith("#")) {
      if (s.toLowerCase() == "#var#") {
        result = EBForm.varValue.toStringAsFixed(0);
      } else if (s.contains("=") && s.endsWith("#")) {
        // #UserGroup=Admin,ProjectManager#
        var useNot = false;
        var operator = "=";
        if (s.contains("!=")) {
          useNot = true;
          operator = "!=";
        }
        final parts = s.split(operator);
        final val1 = EBDatabase.evaluate("${parts[0]}#");
        final compareVals = parts[1].removeLast().split(",");
        if (useNot) {
          result = !compareVals.contains(val1) ? "Yes" : "No";
        } else {
          result = compareVals.contains(val1) ? "Yes" : "No";
        }
      } else if (defineVars.containsKey(s)) {
        result = defineVars[s]!;
      }
    }

    //  Reference prefixes (project.ProjectName)
    //  ----------------------------------------
    //
    // The reference can be:
    //   - A field on the current form - ctl.FieldName or form.FieldName
    //   - A reference to the select row in a collection - project.Field, inspection.FieldName
    //   - A reference to a row in the Settings collection using the primary key - settings.preference.FieldName
    //
    final parts = s.split(".");
    if (parts.length == 1 && defaultCollectionName.isNotEmpty) {
      // --- collection reference using default collection name
      final rows = collections[defaultCollectionName]!.selectedRow();
      if (rows.isNotEmpty) {
        if (rows.containsKey(s)) {
          result = rows[s] ?? "";
          //debugPrint("----- EBDatabase.evaluate  defaultCollectionName applied $s");
        }
      }
    } else if (parts.length == 2 && !["jpg", "jpeg", "png"].contains(parts[1].toLowerCase())) {
      // --- collection prefix referencing selected row  - project.ProjectName
      final String refValue = parts[0].toLowerCase();
      final String fieldName = parts[1];

      if (refValue == "ctl" || refValue == "form") {
        result = EBForm.get(fieldName)!;
      } else if (refValue == "auth") {
        result = (EBAuth.authForm.containsKey(fieldName)) ? EBAuth.authForm[fieldName]! : "";
      } else if (refValue == "pref" || refValue == "preference") {
        result = EBDatabase.pref!.getString(fieldName) ?? "";
      } else if (refValue == "query") {
        // Reference to EBReport.queryRow
        final queryField = s.substring(6);
        if (EBReport.queryRow.containsKey(queryField)) {
          result = EBReport.queryRow[queryField]!;
        } else {
          result = "";
        }
      } else {
        EBCollection? c;
        EBDirective selectedRow;
        if (collectionsByReference.containsKey(refValue)) {
          c = collectionsByReference[refValue];
          selectedRow = c!.selectedRow();

          if (selectedRow.containsKey(fieldName)) {
            result = selectedRow[fieldName];
          } else if (fieldName.toLowerCase() == "count") {
            result = c.rows.length.toString();
          } else if (getLast) {
            result = c.last(fieldName)!;
          } else if (getNext) {
            result = c.next(fieldName);
          } else if (fieldName.toLowerCase() == "childcount") {
            int? iCount = 0;
            final keyValue = c.selectedRow()[c.keyName];
            // EBCollection.childRowCounts[] is generated in EBListBuilder.
            if (c.childRowCounts.containsKey(keyValue)) iCount = c.childRowCounts[keyValue];
            if (iCount == 0) {
              result = (!c.childOndemandDocumentsLoaded.contains(c.selectedRowKey)) ? "-" : "0";
              if (EBAuth.ondemandLoading!.isEmpty) result = "0";
            } else {
              result = iCount.toString();
            }
          } else if (fieldName.toLowerCase() == "grandchildcount") {
            var iCount = 0;
            if (c.isParent) {
              if (c.child!.isParent) {
                // Get the child keys
                final childKeys = <String?>[];
                for (EBDirective childRow in c.child!.rows) {
                  if (childRow[c.keyName] == c.selectedRow()[c.keyName]) {
                    childKeys.add(childRow[c.child!.keyName]);
                  }
                }
                // Count grandChild rows that match one of the child keys
                for (EBDirective grandChildRow in c.child!.child!.rows) {
                  if (childKeys.contains(grandChildRow[c.child!.keyName])) iCount += 1;
                }
              }
            }
            result = iCount.toString();
          } else {
            result = "";
          }
        }
      }
    } else if (parts.length == 3 && parts[0].toLowerCase().startsWith("setting")) {
      // --- settings prefix  - settings.memos.SummaryMemo
      if (EBDatabase.collections.containsKey("Settings")) {
        final c = EBDatabase.collections["Settings"]!;
        final String refValue = parts[1].toLowerCase();
        //if (refValue == "selectlists") refValue = "selectlist";
        final String fieldName = parts[2];
        for (EBDirective row in c.rows) {
          if (row.containsKey("SettingName")) {
            var match = false;
            // Allow for "s" in reference name... i.e. selectList.  or  selectLists.
            if (row["SettingName"].toLowerCase() == refValue) match = true;
            if (row["SettingName"].toLowerCase() == refValue.removeLast()) match = true;
            if (match) {
              if (row.containsKey(fieldName)) {
                result = row[fieldName];
              } else {
                result = s;
              }
              return result;
            }
          }
        }
      }
    }

    // Merge expressions - processingMergeExpressions is used to limit call-back from replaceMergeFields to 1 level.
    if (result.split("#").length > 2 && !processingMergeExpression) {
      processingMergeExpression = true;
      final mergeResult = replaceMergeFields(result);
      processingMergeExpression = false;
      if (mergeResult != result) return mergeResult.replaceAll("%NumberSign", "#");
    }

    result = result.replaceAll("#var#", EBForm.varValue.toStringAsFixed(0));
    result = result.replaceAll("#TemplateName#", EBAuth.templateName!);
    //if (EBDatabase.defineVars.containsKey("#PageNumber#"))    result = result.replaceAll("#PageNumber#",    EBDatabase.defineVars["#PageNumber#"]);
    //if (EBDatabase.defineVars.containsKey("#NumberOfPages#")) result = result.replaceAll("#NumberOfPages#", EBDatabase.defineVars["#NumberOfPages#"]);
    //if (EBDatabase.defineVars.containsKey("#MemoHeight#"))    result = result.replaceAll("#MemoHeight#",    EBDatabase.defineVars["#MemoHeight#"]);
    if (EBDatabase.defineVars.containsKey("#Year#")) result = result.replaceAll("#Year#", DateTime.now().year.toString());

    result = result.replaceAll("*cr*", "\n");
    result = result.replaceAll("’", "'");
    result = result.replaceAll("”", '"');
    result = result.replaceAll("''", "'");
    result = result.replaceAll("%qt", "'");
    result = result.replaceAll("%dqt", '"');
    result = result.replaceAll("–", "-");

    if (formatInt) {
      if (isNumeric(result)) {
        result = "${int.parse(result)}";
      }
    }
    if (formatPaddedInt) {
      // Changes made for Pretium
      // // "1" --> "10"
      // // "1A" -> "11"
      // // "11" -> "110"
      // String result2 = result;
      // if (isNumeric(result2)) {
      //   result2 += "0";
      // } else {
      //   result2 = result2.replaceAll("A","1").replaceAll("B","2").replaceAll("C","3").replaceAll("D","4").replaceAll("E","5").replaceAll("F","6");
      // }
      // if (isNumeric(result2)) {
      //   result2 = "0000${int.parse(result2)}";
      //   result = result2.substring(result2.length - 3);
      // }
      if (isNumeric(result)) {
        if (result.length == 1) {
          result = "0$result";
        }
      }
    }

    if (toLowerCase) {
      result = result.toLowerCase();
    }
    if (combineLines) {
      var newResult = "";
      for (var line in result.split("\n")) {
        if (!line.trim().endsWith(",")) line = "${line.trim()},";
        newResult += "$line "; // /n
      }
      result = newResult.substring(0, newResult.length - 2); // Remove last comma and space
    }
    if (replaceSpecialChars) {
      result = result.replaceAll(" ", "").replaceAll(".", "x").replaceAll("#", "x").replaceAll("-", "x").replaceAll("_", "x").replaceAll("+", "x");
      result = result.replaceAll("\$", "x").replaceAll("%", "x").replaceAll("@", "x").replaceAll("*", "x").replaceAll("'", "x").replaceAll('"', "x");
      result = result.replaceAll("<", "x").replaceAll(">", "x").replaceAll("/", "x").replaceAll("\\", "x");
    }

    if (sortDate) {
      result = result.sortableDate();
    } else if (commaDate) {
      final parts = result.split(" ");
      if (parts.length == 3) {
        if (parts[2].startsWith("19") || parts[2].startsWith("20")) {
          result = "${parts[0]} ${parts[1]}, ${parts[2]}";
        }
      }
    }
    if (extractImageName) {
      result = result.filenameFromUrl();
    }
    if (extractFirstLine) result = result.trim().split("\n")[0];
    if (extractDay) {
      if (result.split(" ").length == 3) result = result.split(" ")[1];
      if (result.length == 1) result = "0$result";
    }
    if (extractMonth) {
      if (result.split(" ").length == 3) result = result.split(" ")[0];
    }
    if (extractMonthNumber) {
      if (result.split(" ").length == 3) {
        final cMonth = result.split(" ")[0];
        if ("Jan,Feb,Mar,Apr,May,Jun,Jul,Aug,Sep,Oct,Nov,Dec".contains(cMonth)) {
          final nMonth = ("Jan,Feb,Mar,Apr,May,Jun,Jul,Aug,Sep,Oct,Nov,Dec".indexOf(cMonth)) ~/ 4 + 1;
          result = "$nMonth";
        } else {
          result = "??";
        }
        if (result.length == 1) result = "0$result";
      }
    }
    if (extractYear) {
      if (result.split(" ").length == 3) result = result.split(" ")[2];
    }

    if (timestamp) {
      result = EBUtil.dateFromTimestamp(result);
    }

    if (toFullMonth) {
      if (result.length == 7) {
        final cYear = result.substring(0, 4);
        final iMonth = int.parse(result.substring(5));
        final cMonth = "January, February, March, April, May, June, July, August, September, October, November, December".split(",")[iMonth - 1].trim();
        result = "$cMonth $cYear";
      }
    }

    if (createList) {
      result = "";
      final sortedRows = EBDatabase.collectionsByReference["project"]!.rows.sortByPropertyText("ProjectNumber");
      for (var row in sortedRows) {
        result = "$result,${row["ProjectNumber"]}";
      }
    }

    result = result.replaceAll("%NumberSign", "#");
    result = result.replaceAll("%DoubleQuote", '"');
    result = result.replaceAll("%SingleQuote", "'");
    return result;
  }

  static String replaceMergeFields(String text) {
    var inMergeString = false;
    var mergeString = "";
    var result = "";

    for (var i = 0; i < text.length; i++) {
      if (text[i] == "#") {
        if (!inMergeString) {
          // Start of merge string
          inMergeString = true;
          mergeString = "";
        } else {
          // End of merge string
          String? mergeValue = "";
          inMergeString = false;
          if (defineVars.containsKey("#$mergeString#")) {
            mergeValue = defineVars["#$mergeString#"];
          } else if (mergeString.contains("/") && defineVars.containsKey("#UsePlural#")) {
            final isPlural = (defineVars["#UsePlural#"]!.toLowerCase() == "yes");
            mergeValue = mergeString.split("/")[isPlural ? 1 : 0];
          } else {
            // If the merge value isn't changed, then the enclosing "#" are added back.
            // Change made to resolve Aqua-Coast Brent problem
            mergeValue = evaluate(mergeString);
            if (mergeValue == mergeString) mergeValue = "#$mergeValue#";
          }
          result += mergeValue!;
        }
      } else {
        if (inMergeString) {
          // Add to mergeString
          mergeString += text[i];
        } else {
          // Add to result string
          result += text[i];
        }
      }
    }
    if (inMergeString) result += "#$mergeString";
    return result;
  }

  static void list() {
    EBCollection? collection;
    for (String? collectionName in collections.keys) {
      collection = collections[collectionName];
      collection!.list(collectionName!.toUpperCase());
      collection.listProperties();
    }
  }

  static Future<void> listFirestore() async {
    EBCollection? collection;
    for (String? collectionName in collections.keys) {
      collection = collections[collectionName];
      await collection!.listFirestore("Firestore - ${collectionName!.toUpperCase()}");
    }
  }

  static Future<void> validate() async {
    EBCollection? collection;
    for (String? collectionName in collections.keys) {
      collection = collections[collectionName];
      await collection!.validate("Validate - ${collectionName!.toUpperCase()}");
    }
  }

  static Future<void> copyDatabase(String targetName) async {
    for (String? name in collections.keys) {
      final keyName = EBDatabase.collections[name]!.keyName;
      final fsCollection = FirebaseFirestore.instance.collection("appData").doc(targetName).collection(name!.toLowerCase());
      var n = 0;
      for (EBDirective row in EBDatabase.collections[name]!.rows) {
        await fsCollection.doc(row[keyName]).set(row);
        n += 1;
      }
    }
  }

  // =============== run() ==========================================================
  static void run(EBDirectives directives) {
    final mode = "Test";

    for (var directive in directives) {
      switch (directive["action"]) {
        case "dbcreate": // name(r), key(r), parent(=), sequence(=), database(=), groups(=), database(=)
          print("dbCreate");
          EBDatabase.createCollection(directive);
          print(EBDatabase.collectionList);
          break;

        case "dblistx":
          print("dbList");
          break;

        case "dbuse":
          print("dbUse ${directive["collection"]}");
          break;

        case "dbselect":
          print("dbSelect ${directive["row"]}");
          break;

        case "dbfind":
          print("dbFind $directive");
          var found = false;
          for (var row in EBDatabase.collections["Projects"]!.rows) {
            if (row["ProjectName"] == directive["projectname"]) {
              print("--- Found ${row["ProjectID"]}");
              EBDatabase.collections["Projects"]!.selectedRowKey = row["ProjectID"];
              found = true;
              break;
            }
          }
          print("--- Not found");
          break;

        case "dbnext":
          print("dbNext");
          break;

        case "dbset":
          print("dbSet");
          // String collection;
          // String field;
          // String value;
          // Map<String, String> row;

          // for (String attr in directive.keys) {
          //   if (attr == "action") continue;
          //   if (attr == "dirnum") continue;
          //   collection = attr.split(".")[0];
          //   field = attr.split(".")[1];
          //   value = directive[attr];
          //   row = EBDatabase.collectionsByReference[collection].selectedRow();
          //   for (String fld in row.keys) {
          //     if (field == fld.toLowerCase()) {
          //       row[fld] = value;
          //     }
          //   }
          // }
          break;

        case "dbadd":
          print("dbAdd");
          // print(EBDatabase.collections.keys);
          // EBDatabase.demoMode = true;
          // Map<String, String> row = {};
          // for (String fld in directive.keys) {
          //   if (fld == "action") continue;
          //   row[fld] = directive[fld];
          // }
          // //dbCollection.add(row);
          // //debugResult("dbaction", "dbAdd");
          // EBDatabase.collections["test1"].add(row);
          //print("====== dbAdd ${EBDatabase.collections["Tests"].rows}");
          break;

        case "dbupdate":
          print("bdUpdate");
          //debugResult("dbaction", "dbUpdate");
          break;

        case "dbdelete":
          print("dbDelete");
          //debugResult("dbaction", "dbDelete");
          break;

        case "dbclear":
          print("dbClear");
          debugResult("dbaction", "dbClear");
          break;

        // case "dblist":
        //   String dir = "<repeat count=5><drawLabel data=abc/> <MoveDown .2/> </repeat>";
        //   EBCompile.compileErrors = [];
        //   EBLirectiveList compiled = EBCompile.compileSection(dir, "TestForm", "Form");
        //   break;

        case "dblist":
          print("EBExecute.dbList");
          final dbFields = "projectname";
          if (dbFields.isNotEmpty) {
            final dbCollection = EBDatabase.collections["Projects"]!;
            var msg = "\n===== COLLECTION: ${dbCollection.collectionName} ===========================\n";
            final fldNames = ["ProjectNumber", "ProjectName"]; //dbFields.split(",");
            var iRow = 0;

            for (EBDirective row in dbCollection.rows) {
              msg += "$iRow: {";
              var first = true;
              for (var fldName in fldNames as Iterable<String>) {
                if (row.containsKey(fldName.trim())) {
                  if (!first) msg += ",";
                  first = false;
                  msg += "$fldName:${row[fldName.trim()]}";
                }
              }
              msg += "}\n";
              iRow += 1;
            }
            print(msg);
          } else {
            print("\n===== COLLECTION: ${dbCollection.collectionName}\n${dbCollection.rows.displayFormat("")}");
          }
          break;

        case "dbload":
          print("-----\n${directive["rows"]}");
          print("----- ${directive["rows"].toString().toCollectionRows()}");
          break;

        default:
          print("**** EBDatabase.run Invalid directive ${directive["action"]}");
      }
    }
  }

  static Future<Uint8List?> download(Uri uri) async {
    final response = await http.get(uri);
    if (response.statusCode != 200) {
      return null;
    }

    return response.bodyBytes;
  }

  //
  //
  // for (EBDirective directive in directives) {
  //   switch (directive["action"]) {
  //     // case "dbmode":
  //     //   mode = directive["mode"];
  //     //   break;
  //
  //     case "dbuse":
  //       useCollection = directive["collection"];
  //       break;
  //
  //     case "dbselect":
  //       EBCollection c = collections[useCollection];
  //       String name = directive["row"].split("=")[0];
  //       String value = directive["row"].split("=")[1].toLowerCase();
  //       for (Map<String, String> row in c.rows) {
  //         if (row[name].toLowerCase() == value) {
  //           collections[useCollection].selectedRowKey = row[c.keyName];
  //           break;
  //         }
  //       }
  //       break;
  //
  //     // case "dblist":
  //     //   print("--- dbList $mode $useCollection");
  //     //   //EBDatabase.list(collectionName);
  //     //   break;
  //     //
  //     // case "dbclear":
  //     //   print("--- dbClear");
  //     //   break;
  //     //
  //     // case "dbadd":
  //     //   print("--- dbAdd");
  //     //
  //     //   Map<String, String> newRow = {};
  //     //   for (String key in directive.keys) {
  //     //     if (key == "action") continue;
  //     //     newRow[key] = directive[key];
  //     //   }
  //     //   //projects.add(newRow);
  //     //   break;
  //     //
  //     // case "dbupdate":
  //     //   print("--- dbUpdate");
  //     //   break;
  //     //
  //     // case "dbdelete":
  //     //   print("--- dbDelete");
  //     //   break;
  //
  //     default:
  //       print("**** Invalid directive ${directive["action"]}");
  //   }
  // }
}
