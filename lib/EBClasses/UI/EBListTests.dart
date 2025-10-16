/*

Dev Notes:
- Document query usage and fieldNames with no collection name.
- Filter docs & tests.



EBListTests.dart
================

This file contains the technical document and test scripts.

EBList is organized into 3 source files:
  - EBList.dart
    - The list widget implemented using ListView or ReorderableListView plus navBar and grid heading rows.
    - Instantiated with EBList(x, y, height, collection, directives)
    - Additional properties can be set.
    - EBList is used by instantiating, setting properties, and then using in a widget tree to invoke the build() method.
    - Methods are provided to test user-invoked methods: loadData(), generateTest() and reorderTest()

  - EBListBuilder.dart
    - Contains the widget generation logic:
      - NavBar
      - List row widgets using either cells of grid columns.  For use in either ListView or ReorderableListView widgets.
      - Heading and filter rows for grids.
      - Lists with groups (fixed or parent).

  - EBReorder.dart
    - Contains the reorder logic for:
      - No groups
      - Parent groups
      - Fixed groups

TESTING LOGIC:
  - Testing is done using an in-memory database ("Demo" mode), with Projects, Inspections and Photos collections.
  - Test data is loaded using defineDatabase(), loadProjects(), loadInspections() and loadPhotos().
  - Testing is done without user interaction by using EBList methods that invoke the build and event handler logic:
    - loadData() - Loads all data, setting list.query.rows
    - generateTest() - Runs the widget generation methods in EBListBuilder.dart
    - orderTest() - Runs the reorder logic in EBReorder.dart
  - expect() methods are used to test data structures.
    - expectString, expectList, expectValue, expectedDisplayedRows
    - All methods use a title, result and expected parameters, and list errors to the console.
  - The test methods return an array of widgets that can be displayed.
  - Tests are run from main():   runApp(ListTests());

TEST SUMMARY:
  - Tests have reference codes with a 2 digit test group and 2 digit test number (L0101) which is displayed with each test result.
  - Test groups are:
    L01 - cells() - EBList instantiation and properties using the cell format (Single column).
    L02 - grids_Defaults
    L03 - grids_UserSorts
    L04 - grids_UserFilters
    L05 - groups_Parent
    L06 - groups_Fixed
    L07 - reorder_NoGroups
    L08 - reorder_ParentGroups
    L09 - reorder_FixedGroups
    L10 - renumber
 */

import 'package:flutter/material.dart';

import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Database/EBCollection.dart';
import '../Database/EBDatabase.dart';
import '../Other/EBAppController.dart';
import 'EBList.dart';

class ListTests extends StatelessWidget {
  const ListTests({super.key});
  static List<Widget>? displayedWidgets;

  @override
  Widget build(BuildContext context) {
    List<Widget> displayedTests;
    // Set the argument to true for the test to be displayed. If more than one test is set to true, the last one will be displayed.
    final t = EBListTests();
    //t.cells(true);
    // t.sortTests(true);
    // t.grids_Defaults(true);
    // t.grids_Defaults(false);
    // t.grids_UserSorts(true);
    // t.grids_UserFilters(true);
    // t.groups_Parent(true);
    // t.groups_Fixed(false);
    // t.reorder_NoGroups(false);
    // t.reorder_ParentGroups(true);
    t.reorder_FixedGroups(true);
    // t.renumber_FixedGroups(true);
    // t.grids_ShowAllRows(true);

    if (displayedWidgets == null) {
      throw Exception("*** No test is set to display ***");
    } else {
      return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: "EBList Test",
          theme: ThemeData(
            primarySwatch: Colors.blue,
          ),
          // home: t.basicTest(),
          //home: t.gridTest(),
          home: Scaffold(body: Stack(children: ListTests.displayedWidgets!)));
    }
  }
}

EBList clone(EBList src, double x, double y) {
  final cloneDirectives = <EBDirective>[];
  for (var dir in src.directives) {
    cloneDirectives.add(Map.from(dir));
  }
  return EBList(
      x: x,
      y: y,
      height: src.height,
      collection: src.collection,
      directives: cloneDirectives);
}

class EBListTests {
  EBCollection? projects, inspections, photos;

  // ================================================= expect & load methods =========================================================
  Future<void> expectString(
      String title, String result, String expected) async {
    var msg = "$title: ";

    if (result == expected) {
      msg += "Ok";
    } else {
      final sp = " " * title.length;
      msg += "*** Error ***\n$sp  Expected: $expected\n$sp  Result:   $result";
    }
    print(msg);
  }

  void expectList(String title, List<Map<String, String>> result,
      List<Map<String, String>> expected) {
    var msg = "$title: ";

    if ("$result" == "$expected") {
      msg += "Ok";
    } else {
      final sp = " " * title.length;
      msg += "*** Error ***\n$sp  Expected: $expected\n$sp  Result:   $result";
    }
    print(msg);
  }

  void expectValue(String title, String result, String expected) {
    var msg = "$title: ";

    if (result == expected) {
      msg += "Ok";
    } else {
      final sp = " " * title.length;
      msg += "*** Error ***\n$sp  Expected: $expected\n$sp  Result:   $result";
    }
    print(msg);
  }

  void defineDatabase() {
    final dbTemplate = <Map<String, String?>>[
      {"name": "Projects", "keyPrefix": "P", "key": "ProjectID", "parent": ""},
      {
        "name": "Inspections",
        "keyPrefix": "I",
        "key": "InspectionID",
        "parent": "Projects"
      },
      {
        "name": "Photos",
        "keyPrefix": "PH",
        "key": "PhotoID",
        "parent": "Inspections",
        "groups": "2.0 SCOPE OF WORK,3.0 DISCUSSION ITEMS,4.0 OUTSTANDING ITEMS"
      }
    ];
    //EBDatabase.databaseMode = "Demo";
    EBDatabase.initialize(dbTemplate);
  }

  void loadProjects() {
    projects = EBDatabase.collections["Projects"];
    projects!.add({
      "ProjectNumber": "1",
      "ClientName": "ABC Corp",
      "StartDate": "Jan 12 2019",
      "City": "Toronto"
    });
    projects!.add({
      "ProjectNumber": "2",
      "ClientName": "Bell Properties",
      "StartDate": "10.10.2019",
      "City": "Chicago"
    });
    projects!.add({
      "ProjectNumber": "3",
      "ClientName": "Bell Properties",
      "StartDate": "Mar 3 2019",
      "City": "Oakville"
    });
  }

  void loadInspections() {
    inspections = EBDatabase.collections["Inspections"];
    projects!.selectedRowKey = "P1";
    inspections!
        .add({"@Seq": "0001", "InspectionNumber": "1", "ClientName": "Acme2"});
    inspections!.add({"@Seq": "0002", "InspectionNumber": "2"});
    inspections!.add({"@Seq": "0003", "InspectionNumber": "3"});

    projects!.selectedRowKey = "P2";
    inspections!.add({"@Seq": "0001", "InspectionNumber": "1"});
    inspections!.add({"@Seq": "0002", "InspectionNumber": "2"});
  }

  void loadPhotos() {
    photos = EBDatabase.collections["Photos"];
    projects!.selectedRowKey = "P1";
    inspections!.selectedRowKey = "I1";
    photos!.add({
      "@Seq": "0001",
      "@DisplayInGroupNumber": "2",
      "@GroupNumber": "2",
      "PhotoNumber": "1",
      "PhotoType": "Repair",
      "Used": "Yes",
      "InspectionNumber": "1"
    });
    photos!.add({
      "@Seq": "0002",
      "@DisplayInGroupNumber": "2",
      "@GroupNumber": "2",
      "PhotoNumber": "2",
      "PhotoType": "Info",
      "Used": "Yes",
      "InspectionNumber": "1"
    });
    photos!.add({
      "@Seq": "0003",
      "@DisplayInGroupNumber": "2",
      "@GroupNumber": "2",
      "PhotoNumber": "3",
      "PhotoType": "Repair",
      "Used": "Yes",
      "InspectionNumber": "1"
    });
    photos!.add({
      "@Seq": "0004",
      "@DisplayInGroupNumber": "3",
      "@GroupNumber": "3",
      "PhotoNumber": "1",
      "PhotoType": "Repair",
      "Used": "No",
      "InspectionNumber": "1"
    });
    photos!.add({
      "@Seq": "0005",
      "@DisplayInGroupNumber": "3",
      "@GroupNumber": "3",
      "PhotoNumber": "2",
      "PhotoType": "Repair",
      "Used": "Yes",
      "InspectionNumber": "1"
    });
    inspections!.selectedRowKey = "I2";
    photos!.add({
      "@Seq": "0001",
      "@DisplayInGroupNumber": "2",
      "@GroupNumber": "2",
      "PhotoNumber": "1",
      "PhotoType": "Repair",
      "Used": "Yes",
      "InspectionNumber": "1"
    });
    photos!.add({
      "@Seq": "0002",
      "@DisplayInGroupNumber": "2",
      "@GroupNumber": "2",
      "PhotoNumber": "2",
      "PhotoType": "Info",
      "Used": "Yes",
      "InspectionNumber": "2"
    });
    photos!.add({
      "@Seq": "0003",
      "@DisplayInGroupNumber": "2",
      "@GroupNumber": "2",
      "PhotoNumber": "3",
      "PhotoType": "Repair",
      "Used": "Yes",
      "InspectionNumber": "2"
    });
    photos!.add({
      "@Seq": "0004",
      "@DisplayInGroupNumber": "3",
      "@GroupNumber": "3",
      "PhotoNumber": "1",
      "PhotoType": "Repair",
      "Used": "No",
      "InspectionNumber": "2"
    });
    photos!.add({
      "@Seq": "0005",
      "@DisplayInGroupNumber": "3",
      "@GroupNumber": "3",
      "PhotoNumber": "2",
      "PhotoType": "Repair",
      "Used": "Yes",
      "InspectionNumber": "2"
    });
    projects!.selectedRowKey = "P2";
    inspections!.selectedRowKey = "I4";
    photos!.add({
      "@Seq": "0001",
      "@DisplayInGroupNumber": "2",
      "@GroupNumber": "2",
      "PhotoNumber": "1",
      "PhotoType": "Urgent",
      "Used": "Yes",
      "InspectionNumber": "1"
    });
    inspections!.selectedRowKey = "I5";
    photos!.add({
      "@Seq": "0001",
      "@DisplayInGroupNumber": "2",
      "@GroupNumber": "2",
      "PhotoNumber": "1",
      "PhotoType": "Repair",
      "Used": "Yes",
      "InspectionNumber": "2"
    });
    photos!.add({
      "@Seq": "0002",
      "@DisplayInGroupNumber": "2",
      "@GroupNumber": "2",
      "PhotoNumber": "2",
      "PhotoType": "Info",
      "Used": "Yes",
      "InspectionNumber": "1"
    });
  }

  // ======================================================== cellTests() ==============================================================
  /*
  - These tests use the single-column, cell format, with the <cell...> directive used to define directives.
  - Data is loaded from the provide collection using the EBQuery class, with optional sorts.
  - Cell formatting uses EBExecute to process the directives that format the cells.
  - These directives use the EBCollection objects, not the query data, which requires that the collection.selectedRow is set as rows are generated.
  - The instantiation arguments are used to position the list and provide the height (width is defined in the Grid directive), and provide the title, collection and directives.
  - The following additional properties can be set after instantiation: allowEdit, allowAdd, allowDelete, sortField, filter, selectedRowColor
  - The following tests validate query.rows and the property settings.
   */
  List<Widget> cells(bool display) {
    defineDatabase();
    loadProjects();
    final dir = <EBDirective>[
      {
        "action": "cell",
        "rowheight": .5,
        "width": 3.0,
        "directives": [
          {
            "action": "drawlabel",
            "label": "project.ClientName",
            "data": "",
            "prefix": "",
            "suffix": "",
            "fontname": "Arial",
            "fontsize": 12.0,
            "fontcolor": "black",
            "backgroundcolor": "white",
            "align": "left",
            "width": 4.0,
            "underline": false,
            "bold": false
          }
        ]
      },
    ];
    final tests = <Widget>[];
    final p = EBDatabase.collections["Projects"];
    final list1 =
        EBList(x: 1.0, y: 0.0, height: 2.5, collection: p, directives: dir);
    list1.title = "Edit & Add";
    final list2 = clone(list1, 1.0, 3.0);
    list2.title = "No Edit";
    list2.allowEdit = false;
    final list3 = clone(list1, 1.0, 6.0);
    list3.title = "No Add";
    list3.allowAdd = false;
    final list4 = clone(list1, 1.0, 9.0);
    list4.title = "No Delete";
    list4.allowDelete = false;
    final list5 = clone(list1, 5.0, 0.0);
    list5.title = "Sort ascending";
    list5.sortField = "ClientName(desc)";
    final list6 = clone(list1, 5.0, 3.0);
    list6.title = "Sort descending";
    list6.sortField = "ClientName";
    final list7 = clone(list1, 5.0, 6.0);
    list7.title = "Red row select";
    list7.selectedRowColor = Colors.red;
    final list8 = clone(list1, 5.0, 9.0);
    list8.title = "listMargins";
    list8.listMargins = .5;

    final result =
        "${list1.x}, ${list1.y}, ${list1.height}, ${list1.title}, ${list1.collection!.collectionName}";
    expectString("L0101 Properties", result, "1, 0, 2.5, Edit & Add, Projects");
    expectString("L0102 allowEdit & allowAdd",
        "${list1.allowEdit}, ${list1.allowAdd}", "true, true");
    expectString("L0103 No Edit", "${list2.allowEdit}, ${list2.allowAdd}",
        "false, true");
    expectString(
        "L0104 No Add", "${list3.allowEdit}, ${list3.allowAdd}", "true, false");
    expectString("L0105 No Delete", "${list4.allowDelete}", "false");
    expectString(
        "L0106 Sort descending", "${list5.sortField}", "ClientName(desc)");
    expectString("L0107 No Delete", "${list6.sortField}", "ClientName");
    // expectList("L02 gridDirectives", list1.gridDirectives, dir[0]["directives"]);
    final widgets = <Widget>[
      list1,
      list2,
      list3,
      list4,
      list5,
      list6,
      list7,
      list8
    ];
    //List<Widget> widgets = [list1];
    if (display) ListTests.displayedWidgets = widgets;
    return widgets;
  }

  // ======================================================== sortTests() ==============================================================
  /*

   */
  List<Widget> sortTests(bool display) {
    defineDatabase();
    loadProjects();
    final dir = <EBDirective>[
      {
        "action": "cell",
        "rowheight": .5,
        "width": 3.0,
        "directives": [
          {
            "action": "drawlabel",
            "label": "project.ClientName",
            "data": "",
            "prefix": "",
            "suffix": "",
            "fontname": "Arial",
            "fontsize": 12.0,
            "fontcolor": "black",
            "backgroundcolor": "white",
            "align": "left",
            "width": 4.0,
            "underline": false,
            "bold": false
          }
        ]
      },
    ];
    final tests = <Widget>[];
    final p = EBDatabase.collections["Projects"];
    final list =
        EBList(x: 1.0, y: 0.0, height: 2.5, collection: p, directives: dir);
    list.title = "Sort Test";
    list.sortField = "ClientName(Desc)";

    //String result = "${list1.x}, ${list1.y}, ${list1.height}, ${list1.title}, ${list1.collection.collectionName}";
    // expectString("L0101 Properties",           result,                                  "1, 0, 2.5, Edit & Add, Projects");
    // expectString("L0102 allowEdit & allowAdd", "${list1.allowEdit}, ${list1.allowAdd}", "true, true");
    // expectString("L0103 No Edit",              "${list2.allowEdit}, ${list2.allowAdd}", "false, true");
    // expectString("L0104 No Add",               "${list3.allowEdit}, ${list3.allowAdd}", "true, false");
    // expectString("L0105 No Delete",            "${list4.allowDelete}",                  "false");
    // expectString("L0106 Sort descending",      "${list5.sortField}",                    "ClientName(desc)");
    // expectString("L0107 No Delete",            "${list6.sortField}",                    "ClientName");

    final widgets = <Widget>[list];
    if (display) ListTests.displayedWidgets = widgets;
    return widgets;
  }

  // ======================================================== grids_Defaults() ==============================================================
  /*
  Grids logic:
  - The grid format displays data in multiple columns, with one field in each column.
  - The <Grid ...> directive contains multiple Column directives that define the column heading, field names, width, sort and filter.
  - Grids rows are Row widgets with a Container for each column.
  - The heading and filter rows are rendered separately from the list to avoid scrolling.
  - The heading row contains the column headings. They are underlined is user sorting is enabled.
  - Two filter rows are rendered if any column has filtering enabled.  The first row uses a textBox.  The second row uses a comboBox (select list).

  Defaults:
  - Defaults for the sort order and filter are set in the <DrawList ...> directive
  - sortField      fieldName  or  sortField=fieldName(desc)
  - defaultFilter  fieldName=Value.  Limited to 1 field.  FieldName is not valdated.  Currently support text filters only.
  */
  List<Widget> grids_Defaults(bool display) {
    defineDatabase();
    loadProjects();
    final tests = <Widget>[];
    final p = EBDatabase.collections["Projects"];
    final dir = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "Proj #",
            "data": "project.ProjectNumber",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "Client name",
            "data": "project.ClientName",
            "width": 2.0
          },
          {
            "action": "column",
            "heading": "Start Date",
            "data": "project.StartDate",
            "width": 2.0
          },
          {
            "action": "column",
            "heading": "City ",
            "data": "project.City",
            "width": 1.5
          }
        ]
      },
    ];

    final y = 0.0;
    final list1 =
        EBList(x: 1.0, y: 0.0, height: 4.0, collection: p, directives: dir);
    list1.title = "ClientName sort";
    list1.sortField = "ClientName";
    final list2 = clone(list1, 1.0, 4.0);
    list2.title = "ClientName(Desc)";
    list2.sortField = "ClientName(Desc)";
    final list3 = clone(list1, 1.0, 8.0);
    list3.title = "ProjectNumber";
    list3.sortField = "ProjectNumber";
    final list4 = clone(list1, 8.0, 0.0);
    list4.title = "Filter on ClientName=ABC Corp";
    list4.defaultFilter = "ClientName=ABC Corp";
    final list5 = clone(list1, 8.0, 4.0);
    list5.title = "Filter on StartDate=Mar 3 2019";
    list5.defaultFilter = "StartDate=Mar 3 2019";
    //EBList list6 = clone(list1, 7.0, 9.0); list6.title = ""; list6.sortField = "

    final widgets = <Widget>[list1, list2, list3, list4, list5];
    if (display) ListTests.displayedWidgets = widgets;
    return widgets;
  }

  // ======================================================== grids_UserSorts() ==============================================================
  /*
   - User sorts are done when user clicks on the column heading.
   - A column sort is enabled using the sort attribute in the column directives.
   - A second click on the same column reverses the sort.
   - A sort indicator is displayed showing the sort direction.
  */
  List<Widget> grids_UserSorts(bool display) {
    defineDatabase();
    loadProjects();
    final tests = <Widget>[];
    final p = EBDatabase.collections["Projects"];
    final dir = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "Proj #",
            "data": "project.ProjectNumber",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "Client name",
            "data": "project.ClientName",
            "width": 2.0
          },
          {
            "action": "column",
            "heading": "Start Date",
            "data": "project.StartDate",
            "width": 2.0
          },
          {
            "action": "column",
            "heading": "City ",
            "data": "project.City",
            "width": 1.5
          }
        ]
      },
    ];

    final list1 =
        EBList(x: 1.0, y: 0.0, height: 4.0, collection: p, directives: dir);
    list1.title = "ProjectNumber sort";
    list1.sortField = "ClientName(desc),City";
    list1.gridDirectives[0]["sort"] = true;
    //
    // EBList list2 = clone(list1, 1.0, 4.0); list2.title = "2";list2.title = "ClientName sort";
    // list2.gridDirectives[0]["sort"] = false;
    // list2.gridDirectives[1]["sort"] = true;
    //
    // EBList list3 = clone(list1, 1.0, 8.0); list3.title = "3";list3.title = "StartDate sort";
    // list3.gridDirectives[1]["sort"] = false;
    // list3.gridDirectives[2]["sort"] = true;

    // expectString("L0201 allowEdit & allowAdd", "${list1.allowEdit}, ${list1.allowAdd}", "true, true");
    // expectString("L0202 No Edit", "${list2.allowEdit}, ${list2.allowAdd}", "false, true");
    // expectString("L0203 No Add", "${list3.allowEdit}, ${list3.allowAdd}", "true, false");

    final widgets = <Widget>[list1];
    if (display) ListTests.displayedWidgets = widgets;
    return widgets;
  }

  // ======================================================== grids_UserFilters() ==============================================================
  /*
    - Two rows are displayed in the list heading for filtering - A text box and a comboBox select list.
    - TextBox - The list is filtered as values are entered.
      The default matching is to the start of the column value.  Entering *value will match within the column contents.  Entering *val1*val2 will match multiple values.
  */
  List<Widget> grids_UserFilters(bool display) {
    defineDatabase();
    loadProjects();
    final tests = <Widget>[];
    final p = EBDatabase.collections["Projects"];
    final dir = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "Proj #",
            "data": "ProjectNumber",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "Name",
            "data": "ClientName",
            "width": 2.0
          },
          {
            "action": "column",
            "heading": "Start Date",
            "data": "StartDate",
            "width": 2.0
          },
          {"action": "column", "heading": "City ", "data": "City", "width": 1.5}
        ]
      },
    ];

    final list1 =
        EBList(x: 1.0, y: 0.0, height: 4.0, collection: p, directives: dir);
    list1.title = "No filters - rows not displayed";
    final list2 = clone(list1, 1.0, 4.0);
    list2.title = "ProjectNumber filter";
    final list3 = clone(list1, 1.0, 8.0);
    list3.title = "ClientName filter";
    final list4 = clone(list1, 1.0, 8.0);
    list4.title = "StartDate filter";
    list1.gridDirectives[0]["sort"] = true;
    list1.gridDirectives[1]["sort"] = true;
    //list1.gridDirectives[2]["sort"] = true;
    //list1.gridDirectives[3]["sort"] = true;
    //list2.gridDirectives[0]["filter"] = true;
    list1.gridDirectives[1]["filter"] = true;
    list1.gridDirectives[2]["filter"] = true;
    //list4.gridDirectives[2]["filter"] = false;

    // expectString("L0201 allowEdit & allowAdd", "${list1.allowEdit}, ${list1.allowAdd}", "true, true");
    // expectString("L0202 No Edit", "${list2.allowEdit}, ${list2.allowAdd}", "false, true");
    // expectString("L0203 No Add", "${list3.allowEdit}, ${list3.allowAdd}", "true, false");

    final widgets = <Widget>[list1]; //, list2, list3];
    if (display) ListTests.displayedWidgets = widgets;
    return widgets;
  }

  // ======================================================== grids_ShowAllRows() ==============================================================
  /*
  - showAllRows is used to show data from parent rows by merging the parent fields into the query row.
  - All parent for the selected parent are loaded using EBQuery.loadForGrandParentRows() is used.

  */
  List<Widget> grids_ShowAllRows(bool display) {
    defineDatabase();
    loadProjects();
    loadInspections();
    loadPhotos();
    final tests = <Widget>[];

    // ----- Projects
    final dir1 = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "#",
            "data": "project.ProjectNumber",
            "width": 1.0,
            "sort": true,
            "filter": true
          },
          {
            "action": "column",
            "heading": "Name",
            "data": "project.ProjectNumber",
            "width": 3.0,
            "sort": true,
            "filter": true
          },
        ]
      },
    ];
    final list1 = EBList(
        x: 1.0,
        y: 1.0,
        height: 8.0,
        collection: EBDatabase.collections["Projects"],
        directives: dir1);
    list1.title = "Projects";

    // ----- Photos for all inspections in the selected project
    final photos = EBDatabase.collections["Photos"];
    final dir = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "showallrows": true,
        "directives": [
          {
            "action": "column",
            "heading": "Ins #",
            "data": "InspectionNumber",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "PhotoID",
            "data": "ProjectNumber",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "PhotoNumber",
            "data": "PhotoNumber",
            "width": 2.0
          },
        ]
      },
    ];

    final y = 0.0;
    projects!.selectedRowKey = "P1";
    final list2 = EBList(
        x: 7.0, y: 1.0, height: 8.0, collection: photos, directives: dir);
    list1.title = "Photos for P1 inspections";

    final widgets = <Widget>[list1, list2];
    if (display) ListTests.displayedWidgets = widgets;
    return widgets;
  }

  // ======================================================== groups_Parent() ==============================================================
  /*

  */
  List<Widget> groups_Parent(bool display) {
    defineDatabase();
    loadProjects();
    loadInspections();
    loadPhotos();
    final tests = <Widget>[];
    projects!.selectedRowKey = "P1";
    inspections!.selectedRowKey = "I1";

    final dir = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "@Seq",
            "data": "photo.@Seq",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "PhotoID",
            "data": "photo.PhotoID",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Number",
            "data": "photo.PhotoNumber",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Type",
            "data": "photo.PhotoType",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
        ]
      },
    ];
    final list1 = EBList(
        x: 0.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Photos"],
        directives: dir);
    list1.title = "Reorder-No Groups";
    list1.useGrid = true;
    list1.allowRowMove = true;
    EBAppController.inListEditMode = true;
    list1.sortField = "@Seq";

    final dir2 = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "@Seq",
            "data": "photo.@Seq",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "PhotoID",
            "data": "photo.PhotoID",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Number",
            "data": "photo.PhotoNumber",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Type",
            "data": "photo.PhotoType",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
        ]
      },
      {
        "action": "grouprows",
        "rowheight": .5,
        "type": "parent",
        "directives": [
          {
            "action": "drawlabel",
            "label": "inspection.InspectionNumber",
            "data": "",
            "prefix": "",
            "suffix": "",
            "fontname": "Arial",
            "fontsize": 16.0,
            "fontcolor": "white",
            "backgroundcolor": "white",
            "align": "left",
            "width": 1.0,
            "underline": false,
            "bold": true
          }
        ]
      }
    ];
    final list2 = EBList(
        x: 7.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Photos"],
        directives: dir2);
    list2.title = "Reorder-ParentGroups";
    list2.useGrid = true;
    list2.allowRowMove = true;
    EBAppController.inListEditMode = true;
    list2.sortField = "@Seq";

    final dir3 = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "@Seq",
            "data": "photo.@Seq",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "@GroupNumber",
            "data": "photo.@GroupNumber",
            "width": 2.0
          },
          {
            "action": "column",
            "heading": "PhotoID",
            "data": "photo.PhotoID",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "Number",
            "data": "photo.PhotoNumber",
            "width": 2.0
          },
          {
            "action": "column",
            "heading": "Type",
            "data": "photo.PhotoType",
            "width": 2.0
          },
        ]
      },
      {
        "action": "grouprows",
        "rowheight": .5,
        "type": "fixed",
        "directives": [
          {
            "action": "drawlabel",
            "label": "#ListGroupName#",
            "data": "",
            "prefix": "",
            "suffix": "",
            "fontname": "Arial",
            "fontsize": 16.0,
            "fontcolor": "white",
            "backgroundcolor": "white",
            "align": "left",
            "width": 1.0,
            "underline": false,
            "bold": true
          }
        ]
      }
    ];
    final list3 = EBList(
        x: 14.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Photos"],
        directives: dir3);
    list3.title = "Reorder-FixedGroups";
    list3.useGrid = true;
    list3.allowRowMove = true;
    EBAppController.inListEditMode = true;
    list3.sortField = "@Seq";
    list3.loadData();
    list3.generateTest();
    list3.reorderTest(4, 1);
    final widgets = <Widget>[list1, list2, list3];
    if (display) ListTests.displayedWidgets = widgets;
    return widgets;
  }

  // ======================================================== groups_Fixed() ==============================================================
  /*

  */
  List<Widget> groups_Fixed(bool display) {
    defineDatabase();
    loadProjects();
    loadInspections();
    loadPhotos();
    final tests = <Widget>[];
    projects!.selectedRowKey = "P1";
    inspections!.selectedRowKey = "I1";

    final dir = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "@Seq",
            "data": "photo.@Seq",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "PhotoID",
            "data": "photo.PhotoID",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Number",
            "data": "photo.PhotoNumber",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Type",
            "data": "photo.PhotoType",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
        ]
      },
    ];
    final list1 = EBList(
        x: 0.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Photos"],
        directives: dir);
    list1.title = "Reorder-No Groups";
    list1.useGrid = true;
    list1.allowRowMove = true;
    EBAppController.inListEditMode = true;
    list1.sortField = "@Seq";

    final dir2 = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "@Seq",
            "data": "photo.@Seq",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "PhotoID",
            "data": "photo.PhotoID",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Number",
            "data": "photo.PhotoNumber",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Type",
            "data": "photo.PhotoType",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
        ]
      },
      {
        "action": "grouprows",
        "rowheight": .5,
        "type": "parent",
        "directives": [
          {
            "action": "drawlabel",
            "label": "inspection.InspectionNumber",
            "data": "",
            "prefix": "",
            "suffix": "",
            "fontname": "Arial",
            "fontsize": 16.0,
            "fontcolor": "white",
            "backgroundcolor": "white",
            "align": "left",
            "width": 1.0,
            "underline": false,
            "bold": true
          }
        ]
      }
    ];
    final list2 = EBList(
        x: 7.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Photos"],
        directives: dir2);
    list2.title = "Reorder-ParentGroups";
    list2.useGrid = true;
    list2.allowRowMove = true;
    EBAppController.inListEditMode = true;
    list2.sortField = "@Seq";

    final dir3 = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "@Seq",
            "data": "photo.@Seq",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "@GroupNumber",
            "data": "photo.@GroupNumber",
            "width": 2.0
          },
          {
            "action": "column",
            "heading": "PhotoID",
            "data": "photo.PhotoID",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "Number",
            "data": "photo.PhotoNumber",
            "width": 2.0
          },
          {
            "action": "column",
            "heading": "Type",
            "data": "photo.PhotoType",
            "width": 2.0
          },
        ]
      },
      {
        "action": "grouprows",
        "rowheight": .5,
        "type": "fixed",
        "directives": [
          {
            "action": "drawlabel",
            "label": "#ListGroupName#",
            "data": "",
            "prefix": "",
            "suffix": "",
            "fontname": "Arial",
            "fontsize": 16.0,
            "fontcolor": "white",
            "backgroundcolor": "white",
            "align": "left",
            "width": 1.0,
            "underline": false,
            "bold": true
          }
        ]
      }
    ];
    final list3 = EBList(
        x: 14.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Photos"],
        directives: dir3);
    list3.title = "Reorder-FixedGroups";
    list3.useGrid = true;
    list3.allowRowMove = true;
    EBAppController.inListEditMode = true;
    list3.sortField = "@Seq";
    list3.loadData();
    list3.generateTest();
    list3.reorderTest(4, 1);
    final widgets = <Widget>[list1, list2, list3];
    if (display) ListTests.displayedWidgets = widgets;
    return widgets;
  }

  // ======================================================== reorder_NoGroups() ==============================================================
  /*

  */
  List<Widget> reorder_NoGroups(bool display) {
    defineDatabase();
    loadProjects();
    loadInspections();
    loadPhotos();
    final tests = <Widget>[];
    projects!.selectedRowKey = "P1";
    inspections!.selectedRowKey = "I1";

    final dir = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "@Seq",
            "data": "photo.@Seq",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "PhotoID",
            "data": "photo.PhotoID",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "Number",
            "data": "photo.PhotoNumber",
            "width": 2.0
          },
          {
            "action": "column",
            "heading": "Type",
            "data": "photo.PhotoType",
            "width": 2.0
          }
        ]
      },
    ];
    final list1 = EBList(
        x: 0.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Photos"],
        directives: dir);
    list1.title = "Photos Reorder-No Groups";
    list1.allowRowMove = true;
    EBAppController.inListEditMode = true;
    list1.sortField = "@Seq";

    final widgets = <Widget>[list1];
    if (display) ListTests.displayedWidgets = widgets;
    return widgets;
  }

  // ======================================================== reorder_ParentGroups() ==============================================================
  /*

  */
  List<Widget> reorder_ParentGroups(bool display) {
    defineDatabase();
    loadProjects();
    loadInspections();
    loadPhotos();

    final ins = EBDatabase.collections["Inspections"];

    projects!.selectedRowKey = "P1";
    inspections!.selectedRowKey = "I1";

    // ----- Projects
    final dir1 = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "#",
            "data": "project.ProjectNumber",
            "width": 1.0,
            "sort": true,
            "filter": true
          },
          {
            "action": "column",
            "heading": "Name",
            "data": "project.ProjectNumber",
            "width": 3.0,
            "sort": true,
            "filter": true
          },
        ]
      },
    ];
    final list1 = EBList(
        x: 1.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Projects"],
        directives: dir1);
    list1.title = "Projects";

    // ----- Inspections
    final dir2 = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "@Seq",
            "data": "inspection.@Seq",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "Ins #",
            "data": "inspection.InspectionNumber",
            "width": 3.0
          },
        ]
      },
    ];

    final list2 = EBList(
        x: 6.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Inspections"],
        directives: dir2);
    list2.title = "Inspections";
    list2.allowRowMove = true;
    EBAppController.inListEditMode = true;
    list2.sortField = "@Seq";

    // ----- Photos with parentGroups
    final dir3 = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "@Seq",
            "data": "photo.@Seq",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "PhotoID",
            "data": "photo.PhotoID",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Number",
            "data": "photo.PhotoNumber",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Type",
            "data": "photo.PhotoType",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
        ]
      },
      {
        "action": "grouprows",
        "rowheight": .5,
        "type": "parent",
        "directives": [
          {
            "action": "drawlabel",
            "label": "inspection.InspectionNumber",
            "data": "",
            "prefix": "",
            "suffix": "",
            "fontname": "Arial",
            "fontsize": 16.0,
            "fontcolor": "white",
            "backgroundcolor": "white",
            "align": "left",
            "width": 1.0,
            "underline": false,
            "bold": true
          }
        ]
      }
    ];

    final list3 = EBList(
        x: 11.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Photos"],
        directives: dir3);
    list3.title = "Reorder ParentGroups";
    list3.allowRowMove = true;
    EBAppController.inListEditMode = true;
    list3.sortField = "@Seq";
    list3.loadData();
    list3.generateTest();
    // String expected = "["
    //     "{RowType: Group, ParentID: I1},"
    //     "{RowType: Data, ParentID: I1, @Seq: 0001, RowID: P1}, "
    //     "{RowType: Data, ParentID: I1, @Seq: 0002, RowID: P2}, "
    //     "{RowType: Data, ParentID: I1, @Seq: 0003, RowID: P3}, "
    //     "{RowType: Data, ParentID: I1, @Seq: 0004, RowID: P4}, "
    //     "{RowType: Data, ParentID: I1, @Seq: 0005, RowID: P5}, "
    //     "{RowType: Group, ParentID: I2}, "
    //     "{RowType: Data, ParentID: I2, @Seq: 0001, RowID: P6}, "
    //     "{RowType: Data, ParentID: I2, @Seq: 0002, RowID: P7}, "
    //     "{RowType: Group, ParentID: I3}]";
    //
    // expectList("L06 parentGroups", list3.displayedRows, expected);

    final widgets = <Widget>[list1, list2, list3];
    if (display) ListTests.displayedWidgets = widgets;
    return widgets;
  }

  // ======================================================== reorder_FixedGroups() ==============================================================
  /*
  - Lists are made reorderable by setting allowRowMove.
  - Row moves are active in EBAppController.inListEditMode.
  - For testing purposes, the EBAppController.inListEditMode is set.

  */
  List<Widget> reorder_FixedGroups(bool display) {
    defineDatabase();
    loadProjects();
    loadInspections();
    loadPhotos();
    final tests = <Widget>[];
    projects!.selectedRowKey = "P1";
    inspections!.selectedRowKey = "I1";
    EBAuth.templateName = "mte"; // Used to determine the renumber() logic.

    // ----- Inspections
    final dir1 = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "@Seq",
            "data": "inspection.@Seq",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "Ins #",
            "data": "inspection.InspectionNumber",
            "width": 3.0
          },
        ]
      },
    ];

    final list1 = EBList(
        x: 0.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Inspections"],
        directives: dir1);
    list1.title = "Inspections";
    list1.allowRowMove = true;
    EBAppController.inListEditMode = true;
    list1.sortField = "@Seq";

    // ----- Photos

    final dir2 = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "PhotoID",
            "data": "photo.PhotoID",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "@Seq",
            "data": "photo.@Seq",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "Ins #",
            "data": "photo.InspectionNumber",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "@GroupNumber",
            "data": "photo.@GroupNumber",
            "width": 2.0
          },
          {
            "action": "column",
            "heading": "@DisplayInGroup",
            "data": "photo.@DisplayInGroupNumber",
            "width": 2.0
          },
          {
            "action": "column",
            "heading": "Photo #",
            "data": "photo.PhotoNumber",
            "width": 1.0
          },
          {
            "action": "column",
            "heading": "Used?",
            "data": "photo.Used",
            "width": 2.0
          },
        ]
      },
      {
        "action": "grouprows",
        "rowheight": .5,
        "type": "fixed",
        "directives": [
          {
            "action": "drawlabel",
            "label": "#ListGroupName#",
            "data": "",
            "prefix": "",
            "suffix": "",
            "fontname": "Arial",
            "fontsize": 16.0,
            "fontcolor": "white",
            "backgroundcolor": "white",
            "align": "left",
            "width": 1.0,
            "underline": false,
            "bold": true
          }
        ]
      }
    ];
    final list2 = EBList(
        x: 5.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Photos"],
        directives: dir2);
    list2.title = "Reorder - Fixed Groups";
    list2.useGrid = true;
    list2.allowRowMove = true;
    EBAppController.inListEditMode = true;
    list2.sortField = "@Seq";
    list2.loadData();
    list2.generateTest();
    //list.reorderTest(4,1);
    final widgets = <Widget>[list1, list2];
    if (display) ListTests.displayedWidgets = widgets;
    return widgets;
  }

  // ======================================================== renumberFixedGroups ==============================================================
  /*

  */
  List<Widget> renumber_FixedGroups(bool display) {
    // List<Widget> widgets = [list1, list2, list3];
    // if (display) ListTests.displayedWidgets = widgets;
    // return widgets;
    return [];
  }

  // ======================================================== reorderTests() ===========================================================
  List<Widget> reorderTests() {
    defineDatabase();
    loadProjects();
    loadInspections();
    loadPhotos();
    final tests = <Widget>[];
    projects!.selectedRowKey = "P1";
    inspections!.selectedRowKey = "I1";

    final dir = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "@Seq",
            "data": "photo.@Seq",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "PhotoID",
            "data": "photo.PhotoID",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Number",
            "data": "photo.PhotoNumber",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Type",
            "data": "photo.PhotoType",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
        ]
      },
    ];
    final list1 = EBList(
        x: 0.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Photos"],
        directives: dir);
    list1.title = "Reorder-No Groups";
    list1.useGrid = true;
    list1.allowRowMove = true;
    EBAppController.inListEditMode = true;
    list1.sortField = "@Seq";

    final dir2 = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "@Seq",
            "data": "photo.@Seq",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "PhotoID",
            "data": "photo.PhotoID",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Number",
            "data": "photo.PhotoNumber",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Type",
            "data": "photo.PhotoType",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
        ]
      },
      {
        "action": "grouprows",
        "rowheight": .5,
        "type": "parent",
        "directives": [
          {
            "action": "drawlabel",
            "label": "inspection.InspectionNumber",
            "data": "",
            "prefix": "",
            "suffix": "",
            "fontname": "Arial",
            "fontsize": 16.0,
            "fontcolor": "white",
            "backgroundcolor": "white",
            "align": "left",
            "width": 1.0,
            "underline": false,
            "bold": true
          }
        ]
      }
    ];
    final list2 = EBList(
        x: 7.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Photos"],
        directives: dir2);
    list2.title = "Reorder-ParentGroups";
    list2.useGrid = true;
    list2.allowRowMove = true;
    EBAppController.inListEditMode = true;
    list2.sortField = "@Seq";

    final dir3 = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "@Seq",
            "data": "photo.@Seq",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "@GroupNumber",
            "data": "photo.@GroupNumber",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "PhotoID",
            "data": "photo.PhotoID",
            "width": 1.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Number",
            "data": "photo.PhotoNumber",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
          {
            "action": "column",
            "heading": "Type",
            "data": "photo.PhotoType",
            "width": 2.0,
            "sort": false,
            "filter": false
          },
        ]
      },
      {
        "action": "grouprows",
        "rowheight": .5,
        "type": "fixed",
        "directives": [
          {
            "action": "drawlabel",
            "label": "#ListGroupName#",
            "data": "",
            "prefix": "",
            "suffix": "",
            "fontname": "Arial",
            "fontsize": 16.0,
            "fontcolor": "white",
            "backgroundcolor": "white",
            "align": "left",
            "width": 1.0,
            "underline": false,
            "bold": true
          }
        ]
      }
    ];
    final list3 = EBList(
        x: 14.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Photos"],
        directives: dir3);
    list3.title = "Reorder-FixedGroups";
    list3.useGrid = true;
    list3.allowRowMove = true;
    EBAppController.inListEditMode = true;
    list3.sortField = "@Seq";
    list3.loadData();
    list3.generateTest();
    list3.reorderTest(4, 1);
    return [list1, list2, list3];
  }

  List<Widget> parentGroupTests() {
    defineDatabase();
    loadProjects();
    loadInspections();
    loadPhotos();
    final tests = <Widget>[];

    final dir = <EBDirective>[
      {
        "action": "grid",
        "rowheight": .5,
        "directives": [
          {
            "action": "column",
            "heading": "Number",
            "data": "photo.PhotoNumber",
            "width": 4.0,
            "sort": true,
            "filter": true
          },
          {
            "action": "column",
            "heading": "Type",
            "data": "photo.PhotoType",
            "width": 4.0,
            "sort": false,
            "filter": true
          },
        ]
      },
      {
        "action": "cell",
        "rowheight": .5,
        "width": 4.0,
        "directives": [
          {
            "action": "drawlabel",
            "label": "inspection.InspectionNumber",
            "data": "",
            "prefix": "",
            "suffix": "",
            "fontname": "Arial",
            "fontsize": 12.0,
            "fontcolor": "black",
            "backgroundcolor": "white",
            "align": "left",
            "width": 4.0,
            "underline": false,
            "bold": false
          }
        ]
      },
      {
        "action": "grouprows",
        "rowheight": .5,
        "type": "parent",
        "directives": [
          {
            "action": "drawlabel",
            "label": "inspection.InspectionNumber",
            "data": "",
            "prefix": "",
            "suffix": "",
            "fontname": "Arial",
            "fontsize": 16.0,
            "fontcolor": "white",
            "backgroundcolor": "white",
            "align": "left",
            "width": 1.0,
            "underline": false,
            "bold": true
          }
        ]
      }
    ];

    final list1 = EBList(
        x: 0.0,
        y: 0.0,
        height: 8.0,
        collection: EBDatabase.collections["Photos"],
        directives: dir);
    list1.title = "ParentGroups with Cells";
    list1.useGrid = false;
    list1.allowRowMove = true;
    //EBAppController.inListEditMode = true;

    final list2 = EBList(
        x: 0.0,
        y: 5.0,
        height: 8.0,
        collection: EBDatabase.collections["Photos"],
        directives: dir);
    list2.title = "ParentGroups with grid";
    list2.useGrid = true;
    list2.allowRowMove = true;
    //EBAppController.inListEditMode = true;

    return [list1, list2];
  }
}
