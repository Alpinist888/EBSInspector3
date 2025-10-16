import 'dart:async';

import 'EBClasses/Compiler/EBCompile.dart';
import 'EBClasses/Database/EBAuth.dart';
import 'EBClasses/Database/EBDatabase.dart';
import 'EBClasses/Images/EBStorage.dart';
import 'EBClasses/Offline/EBSqfLite.dart';
import 'EBClasses/Other/EBAppController.dart';
import 'EBClasses/Other/EBRunCode.dart';

Future<void> launchOffline() async {
  final s = EBStorage();

  // Update the templates if connected
  // if (await EBUtil.isConnected()) {
  //   await Firebase.initializeApp(
  //     options: DefaultFirebaseOptions.currentPlatform,
  //   );

  //   var fsTemplate = FirebaseFirestore.instance.collection("templates").doc("offlineLaunch");
  //   var templateDoc = await fsTemplate.get();
  //   String templateSource = templateDoc.data()[EBAuth.templateSourceField];
  //   await s.saveToDeviceTemplates(templateSource, "offlineLaunch.template");
  //   await s.saveToDeviceTemplates(EBAppController.templateSource, "${EBAuth.templateName}.template");
  //   await s.saveToDeviceTemplates(EBDatabase.templatesForIncludes["components"], "components.template");
  //   FirebaseFirestore.instance.terminate();
  // }

  // ===== Launch offline with offlineLaunch template
  EBDatabase.sqfLite = EBSqfLite();
  final offlineApps = await s.getFileListFromConfig();
  var appList = ",";
  for (var app in offlineApps) {
    appList += "${app.replaceAll(".config", "")},";
  }
  appList = appList.substring(0, appList.length - 1);
  EBDatabase.defineVars["#OfflineApps#"] = appList;
  if (appList.split(",").length == 2) {
    // This indicates there is 1 template, since there is an empty selection.
    EBDatabase.defineVars["#OfflineAppName#"] = appList.split(",")[1];
    await EBRunCode.run("offlineLaunch");
  } else {
    EBAuth.templateName = "offlineLaunch";
    EBStorage.bucketName = "";
    final templateSource = await s.getFromDeviceTemplates("offlineLaunch.template");
    EBAppController.templateSource = templateSource;
    await EBCompile.compile(templateSource);
    final dbDirectives = EBAppController.compiledTemplate["Database"]!;
    await EBDatabase.initialize(dbDirectives);
  }
  EBDatabase.isFiltered = false;
  if (EBDatabase.collections.containsKey("Projects")) {
    if (EBDatabase.collections["Projects"]!.filterDirectives.isNotEmpty) {
      EBDatabase.isFiltered = true;
    }
  }
  EBDatabase.usingListeners = false;
}
