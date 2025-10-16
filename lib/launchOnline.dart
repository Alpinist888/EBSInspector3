// @formatter:off
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'EBClasses/Compiler/EBCompile.dart';
import 'EBClasses/Compiler/EBDictionary.dart';
import 'EBClasses/Database/EBAuth.dart';
import 'EBClasses/Database/EBDatabase.dart';
import 'EBClasses/Images/EBStorage.dart';
import 'EBClasses/Other/EBAppController.dart';
import 'EBClasses/UI/EBForm.dart';
import 'EBClasses/UI/EBList.dart';

Future<void> launchOnline() async {
  EBDatabase.online = true;

  EBDatabase.defineVars["#URLAccount#"] = Uri.base.queryParameters["account"];
  if (EBDatabase.defineVars["#URLAccount#"] == null) EBDatabase.defineVars["#URLAccount#"] = "";
  EBDatabase.defineVars["#URLAccount#"] = EBDatabase.defineVars["#URLAccount#"]!.toLowerCase();

  // sysAdmin can be invoked by setting useSysAdmin from development, or with URL  ?authCode=sysAdmin
  bool launchSysAdmin = false;
  bool launchSupport = false;
  bool launchDevTools = false;
  bool launchDirTests = false;
  String? tutorialName = "";
  bool launchTutorial = false;
  bool launchTaskMgr = false;

  String testTemplate = "";
  final launchTestTemplate = false;

  if (Uri.base.queryParameters["authCode"] == "sysAdmin") launchSysAdmin = true;
  if (Uri.base.queryParameters["authCode"] == "support") launchSupport = true;
  if (Uri.base.queryParameters["authCode"] == "devTools") launchDevTools = true;
  if (Uri.base.queryParameters["authCode"] == "dirTests") launchDirTests = true;
  if (Uri.base.queryParameters["authCode"] == "taskMgr") launchTaskMgr = true;
  if ("${Uri.base.queryParameters["tutorial"]}" != "null") {
    tutorialName = Uri.base.queryParameters["tutorial"];
    launchTutorial = true;
  }

  // Check for demo template if running from browser
  if (!kReleaseMode) {
    //testTemplate = "offlineTest"; // *********************************************************************************** testTemplate
    testTemplate = "editor01";
    //launchTestTemplate = true;
  }

  if (kIsWeb) {
    if (launchTestTemplate) {
      EBAuth.accountName = testTemplate;
      EBAuth.userGroup = "Inspector";
      EBStorage.bucketName = testTemplate;
      EBAuth.templateName = testTemplate;
      EBDatabase.defineVars["#UserName#"] = "Demo";
    }
  } else {
    // Launch online from a device
    final s = EBStorage();

    if (launchTestTemplate) {
      EBAuth.accountName = testTemplate;
      EBAuth.userGroup = "Inspector";
      EBStorage.bucketName = testTemplate;
      EBAuth.templateName = testTemplate;
      EBDatabase.defineVars["#UserName#"] = "Demo";
    }
  }

  // Database
  EBAuth.allowOffline = false;
  EBDatabase.defineVars["#AllowOffline#"] = "No";

  EBAuth.useGrids = false;
  EBAuth.authorizedMenuItems = ["All"];
  await EBDatabase.authenticateFirestore();

  // Attempt #1
  // Configure Firestore with long polling
  // FirebaseFirestore.instance.settings = const Settings(
  //   persistenceEnabled: true, // Keep data locally
  //   cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED, // Optional: Unlimited cache size
  //   host: 'firestore.googleapis.com', // Default Firestore host
  //   sslEnabled: true, // Ensures secure connection
  //   experimentalForceLongPolling: true, // Forces long polling for network reliability
  // );

  // Apply Firestore settings with experimentalForceLongPolling
  // await FirebaseFirestore.instance.setSettings(
  //   persistenceEnabled: true, // Enable offline persistence
  //   cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED, // Optional: Unlimited cache size
  //   forceLongPolling: true, // Correct property for enabling long polling
  // );

  //await EBDatabaseProcedures.copyAppData("cloud9_rca", "travelers", "settings", "SettingID");
  // FirebaseFirestore.instance.settings({
  //   experimentalForceLongPolling: true
  // });

  // FirebaseFirestore.instance.settings = const Settings(
  //   persistenceEnabled: true,
  //   cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  //   forceLongPolling: true,  // Equivalent setting
  // );

  // Load EBDatabase.templateForIncludes
  final fsTemplate = FirebaseFirestore.instance.collection("templates").doc("components");
  final templateDoc = await fsTemplate.get();
  EBDatabase.templatesForIncludes["components"] = templateDoc.data()![EBAuth.templateSourceField];

  final fsTemplate2 = FirebaseFirestore.instance.collection("templates").doc("roofasset");
  final templateDoc2 = await fsTemplate2.get();
  EBDatabase.templatesForIncludes["roofasset"] = templateDoc2.data()![EBAuth.templateSourceField];

  final fsTemplate3 = FirebaseFirestore.instance.collection("templates").doc("cloud9_Shared");
  final templateDoc3 = await fsTemplate3.get();
  EBDatabase.templatesForIncludes["cloud9_Shared"] = templateDoc3.data()![EBAuth.templateSourceField];

  final fsTemplate4 = FirebaseFirestore.instance.collection("templates").doc("pacint");
  final templateDoc4 = await fsTemplate4.get();
  EBDatabase.templatesForIncludes["pacint"] = templateDoc4.data()![EBAuth.templateSourceField];

  final fsTemplate5 = FirebaseFirestore.instance.collection("templates").doc("mrgnb");
  final templateDoc5 = await fsTemplate5.get();
  EBDatabase.templatesForIncludes["mrgnb"] = templateDoc5.data()![EBAuth.templateSourceField];

  print("LAUNCHING EBS-Inspector 3.0  Release #: ${EBAuth.buildNumber}   Build date: ${EBAuth.buildDate}");

  final dictionaryContents = await rootBundle.loadString("assets/dictionary.txt");
  await EBDictionary.compile(dictionaryContents);

  // ----- Set templateSource
  String? templateSource;
  if (launchTestTemplate) {
    EBStorage.bucketName = testTemplate;
    EBAuth.templateName = testTemplate;
    final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(testTemplate);
    final templateDoc = await fsTemplate.get();
    templateSource = templateDoc.data()![EBAuth.templateSourceField];
  } else if (launchSysAdmin) {
    final templateName = "sysAdmin";
    EBStorage.bucketName = templateName;
    EBAuth.templateName = templateName;
    final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(templateName);
    final templateDoc = await fsTemplate.get();
    templateSource = templateDoc.data()![EBAuth.templateSourceField];
    EBAuth.useGrids = true;
  } else if (launchSupport) {
    final templateName = "support";
    EBStorage.bucketName = templateName;
    EBAuth.templateName = templateName;
    final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(templateName);
    final templateDoc = await fsTemplate.get();
    templateSource = templateDoc.data()![EBAuth.templateSourceField];
    EBAuth.useGrids = true;
  } else if (launchDevTools) {
    final templateName = "devTools";
    EBStorage.bucketName = templateName;
    EBAuth.templateName = templateName;
    final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(templateName);
    final templateDoc = await fsTemplate.get();
    templateSource = templateDoc.data()![EBAuth.templateSourceField];
    EBAuth.useGrids = true;
  } else if (launchDirTests) {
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
    EBForm.formState = "Display";
    appController.reloadApp();
    return;
  } else if (launchTutorial) {
    final templateName = tutorialName;
    EBStorage.bucketName = templateName;
    EBAuth.templateName = templateName;
    final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(templateName);
    final templateDoc = await fsTemplate.get();
    templateSource = templateDoc.data()![EBAuth.templateSourceField];
    EBAuth.useGrids = true;
  } else if (launchTaskMgr) {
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
    final newRows = <Map<String, String?>>[];
    for (var row in EBDatabase.collections["Tasks"]!.rows) {
      if (row.containsKey("JohnAction")) {
        if (row["JohnAction"] == "Yes") newRows.add(row);
      }
    }
    EBForm.formState = "Display";
    appController.reloadApp();
    return;
  } else {
    // ===== Launch online with authenticate template
    EBStorage.bucketName = "";
    EBAuth.templateName = "authenticate";
    //EBAuth.templateName = "offlineLaunch";
    final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(EBAuth.templateName);
    final templateDoc = await fsTemplate.get();
    templateSource = templateDoc.data()![EBAuth.templateSourceField];
  }
  EBAppController.templateSource = templateSource;
  await EBCompile.compile(templateSource!);
  final dbDirectives = EBAppController.compiledTemplate["Database"]!;
  await EBDatabase.initialize(dbDirectives);
  if (launchSysAdmin) {
    EBList.maxDisplayedRows = 250;
    await EBDatabase.load();
  }
}
