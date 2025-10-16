// @formatter:off

import 'dart:io' show Platform;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../extensions.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../Database/EBCollection.dart';
import '../Database/EBDatabase.dart';
import '../Database/EBQuery.dart';
import '../Other/EBAppController.dart';
import 'EBListBuilder.dart';
import 'EBListReorder.dart';

class EBList extends StatefulWidget {
  EBList({super.key, this.x, this.y, this.height, this.collection, required this.directives}) {
    title = title;
    builder = EBListBuilder(this);
    reorder = EBListReorder(this);
    //  Load directives into cellDirectives, gridDirectives and groupRowDirectives.
    //  Set isGrid
    for (final dir in directives) {
      switch (dir["action"].toLowerCase()) {
        case "disablelist":
          final String leftExpr = EBDatabase.evaluate(dir["condition"].split("=")[0].trim())!;
          final String rightExpr = EBDatabase.evaluate(dir["condition"].split("=")[1].trim())!;
          if (leftExpr.toLowerCase() == rightExpr.toLowerCase()) {
            allowEdit = false;
            allowAdd = false;
          }
          debugPrint("==== disableList $leftExpr  $rightExpr");
          break;

        case "defaultfilter":
          defaultFilter = "";
          var applyFilter = true;
          if (dir["condition"].isNotEmpty) {
            applyFilter = false;
            var operator = "=";
            if (dir["condition"].contains("!=")) operator = "!=";
            String testExpr = dir["condition"].split(operator)[0].trim();
            testExpr = testExpr.replaceAll("#ShortName#", EBDatabase.defineVars["#ShortName#"]!);
            testExpr = EBDatabase.evaluate(testExpr)!;
            final String? testValue = dir["condition"].split(operator)[1].trim();
            if (operator == "!=") {
              if (testExpr != testValue) {
                applyFilter = true;
                //defaultFilter = dir["filter"];
              }
            } else if (dir["condition"].contains("=")) {
              if (testExpr == testValue) {
                applyFilter = true;
                //defaultFilter = dir["filter"];
              }
            }
            //defaultFilter = defaultFilter.replaceAll("#ShortName#", EBDatabase.defineVars["#ShortName#"]);
          }

          if (applyFilter) {
            defaultFilter = dir["filter"];
            defaultFilter = defaultFilter!.replaceAll("#user.FullName#", EBDatabase.defineVars["#FullName#"]!);
            defaultFilter = defaultFilter!.replaceAll("#ShortName#", EBDatabase.defineVars["#ShortName#"]!);
          }

          break;

        case "cell":
          cellDirectives = dir["directives"];
          cellWidth = dir["width"];
          cellHeight = dir["rowheight"];
          if (dir.containsKey("selecttrace")) selectTrace = dir["selecttrace"];
          break;

        case "grid":
          gridDirectivesOriginal = [];
          gridDirectives = [];
          fixedFilter = dir["filter"];
          showAllRows = dir["showallrows"];
          showAllRowsWithParentFields = dir["showallrowswithparentfields"];
          notEmpty = dir["notempty"];
          if (dir.containsKey("selecttrace")) selectTrace = dir["selecttrace"];

          for (final gridDir in dir["directives"]) {
            if (gridDir["action"] == "column") {
              if (!gridDir.containsKey("sort")) gridDir["sort"] = false;
              if (!gridDir.containsKey("filter")) gridDir["filter"] = false;
              if (!gridDir.containsKey("editable")) gridDir["editable"] = false;
              if (!gridDir.containsKey("resize")) gridDir["resize"] = false;
              if (!gridDir.containsKey("optional")) gridDir["optional"] = false;
              if (!gridDir.containsKey("wrap")) gridDir["wrap"] = false;
              if (!gridDir.containsKey("wrap")) gridDir["editable"] = false;
              gridDirectivesOriginal.add(gridDir);
              gridDirectives.add(gridDir);
            } else {
              debugPrint("Invalid directive in <Grid> = $gridDir");
            }
          }
          gridRowHeight = dir["rowheight"];
          break;

        case "grouprows":
          groupRowDirectives = dir["directives"];
          groupRowHeight = dir["rowheight"];
          fixedGroups = (dir["type"].toLowerCase() == "fixed");
          parentGroups = (dir["type"].toLowerCase() == "parent");
          break;

        default:
          print("*** Invalid directive in <List> section = $dir ***");
      }
    }
    if (groupRowDirectives!.isNotEmpty && gridDirectives.isNotEmpty) {
      for (final dir in gridDirectives) {
        dir["sort"] = false;
        dir["filter"] = false;
        dir["editable"] = false;
      }
    }
    //this.gridDirectivesOriginal = List.from(this.gridDirectives);
    if (cellDirectives!.isEmpty) useGrid = true;
    if (gridDirectives.isNotEmpty) useGrid = true;
    setListWidth();
  }
  static Color? rowColor = Colors.white;
  static int maxDisplayedRows = 200;
  // Properties - Defaults can be overridden by setting properties.  Not in instantiation arguments.
  String? title = "";
  String? fixedFilter = ""; // Filter that is always applied.  Defined in the Grid directive
  String? defaultFilter = "";
  String? sortField = "";
  bool? viewOnly = false;
  bool? allowEdit = true; // Displays the Edit button in navBar
  bool? allowAdd = true; // Displays the Add button in navBar
  bool? allowDelete = true; // Displays the delete icon in editMode.
  String? allowDeleteIfEmpty = ""; // Message displayed if there are child rows.
  bool? addWithImages = false; // Rows are created by adding images.
  bool? allowRowMove = false; // Row move is enabled in editMode
  bool? showAllRows = false; // All rows for grandParent are listed.
  String? notEmpty = "";
  bool? showAllRowsWithParentFields = false;
  bool useGrid = false; // Controls whether cell or grid format should be used when both are available.
  Color? selectedRowColor = Colors.yellow;
  double listMargins = .1; // Left and right margins
  //int maxDisplayedRows = 500;

  // EBList() arguments
  double? x;
  double? y;
  double? width;
  late double widthWithMargins;
  double? height;
  EBCollection? collection;
  EBDirectives directives = [];

  // From the cell, grid and groupRows directives:
  EBDirectives? cellDirectives = [];
  double? cellHeight = .5;
  double? cellWidth = 3.0;
  EBDirectives gridDirectives = [];
  EBDirectives gridDirectivesOriginal = [];
  double? gridRowHeight = .5;
  EBDirectives? groupRowDirectives = [];
  double? groupRowHeight = .5;
  bool parentGroups = false;
  bool fixedGroups = false;
  bool selectTrace = false;

  // Query with displayed data.
  late EBQuery query;

  // displayedRows[] is a List that matches the list row widgets, and is used for re-order logic
  // Contain Maps that define the rows in the displayed list as Data or Group rows:
  //    data rows:          {rowType: "Data", rowIndex: n}
  //    Fixed group rows:   {rowType: "FixedGroup", groupNumber: n}
  //    Parent group rows:  {rowType: "ParentGroup", parentKey: "key"}
  List<Map<String, String?>> displayedRows = [];

  // rowWidgets
  List<Widget> topRowWidgets = [];
  List<Widget> rowWidgets = [];

  // Other
  Function? onSelect;
  late EBListBuilder builder;
  EBListReorder? reorder;
  BuildContext? context;

  EBList clone(double x, double y) {
    this.x = x;
    this.y = y;
    return this;
  }

  void setListWidth() {
    if (useGrid) {
      var totalWidth = 0.0;
      if (EBAuth.templateName == "taskMgr") {
        // The TaskMsg has multiple column sets, based on the selected RowType
        var rowTypeFilter = "Task";
        if (collection!.userFilters2.length > 1) {
          if (collection!.userFilters2[1].isNotEmpty) rowTypeFilter = collection!.userFilters2[1];
        }

        for (EBDirective dir in gridDirectivesOriginal) {
          if (dir["for"].contains(rowTypeFilter)) totalWidth += dir["width"];
        }
      } else {
        for (EBDirective dir in gridDirectives) {
          totalWidth += dir["width"];
        }
      }
      width = totalWidth;
    } else {
      width = cellWidth;
    }
    widthWithMargins = width! + 2 * listMargins;
  }

  // ----- loadData()
  void loadData() {
    query = EBQuery(collection!.collectionName);
    if (!useGrid) {
      showAllRows = false;
      showAllRowsWithParentFields = false;
    }

    if (showAllRowsWithParentFields!) {
      query.loadAllRowsWithParentFields();
    } else if (parentGroups || showAllRows!) {
      query.loadRowsForGrandParent();
    } else {
      query.loadRowsForParent();
    }

    if (collection!.userSortField!.isEmpty) {
      if (collection!.sequence!.isNotEmpty) {
        collection!.userSortField = collection!.sequence;
      }
    }

    if (collection!.userSortField!.isEmpty || !useGrid) {
      if (sortField!.toLowerCase().trim().endsWith("(desc)")) {
        sortField = sortField!.trim();
        collection!.userSortField = sortField!.substring(0, sortField!.length - 6);
        collection!.userSortAscending = false;
      } else {
        collection!.userSortField = sortField!.trim();
        collection!.userSortAscending = true;
      }
    }

    if (allowRowMove!) {
      // Re-orderable lists must be sorted on @Seq, and all rows must have a value.
      collection!.userSortField = "@Seq";
      if (parentGroups) {
        for (var row in query.rows) {
          if (!row.containsKey("@Seq")) row["@Seq"] = "9999";
        }
      } else if (fixedGroups) {
        for (var row in query.rows) {
          if (!row.containsKey("@Seq")) row["@Seq"] = "9999";
          if (!row.containsKey("@GroupNumber")) row["@GroupNumber"] = "3";
        }
      } else {
        for (var row in query.rows) {
          if (!row.containsKey("@Seq")) row["@Seq"] = "9999";
        }
      }
    }

    if (collection!.userSortField!.isNotEmpty) {
      query.sort(collection!.userSortField!, collection!.userSortAscending);
    }

    String fieldName;
    String thisFilter;
    var hasFilters = false;
    query.clearFilters();
    query.fixedFilter = fixedFilter;

    if (defaultFilter!.isNotEmpty) {
      final parts = defaultFilter!.split("=");
      query.addTextFilter(parts[0], parts[1]);
      hasFilters = true;
    }
    final int nFilters = min(collection!.userFilters1.length, gridDirectives.length);
    //for (int iFilter = 0; iFilter < collection.userFilters1.length; iFilter++) {
    for (var iFilter = 0; iFilter < nFilters; iFilter++) {
      fieldName = gridDirectives[iFilter]["data"].toString().removeReference();
      thisFilter = collection!.userFilters1[iFilter];

      if (thisFilter.isNotEmpty) {
        if (fieldName.endsWith("Date")) {
          query.addDateFilter(fieldName, thisFilter);
        } else {
          query.addTextFilter(fieldName, thisFilter);
        }
        hasFilters = true;
      }

      thisFilter = collection!.userFilters2[iFilter];
      if (thisFilter.isNotEmpty) {
        if (fieldName.endsWith("Date")) {
          query.addDateFilter(fieldName, thisFilter);
        } else {
          query.addTextFilter(fieldName, thisFilter);
        }
        hasFilters = true;
      }
    }

    if (notEmpty!.isNotEmpty) query.addTextFilter(notEmpty, "notEmpty");
    if (hasFilters || fixedFilter!.isNotEmpty || notEmpty!.isNotEmpty) {
      query.applyFilters();
    } else {
      query.filteredRows = query.rows;
    }
  }

  void reorderTest(int oldIndex, int newIndex) {
    reorder!.reorder(oldIndex, newIndex);
  }

  void generateTest() {
    builder.generateListWidgets();
  }

  @override
  _EBListState createState() => _EBListState();
}

class _EBListState extends State<EBList> {
  EBQuery? query;

  @override
  void initState() {
    appController.addListener(reload);
    super.initState();
  }

  @override
  void dispose() {
    appController.removeListener(reload);
    super.dispose();
  }

  void reload() {
    ///print("=== EBList reload");
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (EBAuth.templateName == "taskMgr") {
      // Set the columns based on the RowType (TaskMgr only)
      var rowTypeFilter = "Task";
      if (widget.collection!.userFilters2.length > 1) {
        if (widget.collection!.userFilters2[1].isNotEmpty) rowTypeFilter = widget.collection!.userFilters2[1];
      }

      widget.gridDirectives = [];
      for (var dir in widget.gridDirectivesOriginal) {
        if (dir["for"].contains(rowTypeFilter)) {
          widget.gridDirectives.add(dir);
        }
      }
    }

    widget.context = context;
    if (!widget.allowDelete! && !widget.allowRowMove!) widget.allowEdit = false;
    widget.setListWidth(); // Recalculate list width, allowing for property changes and instantiation.
    final builder = widget.builder;
    builder.reload = reload;
    final reorder = widget.reorder;
    widget.loadData();
    widget.topRowWidgets = [];
    widget.rowWidgets = [];
    if (widget.viewOnly!) {
      widget.allowEdit = false;
      widget.allowAdd = false;
    }
    if (EBAppController.inModal || widget.viewOnly!) widget.selectedRowColor = Colors.grey[300];
    builder.generateListWidgets();

    Widget listWidget;
    if (widget.allowRowMove! && EBAppController.inListEditMode) {
      listWidget = ReorderableListView(
          //padding: const EdgeInsets.only(left:4, top:0),  //  50  The list overlaps with the navigation bar.
          children: widget.rowWidgets,
          onReorder: (int oldIndex, int newIndex) async {
            await widget.reorder!.reorder(oldIndex, newIndex);
            //await widget.collection!.renumber();
            setState(() {});
          });
    } else {
      listWidget = ListView.separated(
        //padding: const EdgeInsets.only(left:4, top:0),  // Top of listView padding
        itemBuilder: (context, index) => widget.rowWidgets[index],
        itemCount: widget.rowWidgets.length,
        separatorBuilder: (context, index) => const Divider(height: 0.0),
      );
    }

    final widgets = <Widget>[SizedBox(height: 8), builder.generateNavBar(), Divider()];

    widgets.addAll(widget.topRowWidgets);
    widgets.add(Expanded(child: listWidget));

    //LatLng center = LatLng(1.0, 1.0);
    //widgets.add(EBMap(0.0, 0.0, center, 14.5, {"width": 4.0, "height": 6.0}));

    final leftText = EBAppController.inListEditMode ? "Done" : "Edit";
    final Widget columnWidget = Column(children: widgets);
    var topMargin = widget.y;
    if (topMargin == 0.0 && !kIsWeb) {
      if (Platform.isAndroid) {
        topMargin = 0.5;
      }
      if (Platform.isIOS) {
        topMargin = 0.3;
      }
    }

    ///print("${DateTime.now()} EBList end ${widget.collection.collectionName}");
    return Padding(
        padding: EdgeInsets.only(left: (widget.x! + widget.listMargins) * 72.0, top: topMargin! * 72.0),
        child: SizedBox(width: widget.width! * 72.0, height: widget.height! * 72.0, child: columnWidget));
  }
}
