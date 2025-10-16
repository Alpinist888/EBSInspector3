import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';

import '../Compiler/EBCompile.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Database/EBDatabase.dart';

bool diagnosticsEnabled = true;
String? diagnosticsActiveDirective = "";

void diagnostics(diagnosticCode, msg) {
  if (!diagnosticsEnabled) return;
  if (!EBDatabase.defineVars.containsKey("#DiagnosticCodes#")) return;
  if (!EBDatabase.defineVars.containsKey("#DiagnosticsEnabled#")) return;
  final diagnosticCodes = EBDatabase.defineVars["#DiagnosticCodes#"];
  if (EBDatabase.defineVars["#DiagnosticsEnabled#"] != "Yes") return;
  if (diagnosticCodes!.toLowerCase().contains(diagnosticCode.toLowerCase())) {
    debugPrint(msg);
  }
}

class PanViewNotifier extends ChangeNotifier {
  PanViewNotifier();

  void showDetail() {
    notifyListeners();
  }
}

EBAppController appController = EBAppController(); // Global appController

void debugSourceStart(String s) {
  //print("===> Entering $s")
}

void debugSourceEnd(String s) {
  //print("<=== Exiting $s");
}

//void debugTrace(String s, String msg) {
void debugTrace(String msg) {
  //if (EBAppController.debugActive) EBAppController.debugMessage += "\n---- $msg";
  if (EBAppController.debugActive) print("----- $msg");
}

void debugMessage(String? msg) {
  if (EBAppController.debugActive) EBAppController.debugMessage += "\n$msg";
}

void debugResult(String varName, String value) {
  //print("--- debugResult $varName  $value  ${EBAppController.debugActive}  ${EBAppController.expectValues}");
  if (!EBAppController.debugActive) return;

  final Map<String, dynamic> exp = EBAppController.expectValues;
  //print("===== debugResult varName=$varName  value=$value\n----- $exp");
  if (!exp.containsKey(varName.toLowerCase())) return;
  final String? testName = exp["testname"];
  final String? expected = exp[varName];
  //print("----- $testName  $expected");
  String msg;
  if (value == exp[varName]) {
    msg = "---- Ok. $testName. $varName = $value";
  } else {
    msg = "*** Error. $testName. Expected $varName = '$expected'.  Result = '$value'";
  }
  print("--- msg = $msg");
  EBAppController.debugMessage += "$msg\n";
}

void debugWatch(String topic, String name, value) {
  if (!EBAppController.debugActive) return;
  if (EBAppController.debugWatchList.containsKey(name)) {
    EBAppController.debugWatchList[name] = value.toString();
  }

  EBAppController.watchMessage = "\n   WATCH VARIABLES:";
  for (var key in EBAppController.debugWatchList.keys) {
    EBAppController.watchMessage += "\n   $key = ${EBAppController.debugWatchList[key]}";
  }
}

class EBAppController extends ChangeNotifier {
  EBAppController();
  static bool developerMode = false;
  static String? templateSource = "";
  static Map<String, String> sectionSource = {};
  static Map<String, EBDirectives> compiledTemplate = {};
  static bool inModal = false;
  static bool inListEditMode = false;
  //static bool isConnected = true;
  static String? lastMenuItem = "";
  static bool firstRefresh = true; // The template is not refreshed on the first request
  // static var fontData;
  static bool? debugMode = false;
  static bool debugActive = false;
  static String debugMessage = "";
  static EBDirective debugWatchList = {};
  static String watchMessage = "";
  static Map<String, String?> expectValues = {};
  static bool isPhone = false;
  static double phoneListWidth = 0.0;
  static double? formWidth = 0;
  static bool panView = false;
  static Map<String, dynamic> panViewNotifiers = {};
  static double deviceWidth = 0;
  static BuildContext? context;
  static Map<String, StreamController<String>> progressStreamControllers = {};
  static int watchBreakPoints = -1;
  static bool watchStep = false;
  static bool watchStop = false;
  static bool watchRun = false;
  static String listGroupSelected = "";
  static String diagnostics = "";

  Future<void> init() async {
    // if (EBAuth.supportMode) {
    //   // Create listener to deviceTemplate
    //   final fsRequest = FirebaseFirestore.instance.collection("deviceTemplates").doc(EBAuth.supportCode);
    //   fsRequest.snapshots().listen((doc) async {
    //     final String templateSource = doc.data()!["source"];
    //     await EBCompile.compile(templateSource);
    //     reloadApp();
    //   });

    final List<String> events = kReleaseMode ? ["ReloadDevOnEditorSave"] : ["ReloadLiveOnEditorSave", "ReloadDevOnEditorSave"];

    // Revision to listen to current template only
    String matchTemplate = EBAuth.templateName!;
    if ("eleblancMRGNB,eleblancPrivate,roof1MRGNB,roof1Private".split(",").contains(EBAuth.templateName)) matchTemplate = "mrgnb";
    final fsRequestQuery =
        FirebaseFirestore.instance.collection("requests").where("templateName", isEqualTo: matchTemplate).where(FieldPath.documentId, whereIn: events);

    fsRequestQuery.snapshots().listen((querySnapshot) async {
      for (var doc in querySnapshot.docs) {
        //final fsRequest = FirebaseFirestore.instance.collection("requests").doc(eventName);
        //fsRequest.snapshots().listen((doc) async {
        //debugPrint("---- Template update received for ${doc.data()["templateName"]}");

        // ===== Re-compile on editor save ============
        String? newTemplateName = doc.data()["templateName"];

        // Don't refresh the template if multiple templates are displayed
        if (newTemplateName!.startsWith("roofasset") && EBDatabase.collections.containsKey("Templates")) return;
        if (newTemplateName.startsWith("pacint") && EBDatabase.collections.containsKey("Templates")) return;
        if (newTemplateName.startsWith("cloud9") && EBDatabase.collections.containsKey("Templates")) return;

        // Check if this is a template that is used for components.
        final componentReload = false;

        if (EBDatabase.templatesForIncludes.keys.contains(newTemplateName)) {
          // Force refresh by setting the new template name to the current template.
          final fsComponentTemplate = FirebaseFirestore.instance.collection("templates").doc(newTemplateName);
          final componentTemplateDoc = await fsComponentTemplate.get();
          final String? componentTemplateSource = componentTemplateDoc.data()![EBAuth.templateSourceField];
          EBDatabase.templatesForIncludes[newTemplateName] = componentTemplateSource;
          //print("***** Component reloaded = $newTemplateName ${componentTemplateSource.length}");
          newTemplateName = EBAuth.templateName;
        }
        //print("---- Refresh request  current=${EBAuth.templateName} new=$newTemplateName");
        if (newTemplateName!.startsWith("roofasset") && EBDatabase.collections.containsKey("Templates")) {
          if (!EBAuth.templateName!.startsWith("roofasset")) return;
          newTemplateName = "roofasset";
        } else if (newTemplateName.startsWith("pacint") && EBDatabase.collections.containsKey("Templates")) {
          if (!EBAuth.templateName!.startsWith("pacint")) return;
          newTemplateName = "pacint";
        } else if (newTemplateName.startsWith("cloud9") && EBDatabase.collections.containsKey("Templates")) {
          if (!EBAuth.templateName!.startsWith("cloud9")) return;
          newTemplateName = "cloud9";
        } else {
          // Ignore refresh of different template
          if (newTemplateName != EBAuth.templateName) return;
        }
        //print("Editor requested re-compile '${EBAuth.templateName}'...");
        final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(newTemplateName);
        final templateDoc = await fsTemplate.get();
        final String templateSource = templateDoc.data()![EBAuth.templateSourceField];
        // debugPrint("===== Blocks to compile = ${doc.data()["blocks"]}  ${doc.data()}");
        if ("${doc.data()["blocks"]}" != "null") EBCompile.blocksToCompile = doc.data()["blocks"];

        if ("${doc.data()["breakPoint"]}" != "null") EBCompile.breakPoint = doc.data()["breakPoint"];
        // debugPrint("${doc.data()}");
        // debugPrint("----- Breakpoint set to ${EBCompile.breakPoint}");
        await EBCompile.compile(templateSource);

        // Send error messages to editor.
        //if (EBAppController.developerMode && kIsWeb) {
        if (kIsWeb) {
          final DocumentReference fsSystem = FirebaseFirestore.instance.collection("requests").doc("EditorErrorDisplay");
          String errMsg;
          final errorsFound = EBCompile.compileErrors.isNotEmpty;
          if (!errorsFound) {
            errMsg = "Compile completed. No errors found .";
          } else {
            // Send message to editor if in developerMode.  HTML <br /> required for new line.
            final nErrors = "${EBCompile.compileErrors.length / 2}";
            errMsg = nErrors == "1" ? "$nErrors error found." : "$nErrors errors found.//";
            for (var msg in EBCompile.compileErrors as Iterable<String>) {
              errMsg += "$msg//";
            }
          }
          await fsSystem.update({"message": errMsg});
          reloadApp();
        }
      }
    });
  }

  // static loadMultipleTemplates() {
  //   if (multipleTemplates.length == 0) return;
  //
  //   EBCollection t = EBDatabase.collections["Templates"];
  //   Map saveRow = new Map.from(t.selectedRow());
  //   t.rows = [];
  //   for (Map template in EBAppController.multipleTemplates) {
  //     if (template["TemplateID"] == saveRow["TemplateID"]) {
  //        t.rows.add(new Map.from(saveRow));
  //
  //     } else {
  //       t.rows.add(new Map.from(template));
  //     }
  //   }
  //   t.selectedRowKey = saveRow["TemplateID"];
  // }

  static Future<void> loadTemplate(String name) async {
    EBAuth.templateName = name;
    final DocumentReference fsTemplate = FirebaseFirestore.instance.collection("templates").doc(EBAuth.templateName);
    final templateDoc = await fsTemplate.get();

    // Load the template from 'compiled'
    // compiledTemplate = {};
    //
    // for (String sectionName in templateDoc["compiled"].keys) {
    //   compiledTemplate[sectionName] = [];
    //   for (Map dir in templateDoc["compiled"][sectionName]) {
    //     for (String attrName in dir.keys) {
    //       if (dir[attrName] is int) dir[attrName] = dir[attrName].toDouble();
    //     }
    //     compiledTemplate[sectionName].add(dir);
    //   }
    // }
    templateSource = templateDoc[EBAuth.templateSourceField];
    await EBCompile.compile(templateSource!);
  }

  void reloadApp() {
    notifyListeners();
  }
}
