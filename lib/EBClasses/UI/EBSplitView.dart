// @formatter:off

// Template editor
//   - New class
//   - Load options
//   - Create memo control
//   - onTap logic
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Database/EBDatabase.dart';
import '../Other/EBAppController.dart';
import '../Other/EBUtil.dart';
import 'EBForm.dart';
import 'EBList.dart';

class EBSplitView extends StatefulWidget {
  const EBSplitView({super.key, this.collection, this.templateName});
  final String? collection;
  final String? templateName;
  @override
  _EBSplitViewState createState() => _EBSplitViewState();
}

class _EBSplitViewState extends State<EBSplitView> {
  @override
  void initState() {
    super.initState();
  }

  void _changeRow() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    EBList? list;
    EBForm? form;
    double? formWidth = 8.0;
    String? listTemplateName;
    bool? scroll;

    // Create EBList and EBForm widgets from directives
    // ================================================
    final svTemplate = EBDirectives.from(EBAppController.compiledTemplate[widget.templateName]!);

    for (EBDirective directive in svTemplate) {
      switch (directive["action"].toLowerCase()) {
        case "drawlist":
          listTemplateName = directive["template"];
          final directives = EBAppController.compiledTemplate[listTemplateName]!;
          list = EBList(x: 0.0, y: 0.0, height: 10.0, collection: EBDatabase.collections[widget.collection], directives: directives);
          list.title = EBDatabase.evaluate(directive["title"]);
          list.sortField = directive["sortfield"];
          list.allowEdit = directive["allowedit"];
          list.allowAdd = directive["allowadd"];

          if (!directive.containsKey("allowdelete")) directive["allowdelete"] = false;
          list.allowDelete = directive["allowdelete"];
          if (!directive.containsKey("allowdeleteifempty")) directive["allowdeleteifempty"] = "";
          list.allowDeleteIfEmpty = directive["allowdeleteifempty"];

          list.addWithImages = directive["addwithimages"];
          list.allowRowMove = directive["allowrowmove"];
          list.viewOnly = directive["viewonly"];
          list.selectedRowColor = EBUtil.cvtColor(directive["selectedrowcolor"], 1.0);

          // Grids are displayed for browser only, when defined, and enabled for the User Group
          list.useGrid = kIsWeb && list.gridDirectives.isNotEmpty && EBAuth.useGrids;
          //list.useGrid = list.gridDirectives.isNotEmpty && EBAuth.useGrids;

          list.setListWidth();
          //list.selectedRowColor = directive["selectedrowcolor"];
          break;

        case "drawform":
          scroll = directive["scroll"];
          formWidth = directive["width"];
          bool? viewOnly = directive["viewonly"]; // The viewOnly attribute is always defined
          if (directive.containsKey("allowedit")) viewOnly = !directive["allowedit"]; // If allowEdit is defined, it overrides viewOnly
          form = EBForm(
              x: 0.0,
              y: 0.0,
              height: 10.0,
              width: formWidth,
              title: EBDatabase.evaluate(directive["title"]),
              templateName: directive["template"],
              navBar: true,
              scroll: scroll,
              viewOnly: viewOnly,
              directives: [],
              withoutSplitView: false);

          break;

        default:
          print("Invalid splitForm directive = ${directive["action"]}");
          break;
      }
    }

    final mq = MediaQuery.of(context);
    final deviceWidth = mq.size.width / 72.0;
    EBAppController.deviceWidth = deviceWidth;
    // MediaQuery.of(context).orientation == Orientation.landscape

    // Resize grid columns  (columns with a resize attribute)
    // ===================
    if (list!.useGrid) {
      final availableWidthForList = deviceWidth - formWidth!;
      final requiredAdjust = availableWidthForList - list.widthWithMargins; // -ve for decrease
      var totalAvailableForAdjust = 0.0;
      for (var dir in list.gridDirectives) {
        if (dir["resize"]) totalAvailableForAdjust += dir["width"];
      }

      if (totalAvailableForAdjust > 0) {
        // If the resize columns will be less than .5" each, then switch to Cell format
        if (requiredAdjust < 0 && totalAvailableForAdjust < 1) {
          //list.useGrid = false;
        } else {
          final adjustRatio = requiredAdjust / totalAvailableForAdjust;
          for (var dir in list.gridDirectives) {
            if (dir["resize"]) dir["width"] *= 1.0 + adjustRatio;
          }
        }
      }
      list.setListWidth();
    }

    // Expand the form to the available width for Cell format in the browser
    if (kIsWeb && !list.useGrid) {
      final availableWidthForForm = deviceWidth - list.widthWithMargins;
      if (availableWidthForForm > formWidth!) {
        formWidth = deviceWidth - list.widthWithMargins;
      }
    }

    // Set display type
    // ================
    String splitViewType;
    EBAppController.panView = false;
    if (kIsWeb) {
      // if (deviceWidth >= list.widthWithMargins + formWidth) {
      splitViewType = "SplitView";
      // } else {
      //   splitViewType = "Drawer";
      // }
    } else {
      // Tablet or Phone
      if (deviceWidth >= list.widthWithMargins + formWidth!) {
        splitViewType = "SplitView";
      } else if (deviceWidth < 8.0) {
        // A width less than 8" is assumed to be a phone.  Use PanView
        list.cellWidth = deviceWidth - list.listMargins * 2;
        list.setListWidth();
        splitViewType = "PanView";
        EBAppController.panView = true; // Controls the EBList disclosure button display
      } else {
        // Width over 8" is assumed to be a tablet in portrait - use Drawer icon
        splitViewType = "Drawer";
      }
    }

    // ----- SplitViews are rendered in 3 ways, depending on screen width and device:
    switch (splitViewType) {
      case "SplitView":
        EBAppController.formWidth = formWidth;
        return Scaffold(
            body: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: list.widthWithMargins * 72.0,
              child: list,
            ),
            VerticalDivider(width: 4, thickness: 4),
            Flexible(
              child: form!,
            ),
          ],
        ));
        break;

      case "Drawer":
        EBAppController.formWidth = deviceWidth;
        return Scaffold(
          appBar: AppBar(),
          body: form,
          drawer: Drawer(
            child: Builder(
              builder: (context) {
                return list!;
              },
            ),
          ),
        );
        break;

      case "PanView":
        if (!EBAppController.panViewNotifiers.containsKey(widget.collection)) {
          EBAppController.panViewNotifiers[widget.collection!] = PanViewNotifier();
        }
        EBAppController.isPhone = true;
        EBAppController.phoneListWidth = deviceWidth;
        EBAppController.formWidth = deviceWidth;
        return PanView(left: list, right: form, panViewNotifier: EBAppController.panViewNotifiers[widget.collection]);

      default:
        throw Exception('Unknown split view type: $splitViewType');
    }
  }
}

class PanView extends StatefulWidget {
  const PanView({super.key, this.left, this.right, this.panViewNotifier});
  final EBList? left;
  final Widget? right;
  final PanViewNotifier? panViewNotifier;

  @override
  _PanViewState createState() => _PanViewState();
}

class _PanViewState extends State<PanView> {
  bool detailDisplayed = false;

  @override
  void initState() {
    EBAppController.panView = true;
    widget.panViewNotifier!.addListener(_onChange);
    super.initState();
  }

  @override
  void dispose() {
    widget.panViewNotifier!.removeListener(_onChange);
    super.dispose();
  }

  Future<bool> _onWillPop() async {
    return EBForm.formState == "Display";
  }

  void _onChange() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) {
        return Scaffold(
          appBar: AppBar(),
          // ignore: deprecated_member_use
          body: WillPopScope(onWillPop: _onWillPop, child: widget.right!),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget.left,
    );
  }
}
