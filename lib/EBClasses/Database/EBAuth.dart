import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../extensions.dart';
import '../Compiler/EBCompile.dart';
import '../Images/EBStorage.dart';
import '../Offline/EBSqfLite.dart';
import '../Other/EBAppController.dart';
import '../UI/EBForm.dart';
import '../form_control_widgets/button.dart';
import 'EBDatabase.dart';


// // Set up sysAdmin if requested
// // Process URL parameters  authCode=sysAdmin | crm | devGuide | tutorialnn
// String urlAuthCode = Uri.base.queryParameters["authCode"];
// if (!kReleaseMode && kIsWeb) urlAuthCode = "sysAdmin";
// // =========================================== sysAdmin =======================================================
// if (urlAuthCode == null) urlAuthCode = "";
// if (urlAuthCode == "sysAdmin") {
//   EBAuth.templateName = "sysAdmin";
// }

void setPageTitle(String title, BuildContext context) {
  SystemChrome.setApplicationSwitcherDescription(ApplicationSwitcherDescription(
    label: title,
    primaryColor: Theme.of(context).primaryColor.toARGB32(), // This line is required
  ));
}

class EBAuth {
  // This function authenticates a userName and password and sets:
  static Map<String, String?> userCredentials = {};
  static Map<String, String> authForm = {};
  static String? accountName = "";
  static String? userGroup = "";
  static String? databaseName = "";
  static String? templateName = "";
  static String? dateFormat = "";

  // Database
  static bool useLoadScript = false;
  static List<String> authorizedCollections = [];
  static bool allowOffline = false;
  static String runOn = "Any";
  static String? ondemandLoading = ""; // Collection name
  static bool useGrids = false;
  static bool createTransactions = false;
  static String templateSourceField = kReleaseMode ? "source" : "devSource";

  // AppMenu
  static List<String> authorizedMenuItems = [];

  // Other
  static bool supportMode = false;
  static String supportCode = "";
  static DateTime? launchStartDateTime;
  static String? buildDate;
  static late int buildNumber;
  static String? includeArchived = ""; // Empty - Not on Sign-in form.  "Yes" - Checkon on sign-in form,  "No" - No checked on sign-in form
  static bool useDeveloperTemplate = false;
  static bool demoUser = false;
  static String defines = "";
  static bool dartBreadcrumbs = true; // Controls if Sentry breadcrumbs are added for the Dart calls, versus directive-generated only.
  //static String sessionCode = "";

  static void updateProgressBar(double progress) {
    if (EBAuth.templateName != "sysAdmin") {
      if (EBAppController.progressStreamControllers.containsKey("LoadingProgressBar")) {
        EBAppController.progressStreamControllers["LoadingProgressBar"]!.add("$progress");
      }
    }
  }

  static void displayProgress(String msg) {
    if (EBAuth.templateName != "sysAdmin") {
      if (EBAppController.progressStreamControllers.containsKey("LoadingProgressMessage")) {
        EBAppController.progressStreamControllers["LoadingProgressMessage"]!.add(msg);
      }
    }
  }

  static Future<void> authenticateForSupport(String supportCode) async {
    final fsDeviceTemplates = FirebaseFirestore.instance.collection("deviceTemplates");
    final query = fsDeviceTemplates.limit(9999);
    Map<String, String?> row;
    await query.get().then((querySnapshot) {
      querySnapshot.docs.forEach((userDoc) async {
        row = {};
        for (var key in userDoc.data().keys) {
          row[key] = userDoc.data()[key];
        }
        if (row["TemplateID"] == supportCode) {
          userGroup = "Inspector";
          databaseName = "appleDemo";
          templateName = "appleDemo";
          authorizedCollections = ["All"];
          ondemandLoading = "";
          useGrids = false;
          createTransactions = false;
          authorizedMenuItems = ["All"];
          supportMode = true;
          EBAuth.supportCode = supportCode;
          EBDatabase.defineVars["#UserName#"] = "Support";

          print("Compiling Support template $supportCode...");
          final templateSource = row["source"]!;
          await EBCompile.compile(templateSource);

          EBDatabase.online = true;
          final dbDirectives = EBAppController.compiledTemplate["Database"]!;
          await EBDatabase.initialize(dbDirectives);

          await EBDatabase.load();
          await appController.init();
          EBForm.formState = "Display";
          EBForm.isActive = false;
          appController.reloadApp();
        }
      });
    });
  }

  static Future<void> authenticate(String? userName, String? password) async {
    EBAuth.launchStartDateTime = DateTime.now();

    // ===== Step 1: Find userName and password in Users collection.
    //               Save Users document in userCredentials
    authForm = Map.from(EBForm.formData);

    // if (userName.toLowerCase() == "support") {
    //   // The support code is entered in the password field
    //   EBAuth.authenticateForSupport(password);
    //   Button.buttonDisabled = false;
    //   return;
    // }

    var isValid = false;

    // Check for sysAdmin request - no user name or password under development

    // String templateName = "sysAdmin";
    // //templateName = "devGuide";
    // EBStorage.bucketName = templateName;
    // EBAuth.templateName = templateName;
    // final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(templateName);
    // final templateDoc = await fsTemplate.get();
    // templateSource = templateDoc.data()[EBAuth.templateSourceField];
    // EBAuth.useGrids = true;

    final fsUsers = FirebaseFirestore.instance.collection("appData").doc("authenticate").collection("users");
    final query = fsUsers.limit(9999);
    Map<String, String?> userRow;
    await query.get().then((querySnapshot) {
      for (var userDoc in querySnapshot.docs) {
        userRow = {};
        for (var key in userDoc.data().keys) {
          userRow[key] = userDoc.data()[key];
        }
        final userMatch = (userRow["UserName"]!.toLowerCase().trim() == userName!.toLowerCase().trim());
        final pwMatch = (userRow["Password"]!.toLowerCase().trim() == password!.toLowerCase().trim());
        if (userMatch && pwMatch) {
          isValid = true;
          userCredentials = userRow;
        }
      }
    });

    if (!isValid) {
      displayProgress("*** Invalid user name or password - please re-enter ***");
      appController.reloadApp();
      Button.buttonDisabled = false;
      return;
    }

    // For MTE, a Reviewer that logs in on a mobile device is switch to UserGroup Inspector
    if (userCredentials["AccountID"] == "MTE") {
      if (!kIsWeb) {
        if (userCredentials["UserGroup"] == "Reviewer") {
          userCredentials["UserGroup"] = "Inspector";
        }
      }
    }
    if (EBForm.formData.containsKey("IncludeArchived")) {
      EBAuth.includeArchived = EBForm.formData["IncludeArchived"];
    }
    userGroup = userCredentials["UserGroup"];
    EBDatabase.defineVars["#UserName#"] = userCredentials["UserName"]!;
    EBDatabase.defineVars["#ShortName#"] = userCredentials["UserName"]!.removeFrom("@");
    EBDatabase.defineVars["#FullName#"] = userCredentials["FullName"]!;
    EBDatabase.defineVars["#UserGroup#"] = userCredentials["UserGroup"]!;
    EBAuth.useDeveloperTemplate = (userCredentials["UseDeveloperTemplate"] == "Yes");
    EBAuth.demoUser = (userCredentials["DemoUser"] == "Yes");
    if (EBAuth.useDeveloperTemplate) EBAuth.templateSourceField = "devSource";

    // ===== Step 2: Find the Accounts row for the user and set templateName, databaseName and dateFormat
    final fsAccounts = FirebaseFirestore.instance.collection("appData").doc("authenticate").collection("accounts");
    final accountsQuery = fsAccounts.limit(9999);
    Map<String, String?> accountRow;

    var invalidAppRelease = false;
    await accountsQuery.get().then((querySnapshot) async {
      querySnapshot.docs.forEach((accountDoc) async {
        accountRow = {};
        for (var key in accountDoc.data().keys) {
          accountRow[key] = accountDoc.data()[key];
        }

        // - templateName and databaseName are set from the account.
        // - templateName can be overridden using Users.TemplateNameOverride
        // - databaseName can be overridden using Users.Database (not currently implemented in sysAdmin)
        String? requiredRelease = "";
        if (accountRow["AccountID"]!.toLowerCase() == userCredentials["AccountID"]!.toLowerCase()) {
          if (accountRow.containsKey("RequiredRelease")) requiredRelease = accountRow["RequiredEBS3Release"];
          requiredRelease ??= "";
          if (requiredRelease.isNotEmpty) {
            if (EBAuth.buildNumber < double.parse(requiredRelease)) {
              displayProgress("*** Your device must be updated to the latest EBS3 app ***");
              appController.reloadApp();
              invalidAppRelease = true;
              Button.buttonDisabled = false;
              return;
            }
          }

          if (userCredentials.containsKey("Suspended")) {
            if (userCredentials["Suspended"] == "Yes") {
              displayProgress("*** Your account has been suspended ${userCredentials["SuspendMessage"]} ***");
              appController.reloadApp();
              Button.buttonDisabled = false;
              return;
            }
          }
          //enableMetrics = false;
          //if (accountRow.containsKey("EnableMetrics")) enableMetrics = (accountRow["EnableMetrics"] == "Yes");

          // String dbMode = "Firestore";
          // if (accountRow.containsKey("DatabaseMode")) {
          //   if (accountRow["DatabaseMode"] == "SqfLite") dbMode = "SqfLite";
          //   if (accountRow["DatabaseMode"] == "Demo") dbMode = "Demo";
          // }
          // EBDatabase.databaseMode = dbMode;

          dartBreadcrumbs = true;
          if (accountRow.containsKey("DisableDartBreadcrumbs")) {
            if (accountRow["DisableDartBreadcrumbs"] == "Yes") dartBreadcrumbs = false;
          }

          useLoadScript = false;
          if (accountRow.containsKey("UseLoadScript")) useLoadScript = (accountRow["UseLoadScript"] == "Yes");

          // Account row found.  Set database name override, if provided
          accountName = accountRow["AccountName"];
          templateName = accountRow["TemplateName"];
          EBDatabase.defineVars["#AccountName#"] = accountName;
          if (userCredentials.containsKey("TemplateNameOverride")) {
            if (userCredentials["TemplateNameOverride"] == null) userCredentials["TemplateNameOverride"] = "";
            if (userCredentials["TemplateNameOverride"]!.isNotEmpty) templateName = userCredentials["TemplateNameOverride"];
          }

          var dbName = templateName;
          if (userCredentials.containsKey("Database")) {
            if (userCredentials["Database"]!.isNotEmpty) {
              dbName = userCredentials["Database"];
            }
          }
          databaseName = dbName;

          dateFormat = accountRow.containsKey("DateFormat") ? accountRow["DateFormat"] : "MMM dd yyyy";
          if (dateFormat!.isEmpty) dateFormat = "MMM dd yyyy";

          // Set Rights vars
          final userGroup = EBDatabase.defineVars["#UserGroup#"];
          String varName;
          for (var key in accountRow.keys) {
            if (key.startsWith("${userGroup!}_")) {
              final key2 = key.replaceAll("${userGroup}_", "");
              EBDatabase.defineVars["#$key2#"] = accountRow[key];
            }
          }
        }
      });
    });
    if (invalidAppRelease) {
      Button.buttonDisabled = false;
      return;
    }

    // ===== Step 3: Get the UserGroup row, matching on AccountID and UserGroupName
    //    - Set authorizedCollections, allowOffline, runOn,  useLoadScript, ondemandLoading
    //    - Set authorizedMenuItems
    //    - Set useGrids
    //    - Process Defines
    //    - Save preferences for sign-in defaults

    final fsUserGroups = FirebaseFirestore.instance.collection("appData").doc("authenticate").collection("usergroups");
    final userGroupsQuery = fsUserGroups.limit(9999);
    Map<String, String?> userGroupRow;
    await userGroupsQuery.get().then((querySnapshot) {
      for (var userGroupDoc in querySnapshot.docs) {
        userGroupRow = {};
        for (var key in userGroupDoc.data().keys) {
          userGroupRow[key] = userGroupDoc.data()[key];
        }
        final accountMatch = userGroupRow["AccountID"] == userCredentials["AccountID"];
        final userGroupMatch = userGroupRow["UserGroupName"] == userCredentials["UserGroup"];
        if (accountMatch && userGroupMatch) {
          EBAuth.authorizedCollections = userGroupRow["Collections"]!.splitAndTrim();
          if (!userGroupRow.containsKey("AllowOffline")) userGroupRow["AllowOffline"] = "No";
          EBAuth.allowOffline = (userGroupRow["AllowOffline"] == "Yes");

          if (!userGroupRow.containsKey("RunOn")) userGroupRow["RunOn"] = "Any";
          if (userGroupRow["RunOn"]!.isEmpty) userGroupRow["RunOn"] = "Any";
          EBAuth.runOn = userGroupRow["RunOn"]!;

          // UserGroup UseLoadScript can only be used to enable, overridding the account setting.
          if (userGroupRow.containsKey("UseLoadScript")) {
            if (userGroupRow["UseLoadScript"] == "Yes") useLoadScript = true;
          }

          EBDatabase.defineVars["#AllowOffline#"] = EBAuth.allowOffline ? "Yes" : "No";

          if (!userGroupRow.containsKey("OndemandLoading")) userGroupRow["OndemandLoading"] = "";
          ondemandLoading = userGroupRow["OndemandLoading"];

          authorizedMenuItems = userGroupRow["MenuItems"]!.splitAndTrim();
          if (userGroupRow["UseGrids"] == null) userGroupRow["UseGrids"] = "No";
          userCredentials["UseGrids"] = userGroupRow["UseGrids"];
          useGrids = (userCredentials["UseGrids"] == "Yes");

          // Defines can be provided in both UserGroups and Users
          //if (!userGroupRow.containsKey("Defines")) userGroupRow["Defines"] = "";
          // if (userGroupRow["Defines"].isNotEmpty) {
          //   String name;
          //   String value;
          //   for (String line in userGroupRow["Defines"].split("\n")) {
          //     if (line.startsWith("//")) continue;
          //     if (line.trim().isEmpty) continue;
          //     name = line.trim().split(" ")[0];
          //     value = line.trim().replaceAll(name, "").trim();
          //     EBDatabase.defineVars[name] = value;
          //   }
          // }
          // String userDefines = "";
          // if (userCredentials.containsKey("Defines")) userDefines = userCredentials["Defines"];
          // if (userDefines.isNotEmpty) {
          //   String name;
          //   String value;
          //   for (String line in userDefines.split("\n")) {
          //     if (line.startsWith("//")) continue;
          //     if (line.trim().isEmpty) continue;
          //     name = line.trim().split(" ")[0];
          //     value = line.trim().replaceAll(name, "").trim();
          //     EBDatabase.defineVars[name] = value;
          //   }
          // }
          // 2024-10-01 - Commented out. Crashed. Not used.
          //defines = userCredentials["Defines"] + userGroupRow["Defines"];
          final rights = "";
        }
      }
    });

    // ===== Step 4: Load the template and database, and set the Rights vars
    EBAuth.launchStartDateTime = DateTime.now();

    final startTime = DateTime.now();
    displayProgress("Compiling template '$templateName'...");
    final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(EBAuth.templateName);
    final templateDoc = await fsTemplate.get();
    final String templateSource = templateDoc.data()![EBAuth.templateSourceField];
    //templateSource = defines + templateSource;
    final compileOkay = await EBCompile.compile(templateSource);
    if (!compileOkay) {
      var msg = "Please contact support@eBusiness-Solutions.ca or (905) 510-4780\n";
      msg += "Compile errors in template ${EBAuth.templateName} Build ${EBAuth.buildNumber}:\n";
      var nErr = 0;
      for (var err in EBCompile.compileErrors as Iterable<String>) {
        if (err.isNotEmpty) {
          nErr += 1;
          if (nErr == 4) msg += "\n\n\n\n";
          msg += "${err.replaceAll("---", "").replaceAll(" ***", "")}\n";
        }
      }
      //await alert(context: EBAppController.context, title: "Test", message: "No Internet connection.");

      displayProgress(msg);
      debugPrint(msg);
    }

    bool runOnOkay = false;
    if (kIsWeb && runOn == "PC") runOnOkay = true;
    if (!kIsWeb && runOn == "Device") runOnOkay = true;
    if (runOn == "Any") runOnOkay = true;
    if (!runOnOkay) {
      if (kIsWeb) displayProgress("     *** You are not authorized to run on PC ***");
      if (!kIsWeb) displayProgress("     *** You are only authorized to run on PC ***");
      isValid = false;
      Button.buttonDisabled = false;
      return;
    }

    EBDatabase.online = true;
    if (compileOkay) displayProgress("Loading database...");
    final dbDirectives = EBAppController.compiledTemplate["Database"]!;
    await EBDatabase.initialize(dbDirectives);
    await EBDatabase.load();
    await appController.init();
    EBForm.formState = "Display";
    EBForm.isActive = false;
    appController.reloadApp();
    EBStorage.bucketName = templateName;

    // EBAuth.sessionCode = EBUtil.generateKey();

    // EBDatabase.defineVars["#SessionCode#"] = EBAuth.sessionCode;
    // if (!templateName.startsWith("master") && !templateName.startsWith("_")) {
    //   CollectionReference<EBDirective> fsSessions;
    //   fsSessions = FirebaseFirestore.instance.collection("appLog").doc(templateName).collection("sessions");
    //   String key = EBUtil.generateKey();
    //   String start = DateFormat('yyyyMMdd.hhmmss.S').format(DateTime.now());
    //   fsSessions.doc(key).set({"SessionID": key, "SessionCode": EBAuth.sessionCode, "SessionStart": start, "Account": EBAuth.userCredentials["AccountID"], "User": userCredentials["UserName"]});
    // }

    if (!kIsWeb) {
      displayProgress("Launching offline...");
      await EBStorage.createFolder("Templates");
      await EBStorage.createFolder("Photos");
      // For multiple template apps, create a Photos folder for each template
      if (EBDatabase.collections.containsKey("Templates")) {
        for (var row in EBDatabase.collections["Templates"]!.rows) {
          await EBStorage.createFolder("Photos/${row["TemplateID"]}");
        }
      } else {
        await EBStorage.createFolder("Photos/${EBAuth.templateName}");
      }
      await EBStorage.createFolder("Databases");
      await EBStorage.createFolder("Config");
      EBDatabase.sqfLite = EBSqfLite();

      final s = EBStorage();
      final offlineApps = await s.getFileListFromConfig();
      final offlineExists = offlineApps.contains("${EBAuth.templateName}.config");
      EBDatabase.defineVars["#OfflineDatabase#"] = offlineExists ? "Yes" : "No";

      if (offlineExists) {
        await EBDatabase.sqfLite.open();
      }
    }

    ////await launchOffline();
  }

  //if (!kIsWeb) {
  //  EBStorage s = EBStorage();
  //  await s.downloadMissingImages();
  //}

  //await EBSqfLite.sqfLiteTest();

  // Cache accountImage files
  //print("AccountImage files caching commented out");
  // if (EBDatabase.collections.containsKey("AccountImages")) {
  //   String fn;
  //   EBStorage s = EBStorage();
  //   for (Map<String, String> row in EBDatabase.collections["AccountImages"].rows) {
  //     fn = row["url"].filenameFromUrl();
  //     s.loadCache(fn);
  //   }
  // }

  // *** Settings filters are not implemented.
  // Add Settings.Filters row for this user if missing
  // A Firestore query is used to get the next key, since the EBCollection is filtered and doesn't contain all rows.
  // bool missing = true;
  // EBCollection settings = EBDatabase.collections["Settings"];

  // CollectionReference<EBDirective> fsSettings =
  //     FirebaseFirestore.instance.collection("appData").doc(EBAuth.templateName).collection("settings");
  // var settingsQuery = fsSettings.limit(999);
  // Map<String, String> settingRow;

  // await settingsQuery.get().then((querySnapshot) async {
  //   bool missing = true;
  //   int maxKey = 0;
  //   querySnapshot.docs.forEach((settingDoc) {
  //     settingRow = {};
  //     for (String key in settingDoc.data().keys) {
  //       settingRow[key] = settingDoc.data()[key];
  //     }
  //     maxKey = max(maxKey, int.parse(settingRow["SettingID"].substring(1)));
  //     if (settingRow["SettingName"] == "Filters" && settingDoc["UserName"] == userCredentials["UserName"]) {
  //       missing = false;
  //     }
  //   });
  //   if (missing && useSettingsFilters) {
  //     await settings
  //         .addWithKey({"SettingID": "S${maxKey + 1}", "SettingName": "Filters", "UserName": userCredentials["UserName"], "UserGroup": "All"});
  //   }
  // });
}
