// @formatter:off

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../extensions.dart';
import '../../main.dart';
import '../Compiler/EBCompile.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Database/EBDatabase.dart';
import '../Other/EBAppController.dart';
import '../Other/EBReport.dart';
import '../Other/EBUtil.dart';
import 'EBForm.dart';
import 'EBSplitView.dart';

class EBAppMenu2 extends StatefulWidget {
  const EBAppMenu2({super.key});
  static List<String> authorizedMenuItems = [];
  static int selectedItem = 0; // Was previously set in main (to 0)
  static int lastDblClick = 0;
  static void requestEditorSection(String tabName) {
    // Not implemented - Processes editor request to change the menu selection to match the editor section.
    tabName = tabName.trim();
    // if (EBAppController.developerMode) {
    //   if (tabName != "Report") {
    //     tabName = tabName.substring(0, tabName.length - 1);
    //   }
    //   final FirebaseFirestore firestore = FirebaseFirestore.instance;
    //   DocumentReference fsSystem = FirebaseFirestore.instance.collection("system").doc("EditorSectionRequest");
    //   fsSystem.update({"sectionName": tabName});
    // }
  }

  @override
  _EBAppMenu2State createState() => _EBAppMenu2State();
}

class _EBAppMenu2State extends State<EBAppMenu2> {
  List<Map<String, dynamic>> menuItems = []; // The text and templateName for each menu item, obtained from the templates AppMenu section.
  List<bool>? itemDisable; // Disables due to no parent selected row.
  final double _topBarHeight = 80.0;
  final PageController _pageController = PageController(initialPage: EBAppMenu2.selectedItem); //initialPage: 2

  @override
  void initState() {
    appController.addListener(reload);
    // if (EBAppMenu2.selectedItem!=null) {
    //   _pageController.jumpToPage(EBAppMenu2.selectedItem);
    // }
    super.initState();
    addSentryScope();
  }

  Future<void> addSentryScope() async {
    final connectionType = await addNetworkInfoToSentry();

    Sentry.configureScope((scope) {
      scope.setTag('connection_type', connectionType);
      scope.setUser(
        SentryUser(
          id: EBAuth.userCredentials["AccountID"],
          username: EBAuth.userCredentials["UserName"],
          data: {
            'fullName': EBAuth.userCredentials['FullName'],
            'userGroup': EBAuth.userCredentials['UserGroup'],
            'templateName': EBAuth.templateName,
            'accountName': EBAuth.accountName,
          },
        ),
      );
    });
  }

  @override
  void dispose() {
    appController.removeListener(reload);
    super.dispose();
  }

  void reload() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // The Cloud9 title is set to the user group for demo.
    if (EBDatabase.defineVars["#AccountName#"] == "Cloud9" && kIsWeb) {
      if (EBDatabase.defineVars.containsKey("#UserGroup#")) {
        var group = EBDatabase.defineVars["#UserGroup#"];
        if (group == "Shared") group = "Consultant";
        //setPageTitle("EBS3.0 - $group", context);
      }
    }

    ///print("${DateTime.now()} EBAppMenu2 build");
    menuItems = [];
    final itemDisable = <bool>[];
    if (!EBAppController.compiledTemplate.containsKey("AppMenu")) {
      print("*** EBAppMenu2 error - There is no 'AppMenu' section in compiled template '${EBAuth.templateName}'");
    }
    final appMenuTemplate = EBAppController.compiledTemplate["AppMenu"]!;
    String? logoFileName = "bannerLogo.png"; // EBS-Inspector logo

    for (EBDirective directive in appMenuTemplate) {
      if (directive["action"] == "bannerlogo") {
        logoFileName = directive["name"];
      } else {
        // if (directive["usergroups"].isNotEmpty) {
        //   if (!directive["usergroups"].toLowerCase().contains(EBAuth.userGroup.toLowerCase())) {
        //     continue;
        //   }
        // }
        if (EBAuth.authorizedMenuItems.isNotEmpty) {
          if (EBAuth.authorizedMenuItems[0] != "All") {
            if (!EBAuth.authorizedMenuItems.contains(directive["text"])) continue;
          }
        }
        menuItems.add({"text": directive["text"], "templateName": directive["template"]});
        if (EBAppController.lastMenuItem != null) {
          if (directive["text"] == EBAppController.lastMenuItem) {
            //widget.selectedItem = menuItems.length - 1;
          }
        }
        if (directive["required"].isNotEmpty && directive["required"] != null && EBDatabase.collections[directive["required"]] != null) {
          itemDisable.add(EBDatabase.collections[directive["required"]]!.selectedRowKey!.isEmpty);
        } else {
          itemDisable.add(false);
        }
      }
    }

    final menuBarWidgets = <Widget>[];

    // Add menu bar logo
    Widget imageWidget = Padding(padding: const EdgeInsets.all(1.0), child: Image.asset("assets/images/$logoFileName"));
    if (EBAuth.templateName!.startsWith("tutorial"))
      imageWidget = Text("    ${EBAuth.templateName!.proper()}", style: TextStyle(fontSize: 28.0, color: Colors.white, decoration: TextDecoration.none));

    if (EBAuth.templateName == "roofstar") {
      final Widget bannerText = Text("     Guarantee Management System",
          style: TextStyle(fontSize: 24.0, color: Color.fromARGB(230, 230, 230, 230), decoration: TextDecoration.none));
      imageWidget = Row(children: [imageWidget, bannerText]);
    }

    String activeSyncs = EBDatabase.evaluate("settings.Offline.ActiveSyncs")!;
    if (activeSyncs.startsWith("settings")) activeSyncs = "";
    if (activeSyncs.isNotEmpty) {
      final Widget syncText1 = Text("  ", style: TextStyle(fontSize: 10.0, color: Color.fromARGB(255, 200, 200, 200), decoration: TextDecoration.none));
      final Widget syncText2 =
          Text("  Sync in process", style: TextStyle(fontSize: 18.0, color: Color.fromARGB(255, 200, 200, 200), decoration: TextDecoration.none));

      final Widget syncText3 =
          Text("          $activeSyncs", style: TextStyle(fontSize: 12.0, color: Color.fromARGB(255, 200, 200, 200), decoration: TextDecoration.none));

      final Widget col = Column(children: [syncText1, syncText2, syncText3]);
      imageWidget = Row(children: [imageWidget, col]);
    }

    imageWidget = GestureDetector(
        onDoubleTap: () async {
          // Setting developer mode requires 2 double clicks within 2 seconds.
          final currentTime = DateTime.now().millisecondsSinceEpoch;
          if (currentTime > EBAppMenu2.lastDblClick + 2000) {
            EBAppMenu2.lastDblClick = currentTime;
            return;
          }

          EBAppController.developerMode = !EBAppController.developerMode;
          final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(EBAuth.templateName);
          final templateDoc = await fsTemplate.get();
          final String templateSource = templateDoc.data()![EBAuth.templateSourceField];

          await EBCompile.compile(templateSource);
          appController.reloadApp();
          print("Developer mode = ${EBAppController.developerMode}");
        },
        child: imageWidget);
    menuBarWidgets.add(imageWidget);
    menuBarWidgets.add(Spacer());

    //menuBarWidgets.add(Material(child:ComboBox(2.0, 0.2, ["a","b","c"], "a", (String text) {print(text);})));
    //menuBarWidgets.add(ComboBox(2.0, 0.2, ["a","b","c"], "a", (String text) {print(text);}));
    //menuBarWidgets.add(Spacer());

    if (EBAppController.developerMode) {
      menuBarWidgets.add(TextButton(child: Text("Activated"), onPressed: () {}));
    }
    // menuBarWidgets.add(Text("Sync in process by Hector Ramos"));

    menuBarWidgets.add(Spacer());
    menuBarWidgets.add(Spacer());
    menuBarWidgets.add(Spacer());

    var index = 0;
    if (EBAuth.templateName != "authenticate" && EBAuth.templateName != "register" && EBAuth.templateName != "offlineLaunch") {
      for (EBDirective menuItem in menuItems) {
        final index0 = index;
        Function? onPressed;
        if (!EBAppController.inModal && !itemDisable[index0] && EBAuth.templateName!.isNotEmpty) {
          onPressed = () async {
            final pref = await SharedPreferences.getInstance();
            EBAppController.lastMenuItem = menuItem["text"];

            EBUtil.addBreadcrumb('EBAppMenu2: ${menuItem["text"]}');

            final key = "${EBAuth.templateName}_AppMenu_SelectedItem";
            await pref.setString(key, index0.toString());
            EBAppMenu2.selectedItem = index0;
            _pageController.jumpToPage(index0);
            //appController.reloadApp();
            setState(() {});
            // Send sync request to editor
            if (EBAppController.developerMode) {
              final DocumentReference fsRequest = FirebaseFirestore.instance.collection("requests").doc("EditorSelectMenuItem");
              await fsRequest.update({"menuItem": menuItem["text"]});
            }
          };
        }
        var textColor = Colors.white;
        final Color fg = (index0 == EBAppMenu2.selectedItem ? Colors.white : textColor);
        final Color bg = (index0 == EBAppMenu2.selectedItem ? Colors.blue : Colors.black38);

        if (itemDisable[index0] || EBAppController.inModal) textColor = Color.fromARGB(255, 240, 240, 240);

        menuBarWidgets.add(Container(
            margin: EdgeInsets.only(left: 10, top: 10),
            child: TextButton(
              onPressed: onPressed as void Function()?,
              style: TextButton.styleFrom(
                foregroundColor: fg,
                backgroundColor: bg,
                disabledForegroundColor: Color.fromARGB(255, 150, 150, 150), //textColor,
                surfaceTintColor: Colors.yellow,
              ),
              child: Text("  ${menuItem["text"]}  "),
            )));
        index += 1;
      }
    }

    menuBarWidgets.add(Spacer());
    //menuBarWidgets.add(Material(child:dropDown(1, .3, 3, .3, "a,b,c")));
    //ctls.add(dropDown(x2, y2, directive["width"], directive["height"], directive["options"]));

    final Widget standard = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top menu bar
        Container(
          height: _topBarHeight, color: Colors.black,
          //child: Padding(padding: const EdgeInsets.symmetric(horizontal: 0), child: Row(children: menuBarWidgets),),  //16
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Row(children: menuBarWidgets),
          ), //16
        ),

        SizedBox(
          height: MediaQuery.of(context).size.height - _topBarHeight - 20,
          child: PageView.builder(
            controller: _pageController,
            physics: NeverScrollableScrollPhysics(),
            itemCount: 10,
            itemBuilder: (context, index) {
              return _getWidget(menuItems[index]["templateName"]);
            },
          ),
        ),
      ],
    );

    final Widget debug = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top menu bar
        Container(
          height: _topBarHeight, color: Colors.black,
          //child: Padding(padding: const EdgeInsets.symmetric(horizontal: 0), child: Row(children: menuBarWidgets),),  //16
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Row(children: menuBarWidgets),
          ), //16
        ),

        SizedBox(
          height: MediaQuery.of(context).size.height - _topBarHeight - 500,
          width: 1200,
          child: PageView.builder(
            controller: _pageController,
            physics: NeverScrollableScrollPhysics(),
            itemCount: 6,
            itemBuilder: (context, index) {
              return _getWidget(menuItems[index]["templateName"]);
            },
          ),
        ),

        Material(
          type: MaterialType.transparency,
          child: Text(EBAppController.debugMessage, style: TextStyle(fontSize: 14.0, color: Colors.black)),
        ),

        Material(
          type: MaterialType.transparency,
          child: Text(EBAppController.watchMessage, style: TextStyle(fontSize: 14.0, color: Colors.black)),
        )
      ],
    );

    //if (EBAppController.debugMode) {
    //  return debug;

    //} else {
    return standard;

    //}
  }

  Widget _getWidget(String templateName) {
    final children = <Widget>[];
    String? collection;
    var templateType = "";
    final templateName2 = templateName.removeFrom("_");
    if (templateName2.endsWith("Form")) {
      templateType = "Form";
    }
    if (templateName2.endsWith("SplitView")) {
      templateType = "SplitView";
      collection = "${templateName2.substring(0, templateName2.length - 9)}s";
    }
    if (templateName2.endsWith("Report")) {
      templateType = "Report";
      collection = "${templateName2.substring(0, templateName2.length - 6)}s";
    }

    switch (templateType) {
      case "Form":
        children
            .add(EBForm(x: 0.0, y: 0.0, height: 10.0, width: 15.0, title: "", templateName: templateName, navBar: false, scroll: true, withoutSplitView: true));
        break;

      case "SplitView":
        children.add(EBSplitView(collection: collection, templateName: templateName));
        break;

      case "Report":
        children.add(EBReport(templateName: templateName, directives: []));
        break;
    }

    return Scaffold(body: Padding(padding: EdgeInsets.only(left: 0.0, top: 0.0), child: Stack(fit: StackFit.expand, children: children)));
  }
}
