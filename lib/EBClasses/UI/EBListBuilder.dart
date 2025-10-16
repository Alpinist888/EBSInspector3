//
// This class generates Widgets for EBList:
//  - generateNavBar()
//  - generateListWidgets
//  - generateCellDataRowWidgets
//  - generateCellDataRowWidget
//  - generateGridHeadingRowWidget
//  - generateGridFilterRow1Widget
//  - generateGridFilterRow2Widget
//  - generateGridDataRowWidgets
//  - generateGridDataRowWidget
//  - generateGroupRow

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

// import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../extensions.dart';
import '../../widgets/alert.dart';
import '../../widgets/confirm.dart';
import '../Compiler/EBCompile.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Database/EBDatabase.dart';
import '../Database/EBQuery.dart';
import '../Images/EBPhoto.dart';
import '../Images/EBStorage.dart';
import '../Other/EBAppController.dart';
import '../Other/EBReportViewer.dart';
import '../Other/EBUtil.dart';
import '../form_control_widgets/checkbox.dart';
import '../form_control_widgets/combobox.dart';
import 'EBExecute.dart';
import 'EBForm.dart';
import 'EBList.dart';

class EBListBuilder {
  EBListBuilder(EBList l) {
    list = l;
  }
  late EBList list;
  late Function reload;
  static int nextKey = 0;
  bool photosFromAlbum = false;
  Map<String, Alignment> alignment = {"left": Alignment.centerLeft, "center": Alignment.center, "right": Alignment.centerRight};

  Future<bool> checkOnline(String message) async {
    if (EBDatabase.online && !(await EBUtil.isConnected())) {
      await alert(context: list.context!, title: message, message: "No Internet connection.");
      return false;
    }
    return true;
  }

  Future<List<String>> getPhotos(String source) async {
    EBAppController.context = list.context;
    final photo = EBPhoto();
    EBPhoto.allowMultipleSelect = (source.toLowerCase() != "camera");
    EBPhoto.photoSource = source;
    final photoList = await photo.getPhoto("", true, list.context);
    return photoList;
  }

  Future<void> addPhotoDocuments(List<String> fileList) async {
    if (fileList.isEmpty) return;
    final photos = EBDatabase.collections["Photos"]!;
    final parent = photos.parent!;
    final parentKeyName = parent.keyName;
    final parentKeyValue = parent.selectedRowKey;

    String seq; // Seq for the selected photo row.  Added photos will be inserted after.
    String? insertAfterSeq = "9000";
    String? displayInGroupNumber = "";
    var nNextSeq = 0;
    final bool group1 = "stationOne,erc,travelers, demo, apex".split(",").contains(EBAuth.templateName) ||
        EBAuth.templateName!.startsWith("aquacoast") ||
        EBAuth.templateName!.startsWith("northEast");

    final bool group2 =
        "mte,nrh,bha".split(",").contains(EBAuth.templateName) || EBAuth.templateName!.startsWith("pacint") || EBAuth.templateName!.startsWith("demo");
    if (group1) {
      // Add at end of photos
      insertAfterSeq = "9000";
    } else if (group2) {
      // The group is set to the selected photo or selected group, or "2" if no selection
      displayInGroupNumber = "2";
      if (EBAppController.listGroupSelected.isNotEmpty) {
        // displayInGroupNumber = EBAppController.listGroupSelected.substring(0, 1);
        displayInGroupNumber = EBAppController.listGroupSelected.leadingDigits().toString();
      } else if (photos.selectedRowKey!.isNotEmpty) {
        insertAfterSeq = photos.selectedRow()["@Seq"];
        displayInGroupNumber = photos.selectedRow()["@DisplayInGroupNumber"];
      }
    } else {
      if (photos.selectedRowKey!.isNotEmpty) {
        insertAfterSeq = photos.selectedRow()["@Seq"];
      }
    }
    final s = EBStorage();
    String fn;
    Map<String, dynamic> newRow = {};
    var first = true;
    String? newSelected = "";
    var nImage = 0;

    for (var file in fileList) {
      newRow = photos.rowWithDefaults();
      newRow[photos.keyName!] = EBUtil.generateKey();
      newRow["FileName"] = file;
      newRow["FileNameBackup"] = file;
      newRow[parentKeyName!] = parentKeyValue;
      newRow["@Seq"] = insertAfterSeq! + nNextSeq.toString().padLeft(4, "0");

      fn = file.filenameFromUrl();
      if (EBDatabase.online) newRow["PhotoSize"] = await s.getSize(fn);
      if (displayInGroupNumber != "") {
        newRow["@DisplayInGroupNumber"] = displayInGroupNumber;
        newRow["@GroupNumber"] = displayInGroupNumber;
      }
      debugPrint(
          "==== adding photo $nImage with parent $parentKeyName = $parentKeyValue  ${photos.keyName} = ${newRow[photos.keyName]}  @Seq=${newRow["@Seq"]}");
      await photos.add(newRow as Map<String, String?>);

      if (first) {
        newSelected = photos.selectedRowKey;
        first = false;
      }
      nImage += 1;
      nNextSeq += 1;
    }

    if (!kIsWeb) {
      // A delay is required to allow the listeners to complete when offline
      final isConnected = await EBUtil.isConnected();
      if (!isConnected) await Future.delayed(Duration(seconds: 1 + (nImage / 10).round()));
    }
    await photos.renumber();
    photos.selectedRowKey = newSelected;
    // appController.reloadApp();  Done in renumber
  }

  Widget generateNavBar() {
    // ----- Event handlers
    Function? onLeftTap;
    if (!EBAppController.inModal && list.allowEdit!) {
      onLeftTap = () async {
        if (await checkOnline("Edit is not available")) {
          EBUtil.addBreadcrumb('EBList: Edit ${list.collection!.collectionName}');
          EBAppController.inModal = true;
          EBAppController.inListEditMode = true;
          appController.reloadApp();
          reload();
        }
      };
    }

    if (EBAppController.inListEditMode) {
      onLeftTap = () async {
        EBAppController.inModal = false;
        EBAppController.inListEditMode = false;
        appController.reloadApp();
        reload();
      };
    }

    Future<void> onImportTap() async {
      if (await checkOnline("Photo import is not available")) {
        EBUtil.addBreadcrumb('EBList: Import ${list.collection!.collectionName}');

        final fileList = await getPhotos("import");
        await addPhotoDocuments(fileList);
      }
    }

    Future<void> onCameraTap() async {
      if (await checkOnline("The camera is not available")) {
        EBUtil.addBreadcrumb('EBList: Camera ${list.collection!.collectionName}');

        final fileList = await getPhotos("camera");
        await addPhotoDocuments(fileList);
      }
    }

    Future<void> onUploadTap() async {
      if (await checkOnline("Upload is not available")) {
        EBUtil.addBreadcrumb('EBList: Upload ${list.collection!.collectionName}');

        final fileList = await getPhotos("upload");
        await addPhotoDocuments(fileList);
      }
    }

    Future<void> onAddTap() async {
      if (await checkOnline("Add is not available")) {
        EBUtil.addBreadcrumb('EBList: Add ${list.collection!.collectionName}');

        EBForm.formState = "Add";
        EBForm.formData = {};
        EBForm.isActive = true;
        EBForm.activeCollectionName = list.collection!.collectionName;
        EBAppController.inModal = true;
        if (EBAppController.panView) {
          EBAppController.panViewNotifiers[list.collection!.collectionName].showDetail();
        } else {
          appController.reloadApp();
        }
      }
    }

    final navBarBtns = <Widget>[];

    // Edit or Done on left
    navBarBtns.add(SizedBox(width: 8.0, height: 32)); // Sets height of the navBar. Was 28
    if (list.allowEdit!) {
      final leftText = EBAppController.inListEditMode ? " Done " : " Edit ";
      navBarBtns
          .add(GestureDetector(onTap: onLeftTap as void Function()?, child: Text(leftText, style: TextStyle(fontSize: 24, color: CupertinoColors.activeBlue))));
    }

    // Title
    navBarBtns.add(Expanded(child: Center(child: Text(list.title! + (EBDatabase.online ? "" : "(Offline)")))));

    // Import, Camera, Upload or + on Right
    if (list.allowAdd! && !EBAppController.inListEditMode && !EBAppController.inModal) {
      if (list.addWithImages!) {
        if (kIsWeb) {
          navBarBtns.add(IconButton(icon: Icon(Icons.arrow_upward, color: Colors.blue, size: 24.0), onPressed: onUploadTap as void Function()?));
        } else {
          navBarBtns.add(IconButton(icon: Icon(Icons.photo_album_rounded, color: Colors.blue, size: 24.0), onPressed: onImportTap as void Function()?));
          navBarBtns.add(SizedBox(width: 10.0));
          navBarBtns.add(IconButton(icon: Icon(Icons.camera_alt_rounded, color: Colors.blue, size: 24.0), onPressed: onCameraTap as void Function()?));
        }
      } else {
        final style = TextStyle(fontSize: 32, color: CupertinoColors.activeBlue, fontWeight: FontWeight.normal);
        navBarBtns.add(GestureDetector(onTap: onAddTap as void Function()?, child: Text(" + ", style: style)));
      }
    }
    navBarBtns.add(SizedBox(width: 18.0));
    return SizedBox(width: list.width! * 72.0, child: Row(children: navBarBtns));
  }

  void generateListWidgets() {
    if (list.parentGroups) {
      generateParentGroupsListWidgets();
    } else if (list.fixedGroups) {
      generateFixedGroupsListWidgets();
    } else if (list.useGrid) {
      generateHeadingRowWidget();
      var filterRequested = false;
      for (EBDirective dir in list.gridDirectives) {
        if (dir["filter"]) filterRequested = true;
      }

      if (filterRequested && !list.fixedGroups && !list.parentGroups) {
        generateFilterRow1Widget();
        generateFilterRow2Widget();
        final bt = BorderSide(width: .1, color: Colors.grey);
        final bb = BorderSide(width: .5, color: Colors.grey);
        final bs = BorderSide(width: 1, color: Colors.grey);
        final box = BoxDecoration(color: Colors.grey[500], border: Border(top: bt, bottom: bb, left: bs, right: bs));
        final max = EBDatabase.evaluate("#settings.Preferences.MaxDisplayedRows_#ShortName##")!;
        if (max.isNotEmpty && !max.startsWith("#")) EBList.maxDisplayedRows = int.parse(max);
        var maxRows = EBList.maxDisplayedRows;
        if (maxRows < 10) maxRows = 100;
        final ts = TextStyle(color: Colors.white, fontWeight: FontWeight.normal, fontSize: 12.0);
        String msg;
        final nRows = list.query.filteredRows.length;
        if (nRows > maxRows) {
          msg = "$maxRows of ${list.query.filteredRows.length} rows";
        } else {
          msg = "${list.query.filteredRows.length} rows";
        }
        if (nRows > 10) {
          list.topRowWidgets.add(Row(children: [
            Container(
              width: list.width! * 72.0,
              height: 18,
              decoration: box,
              child: Padding(padding: EdgeInsets.only(top: 2.0, right: 10.0), child: Text(msg, style: ts, textAlign: TextAlign.right)),
            )
          ]));
        }
      }
      list.topRowWidgets.add(Divider(height: 1, color: Colors.black));

      generateGridDataRowWidgets();
    } else {
      generateCellDataRowWidgets();
    }
  }

  void generateParentGroupsListWidgets() {
    final p = list.collection!.parent!;
    final parentQuery = EBQuery(list.collection!.parent!.collectionName);
    parentQuery.loadRowsForParent();
    parentQuery.sortOnText("@Seq", true);
    final saveSelectedParentKey = p.selectedRowKey;
    final saveSelectedRowKey = list.collection!.selectedRowKey;

    if (list.useGrid) generateHeadingRowWidget();
    list.displayedRows = [];

    for (var parentRow in parentQuery.rows) {
      p.selectedRowKey = parentRow[p.keyName];
      list.displayedRows.add({"RowType": "Group", "ParentID": p.selectedRowKey});
      generateGroupRowWidget("");

      for (var childRow in list.query.rows) {
        if (childRow[p.keyName] == p.selectedRowKey) {
          if (list.useGrid) {
            generateGridDataRowWidget(childRow, saveSelectedRowKey);
          } else {
            generateCellDataRowWidget(childRow, saveSelectedRowKey);
          }

          list.displayedRows.add({
            "RowType": "Data",
            "ParentID": p.selectedRowKey,
            "@Seq": childRow["@Seq"],
            "Used": childRow["Used"],
            "RowID": childRow[list.collection!.keyName]
          });
        }
      }
    }
    p.selectedRowKey = saveSelectedParentKey;
    list.collection!.selectedRowKey = saveSelectedRowKey;
  }

  void generateFixedGroupsListWidgets() {
    final firstGroupNumber = list.collection!.groups!.split(",")[0].leadingDigits().toString();

    for (var row in list.query.rows) {
      if (!row.containsKey("@DisplayInGroupNumber")) {
        row["@DisplayInGroupNumber"] = firstGroupNumber;
        list.collection!.update(row);
      }
      if (!row.containsKey("@GroupNumber")) {
        row["@GroupNumber"] = firstGroupNumber;
        list.collection!.update(row);
      }
    }

    if (list.useGrid) generateHeadingRowWidget();
    list.displayedRows = [];
    final saveSelectedRowKey = list.collection!.selectedRowKey;
    int lastGroupNumber;
    var groupNames = list.collection!.groups;
    if (list.collection!.groupsOverride.isNotEmpty) groupNames = list.collection!.groupsOverride;
    for (var groupName in groupNames!.split(",")) {
      lastGroupNumber = groupName.leadingDigits();
      list.displayedRows.add({"RowType": "Group", "@GroupNumber": lastGroupNumber.toString()});
      EBDatabase.defineVars["#ListGroupName#"] = groupName;
      generateGroupRowWidget(groupName);

      for (var row in list.query.rows) {
        if (row["@DisplayInGroupNumber"]!.leadingDigits() == lastGroupNumber) {
          if (list.useGrid) {
            generateGridDataRowWidget(row, saveSelectedRowKey);
          } else {
            generateCellDataRowWidget(row, saveSelectedRowKey);
          }

          list.displayedRows.add({
            "RowType": "Data",
            "@Seq": row["@Seq"],
            "RowID": row[list.collection!.keyName],
            "@DisplayInGroupNumber": lastGroupNumber.toString(),
            "InspectionNumber": row["InspectionNumber"],
            "@GroupNumber": row["@GroupNumber"],
            "Used": row["Used"]
          });
        }
      }
    }
    list.collection!.selectedRowKey = saveSelectedRowKey;
  }

  void generateCellDataRowWidgets() {
    list.collection!.countChildRows();
    final saveSelectedRowKey = list.collection!.selectedRowKey;
    var nRows = 0;
    for (var row in list.query.filteredRows) {
      nRows += 1;
      //if (nRows == 1) generateCellDataRowWidget(row, saveSelectedRowKey);
      generateCellDataRowWidget(row, saveSelectedRowKey);
    }
    list.collection!.selectedRowKey = saveSelectedRowKey;

    EBAppController.context = list.context;
  }

  Future<void> loadNewTemplate() async {
    // loadNewTemplate loads a template when there are multiple templates - RAM, MRGNB, PacInt.
    // The main template (roofasset) has the Templates collection, menu and form.
    // The form must contain field LoadTemplate=Yes
    // The Templates directives from the master template (collection, appMenu and TemplateSV) are merged into the loaded template.
    // When further templates are loaded, these same directives are extracted and merged with the new template.
    // The templates SplitView (SplitView, List and Form) must be merged at the end.

    if (!EBDatabase.collections["Templates"]!.selectedRow().containsKey("LoadTemplate")) return;
    if (EBDatabase.collections["Templates"]!.selectedRow()["LoadTemplate"] != "Yes") return;

    var databaseLine = "";
    var appMenuLine = "";
    var templateSV = "";
    var retainTheRest = false;
    for (var line in EBAppController.templateSource!.split("\n")) {
      if (line.toLowerCase().contains("<collection ") && line.contains("Templates")) {
        databaseLine = line;
      } else if (line.toLowerCase().contains("<menuitem ") && line.contains("Templates ")) {
        appMenuLine = line;
      } else if (line.toLowerCase().contains("<templatesplitview>")) {
        templateSV = "$line\n";
        retainTheRest = true;
      } else if (retainTheRest) {
        templateSV += "$line\n";
      }
    }

    // Merge the Templates directives into the new template
    final templateID = list.collection!.selectedRow()["TemplateID"];
    EBAuth.templateName = templateID;
    EBStorage.bucketName = templateID;
    final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(templateID);
    final templateDoc = await fsTemplate.get();
    String templateSource = templateDoc.data()![EBAuth.templateSourceField];
    templateSource = templateSource.replaceAll("<Database>", "<Database>\n$databaseLine");
    templateSource = templateSource.replaceAll("<AppMenu>", "<AppMenu>\n$appMenuLine");
    templateSource = templateSource += "\n$templateSV";
    await EBCompile.compile(templateSource);
    //  Clear and load the database
    final dbDirectives = EBAppController.compiledTemplate["Database"]!;
    await EBDatabase.initialize(dbDirectives);
    await EBDatabase.load();
    EBDatabase.collections["Templates"]!.selectedRowKey = templateID;

    // // Set #OfflineDatabase#
    // if (!kIsWeb) {
    //   EBStorage s = EBStorage();
    //   List<String> offlineApps = await s.getFileListFromConfig();
    //   bool offlineExists = offlineApps.contains("$templateID.config");
    //   EBDatabase.defineVars["#OfflineDatabase#"] = offlineExists? "Yes": "No";

    //   if (offlineExists) {
    //     await EBDatabase.sqfLite.open();
    //   }
    // }
  }

  void generateCellDataRowWidget(Map<String, String?> row, String? saveSelectedRowKey) {
    list.onSelect = () async {
      if (list.selectTrace) EBUtil.directiveAddBreadcrumb("Cell Row Select");
      EBAppController.listGroupSelected = "";

      list.collection!.selectedRowKey = row[list.collection!.keyName];
      list.collection!.clearChildSelectedRows();

      // Load the template if there are multiple templates
      if (list.collection!.collectionName == "Templates" && EBAuth.templateName != "sysAdmin") {
        await loadNewTemplate();
      }

      if (list.collection!.childOndemandLoading) {
        final listRow = list.collection!.selectedRow();
        final keyName = list.collection!.keyName;
        final keyValue = listRow[keyName];

        // Check if child documents for the select document have been loaded.
        if (!list.collection!.childOndemandDocumentsLoaded.contains(keyValue)) {
          await list.collection!.child!.loadAndListen("", "", keyValue!);
          if (list.collection!.child!.isParent) {
            if (list.collection!.child!.rows.isNotEmpty) {
              // Only ILD uses the following code. Comments refer to ILD collections
              for (int iRow = 0; iRow < list.collection!.child!.rows.length; iRow++) {
                // Repeat for each Area
                final Map<String, String?> row = list.collection!.child!.rows[iRow];
                final keyName2 = list.collection!.child!.keyName;
                final keyValue2 = row[keyName2];
                if (!list.collection!.child!.childOndemandDocumentsLoaded.contains(keyValue2)) {
                  // Load the Photos for the Area if not already loaded.
                  await list.collection!.child!.child!.loadAndListen("", "", keyValue2!);
                  list.collection!.child!.childOndemandDocumentsLoaded.add(keyValue2);
                }
              }
            }
          }

          list.collection!.childOndemandDocumentsLoaded.add(keyValue);
        }
      }

      // If this is a child collection, position the parent
      if (list.collection!.isChild) {
        final keyName = list.collection!.parent!.keyName;
        list.collection!.parent!.selectedRowKey = list.collection!.selectedRow()[keyName];
      }

      ///await list.collection.setImageSize();
      appController.reloadApp();
    };

    if (EBAppController.inModal) list.onSelect = null;
    final isSelected = (row[list.collection!.keyName] == saveSelectedRowKey);
    list.collection!.selectedRowKey = row[list.collection!.keyName];
    EBDatabase.collections[list.collection!.collectionName]!.selectedRowKey = row[list.collection!.keyName];

    EBExecute.init();
    EBExecute.cursor = {"x": .1, "y": .1};
    EBExecute.renderingWidth = list.width;
    EBExecute.generatingList = true; // Causes buttons to be generated, which are otherwise only generated in form edit mode.
    EBDatabase.defaultCollectionName = list.collection!.collectionName;
    EBList.rowColor = Colors.white;
    EBExecute.processFormDirectives(list.cellDirectives!);
    EBExecute.generatingList = false;
    if (EBAppController.inListEditMode && list.allowDelete!) {
      final id = list.collection!.selectedRowKey;
      EBExecute.ctls.add(Padding(
          padding: EdgeInsets.only(left: list.width! * 72.0 - 60.0, top: 0.0), //list.width - 60.0
          child: IconButton(
            icon: Icon(Icons.delete_forever_outlined, color: Colors.red, size: 24.0), //semanticLabel: "Sort Ascending")]
            onPressed: () async {
              if (await checkOnline("Delete is not available")) {
                EBUtil.addBreadcrumb('EBList: Delete ${list.collection!.collectionName}');

                final msg = list.collection!.collectionName.removeLast().toLowerCase();

                if (list.allowDeleteIfEmpty!.isNotEmpty) {
                  if (list.collection!.childCount(id) > 0) {
                    await alert(context: list.context!, title: "DELETE NOT ALLOWED", message: list.allowDeleteIfEmpty);
                    return;
                  }
                }
                if (await confirm(context: list.context!, title: "DELETE REQUESTED", message: "Please confirm $msg should be deleted")) {
                  await list.collection!.delete({list.collection!.keyName!: id});
                  if (list.collection!.collectionName == "Photos") {
                    await list.collection!.renumber();
                  }
                  list.collection!.selectedRowKey = "";
                  appController.reloadApp();
                }

                // await list.collection.delete({list.collection.keyName: id});
                // if (list.collection.collectionName == "Photos") list.collection.renumber();
                // appController.reloadApp();
              }
            },
          )));
    } else if (isSelected && EBAppController.panView) {
      EBExecute.ctls.add(Padding(
          padding: EdgeInsets.only(left: list.width! * 72.0 - 60.0, top: 0.0), // -10
          child: IconButton(
            icon: Icon(Icons.chevron_right, color: Colors.black, size: 24.0), //semanticLabel: "Sort Ascending")]
            onPressed: () {
              EBAppController.panViewNotifiers[list.collection!.collectionName].showDetail();
            },
          )));
    }

    final listKey = EBListBuilder.nextKey.toString();
    EBListBuilder.nextKey += 1;
    list.rowWidgets.add(GestureDetector(
        key: Key(listKey),
        onTap: list.onSelect as void Function()?,
        child: Container(
            width: list.width! * 72.0,
            height: list.cellHeight! * 72.0,
            decoration: BoxDecoration(color: isSelected ? list.selectedRowColor : EBList.rowColor), // Colors.white),
            child: Stack(children: EBExecute.ctls))));
    EBDatabase.defaultCollectionName = "";
  }

  void generateHeadingRowWidget() {
    final headingColumns = <Widget>[];
    final box = BoxDecoration(color: Colors.black, border: Border.all(color: Colors.black)); // greyColor.fromARGB(100, 200, 200, 200)
    var iColumn = 0;

    for (EBDirective dir in list.gridDirectives) {
      if (list.collection!.userFilters1.length < iColumn + 1) {
        list.collection!.userFilters1.add("");
        list.collection!.filterComboBoxControllers.add(TextEditingController(text: ""));
      }
      if (list.collection!.userFilters2.length < iColumn + 1) list.collection!.userFilters2.add("");
      final currentColumn = iColumn;

      final thisColumn = dir["data"].toString().removeReference().replaceAll("#ShortName#", EBDatabase.defineVars["#ShortName#"]!);
      IconData? sortIndicator;
      if (thisColumn == list.collection!.userSortField && dir["sort"]) {
        sortIndicator = list.collection!.userSortAscending ? Icons.arrow_downward : Icons.arrow_upward;
      }
      var ts = TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12.0);
      Function? onSortTap;
      if (dir["sort"] && !EBAppController.inModal) {
        ts = TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13.0,
            decoration: TextDecoration.underline,
            decorationThickness: 2,
            decorationColor: Colors.white);
        onSortTap = () {
          // If same column, reverse the sort, otherwise it is ascending

          final requestedColumn = dir["data"].toString().removeReference().replaceAll("#ShortName#", EBDatabase.defineVars["#ShortName#"]!);
          if (requestedColumn == list.collection!.userSortField) {
            list.collection!.userSortAscending = !list.collection!.userSortAscending;
          } else {
            list.collection!.userSortAscending = true;
          }

          list.collection!.userSortField = requestedColumn;
          reload();
        };
      }

      headingColumns.add(GestureDetector(
        onTap: onSortTap as void Function()?,
        child: Container(
          width: dir["width"] * 72.0,
          height: 35,
          decoration: box,
          child: Row(children: [
            Flexible(
                child: Container(
                    padding: EdgeInsets.all(2), // alignment: alignment[dir["align"]],
                    child: Text(dir["heading"], style: ts))),
            Icon(sortIndicator, color: Colors.white, size: 14.0)
          ] //semanticLabel: "Sort Ascending")]
              ),
        ),
      ));
      iColumn += 1;
    }
    final listKey = EBListBuilder.nextKey.toString();
    EBListBuilder.nextKey += 1;
    list.topRowWidgets.add(Row(key: Key(listKey), children: headingColumns));
  }

  void generateFilterRow1Widget() {
    int currentColumn;

    //Function onChange = (String text) {userFilters[currentColumn] = text;  setState((){{);
    final filterRow = <Widget>[];

    final bs1 = BorderSide(width: 1.0, color: Colors.black);
    final bs2 = BorderSide(width: 2.0, color: Colors.black);
    final box = BoxDecoration(color: Colors.grey[100], border: Border(left: bs1, right: bs1, bottom: bs2));

    var iColumn = 0;
    for (EBDirective dir in list.gridDirectives) {
      final currentColumn = iColumn;
      Widget filterInput = Text("");
      if (dir["filter"] && !EBAppController.inModal) {
        //list.filterComboBoxControllers[currentColumn].text = list.userFilters1[currentColumn];
        final autofocus = (currentColumn == list.collection!.filterComboxFocus);
        filterInput = CupertinoTextField(
            autofocus: autofocus,
            controller: list.collection!.filterComboBoxControllers[currentColumn],
            onChanged: (value) {
              list.collection!.userFilters1[currentColumn] = value;
              list.collection!.filterComboxFocus = currentColumn;
              appController.reloadApp();
            });
      }

      filterRow.add(Container(
          width: dir["width"] * 72.0,
          height: 35,
          padding: EdgeInsets.all(2),
          decoration: box, //alignment: alignment[dir["align"]
          child: filterInput));
      iColumn += 1;
    }
    final listKey = EBListBuilder.nextKey.toString();
    EBListBuilder.nextKey += 1;
    list.topRowWidgets.add(Row(key: Key(listKey), children: filterRow));
  }

  void generateFilterRow2Widget() {
    int currentColumn;
    final filterRow = <Widget>[];
    final bs1 = BorderSide(width: 1.0, color: Colors.black);
    final bs2 = BorderSide(width: 2.0, color: Colors.black);
    final box = BoxDecoration(color: Colors.grey[100], border: Border(left: bs1, right: bs1, bottom: bs2));

    var iColumn = 0;
    for (EBDirective dir in list.gridDirectives) {
      final currentColumn = iColumn;
      Widget filterSelect = Text("");
      if (dir["filter"] && !EBAppController.inModal) {
        final fieldName = dir["data"].toString().removeReference().replaceAll("#ShortName#", EBDatabase.defineVars["#ShortName#"]!);
        final selectList = <String>[""];
        if (dir["filterselectoptions"].length > 0) {
          for (String item in dir["filterselectoptions"].split(",")) {
            selectList.add(item.trim());
          }
        } else {
          final selectList1 = List<String>.from(list.query.getSelectList(fieldName));

          for (var item in selectList1) {
            selectList.add(item);
          }
        }
        var currentValue = list.collection!.userFilters2[currentColumn]; // "All"
        if (currentValue == "") currentValue = ""; // "All"
        filterSelect = ComboBox(0.0, 0.0, selectList, currentValue, (String text) {
          list.collection!.userFilters2[currentColumn] = text;
          reload();
        });
      }

      filterRow.add(Container(
          width: dir["width"] * 72.0,
          height: 32,
          padding: EdgeInsets.all(2),
          decoration: box, //alignment: alignment[dir["align"]
          child: filterSelect));
      iColumn += 1;
    }
    final listKey = EBListBuilder.nextKey.toString();
    EBListBuilder.nextKey += 1;
    list.topRowWidgets.add(Row(key: Key(listKey), children: filterRow));
  }

  void generateGridDataRowWidgets() {
    list.collection!.countChildRows();
    final saveSelectedRowKey = list.collection!.selectedRowKey;
    var listLineNumber = 1;
    var nRows = 0;
    list.collection!.countChildRows();
    for (var row in list.query.filteredRows) {
      nRows += 1;
      if (nRows > EBList.maxDisplayedRows) break;
      row["ListLineNumber"] = (listLineNumber++).toString();
      //row["ChildCountNumber"] = list.collection.childCount(row[list.collection.keyName]).toString();
      row["ChildCountNumber"] = list.collection!.childRowCounts[row[list.collection!.keyName]].toString();
      generateGridDataRowWidget(row, saveSelectedRowKey);
    }
    list.collection!.selectedRowKey = saveSelectedRowKey;
  }

  void generateGridDataRowWidget(Map<String, String?> row, String? saveSelectedRowKey) {
    list.onSelect = () async {
      if (list.selectTrace) EBUtil.directiveAddBreadcrumb("Grid Row Select");
      list.collection!.selectedRowKey = row[list.collection!.keyName];
      if (list.collection!.keyName == 'ReportViewerID') {
        unawaited(Loader.showLoader(list.context!, message: "Please wait while report loads"));
      }
      list.collection!.clearChildSelectedRows();

      // Load the template if there are multiple templates
      if (list.collection!.collectionName == "Templates" && EBAuth.templateName != "sysAdmin") {
        await loadNewTemplate();
      }

      // Select the Projects parent row if this is the Inspections grid.
      // if (list.collection.collectionName == "Inspections" && EBDatabase.collections.keys.contains("Projects")) {
      //   debugPrint("--- Grid row select ${list.collection.collectionName}");
      //   EBDatabase.collections["Projects"].selectedRowKey = row[list.collection.parent.keyName];
      // }

      if (list.collection!.childOndemandLoading) {
        final listRow = list.collection!.selectedRow();
        final keyName = list.collection!.keyName;
        final keyValue = listRow[keyName];
        // Check if child documents for the selected document have been loaded.
        if (!list.collection!.childOndemandDocumentsLoaded.contains(keyValue)) {
          // Comments are for ILD with collections Inspections --> Areas --> Photos
          await list.collection!.child!.loadAndListen("", "", keyValue!); // Load Areas
          if (list.collection!.child!.isParent) {
            // Only true for ILD. Areas is parent
            if (list.collection!.child!.rows.isNotEmpty) {
              // If there are areas
              for (int iRow = 0; iRow < list.collection!.child!.rows.length; iRow++) {
                // For each Area
                final Map<String, String?> row = list.collection!.child!.rows[iRow]; // G
                final keyName2 = list.collection!.child!.keyName;
                final keyValue2 = row[keyName2];
                if (!list.collection!.child!.childOndemandDocumentsLoaded.contains(keyValue2)) {
                  // Load the Photos for the Area if not already loaded.
                  await list.collection!.child!.child!.loadAndListen("", "", keyValue2!);
                  list.collection!.child!.childOndemandDocumentsLoaded.add(keyValue2);
                }
              }
            }
          }

          list.collection!.childOndemandDocumentsLoaded.add(keyValue);
        }
      }

      // If this is a child collection, position the parent
      if (list.collection!.isChild) {
        final keyName = list.collection!.parent!.keyName;
        list.collection!.parent!.selectedRowKey = list.collection!.selectedRow()[keyName];
      }
      await list.collection!.setImageSize();

      ///print("${DateTime.now()} EBList reloadApp()");
      appController.reloadApp();
    };
    if (EBAppController.inModal) list.onSelect = null;
    final isSelected = row[list.collection!.keyName] == saveSelectedRowKey;
    final columnWidgets = <Widget>[];
    final bs = BorderSide(width: .5, color: Colors.grey);
    final box = BoxDecoration(border: Border(left: bs, right: bs, bottom: bs), color: isSelected ? list.selectedRowColor : Colors.white);

    var nColumn = 0;
    final nColumns = list.gridDirectives.length;
    Widget columnWidget;
    for (EBDirective dir in list.gridDirectives) {
      final key = dir["data"].toString().removeReference().replaceAll("#ShortName#", EBDatabase.defineVars["#ShortName#"]!);
      //if (key == "RowType") continue;
      var text = row[key];
      if (dir.containsKey("blankforno")) {
        if (dir["blankforno"] && text == "No") text = "";
      }
      text ??= "";
      if (dir["url"].toString().isNotEmpty) {
        columnWidget = GestureDetector(
            onTap: () {
              // launch(row[dir["url"]]);
              launchUrl(Uri.parse("file:///Users/jimmaybee"));
            },
            child: Text(text, style: TextStyle(overflow: TextOverflow.ellipsis, decoration: TextDecoration.underline)));
      } else {
        if (dir["editable"] && EBAppController.inListEditMode) {
          print("e1");
          print("=== Selected = xx${list.collection!.selectedRowKey}xx");
          print("e2");
          final name = "${row["ProjectID"]!}_${dir["data"].replaceAll("#ShortName#", EBDatabase.defineVars["#ShortName#"])}_ListColumn";
          final checked = (text == "Yes");
          final updateDatabase = true;
          print("${row.keys}");
          print("ID = ${row["ProjectID"]}");
          //log("{row.keys}");
          //columnWidget = checkBox(0.0, 0.0, checked, name, false, updateDatabase);
          columnWidget = CheckBox(
              x: 0.0, y: 0.0, value: checked, name: name, disabled: false, updateDatabase: false, updateCollectionName: "", updateKeyValue: "", clear: "");
        } else {
          nColumn += 1;
          if (!dir.containsKey("wrap")) dir["wrap"] = false;
          columnWidget = Text(text);
          if (!dir["wrap"]) columnWidget = Text(text, style: TextStyle(overflow: TextOverflow.ellipsis));
        }
      }
      ////debugPrint("=== 9 ${DateTime.now()}");
      if (nColumn == nColumns && EBAppController.inListEditMode && list.allowDelete!) {
        final id = row[list.collection!.keyName];
        final Widget deleteWidget = Padding(
            padding: EdgeInsets.only(left: dir["width"] * 72.0 - 60.0, top: 0.0),
            child: IconButton(
              icon: Icon(Icons.delete_forever_outlined, color: Colors.red, size: 24.0), //semanticLabel: "Sort Ascending")]
              onPressed: () async {
                if (await checkOnline("Delete is not available")) {
                  final msg = list.collection!.collectionName.removeLast().toLowerCase();

                  if (list.allowDeleteIfEmpty!.isNotEmpty) {
                    if (list.collection!.childCount(id) > 0) {
                      await alert(context: list.context!, title: "DELETE NOT ALLOWED", message: list.allowDeleteIfEmpty);
                      return;
                    }
                  }
                  if (EBAppController.developerMode) {
                    final action = await confirmWithAll(context: list.context!, title: "DELETE REQUESTED", message: "Please confirm $msg should be deleted");
                    if (action == "Yes") {
                      await list.collection!.delete({list.collection!.keyName!: id});
                      if (list.collection!.collectionName == "Photos") await list.collection!.renumber();
                      appController.reloadApp();
                    } else if (action == "All") {
                      final nDeleteRows = list.query.filteredRows.length;

                      if (await confirm(context: list.context!, title: "DELETE ALL ROWS", message: "Please confirm that $nDeleteRows rows should be deleted")) {
                        final deleteKeys = <String?>[];
                        for (var row in list.query.filteredRows) {
                          deleteKeys.add(row[list.collection!.keyName]);
                        }
                        final deleteRow = <String, String?>{};
                        for (var key in deleteKeys) {
                          deleteRow[list.collection!.keyName!] = key;
                          await list.collection!.delete(deleteRow);
                        }
                        appController.reloadApp();
                      }
                    }
                  } else {
                    if (await confirm(context: list.context!, title: "DELETE REQUESTED", message: "Please confirm $msg should be deleted")) {
                      await list.collection!.delete({list.collection!.keyName!: id});
                      if (list.collection!.collectionName == "Photos") await list.collection!.renumber();
                      appController.reloadApp();
                    }
                  }
                }
              },
            ));
        columnWidget = Stack(children: [Text(text), deleteWidget]);
      }

      columnWidgets.add(Container(
          width: dir["width"] * 72.0,
          height: list.gridRowHeight! * 72.0,
          padding: EdgeInsets.all(2), //Text(text),
          decoration: box,
          //alignment: alignment[dir["align"]],
          child: columnWidget));
    }

    final listKey = EBListBuilder.nextKey.toString();
    EBListBuilder.nextKey += 1;

    void onDblTap() {
      EBDatabase.collections["Projects"]!.selectedRow()["Active"] = "Yes";
    }

    ////debugPrint("=== 10 ${DateTime.now()}");
    list.rowWidgets
        .add(GestureDetector(key: Key(listKey), onTap: list.onSelect as void Function()?, child: Row(children: columnWidgets))); //onDoubleTap: onDblTap,
  }

  void generateGroupRowWidget(String groupName) {
    void tapCheck() {
      appController.reloadApp();
      EBAppController.listGroupSelected = groupName;
      list.collection!.selectedRowKey = "";
    }

    EBExecute.init();
    EBExecute.cursor = {"x": .1, "y": .1};
    EBExecute.processFormDirectives(list.groupRowDirectives!);
    var box = BoxDecoration(border: Border.all(color: Colors.grey), color: Colors.grey);
    if (groupName == EBAppController.listGroupSelected) box = BoxDecoration(border: Border.all(color: Colors.grey[200]!), color: Colors.grey[700]);

    final Widget groupRowWidget = Container(
        width: (list.width! - list.listMargins * 2) * 72,
        height: list.groupRowHeight! * 72.0,
        padding: EdgeInsets.all(2),
        decoration: box,
        //child: Text("Group", style: TextStyle(color: Colors.white))
        child: Stack(children: EBExecute.ctls));

    final listKey = EBListBuilder.nextKey.toString();
    EBListBuilder.nextKey += 1;

    //list.rowWidgets.add(Row(key: Key(listKey), children: [groupRowWidget]));
    list.rowWidgets.add(GestureDetector(key: Key(listKey), onTap: tapCheck, child: Row(key: Key(listKey), children: [groupRowWidget])));
  }
}
