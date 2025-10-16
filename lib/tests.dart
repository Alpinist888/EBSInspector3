//import 'package:flutter_sms/flutter_sms.dart';

//import 'package:platform/platform.dart';
//import 'package:shared_preferences/shared_preferences.dart';
// import 'EBClasses/Database/EBAuth.dart';
// import 'EBClasses/Database/EBCollection.dart';
// import 'EBClasses/Database/EBImport.dart';
// import 'EBClasses/Database/EBParse.dart';
// import 'EBClasses/Database/EBStorage.dart';
// import 'EBClasses/Database/EBDatabase.dart';

// =============== Backups =======================================================
//print("Backing up MTE appData...");
//String backupDate = "20220806"; //                                                          07-19   08-06
// await EBDatabase.backupAppData("mte", "mte$backupDate", "accountimages", "ImageID"); //         1       1
// await EBDatabase.backupAppData("mte", "mte$backupDate", "projects", "ProjectID"); //           72      75
// await EBDatabase.backupAppData("mte", "mte$backupDate", "inspections", "InspectionID"); //    681     697
// await EBDatabase.backupAppData("mte", "mte$backupDate", "photos", "PhotoID"); //           12,570  12,891
// await EBDatabase.backupAppData("mte", "mte$backupDate", "settings", "SettingID"); //            8       4

// print("Backing up Aquacoast appData..."); //                                                                7-27    08-06
// await EBDatabase.backupAppData("aquacoast", "ace$backupDate", "accountimages", "ImageID"); //         5        5        5
// await EBDatabase.backupAppData("aquacoast", "ace$backupDate", "projects", "ProjectID"); //          599      616      617
// await EBDatabase.backupAppData("aquacoast", "ace$backupDate", "inspections", "InspectionID"); //   7459     7567    10298 ??
// await EBDatabase.backupAppData("aquacoast", "ace$backupDate", "photos", "PhotoID"); //           154375   210313
// await EBDatabase.backupAppData("aquacoast", "ace$backupDate", "settings", "SettingID");

// print("Google Storage used:");
// EBAuth.databaseName = "aquacoast";
// EBStorage s = EBStorage();
// Map<String, int> prefixList = await s.getOnlinePrefixList();
// for (String key in prefixList.keys) {
//   print("  $key:  ${prefixList[key]}");
// }

// print("Backing up templates...");
// await EBDatabase.backupTemplates(backupDate.replaceAll("2022", ""));
//await EBDatabase.backupTransactions(); // July 16 2022   72162 transactions

// print("Backing up Metrics...");
// await EBDatabase.backupMetrics("0807");

// try {
//   EBDirective m = {};
//   m["Test"] = 1;
//   String test = m["Test"].length;
// } catch (e) {
//   print(e);
//   EBUtil.logCrashMetrics("$e");
// }

// await EBDatabase.testLoad("projects");
// await EBDatabase.testLoad("inspections");
// await EBDatabase.testLoad("photos");

// Future<void> _sendSMS(String message, List<String> recipents) async {
//   final result =
//       await sendSMS(message: message, recipients: recipents).catchError(print);
//   print(result);
// }

//_sendSMS("Hello", ["9055104780"]);

// runZonedGuarded(
//   () async {
//     runApp(MyApp());

//     // Test app for crash reporting
//     //     MaterialApp(
//     //   home: Scaffold(
//     //       body: Center(
//     //     child: FlatButton(
//     //       onPressed: () {
//     //         print("attempting crash...");
//     //         EBDirective test = {};
//     //         test["a"] = 1;
//     //         print(test["a"].length);
//     //         print("continuing");
//     //       },
//     //       child: Text('test'),
//     //     ),
//     //   )),
//     // ));
//   },
//   (Object error, StackTrace stack) async {
//     print("*********** Error Captured 1 *************");
//     print(error.toString());
//     print(stack.toString());
//   },
//   zoneSpecification: ZoneSpecification(
//     errorCallback: (self, parent, zone, error, stackTrace) {
//       print("*********** Error Captured 2 *************");
//       print(error.toString());
//       print(stackTrace.toString());
//     },
//     handleUncaughtError: (self, parent, zone, error, stackTrace) {
//       print("*********** Error Captured 3 *************");
//       print(error.toString());
//       print(stackTrace.toString());
//     },
//   ),
//);

//     //FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
// FlutterError.onError = (FlutterErrorDetails errorDetails) async {
//   //https://stackoverflow.com/questions/54294656/flutter-how-to-implement-fluttererror-onerror-correctly
//   print("*********** Error Captured *************");
//   print(errorDetails.exception.toString());
//   print(errorDetails.stack.toString());
//   EBUtil.logCrashMetrics(errorDetails.exception.toString(), errorDetails.stack.toString());
//   //FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
// };

// FirebaseCrashlytics.instance.setCustomKey('user', 'Jim');
// FirebaseCrashlytics.instance.log('Starting application');
// FirebaseCrashlytics.instance.setUserIdentifier('Jim');

// print("Google Storage used:");
// EBAuth.databaseName = "aquacoast";
// EBStorage s = EBStorage();
// Map<String, int> prefixList = await s.getOnlinePrefixList();
// for (String key in prefixList.keys) {
//   print("  $key:  ${prefixList[key]}");
// }

// Test crash
// if (!kReleaseMode) FirebaseCrashlytics.instance.crash();

// Storage delete tests
//print("# online files = ${(await s.getFileListFromOnline()).length}");
//await s.deleteOnline("JM_EBSI009541.jpg");
//await s.deleteOnlineWithPrefix("GDB2");
//await s.deleteOnlineWithPrefix("GDB3");

//print("# online files = ${(await s.getFileListFromOnline()).length}")

// int nMarkup = 0;
// for (Map<String, String> row in EBDatabase.collections["Projects"].rows) {
//   if (row.containsKey("SitePlanImage")) {
//     if (row["SitePlanImage"].length > 17) {
//       nMarkup += 1;
//       print("$nMarkup. ${row["SitePlanImage"]}");
//     }
//   }
// }

// nMarkup = 0;
// for (Map<String, String> row in EBDatabase.collections["Photos"].rows) {
//   if (row.containsKey("Markup")) {
//     if (row["Markup"].length > 17) {
//       nMarkup += 1;
//       print("$nMarkup. ${row["Markup"]}");
//     }
//   }
// }




//============================================================================ From main.dart - on Nov 16 2024

//import 'package:super_drag_and_drop/super_drag_and_drop.dart';
//import 'package:super_clipboard_example/widget_for_reader.dart';
//import 'package:super_sliver_list/super_sliver_list.dart';


  // CollectionReference<EBDirective> fsLogging;
  // fsLogging = FirebaseFirestore.instance.collection("appData").doc("logs").collection("logs");
  // var logNumber = 0;
  // final loggingSessionKey = EBUtil.generateKey();
  // Future<void> addLog(String msg) async {
  //   final key = EBUtil.generateKey();
  //   logNumber += 1;
  //   var time = "${DateTime.now()}";
  //   time = "${time.substring(0, time.indexOf("."))} ";
  //   await fsLogging.doc(key).set({
  //     "DateTime": time,
  //     "LogID": key,
  //     "SessionID": loggingSessionKey,
  //     "Directive": "main()",
  //     "AccountName": "Brent",
  //     "UserName": "Brent",
  //     "LogNumber": "$logNumber",
  //     "Message": msg
  //   });
  //   debugPrint("$logNumber $msg");
  // }

  // final mailer = Mailer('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');  // Max
  // //var fromAddress = Address("itscallmeglitch@gmail.com");
  // var fromAddress = Address("jmaybee@eBusiness-Solutions.ca");
  // //var toAddress = Address("jim@eBusiness-Solutions.ca"); // Doesn't work
  // var toAddress = Address("patmaybee3@gmail.com");         // Works!

  // var subject = "SendGrid Test";
  // var content = Content('text/plain', "Test Email");
  // var personalization = Personalization([toAddress]);
  // final email = Email([personalization], fromAddress, subject, content: [content], attachments: []);
  // mailer.send(email).then((result) {
  //   debugPrint("Test sent");
  // }).catchError((error,stack) {
  //   debugPrint("Failed to send test EMail: $error\n$stack");
  // });

  // ç //
  // await EBDatabaseProcedures.backupAppData("ild-nz", "nz$backupDate", "contractors", "ContractorID");  // 1
  // await EBDatabaseProcedures.backupAppData("ild-nz", "nz$backupDate", "projects",    "ProjectID");     // 3
  // await EBDatabaseProcedures.backupAppData("ild-nz", "nz$backupDate", "inspections", "InspectionID");  // 58
  // await EBDatabaseProcedures.backupAppData("ild-nz", "nz$backupDate", "photos",      "PhotoID");       // 1641
  // await EBDatabaseProcedures.backupAppData("ild-nz", "nz$backupDate", "settings",    "SettingID");     // 6

  //String backupDate = "20240416aqua";
  //backupDate = "20240401";
  //await EBDatabaseProcedures.backupAppData("cloud9_rca", "c9rca$backupDate", "projects",    "ProjectID");
  //await EBDatabaseProcedures.backupAppData("cloud9_rca", "c9rca$backupDate", "inspections", "InspectionID");
  //await EBDatabaseProcedures.backupAppData("cloud9_rca", "c9rca$backupDate", "photos",      "PhotoID");
  //await EBDatabaseProcedures.backupAppData("cloud9_rca", "c9rca$backupDate", "settings",    "SettingID");
  //await EBDatabaseProcedures.restoreAppData("cloud9_rca",   "c9rca$backupDate", "inspections", "InspectionID");
  // String backupDate = "20240621";
  // for (String template in ["pacintCondition", "pacintEvolution", "pacintInspection"]) {
  //   await EBDatabaseProcedures.backupAppData("$template", "$template$backupDate", "projects",    "ProjectID");
  //   await EBDatabaseProcedures.backupAppData("$template", "$template$backupDate", "inspections", "InspectionID");
  //   await EBDatabaseProcedures.backupAppData("$template", "$template$backupDate", "photos",      "PhotoID");
  // }

  // ILD-NZ inspection & photo delete for documents with no parent.
  // List<Map<String, String>> projects    = await EBDatabaseProcedures.loadFirestoreCollection("ild-nz", "Projects");
  // List<Map<String, String>> inspections = await EBDatabaseProcedures.loadFirestoreCollection("ild-nz", "Inspections");
  // List<Map<String, String>> photos      = await EBDatabaseProcedures.loadFirestoreCollection("ild-nz", "Photos");
  // int n1 = projects.length;
  // int n2 = inspections.length;
  // int n3 = photos.length;
  // List<String> projectKeys = [];
  // for (Map<String, String> project in projects) {
  //   projectKeys.add(project["ProjectID"]);
  // }

  // List<String> inspectionKeys = [];
  // int nMatch1 = 0;
  // int nDelete1 = 0;
  // List<String> deleteKeys1 = [];

  // for (Map<String, String> inspection in inspections) {
  //   if (projectKeys.contains(inspection["ProjectID"])) {
  //     nMatch1 += 1;
  //     inspectionKeys.add(inspection["InspectionID"]);

  //   } else {
  //     nDelete1 += 1;
  //     deleteKeys1.add(inspection["InspectionID"]);
  //   }
  // }

  // int nMatch2 = 0;
  // int nDelete2 = 0;
  // List<String> deleteKeys2 = [];

  // for (Map<String, String> photo in photos) {
  //   if (inspectionKeys.contains(photo["InspectionID"])) {
  //     nMatch2 += 1;

  //   } else {
  //     nDelete2 += 1;
  //     deleteKeys2.add(photo["PhotoID"]);
  //   }
  // }

  // debugPrint("$n1 $n2 $n3  $nMatch1 $nDelete1    $nMatch2 $nDelete2");

  // CollectionReference<EBDirective> fsInspections = FirebaseFirestore.instance.collection("appData").doc("ild-nz").collection("inspections");
  // debugPrint("1");
  // int n = 0;
  // for (String key in deleteKeys1) {
  //   debugPrint("Deleting inspection $n");
  //   await fsInspections.doc(key).delete();
  //   n += 1;
  // }
  // CollectionReference<EBDirective> fsPhotos = FirebaseFirestore.instance.collection("appData").doc("ild-nz").collection("photos");
  // n = 0;
  // for (String key in deleteKeys2) {
  //   debugPrint("Deleting photo $n");
  //   await fsPhotos.doc(key).delete();
  //   n += 1;
  // }

  // await EBDatabaseProcedures.backupAppData("aquacoast", "ace$backupDate", "accountimages", "ImageID"); //         5        5        5
  // await EBDatabaseProcedures.backupAppData("aquacoast", "ace$backupDate", "projects", "ProjectID"); //          599      616      617
  // await EBDatabaseProcedures.backupAppData("aquacoast", "ace$backupDate", "inspections", "InspectionID"); //   7459     7567    10298 ??
  // await EBDatabaseProcedures.backupAppData("aquacoast", "ace$backupDate", "photos", "PhotoID"); //           154375   210313

  //String backupDate = "20240416";
  //await EBDatabaseProcedures.backupAppData("aquacoast2", "ace2$backupDate", "companys",    "CompanyID");
  //await EBDatabaseProcedures.backupAppData("aquacoast2", "ace2$backupDate", "projects",    "ProjectID");
  //await EBDatabaseProcedures.backupAppData("aquacoast2", "ace2$backupDate", "inspections", "InspectionID");
  //await EBDatabaseProcedures.backupAppData("aquacoast2", "ace2$backupDate", "photos",      "PhotoID");
  //await EBDatabaseProcedures.backupAppData("aquacoast2", "ace2$backupDate", "settings",    "SettingID");

  //await EBDatabaseProcedures.backupTemplates("20240404");
  
  
  //EBDatabase.online = true; // Testing override
  // bool ercFolderExists = false;
  // if (!kIsWeb) {
  //   ercFolderExists = await EBStorage.folderExists("Photos/erc");
  // }
  //debugPrint("pref = ${pref.getString("templateName")}");
  // if (pref.getString("templateName") == "erc" && !kIsWeb && pref.getString("online") == "No" && !ercFolderExists) {
  //   EBStorage s = EBStorage();
  //   String templateName = "erc";
  //   EBAuth.templateName = templateName;
  //   EBDatabase.sqfLite = EBSqfLite();
  //   await EBDatabase.sqfLite.open();
  //   try {
  //     await addLog("Converting erc");
  //     await addLog("Before:");
  //     await addLog("Files in Documents = ${(await s.getFileListFromDeviceFolder(""))}");
  //     await addLog("Files in Config = ${(await s.getFileListFromDeviceFolder("Config"))}");
  //     await addLog("Files in Databases = ${(await s.getFileListFromDeviceFolder("Databases"))}");
  //     await addLog("Files in Templates = ${(await s.getFileListFromDeviceFolder("Templates"))}");
  //     await addLog("# files in Photos = ${(await s.getFileListFromDeviceFolder("Photos")).length}");
  //     await addLog("# files in Photos/$templateName = ${(await s.getFileListFromDeviceFolder("Photos/$templateName")).length}");
  //     await addLog("pref.accountName = ${pref.getString("accountName")}");
  //     await addLog("pref.templateName = ${pref.getString("templateName")}");
  //     await addLog("pref.online = ${pref.getString("online")}");
  //     List<String> photosAdded = await EBDatabase.sqfLite.queryAddedPhotos();
  //     await addLog("# AddedPhotos = ${photosAdded.length}");

  //   } catch (e, s) {
  //     await addLog("*** Error $e");
  //     await addLog("*** $s");
  //   }

  //   // Move the photos
  //   EBStorage.createFolder("Photos/erc");
  //   await s.moveDevicePhotos("erc");
  //   await addLog("Photos moved");

  //   // Create Config file from preferences
  //   EBStorage.createFolder("Config");
  //   EBDirective config = {};
  //   config["userCredentials"] = pref.getString("userCredentials");
  //   config["accountName"]     = pref.getString("accountName");
  //   config["userGroup"]       = pref.getString("userGroup");
  //   config["templateName"]    = pref.getString("templateName");
  //   config["bucketName"]      = pref.getString("bucketName");
  //   config["useGrids"]        = pref.getString("useGrids");
  //   config["authorizedCollections"] = pref.getString("authorizedCollections");
  //   config["authorizedMenuItems"]   = pref.getString("authorizedMenuItems");
  //   config["online"]                = pref.getString("online");
  //   config["defineVars"]            = pref.getString("defineVars");
  //   await s.saveConfigToDevice(json.encode(config), templateName + ".config");
  //   EBDatabase.online = false;

  //   try {
  //     await addLog("After:");
  //     await addLog("Files in Documents = ${(await s.getFileListFromDeviceFolder(""))}");
  //     await addLog("Files in Config = ${(await s.getFileListFromDeviceFolder("Config"))}");
  //     await addLog("Files in Databases = ${(await s.getFileListFromDeviceFolder("Databases"))}");
  //     await addLog("Files in Templates = ${(await s.getFileListFromDeviceFolder("Templates"))}");
  //     await addLog("# files in Photos = ${(await s.getFileListFromDeviceFolder("Photos")).length}");
  //     await addLog("# files in Photos/$templateName = ${(await s.getFileListFromDeviceFolder("Photos/$templateName")).length}");
  //     await addLog("pref.accountName = ${pref.getString("accountName")}");
  //     await addLog("pref.templateName = ${pref.getString("templateName")}");
  //     await addLog("pref.online = ${pref.getString("online")}");

  //   } catch (e, s) {
  //     await addLog("*** Error $e");
  //     await addLog("*** $s");
  //   }
  // }
  //EBDatabase.online = true; //false;  // Offline override
  
  
  
  
  
// class MyDropRegion extends StatelessWidget {
//   @override
//   Widget build(BuildContext context) {
//     return DropRegion(
//       // Formats this region can accept.
//       formats: Formats.standardFormats,
//       hitTestBehavior: HitTestBehavior.opaque,
//       onDropOver: (event) {
//         // You can inspect local data here, as well as formats of each item.
//         // However on certain platforms (mobile / web) the actual data is
//         // only available when the drop is accepted (onPerformDrop).
//         final item = event.session.items.first;
//         if (item.localData is Map) {
//           // This is a drag within the app and has custom local data set.
//         }
//         if (item.canProvide(Formats.plainText)) {
//           // this item contains plain text.
//         }
//         // This drop region only supports copy operation.
//         if (event.session.allowedOperations.contains(DropOperation.copy)) {
//           return DropOperation.copy;
//         } else {
//           return DropOperation.none;
//         }
//       },
//       onDropEnter: (event) {
//         // This is called when region first accepts a drag. You can use this
//         // to display a visual indicator that the drop is allowed.
//       },
//       onDropLeave: (event) {
//         // Called when drag leaves the region. Will also be called after
//         // drag completion.
//         // This is a good place to remove any visual indicators.
//       },
//       onPerformDrop: (event) async {
//         //debugPrint("Drop Global ${event.position.global.dx} ${event.position.global.dy}");
//         String newSource = "";

//         // Called when user dropped the item. You can now request the data.
//         // Note that data must be requested before the performDrop callback
//         // is over.
//         final item = event.session.items.first;

//         // data reader is available now
//         final reader = item.dataReader;
//         String droppedText = "";
//         if (reader.canProvide(Formats.plainText)) {
//           reader.getValue<String>(Formats.plainText, (value) async {
//             if (value != null) {
//               // You can access values through the `value` property.
//               droppedText = value;
//               int nLine = 0;
//               for (String line in EBAppController.templateSource.split("\n")) {
//                 nLine += 1;
//                 newSource += "$line\n";

//                 if (line.contains("name=ProjectName")) {
//                   newSource += "$droppedText\n";
//                   debugPrint("Dropped line added after line $nLine = $droppedText");
//                 }
//               }
//               EBAppController.templateSource = newSource;
//               await EBCompile.compile(EBAppController.templateSource);
//               appController.reloadApp();
//             }
//           }, onError: (error) {
//             print('Error reading value $error');
//           });
//         }

//         if (reader.canProvide(Formats.png)) {
//           reader.getFile(Formats.png, (file) {
//             debugPrint("png dropped");
//             // Binary files may be too large to be loaded in memory and thus
//             // are exposed as stream.
//             final stream = file.getStream();

//             // Alternatively, if you know that that the value is small enough,
//             // you can read the entire value into memory:
//             // (note that readAll is mutually exclusive with getStream(), you
//             // can only use one of them)
//             // final data = file.readAll();
//           }, onError: (error) {
//             print('Error reading value $error');
//           });
//         }
//       },
//       child: EBAppMenu2(),
//     );
//   }
// }




// Future<void> countPhotos(String acct) async {
//   final fsCollection = FirebaseFirestore.instance.collection("appData").doc(acct).collection("photos");
//   final query = await fsCollection.count().get();
//   debugPrint("========= $acct ${query.count!}");
//   return;
// }

// Future<void> main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   await EBDatabase.authenticateFirestore();
//   await countPhotos("advansys");
//   await countPhotos("apex");
//   await countPhotos("aquacoast");
//   await countPhotos("aquacoast2");

//   await countPhotos("atc");
//   await countPhotos("bha");
//   await countPhotos("cloud9_ir");
//   await countPhotos("cloud9_qa");
//   await countPhotos("cloud9_rca");
//   await countPhotos("eleblancMRGNB");
//   await countPhotos("eleblancPrivate");
//   await countPhotos("erc");
//   await countPhotos("evolution");
//   await countPhotos("ild");
//   await countPhotos("ild-nz");
//   await countPhotos("jocelyn");
//   await countPhotos("mortisegroup");
//   await countPhotos("mte");
//   await countPhotos("pacintCondition");
//   await countPhotos("pacintEvolution");
//   await countPhotos("pacintInspection");
//   await countPhotos("roof1MRGNB");
//   await countPhotos("roof1Private");
//   await countPhotos("roofassetFabral");
//   await countPhotos("roofassetInfrared");
//   await countPhotos("roofassetNewCons");
//   await countPhotos("roofassetPublixEval");
//   await countPhotos("roofassetQA");
//   await countPhotos("roofassetVisual");

// ============================================================ end main.dart extract



  