import 'dart:async';
import 'dart:convert';

import 'package:clipboard/clipboard.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../extensions.dart';
import '../../widgets/alert.dart';
import '../Compiler/EBCompile.dart';
//import 'EBPreprocess.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Database/EBDatabase.dart';
import '../Database/EBDatabaseProcedures.dart';
import '../Images/EBStorage.dart';
import '../Offline/EBSqfLite.dart';
import '../UI/EBForm.dart';
import '../UI/EBList.dart';
import '../form_control_widgets/button.dart';
import 'EBAppController.dart';
import 'EBUtil.dart';

class EBRunCode {
  static bool firstResponse = true;

  static String logMessage = "";
  static void logMsg(String msg) {
    var time = "${DateTime.now()}".substring(11);
    time = time.substring(0, time.indexOf("."));
    if (logMessage.isNotEmpty) logMessage += "\n";
    logMessage += "$time $msg";
    if (EBAppController.progressStreamControllers.containsKey("ScriptLog")) {
      EBAppController.progressStreamControllers["ScriptLog"]!.add(logMessage);
    }
  }

  static Future<void> run(String runName) async {
    if (runName.toLowerCase().startsWith("devtoolstest")) {
      EBDatabase.defineVars["#test#"] = runName.substring(12);
      appController.reloadApp();
      return;
    }
    switch (runName.toLowerCase()) {
      case "mtenotify":
        final messages = <String, List<List<Map<String, String>>>>{};
        for (var row in EBDatabase.collections["Inspections"]!.rows) {
          if (["Approve", "Initiated", "Revise", "To be Reviewed"].contains(row["Status"])) {
            //if (!messages.)
          }
        }
        break;

      case "acedeleteunusedcompanies":
        debugPrint("Aqua-coast Company deletes");
        //logMsg("Deleting unused Aquacoast Companies");
        //logMsg("Any companies not referenced in the project.ClientName, ClientToBill or Architect fields are deleted.");

        final projects = EBDatabase.collections["Projects"];
        final companys = EBDatabase.collections["Companys"]!;
        var nCompanies = 0;
        var nFound = 0;
        var nDeleted = 0;
        for (var company in companys.rows) {
          nCompanies += 1;
          final companyName = company["CompanyName"];
          var found = false;
          for (var project in projects!.rows) {
            final name1 = project["ClientName"];
            final name2 = project["ClientToBill"];
            final name3 = project["Architect"];
            if (companyName == name1 || companyName == name2 || companyName == name3) {
              found = true;
              break;
            }
          }
          if (found) {
            nFound += 1;
          } else {
            await companys.delete(company);
            debugPrint("$nDeleted: $companyName deleted.");
            nDeleted += 1;
          }
        }
        //logMsg("$nDeleted companies deleted.");
        //logMsg("$nFound of $nCompanies found.");
        debugPrint("$nDeleted companies deleted.");
        debugPrint("$nFound of $nCompanies found.");
        break;

      case "aceprojectcheck":
        debugPrint("Aqua-coast Project check - Company references are in Companys collection");
        final projects = EBDatabase.collections["Projects"]!;
        final companys = EBDatabase.collections["Companys"]!;
        final nCompanies = 0;
        final nFound = 0;
        final nDeleted = 0;
        final companies = <String, String>{};
        for (var company in companys.rows) {
          companies[company["CompanyName"]!] = "";
        }
        var nMissing = 0;
        for (var project in projects.rows) {
          var name1 = project["ClientName"];
          var name2 = project["ClientToBill"];
          var name3 = project["Architect"];
          name1 ??= "";
          name2 ??= "";
          name3 ??= "";
          if (name1 == "#N/A") name1 = "";
          if (name2 == "#N/A") name2 = "";
          if (name3 == "#N/A") name3 = "";
          if (name1.isNotEmpty && !companies.containsKey(name1)) {
            nMissing += 1;
            debugPrint("${project["ProjectNumber"]} $nMissing Missing $name1 (ClientName)");
          }
          if (name2.isNotEmpty && !companies.containsKey(name2)) {
            nMissing += 1;
            debugPrint("${project["ProjectNumber"]} $nMissing Missing $name2 (ClientToBill)");
          }
          if (name3.isNotEmpty && !companies.containsKey(name3)) {
            nMissing += 1;
            debugPrint("${project["ProjectNumber"]} $nMissing Missing $name3 (Architect)");
          }
        }
        debugPrint("# missing = $nMissing");
        break;

      case "copytoclipboard":
        final text = EBDatabase.collections["Projects"]!.selectedRow()["ProjectNumber"];
        await FlutterClipboard.copy("R:\\Jobs\\Job Files\\$text");
        debugPrint("Copied to clipboard: $text");
        break;

      case "setarchivedtono":
        // Used for AquaCoast2 = 2024-04-16
        // int nSet = 0;
        // Map<String, String> updatedRow;
        // for (Map<String, String> row in EBDatabase.collections["Projects"].rows) {
        //   updatedRow = Map.from(row);
        //   updatedRow["Archived"] = "No";
        //   await EBDatabase.collections["Projects"].update(updatedRow);
        //   nSet += 1;
        //   debugPrint("$nSet rows set");
        // }
        break;

      case "progressmessagetest":
        for (var i = 0; i < 10; i++) {
          await Future.delayed(Duration(milliseconds: 200));
          EBAppController.progressStreamControllers["TestMessage"]!.add("Progress $i");
        }
        break;

      case "progressmemotest":
        print("EBRunCode.progressMemoTest");
        var testMemo = "";
        for (var i = 0; i < 100; i++) {
          await Future.delayed(Duration(milliseconds: 20));
          testMemo += "Progress $i\n";
          EBAppController.progressStreamControllers["TestMessage"]!.add(testMemo);
        }
        break;

      case "test":
        print("RunCode test");
        break;

      case "loaddevtoolscollections":
        final keys = List<String>.from(EBDatabase.collectionList);
        for (var key in keys) {
          if (!"DevProjects,DevTests,DevSettings,Tasks,Templates".split(",").contains(key)) {
            print("--- Removing $key");
            EBDatabase.collections.remove(key);
          }
        }
        final databaseDirectives = EBForm.formData["Database"]!.removeComments();
        EBCompile.compileErrors = [];
        final compiled = EBCompile.compileSection(databaseDirectives, "TestReport", "Database");
        if (EBCompile.compileErrors.isNotEmpty) {
          EBAppController.debugMessage = "";
          for (var err in EBCompile.compileErrors as Iterable<String>) {
            EBAppController.debugMessage += "$err\n";
          }
          break;
        }

        for (var dir in compiled) {
          dir["database"] = EBForm.formData["TemplateName"];
          EBDatabase.createCollection(dir);
        }

        for (var dir in compiled) {
          final c = EBDatabase.collections[dir["name"]]!;

          //await c.loadWithFilters();
          debugPrint("=== c.loadWithFilters removed 12/23/2024");
          debugPrint("---- Loaded ${c.rows.length} ${c.collectionName}");
          if (c.rows.isNotEmpty) c.selectedRowKey = c.rows[0][c.keyName];
        }

        //await appController.init();
        ///EBForm.formState = "Display";
        EBForm.isActive = false;
        appController.reloadApp();
        break;

      case "alerttest":
        await alert(context: EBAppController.context!, title: "Sync Completed", message: "1 Inspection and 10 photos uploaded.");
        break;

      case "alerttest2":
        await alert(context: EBAppController.context!, title: "Sync Failed", message: "Error code 201 during photo upload.\nPlease re-run");
        //await alert(context: EBAppController.context!, title: "Test", message: "Test2");
        break;

      case "progresstest":
        for (var i = 0; i < 11; i++) {
          EBAppController.progressStreamControllers["LoadingProgressBar"]!.add("${i / 10}");
          EBAppController.progressStreamControllers["LoadingProgressMessage"]!.add("$i of 10");
          await Future.delayed(Duration(milliseconds: 200));
        }
        break;

      case "signin":
        await EBDatabase.authenticateFirestore();
        break;

      case "signout":
        await EBDatabase.signOutFirestore();
        break;

      case "fstest":
        final query = EBDatabase.fsTransactions.limit(9999);
        await query.get().then((querySnapshot) {
          var n = 0;
          querySnapshot.docs.forEach((doc) async {
            n += 1;
          });
          print("# rows = $n");
        });
        break;

      case "sqflist":
        debugPrint("EBRunCode.sqfList disabled 2023-05-30");
        break;

      case "authenticate":
        EBDatabase.defineVars["#LoginMessage#"] = "";

        if (EBForm.get("UserName")!.isEmpty) {
          //if (EBAuth.buildNumber < 80) {
          EBAppController.progressStreamControllers["LoadingProgressMessage"]!.add("Please enter user name");
          //} else {
          //  EBDatabase.defineVars["#LoginMessage#"] = "Please enter user name";
          //}
          Button.buttonDisabled = false;
          appController.reloadApp();
        } else if (EBForm.get("Password")!.isEmpty) {
          //if (EBAuth.buildNumber < 80) {
          EBAppController.progressStreamControllers["LoadingProgressMessage"]!.add("Please enter password");
          //} else {
          //  EBDatabase.defineVars["#LoginMessage#"] = "Please enter user name";
          //}
          Button.buttonDisabled = false;
          appController.reloadApp();
        } else {
          //EBAppController.progressStreamControllers["LoadingProgressMessage"].add(""); // Crashes ILD-NZ Android
          //EBDatabase.defineVars["#LoginMessage#"] = "";
          await EBAuth.authenticate(EBForm.get("UserName"), EBForm.get("Password"));
          await EBDatabase.pref!.setString("UserName", EBForm.get("UserName")!);
          await EBDatabase.pref!.setString("Password", EBForm.get("Password")!);
          EBForm.formState = "Display";
        }
        //debugPrint("#LoginMessage# = ${EBDatabase.defineVars["#LoginMessage#"]}");
        break;

      case "offlinelaunch":
        String appName;
        if (!EBForm.formData.containsKey("OfflineAppName")) {
          appName = "${EBDatabase.defineVars["#OfflineAppName#"]!}.config";
        } else {
          appName = "${EBForm.get("OfflineAppName")!}.config";
        }
        final s = EBStorage();
        final prefText = await s.getFromDeviceConfig(appName);
        EBDirective config = {};
        config = json.decode(prefText);
        EBAuth.accountName = config["accountName"];
        EBAuth.userGroup = config["userGroup"];
        EBStorage.bucketName = config["bucketName"];
        EBAuth.templateName = config["templateName"];
        EBAuth.useGrids = config["useGrids"] == "Yes";

        Map<String, dynamic> temp1 = jsonDecode(config["userCredentials"]);
        EBAuth.userCredentials = {};

        for (var key in temp1.keys) {
          EBAuth.userCredentials[key] = temp1[key];
        }
        List<dynamic> temp = jsonDecode(config["authorizedCollections"]);
        EBAuth.authorizedCollections = [];

        for (var value in temp) {
          EBAuth.authorizedCollections.add(value);
        }

        EBAuth.authorizedMenuItems = [];
        temp = jsonDecode(config["authorizedMenuItems"]);

        for (var value in temp) {
          EBAuth.authorizedMenuItems.add(value);
        }

        EBDatabase.defineVars = {};
        temp1 = jsonDecode(config["defineVars"]);

        for (var key in temp1.keys) {
          EBDatabase.defineVars[key] = temp1[key];
        }

        EBDatabase.deviceDocuments = await EBStorage.deviceDirectory();
        // Refresh offline template if connected
        final isConnected = await EBUtil.isConnected();
        if (isConnected) {
          await EBDatabase.authenticateFirestore();
          final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(EBAuth.templateName);
          final templateDoc = await fsTemplate.get();
          final templateString = templateDoc.data()![EBAuth.templateSourceField];
          await s.saveToDeviceTemplates(templateString, "${EBAuth.templateName}.template");

          // Copy components template
          final fsTemplate2 = FirebaseFirestore.instance.collection("templates").doc("components");
          final templateDoc2 = await fsTemplate2.get();
          final templateString2 = templateDoc2.data()![EBAuth.templateSourceField];
          await s.saveToDeviceTemplates(templateString2, "components.template");
        }
        // Load components - Used in #include directives
        final componentSource = await s.getFromDeviceTemplates("components.template");
        EBDatabase.templatesForIncludes["components"] = componentSource;

        final templateSource = await s.getFromDeviceTemplates("${EBAuth.templateName}.template");
        EBAppController.templateSource = templateSource;
        await EBCompile.compile(templateSource);

        final dbDirectives = EBAppController.compiledTemplate["Database"]!;
        await EBDatabase.initialize(dbDirectives);

        // Load database from sqfLite tables
        EBDatabase.sqfLite = EBSqfLite();
        await EBDatabase.sqfLite.open();
        for (String collectionName in EBDatabase.collectionList) {
          if (EBDatabase.collections[collectionName]!.onlineOnly!) continue;
          EBDatabase.collections[collectionName]!.rows = await EBDatabase.sqfLite.queryAllExceptDeleted(collectionName);
        }
        EBForm.formState = "Display";
        appController.reloadApp();
        break;

      case "sysadmin":
        EBForm.formState = "Display";
        final templateName = "sysAdmin";
        EBStorage.bucketName = templateName;
        EBAuth.templateName = templateName;
        final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(templateName);
        final templateDoc = await fsTemplate.get();
        final String templateSource = templateDoc.data()![EBAuth.templateSourceField];
        EBAuth.useGrids = true;
        await EBCompile.compile(templateSource);
        final dbDirectives = EBAppController.compiledTemplate["Database"]!;
        await EBDatabase.initialize(dbDirectives);
        await EBDatabase.load();
        appController.reloadApp();
        EBList.maxDisplayedRows = 250;
        break;

      case "devtools":
        EBForm.formState = "Display";
        final templateName = "devTools";
        EBStorage.bucketName = templateName;
        EBAuth.templateName = templateName;
        final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(templateName);
        final templateDoc = await fsTemplate.get();
        final String templateSource = templateDoc.data()![EBAuth.templateSourceField];
        EBAuth.useGrids = true;
        await EBCompile.compile(templateSource);
        final dbDirectives = EBAppController.compiledTemplate["Database"]!;
        await EBDatabase.initialize(dbDirectives);
        await EBDatabase.load();
        appController.reloadApp();
        break;

      case "templatesearch":
        final searchText = EBDatabase.evaluate("template.SearchText")!.toLowerCase();
        debugPrint("TEMPLATE SEARCH for $searchText:\n${"-" * (21 + searchText.length)}");
        var nTemplatesFound = 0;
        var nLinesFound = 0;
        for (EBDirective row in EBDatabase.collections["Templates"]!.rows) {
          if (row.containsKey("devSource")) {
            if (row["devSource"].toLowerCase().contains(searchText)) {
              nTemplatesFound += 1;
              var nLine = 0;
              for (String line in row["devSource"].split("\n")) {
                nLine += 1;
                if (line.toLowerCase().contains(searchText)) {
                  debugPrint("${row["TemplateID"]} $nLine: ${line.trim()}");
                  nLinesFound += 1;
                }
              }
            }
          }
        }
        debugPrint("\n===== $nLinesFound lines found in $nTemplatesFound templates with $searchText.\n");
        break;

      case "dirtests":
        EBForm.formState = "Display";
        final templateName = "dirTests";
        EBStorage.bucketName = templateName;
        EBAuth.templateName = templateName;
        final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(templateName);
        final templateDoc = await fsTemplate.get();
        final String templateSource = templateDoc.data()![EBAuth.templateSourceField];
        EBAuth.useGrids = true;
        await EBCompile.compile(templateSource);
        final dbDirectives = EBAppController.compiledTemplate["Database"]!;
        await EBDatabase.initialize(dbDirectives);
        await EBDatabase.load();
        appController.reloadApp();
        break;

      case "taskmgr":
        EBForm.formState = "Display";
        final templateName = "taskMgr";
        EBStorage.bucketName = templateName;
        EBAuth.templateName = templateName;
        final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(templateName);
        final templateDoc = await fsTemplate.get();
        final String templateSource = templateDoc.data()![EBAuth.templateSourceField];
        EBAuth.useGrids = true;
        await EBCompile.compile(templateSource);
        final dbDirectives = EBAppController.compiledTemplate["Database"]!;
        await EBDatabase.initialize(dbDirectives);
        await EBDatabase.load();
        appController.reloadApp();
        break;

      case "fluttertests":
        EBForm.formState = "Display";
        print("FlutterTests");
        final templateName = "flutterTests";
        EBStorage.bucketName = templateName;
        EBAuth.templateName = templateName;
        final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(templateName);
        final templateDoc = await fsTemplate.get();
        final String templateSource = templateDoc.data()![EBAuth.templateSourceField];
        EBAuth.useGrids = true;
        await EBCompile.compile(templateSource);
        final dbDirectives = EBAppController.compiledTemplate["Database"]!;
        await EBDatabase.initialize(dbDirectives);
        await EBDatabase.load();
        appController.reloadApp();
        break;

      case "devguide":
        EBForm.formState = "Display";
        print("FlutterTests");
        final templateName = "devGuide";
        EBStorage.bucketName = templateName;
        EBAuth.templateName = templateName;
        final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(templateName);
        final templateDoc = await fsTemplate.get();
        final String templateSource = templateDoc.data()![EBAuth.templateSourceField];
        EBAuth.useGrids = true;
        await EBCompile.compile(templateSource);
        final dbDirectives = EBAppController.compiledTemplate["Database"]!;
        await EBDatabase.initialize(dbDirectives);
        await EBDatabase.load();
        appController.reloadApp();
        break;

      case "testscripts":
        EBForm.formState = "Display";
        final templateName = "testScripts";
        EBStorage.bucketName = templateName;
        EBAuth.templateName = templateName;
        final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(templateName);
        final templateDoc = await fsTemplate.get();
        final String templateSource = templateDoc.data()![EBAuth.templateSourceField];
        EBAuth.useGrids = true;
        await EBCompile.compile(templateSource);
        final dbDirectives = EBAppController.compiledTemplate["Database"]!;
        await EBDatabase.initialize(dbDirectives);
        await EBDatabase.load();

        ///EBForm.formState = "Display";
        appController.reloadApp();
        break;

      case "support":
        debugPrint("Support");
        EBForm.formState = "Display";
        final templateName = "support";
        EBStorage.bucketName = templateName;
        EBAuth.templateName = templateName;
        final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(templateName);
        final templateDoc = await fsTemplate.get();
        final String templateSource = templateDoc.data()![EBAuth.templateSourceField];
        EBAuth.useGrids = true;
        await EBCompile.compile(templateSource);
        final dbDirectives = EBAppController.compiledTemplate["Database"]!;
        await EBDatabase.initialize(dbDirectives);
        await EBDatabase.load();

        ///EBForm.formState = "Display";
        appController.reloadApp();
        break;

      case "sendrequest":
        final request = EBForm.formData["Request"];
        final firestore = FirebaseFirestore.instance;
        final DocumentReference fsRequest = FirebaseFirestore.instance.collection("supportRequests").doc("Request");
        await fsRequest.update({"request": request});
        if (request == "connect") {
          final fsRequest = FirebaseFirestore.instance.collection("supportRequests").doc("Response");
          fsRequest.snapshots().listen((doc) async {
            if (!EBRunCode.firstResponse) {
              final String? response = doc.data()!["response"];
              EBForm.formData["SessionLog"] = "${EBForm.formData["SessionLog"]}$response\n";
              appController.reloadApp();
            }
            EBRunCode.firstResponse = false;
          });

          //} else if (request == "close") {
        }
        break;

      // case "connect":
      //   // Connect saves the template to Firestore deviceTemplates collection for EBS support editing.
      //   // A listener is created to update device template and re-compile when changes are saved by EBS support.
      //
      //   if (!await EBUtil.isConnected()) {
      //     await alert(context: EBAppController.context, title: "Unable to connect", message: "Internet connection is required.");
      //   } else if (EBForm.formData.isEmpty) {
      //     await alert(context: EBAppController.context, title: "Unable to connect", message: "Please enter a support code.");
      //   } else {
      //     String supportCode = EBForm.formData["SupportCode"];

      //     // Save to deviceTemplates
      //     final fsTemplates = FirebaseFirestore.instance.collection("deviceTemplates");
      //     EBStorage s = EBStorage();
      //     String templateSource = await s.getFromDeviceTemplates("${EBAuth.templateName}.template");
      //     await fsTemplates.doc(supportCode).set({"TemplateID": supportCode, "source": templateSource});

      //     // Create listener
      //     final fsRequest = FirebaseFirestore.instance.collection("deviceTemplates").doc(supportCode);
      //     await fsRequest.snapshots().listen((doc) async {
      //       String templateSource = doc.data()["source"];
      //       EBStorage s = EBStorage();
      //       s.saveToDeviceTemplates(templateSource, "${EBAuth.templateName}.template");
      //       print("Compiling...");
      //       await EBCompile.compile(templateSource);
      //       print("Reloading...");
      //       appController.reloadApp();
      //     });
      //   }
      //   break;

      case "convertmetrics":
        var n = 0;
        final metrics = EBDatabase.collections["Metrics"]!;
        for (var row in metrics.rows) {
          if (!row.containsKey("MetricsVersionNumber")) {
            n += 1;
            row["MetricsVersionNumber"] = "2";
            row["BuildNumber"] = "24";
            row["DevSystem"] = row["Dev"];
            row["User"] = row["FullName"];
            row["Event"] = row["Type"];
            row["EventType"] = "";
            row["EventTopic"] = "";
            if (row["Event"] == "Database") {
              row["EventType"] = row["Operation"];
              row["EventTopic"] = row["CollectionName"];
            }
            String? duration = "";
            if (row.containsKey("LaunchSeconds")) duration = row["LaunchSeconds"];
            duration ??= "";
            row["Duration"] = duration;

            // Remove unused fields

            row.remove("Collection");
            row.remove("CollectionName");
            row.remove("Dev");
            row.remove("FullName");
            row.remove("LaunchSeconds");
            row.remove("Operation");
            row.remove("Type");
            row.remove("UploadSize");
            row.remove("UploadSource");
            row.remove("UploadTime");
            await metrics.update(row);
          }
        }
        print("$n rows converted");
        break;

      case "recalculatestorage":
        // print("Recalculating storage usage...");
        // final s = EBStorage();
        // int? size;
        // List stats;

        // final accounts = "appleDemo,authenticate,corbett,nrh";

        // for (var account in accounts.split(",")) {
        //   stats = await s.getStats(account);
        //   size = (stats[1] / 1000000).toInt();
        //   MetricsChart.storageFileCounts.add([account, stats[0]]);
        //   MetricsChart.storageFileSizes.add([account, size]);
        // }
        // print(MetricsChart.storageFileCounts);
        // print(MetricsChart.storageFileSizes);
        break;

      case "download":
        // bool isConnected = await EBUtil.isConnected();
        // if (!isConnected) {
        //   await alert(context: EBAppController.context, title: "Download is not available", message: "No Internet connection");
        //   return;
        // }

        // if (EBDatabase.collections["Inspections"].selectedRow()["@EnterOffline"] != "Yes") return;
        // await EBDatabase.sqfLite.download();
        // await EBDatabase.load();
        // appController.reloadApp();
        // await EBDatabase.signOutFirestore();
        // await alert(context: EBAppController.context, title: "Inspection downloaded", message: "You are now running offline");
        break;

      case "architectregistration":
        // Accounts:
        // - AccountID
        // - AccountName
        // - TemplateName ??
        // - UserGroupList
        final acctID = EBUtil.generateKey();
        final accountName = EBForm.formData["AccountName"];
        final fsAccounts = FirebaseFirestore.instance.collection("appData").doc("authenticate").collection("accounts");
        final acctDoc = <String, String?>{"AccountID": acctID, "AccountName": accountName, "TemplateName": accountName, "UserGroupList": "Inspector,Reviewer"};
        await fsAccounts.doc(acctID).set(acctDoc);
        print("Account $acctID added");

        // UserGroups:
        // - UserGroupID
        // - AccountID
        // - UserGroupName
        // - Collections
        // - OnlineOnly
        // - OndemandLoading
        // - MenuItems
        // - Use Grids
        final groupID = EBUtil.generateKey();

        final fsGroups = FirebaseFirestore.instance.collection("appData").doc("authenticate").collection("usergroups");

        final groupDoc = <String, String?>{
          "UserGroupID": groupID,
          "AccountID": acctID,
          "AccountName": accountName,
          "TemplateName": accountName,
          "UserGroupName": "Inspector",
          "Collections": "All",
          "MenuItems": "All",
          "OnlineOnly": "Yes",
          "OndemandLoading": "No",
          "UseGrids": "No"
        };
        await fsGroups.doc(groupID).set(groupDoc);
        print("Group $groupID added");

        // Users:
        // - UserID
        // - AccountID
        // - UserName
        // - FullName
        // - Password
        // - UserGroup
        final userID = EBUtil.generateKey();
        final fsUsers = FirebaseFirestore.instance.collection("appData").doc("authenticate").collection("users");
        final userName = EBForm.formData["UserName"];
        final password = EBForm.formData["Password"];
        final userDoc = <String, String?>{
          "UserID": userID,
          "AccountID": acctID,
          "FullName": "",
          "UserName": userName,
          "Password": password,
          "UserGroup": "Inspector"
        };
        await fsUsers.doc(userID).set(userDoc);
        print("User $userID added");

        // Templates
        //  - AccountID
        //  - TemplateID
        //  - devSource
        //  - source
        //  - live
        final templateID = accountName;
        final fsTemplates = FirebaseFirestore.instance.collection("templates");
        final templateDoc = <String, String?>{
          "TemplateID": templateID,
          "AccountID": acctID,
          "devSource": EBAppController.templateSource,
          "source": EBAppController.templateSource,
          "live": "Yes"
        };
        await fsTemplates.doc(templateID).set(templateDoc);
        print("Template $templateID added");

        // Copy collections
        await EBDatabaseProcedures.saveCollectionToFirestore("AccountImages", "ImageID", accountName);
        await EBDatabaseProcedures.saveCollectionToFirestore("Projects", "ProjectID", accountName);
        await EBDatabaseProcedures.saveCollectionToFirestore("Inspections", "InspectionID", accountName);
        await EBDatabaseProcedures.saveCollectionToFirestore("Photos", "PhotoID", accountName);
        await EBDatabaseProcedures.saveCollectionToFirestore("Settings", "SettingID", accountName);
        break;

        //case "calculatequote":
        // EBForm.formData["QuoteTotal"] = "100.0";
        // int nUsers = int.parse(EBForm.formData["UserCount"]);
        // if (!EBForm.formData.containsKey("Annual")) EBForm.formData["Annual"] = "No";
        // if (EBForm.formData["Annual"] == null) EBForm.formData["Annual"] = "No";
        // bool annual = EBForm.formData["Annual"] == "Yes";
        // int price = 79;
        // if (annual) {
        //   price = 79;
        //   if (nUsers > 5) price = 59;
        //   if (nUsers > 10) price = 49;
        //   if (nUsers > 25) price = 39;
        // } else {
        //   price = 790;
        //   if (nUsers > 5) price = 590;
        //   if (nUsers > 10) price = 490;
        //   if (nUsers > 25) price = 390;
        // }

        // EBDatabase.defineVars["#QuoteTotal#"] = "\$ ${nUsers * price}";
        // appController.reloadApp();
        break;

      default:
        print("Invalid runCode = $runName ");
    }
  }

  static Future<void> copyCollection(String accountName, String collectionName, String filter) async {
    final fsCollection = FirebaseFirestore.instance.collection("appData").doc(accountName).collection(collectionName.toLowerCase());
    Query<EBDirective> query;
    if (filter.isNotEmpty) {
      query = fsCollection.where(filter.split("=")[0], isEqualTo: filter.split("=")[1]);
    } else {
      query = fsCollection;
    }

    Map<String, String?> row;
    final n = 0;

    final rows = <Map<String, String?>>[];
    await query.get().then((QuerySnapshot querySnapshot) {
      for (var doc in querySnapshot.docs) {
        final d = doc.data() as Map<dynamic, dynamic>;
        row = {};
        for (var key in d.keys as Iterable<String>) {
          row[key] = d[key];
        }
        rows.add(row);
      }
    });

    final c = EBDatabase.collections[collectionName];
    for (var row in rows) {
      await c!.add(row);
    }

    print("---- copyCollection $collectionName  filter=$filter  # rows = ${rows.length}");
  }
}
