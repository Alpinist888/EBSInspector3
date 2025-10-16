// @formatter:off
import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'EBClasses/Compiler/EBDictionary.dart';
import 'EBClasses/Database/EBAuth.dart';
import 'EBClasses/Database/EBDatabase.dart';
import 'EBClasses/Images/EBPhotoPicker.dart';
import 'EBClasses/Images/EBStorage.dart';
import 'EBClasses/Other/EBAppController.dart';
import 'EBClasses/Other/EBAppMenuController.dart';
import 'EBClasses/UI/EBAppMenu.dart';
import 'EBClasses/UI/EBAppMenu2.dart';
import 'EBClasses/form_control_widgets/label.dart';
import 'firebase_options.dart';
import 'launchOffline.dart';
import 'launchOnline.dart';

const String notionApiKey = "your_notion_api_key";
const String pageId = "your_page_id"; // Replace with your Notion page ID
const String notionVersion = "2022-06-28"; // Specify the Notion API version

Future<void> getDocumentCount(String collectionName) async {
  final query = FirebaseFirestore.instance.collection(collectionName);
  final aggregateQuery = await query.count().get();
  debugPrint("# documents = ${aggregateQuery.count}");
}

// Notion API test
Future<void> countLinesInCodeBlock() async {
  debugPrint("====== countLinesInCodeBlock start");
  final url = "https://api.notion.com/v1/blocks/1679b5f878a780bbaa87ec9ef18ee735/children";

  final headers = {
    "Authorization": "Bearer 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",
    "Notion-Version": "2022-06-28",
    "Content-Type": "application/json",
  };

  final response = await http.get(Uri.parse(url), headers: headers);
  debugPrint("====== Responded with ${response.statusCode}");
  if (response.statusCode == 200) {
    final data = json.decode(response.body);
    int totalLines = 0;

    int n = 0;
    for (var block in data['results']) {
      n += 1;
      debugPrint("=== Pass $n  ${block['type']} $totalLines  ${block['type']}");
      if (block['type'] == 'code') {
        //debugPrint("==== Code block0 = ${block['code']}");
        //debugPrint("==== Code block1 = ${block['code']["rich_text"]}");
        //debugPrint("==== Code block2 = ${block['code']["rich_text"][0]}");
        //debugPrint("==== Code block3 = \n${block['code']["rich_text"][0]["text"]["content"]}");

        final codeContent = block['code']['rich_text'][0]['text']['content'] as String;
        debugPrint("codeContent= $codeContent");
        totalLines += codeContent.split('\n').length;
      }
    }

    print("The code block contains $totalLines lines.");
  } else {
    print("Error: ${response.statusCode}");
    print("Message: ${response.body}");
  }
}

Future<String> addNetworkInfoToSentry() async {
  final connectivityResult = await Connectivity().checkConnectivity();
  String connectionType = 'unknown';

  // Check the result list for different connection types
  if (connectivityResult.contains(ConnectivityResult.wifi)) {
    connectionType = 'wifi';
  } else if (connectivityResult.contains(ConnectivityResult.mobile) || connectivityResult.contains(ConnectivityResult.ethernet)) {
    // Grouping mobile and ethernet under cellular for simplicity, adjust as needed
    connectionType = 'cellular';
  } else if (connectivityResult.contains(ConnectivityResult.vpn)) {
    // Note: connectivity_plus doesn't guarantee detecting the underlying network type through a VPN.
    connectionType = 'vpn';
  } else if (connectivityResult.contains(ConnectivityResult.none)) {
    connectionType = 'none';
  }

  return connectionType;
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main(List<String> args) async {
  // dartPadPlus();
  await runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    await SentryFlutter.init(
      (options) {
        options.dsn = 'https://d678d97c0206692a43870825805ef241@o4507556040736768.ingest.us.sentry.io/4507556537630720';
        // Enable screenshot attachment
        options.attachScreenshot = true;
        // Enable native crash handling
        options.enableNativeCrashHandling = true;

        // Session Replay
        options.experimental.replay.sessionSampleRate = 1.0;
        options.experimental.replay.onErrorSampleRate = 1.0;

        options.beforeSend = (event, hint) async {
          return event;
        };
      },
    );

    //TODO: Check if here is the right place to do it or not
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    //debugPrint("========= Getting count");
    //await getDocumentCount("templates");
    //await getDocumentCount("templatesBackup");
    //debugPrint("Returned");

    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);

    // final EBDatabaseTests tests = EBDatabaseTests();
    // await tests.singleCollectionTests();

    // Backup templates
    await EBDatabase.authenticateFirestore();
    //await EBDatabaseProcedures.backupTemplates("20250915");

    WidgetsFlutterBinding.ensureInitialized();
    //await EBDatabase.authenticateFirestore(); // Not required - Done in launchOnline.dart
 
    EBDatabase.pref = await SharedPreferences.getInstance();
    EBAuth.buildDate = "October 14, 2025";
    // 136 was also uploaded to cloud9.ebs-inspector.com only.
    EBAuth.buildNumber = 136; // Build and testFlight distribution on Oct 14
    EBDatabase.defineVars["#BuildDate#"] = EBAuth.buildDate;
    EBDatabase.defineVars["#BuildYear#"] = "2025";
    EBDatabase.defineVars["#BuildNumber#"] = EBAuth.buildNumber.toString();
    //await EBMapMarker.init();
    final dictionaryContents = await rootBundle.loadString("assets/dictionary.txt");
    await EBDictionary.compile(dictionaryContents);
    if (!kIsWeb) {
      final pref = EBDatabase.pref;
      EBDatabase.online = pref!.getString("online") == "Yes";
    }
    final EBStorage s = EBStorage();
    if (!kIsWeb) {
      EBDatabase.deviceDocuments = await EBStorage.deviceDirectory();
      debugPrint("--- DeviceDirectory:\n${EBDatabase.deviceDocuments}");
      var devDir = EBDatabase.deviceDocuments.replaceAll("/Users/jimmaybee/Library/Developer/CoreSimulator/", "");
      devDir = devDir.replaceAll("Application/", "\nApplication/").replaceAll("/Documents", "");
      EBDatabase.defineVars["#DeviceDocuments#"] = devDir;
    }

    if (EBDatabase.online) {
      await launchOnline();
    } else if (!kIsWeb) {
      // Running on device - launch online if there is no offline config file

      final offlineApps = await s.getFileListFromConfig();
      if (offlineApps.isEmpty) {
        await launchOnline();
      } else {
        await launchOffline();
      }
    }

    //runApp(MyApp2());  // EBPhotoPicker test

    runApp(
      SentryWidget(child: MyApp()),
    );
  }, (exception, stackTrace) async {
    await Sentry.captureException(exception, stackTrace: stackTrace);
  });
}

class MyApp2 extends StatelessWidget {
  const MyApp2({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: "EBS-Inspector 3.0 Photo Picker Test",
      theme: ThemeData(
        primarySwatch: Colors.blue,
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.blue,
          foregroundColor: Colors.white, // Sets the text color in the AppBar
        ),
      ),
      //home: EBPhotoPicker(),
      home: PhotoPickerDemo(),

      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
    );
  }
}
// For widget unit tests.
// class MyApp extends StatelessWidget {
//   const MyApp({super.key});

//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       title: "EBS-Inspector 3.0 DartPad++",
//       theme: ThemeData(
//         primarySwatch: Colors.blue,
//       ),
//       home: Stack(children: [
//         // CalendarButton(x: 1.0, y: 1.0 + .05, directive: {"name": "Test"})
//         Label(x: 1.0, y: 2.0, text: "Test Label 1", style: {"bold": true, "fontcolor": "Blue", "align": "Right", "url": "", "fontsize": 18.0}),
//         Label(x: 1.0, y: 3.0, text: "Test Label 2", style: {"bold": true, "fontcolor": "Green", "align": "Right", "url": "", "fontsize": 24.0}),
//         Label(x: 1.0, y: 4.0, text: "Test Label 3", style: {"bold": true, "fontcolor": "Red", "align": "Right", "url": "", "fontsize": 12.0}),
//         CalendarButton(x: 1.0, y: 3.0, directive:{"Test": "DateField"}),
//       ]),
//       localizationsDelegates: const [
//         GlobalMaterialLocalizations.delegate,
//         GlobalWidgetsLocalizations.delegate,
//       ],
//     );
//   }
// }

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    EBAppController.context = context;
    var topMenu = false;
    if (kIsWeb) topMenu = true;
    if (defaultTargetPlatform == TargetPlatform.macOS) topMenu = true;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => EBAppMenuController()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: "EBS-Inspector 3.0",
        theme: ThemeData(
          primarySwatch: Colors.blue,
        ),
        home: topMenu ? EBAppMenu2() : EBAppMenu(),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        navigatorObservers: [SentryNavigatorObserver()],
      ),
    );
  }
}

class MyDartPadApp extends StatelessWidget {
  const MyDartPadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "EBS-Inspector 3.0 DartPad++",
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: Stack(children: [
        // CalendarButton(x: 1.0, y: 1.0 + .05, directive: {"name": "Test"})
        Label(x: 1.0, y: 2.0, text: "Test Label 1", style: {"bold": true, "fontcolor": "Blue", "align": "Right", "url": "", "fontsize": 18.0}),
        Label(x: 1.0, y: 3.0, text: "Test Label 2", style: {"bold": true, "fontcolor": "Green", "align": "Right", "url": "", "fontsize": 24.0}),
        Label(x: 1.0, y: 4.0, text: "Test Label 3", style: {"bold": true, "fontcolor": "Red", "align": "Right", "url": "", "fontsize": 12.0}),
      ]),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
    );
  }
}

class FailToLaunch extends StatelessWidget {
  const FailToLaunch({super.key, this.msg});
  final String? msg;
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: "EBS3",
        theme: ThemeData(
          primarySwatch: Colors.blue,
        ),
        home: Scaffold(body: Center(child: Text("Unable to launch EBS-Inspector 3.0.\n$msg"))));
  }
}
