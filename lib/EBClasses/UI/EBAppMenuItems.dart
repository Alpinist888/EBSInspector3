import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../extensions.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Other/EBAppController.dart';
import '../Other/EBAppMenuController.dart';
import '../Other/EBReport.dart';
import '../Other/EBUtil.dart';
import 'EBForm.dart';
import 'EBSplitView.dart';

class EbAppMenuItems extends StatefulWidget {
  const EbAppMenuItems({super.key});

  @override
  State<EbAppMenuItems> createState() => _EbAppMenuItemsState();
}

class _EbAppMenuItemsState extends State<EbAppMenuItems> {
  late Function(int)? onTap;

  // The text and templateName for each menu item, obtained from the templates AppMenu section.
  late List<Map<String, dynamic>> menuItems;
  late List<BottomNavigationBarItem> menuBarItems;

  @override
  void initState() {
    super.initState();
  }

  Widget _getWidget(String templateName) {
    Widget child;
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
        child = EBForm(x: 0.0, y: 0.0, height: 10.0, width: 15.0, title: "", templateName: templateName, navBar: false, scroll: true, withoutSplitView: false);
        break;

      case "SplitView":
        child = EBSplitView(collection: collection, templateName: templateName);
        //children.add(EBSplitView2());
        break;

      case "Report":
        child = Scaffold(
          body: EBReport(templateName: templateName, directives: []),
        );
        break;

      default:
        child = ErrorWidget('Unknown template "$templateType');
    }

    return child;
  }

  void getMenuItems() {
    menuItems = [];
    final itemDisable = <bool>[];

    final appMenuTemplate = EBAppController.compiledTemplate["AppMenu"]!;

    for (EBDirective directive in appMenuTemplate) {
      if (directive["action"] != "bannerlogo") {
        if (EBAuth.authorizedMenuItems.isNotEmpty) {
          if (EBAuth.authorizedMenuItems[0] != "All") {
            if (!EBAuth.authorizedMenuItems.contains(directive["text"])) continue;
          }
        }

        if (directive.containsKey("pconly")) {
          if (directive["pconly"]) continue;
        }

        menuItems.add({"text": directive["text"], "templateName": directive["template"]});
        //if (directive["required"].isNotEmpty) {
        //  print("64");
        //  print(EBDatabase.collections.keys);
        //  print(directive);
        //  itemDisable.add((EBDatabase.collections[directive["required"]].selectedRowKey.isEmpty));
        //} else {
        itemDisable.add(false);
        //}
      }
    }
  }

  void getMenuBarItems() {
    menuBarItems = <BottomNavigationBarItem>[];

    // There is no menu on the authenticate and register forms
    for (var menuItem in menuItems as Iterable) {
      menuBarItems.add(
        BottomNavigationBarItem(
          label: menuItem["text"],
          icon: Icon(CupertinoIcons.book_solid),
          backgroundColor: Colors.yellow, //Colors.amberAccent,
        ),
      );
    }
  }

  Widget _buildTabView(int index) {
    final Map<int, Widget> cachedTabViews = {};

    if (!cachedTabViews.containsKey(index)) {
      cachedTabViews[index] = _getWidget(menuItems[index]["templateName"]);
    }
    return cachedTabViews[index]!;
  }

  @override
  Widget build(BuildContext context) {
    getMenuItems();
    getMenuBarItems();
    final menuProvider = context.watch<EBAppMenuController>();

    if (!EBAppController.inModal) {
      onTap = (index) async {
        EBUtil.addBreadcrumb('EBAppMenu: ${menuItems[index]["text"]}');
        Provider.of<EBAppMenuController>(context, listen: false).setIndex(index);
      };
    }

    return Scaffold(
      body: IndexedStack(
        index: menuProvider.index,
        children: List.generate(
          menuItems.length,
          (index) => index == menuProvider.index ? _buildTabView(index) : const SizedBox(),
        ),
      ),
      bottomNavigationBar: CupertinoTabBar(
        activeColor: CupertinoColors.activeBlue,
        inactiveColor: CupertinoColors.systemGrey3,
        iconSize: 32.0,
        items: menuBarItems,
        currentIndex: menuProvider.index,
        onTap: onTap,
      ),
      backgroundColor: CupertinoColors.activeBlue,
    );
  }
}
