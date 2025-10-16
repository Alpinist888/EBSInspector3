// @formatter:off

import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:validators/validators.dart';

import '../../extensions.dart';
import '../Compiler/EBTypes.dart';
import '../Images/EBStorage.dart';
import '../Other/EBAppController.dart';
import '../Other/EBUtil.dart';
import 'EBAuth.dart';
import 'EBDatabase.dart';
import 'EBQuery.dart';

class EBCollection extends ChangeNotifier {
  // METHODS:
  // --------
  //  EBCollection       - (collectionName, keyName, keyPrefix, sequence, [parent]), creates object, sets parent properties, sets child properties for the parent.
  //  addWithKey(row)    - Adds a row using an object t                                                                                                                                                                                                     hat contains key values.
  //  add(row)           - Adds a row, setting primary and foreign keys.  Key value of added row is returned.
  //  add2(row)          - Updates in-memory data.
  //  update(row)        - Updates a row.  Key value is provided with the row.
  //  update2(row)       - Updates in-memory data.
  //  delete()           - Deletes a row. Key value is provided with the row.
  //  delete2()          - Updates in-memory data.
  //  listProperties()   - List all properties
  //  list()             - List all rows.
  //
  //  NOTES: If the app is running with Firestore, then add, update and delete update Firestore,
  //         then add2, update2 and delete2 update the in-memory data (rows) in response to the listener events
  //         that are triggered for both local and remote operations.
  //         If the app is running in-memory only, then the add, update and delete methods invoke the add2, update2 and delete2 methods.

  EBCollection(
      {required this.collectionName,
      required this.keyName,
      required this.keyPrefix,
      required this.sequence,
      this.parent,
      this.selected,
      required this.from,
      this.database,
      this.groups,
      this.logFile,
      this.onlineOnly}) {
    // Set defaults for parent properties - If a child object is instantiated, these will be updated
    isParent = false;
    child = null;
    isChild = false;
    if (parent != null) {
      isChild = true;
      parent!.isParent = true;
      parent!.child = this;
    }
    var dbName = EBAuth.templateName;
    if (database == null) {
      dbName = EBAuth.templateName;
    } else if (database!.isNotEmpty) {
      dbName = database;
    }

    if (groups!.isNotEmpty) {
      groupNames = {};
      var groupsToBeUsed = groups;
      if (collectionName == "Photos") {
        groupsOverride = "";
        groupsToBeUsed = groupsOverride;
      }
      for (var groupName in groupsToBeUsed!.split(",")) {
        final iGroup = groupName.leadingDigits();
        groupNames[iGroup] = groupName;
      }
    }
    rows = [];
    if (EBDatabase.online) {
      //  appData/authentication/users
      //  templates
      if (dbName == "templates" && (EBAuth.templateName == "sysAdmin" || EBAuth.templateName == "devTools")) {
        fsCollection = FirebaseFirestore.instance.collection(collectionName.toLowerCase());
      } else if (dbName == "directives") {
        fsCollection = FirebaseFirestore.instance.collection("directives");
      } else if (dbName == "dirtests") {
        fsCollection = FirebaseFirestore.instance.collection("dirtests");
        //} else if (dbName == "tasks") {
        //  fsCollection = FirebaseFirestore.instance.collection("tasks");
        // } else if (dbName == "devProjects") {
        //   fsCollection = FirebaseFirestore.instance.collection("devProjects");
        // } else if (dbName == "devTests") {
        //   fsCollection = FirebaseFirestore.instance.collection("devTests");
      } else if (dbName == "exportLogs") {
        fsCollection = FirebaseFirestore.instance.collection("exportLogs");
      } else if (dbName == "metrics") {
        fsCollection = FirebaseFirestore.instance.collection("metrics");
      } else if (dbName == "deviceTemplates") {
        fsCollection = FirebaseFirestore.instance.collection("deviceTemplates");
      } else {
        if (logFile!) {
          fsCollection = FirebaseFirestore.instance.collection("appLog").doc(dbName).collection(collectionName.toLowerCase());
        } else {
          fsCollection = FirebaseFirestore.instance.collection("appData").doc(dbName).collection(collectionName.toLowerCase());
          fsTransactionLog = FirebaseFirestore.instance.collection("appLog").doc(dbName).collection(collectionName.toLowerCase());
        }
      }
    }
  }
  // PROPERTIES:
  final String collectionName;
  final String? keyName; // The primary key name.
  final String? keyPrefix; // Prefix assigned to new rows by add() method.
  final String? sequence;
  String? selected = "";
  final String? from;
  EBDirectives filterDirectives = [];
  final String? database;
  final String? groups;
  final bool? logFile;
  final bool? onlineOnly;

  String groupsOverride = "";
  late Map<int, String> groupNames;
  bool batchUpdateActive = false;
  Map<String, Map<String, String?>> batchRows = {};

  // Parent child properties - set by constructor
  late bool isChild;
  EBCollection? parent; // The parent EBCollection
  late bool isParent;
  EBCollection? child; // The child EBCollection - set when the child is instantiated

  // Firestore collection - Used if EBDatabase.online
  CollectionReference<EBDirective>? fsCollection;
  CollectionReference<EBDirective>? fsTransactionLog;

  // Properties set during usage
  List<Map<String, String?>> rows = []; // Filtered rows in the collection.
  String? selectedRowKey; // primary key of the selected row
  String? savedSelectedRowKey;
  Map<String, String?> lastAddedRow = {};
  EBDirective optionLists = {};
  List<String> userFilters1 = [];
  List<String> userFilters2 = [];
  String? userSortField = "";
  bool userSortAscending = true;
  List<TextEditingController> filterComboBoxControllers = [TextEditingController(text: "")];
  int filterComboxFocus = 0;
  Map<String, int> childRowCounts = {};

  List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>> firestoreListeners = [];
  bool childOndemandLoading = false;
  List<String> childOndemandDocumentsLoaded = [];

  Future<void> loadAndListen(String shard1, String shard2, String parentKey) async {
    if (shard1.isEmpty && shard2.isEmpty) {
      shard1 = "0"; // Reset to get all documents
      shard2 = "{";
    }
    var query = fsCollection!.where(FieldPath.documentId, isGreaterThanOrEqualTo: shard1).where(FieldPath.documentId, isLessThan: shard2);
    if (parentKey.isNotEmpty) {
      query = query.where(parent!.keyName!, isEqualTo: parentKey);
      debugPrint("****** EBCollection.loadAndListen where added ???  $collectionName  $parentKey ");
    }

    if ((collectionName == "Accounts" || collectionName == "Users") && EBAuth.templateName != "sysAdmin") {
      query = query.where("AccountID", isEqualTo: EBAuth.accountName);
    }

    if (collectionName == "ReportViewers" && EBAuth.templateName == "reportViewer") {
      debugPrint("==== Client name=${EBAuth.userCredentials["ClientName"]}");
      query = query.where("ClientName", isEqualTo: EBAuth.userCredentials["ClientName"]);
    }

    // A Completer object is used to complete the initial document loading.
    var nRows = 0;
    final loadRows = Completer<void>();
    late StreamSubscription<QuerySnapshot<Map<String, dynamic>>> listener;
    listener = query.snapshots().listen((querySnapshot) async {
      Map<String, String?> row;

      for (final change in querySnapshot.docChanges) {
        row = {};
        var nRow = 0;
        final nTotal = change.doc.data()!.length;
        for (String? key in change.doc.data()!.keys) {
          if (key!.contains(".")) continue;
          if (change.doc.data()![key] is! String) {
            //debugPrint(
            //    "=== loadAndListen Not a String ${collection!.collectionName} ID=${change.doc.data()![collection!.keyName]})  field=$key\ndata=${change.doc.data()![key]}");
          } else {
            try {
              row[key] = change.doc.get(key);
              nRow += 1;
            } catch (e) {
              debugPrint("==== Error:\n----- e= $e\n----- key=$key\n----- var=${change.doc.get(key)}");
            }
          }
        }

        if (loadRows.isCompleted) {
          // This is listener event after the initial loading.
          if (change.type == DocumentChangeType.added) {
            add2(row);
          } else if (change.type == DocumentChangeType.modified) {
            update2(row);
          } else if (change.type == DocumentChangeType.removed) {
            delete2(row);
          }
          // EBDatabase.applyDatabaseFilters();
          if (!EBAppController.inModal) appController.reloadApp();
        } else {
          nRows += 1;
          rows.add(row);
        }
      }
      if (!loadRows.isCompleted) {
        loadRows.complete();
      }
    });

    await loadRows.future; // Waits until the above loadRows.complete() is called.
    shard1 = "0"; // Reset to get all documents
    shard2 = "{";
    firestoreListeners.add(listener);
    return;
  }

  Future<void> loadFiltered() async {
    // This is used when the Projects collection is filtered, such as ILD filtering to AssignedRep
    Map<String, String?> row;
    var query = fsCollection!.limit(9999);
    if (!isChild) {
      if (collectionName == "Projects") {
        // Add Projects filters to the query
        String fieldName;
        String equalTo;
        for (EBDirective directive in filterDirectives) {
          fieldName = "";
          if (directive.containsKey("field")) fieldName = directive["field"];
          if (fieldName.isNotEmpty) {
            equalTo = EBDatabase.evaluate(directive["equalto"])!;
            if (equalTo.isNotEmpty) {
              query = query.where(fieldName, isEqualTo: equalTo);
            }
          }
        }
      }

      await query.get().then((querySnapshot) {
        for (var doc in querySnapshot.docs) {
          row = {};
          for (var key in doc.data().keys) {
            row[key] = doc.data()[key];
          }
          rows.add(row);
        }
      });
    } else {
      // child collection - Query rows for each parent
      for (Map<String, String?> parentRow in parent!.rows) {
        final query = fsCollection!.where(parent!.keyName!, isEqualTo: parentRow[parent!.keyName]);

        await query.get().then((querySnapshot) {
          for (var doc in querySnapshot.docs) {
            row = {};
            for (var key in doc.data().keys) {
              row[key] = doc.data()[key];
            }
            rows.add(row);
          }
        });
      }
    }
  }

  Map<String, String?> selectedRow() {
    for (var row in rows) {
      if (row[keyName] == selectedRowKey) {
        return row;
      }
    }
    return {};
  }

  void clearChildSelectedRows() {
    ///print("--- clearChildSelectedRows()");
    if (!isParent) return;
    child!.selectedRowKey = "";
    child!.clearChildSelectedRows();
  }

  EBDirectives rowsMatchingParent() {
    ///print("--- rowsMatchingParent()");
    String? parentKeyName;
    String? parentKeyValue;
    List<Map<String, String?>>? matchingRows = [];
    if (isChild) {
      parentKeyName = parent!.keyName;
      parentKeyValue = parent!.selectedRowKey;
      for (var row in rows) {
        if (row[parentKeyName] == parentKeyValue) matchingRows.add(row);
      }
    } else {
      matchingRows = rows;
    }

    return matchingRows.sortByProperty("@Seq");
  }

  Future<void> renumber() async {
    // startBatch();
    var renumberType = "Single";
    if (EBAuth.templateName!.startsWith("aquacoast")) renumberType = "CarryForward";
    if (EBAuth.templateName == "architectDemo01") renumberType = "CarryForward";
    if (EBAuth.templateName == "erc") renumberType = "CarryForward";
    if (EBAuth.templateName == "group161") renumberType = "CarryForward";
    if (EBAuth.templateName!.startsWith("northEast")) renumberType = "CarryForward";
    if (EBAuth.templateName!.startsWith("pacint")) renumberType = "SeqOnly"; // Pacific Interior does photo numbering in report
    //if (EBAuth.templateName == "pretium") renumberType = "CarryForward";
    if (EBAuth.templateName == "sov") renumberType = "CarryForward";
    if (EBAuth.templateName == "stationOne") renumberType = "CarryForward";
    if (EBAuth.templateName == "testReorder02") renumberType = "CarryForward";
    if (EBAuth.templateName == "travelers") renumberType = "CarryForward";

    // Removed 2024-08-27 if (EBAuth.templateName == "apex") renumberType = "FixedGroups";
    if (EBAuth.templateName == "bha") renumberType = "FixedGroups";
    if (EBAuth.templateName == "mte") renumberType = "FixedGroups";
    if (EBAuth.templateName == "nrh") renumberType = "FixedGroups";
    if (EBAuth.templateName == "testReorder03") renumberType = "FixedGroups";

    if (EBAuth.templateName == "ild") renumberType = "ParentGroups";

    if (collectionName != "Photos") renumberType = "Single";

    debugPrint("==== renumber  $renumberType");
    switch (renumberType) {
      case "SeqOnly":
        await renumberSeqOnly();

      case "Single":
        await renumberSingle();
        break;

      case "CarryForward":
        await renumberCarryForward();
        break;

      case "FixedGroups":
        await renumberWithFixedGroups();
        break;

      case "ParentGroups":
        await renumberWithParentGroups();
        break;
    }
    // await updateBatch();
    appController.reloadApp();
  }

  Future<void> renumberSeqOnly() async {
    int newSeq = 0;
    String newSeqString = "";
    final Map<String, String> revisedRow = {};

    for (var sourceRow in rowsMatchingParent().sortByProperty("@Seq")) {
      newSeqString = newSeq.toString().padLeft(4, "0");
      newSeq += 1;

      if (sourceRow["@Seq"] != newSeqString) {
        revisedRow["PhotoID"] = sourceRow["PhotoID"];
        revisedRow["@Seq"] = newSeqString;
        await update(revisedRow);
      }
    }
  }

  Future<void> renumberSingle() async {
    // All photos are renumbered
    int newSeq = 0;
    String newSeqString = "";
    int newPhotoNumber = 1;
    String newPhotoNumberString = "";
    final Map<String, String> revisedRow = {};

    for (var sourceRow in rowsMatchingParent().sortByProperty("@Seq")) {
      newSeqString = newSeq.toString().padLeft(4, "0");
      newSeq += 1;
      if (sourceRow["Used"] == "Yes") {
        newPhotoNumberString = newPhotoNumber.toString();
        newPhotoNumber += 1;
      } else {
        newPhotoNumberString = "";
      }

      if (sourceRow["@Seq"] != newSeqString || sourceRow["PhotoNumber"] != newPhotoNumberString) {
        revisedRow["PhotoID"] = sourceRow["PhotoID"];
        revisedRow["@Seq"] = newSeqString;
        revisedRow["PhotoNumber"] = newPhotoNumberString;
        await update(revisedRow);
      }
    }
  }

  Future<void> renumberCarryForward() async {
    final currentInspectionNumber = EBDatabase.collections["Inspections"]!.selectedRow()["InspectionNumber"];
    int newSeq = 0;
    String newSeqString = "";
    int newPhotoNumber = 1;
    String newPhotoNumberString = "";
    final Map<String, String> revisedRow = {};

    for (var sourceRow in rowsMatchingParent().sortByProperty("@Seq")) {
      newSeqString = newSeq.toString().padLeft(4, "0");
      newSeq += 1;

      newPhotoNumberString = sourceRow["PhotoNumber"];

      if (sourceRow["InspectionNumber"] == currentInspectionNumber) {
        if (sourceRow["Used"] == "Yes") {
          newPhotoNumberString = newPhotoNumber.toString();
          newPhotoNumber += 1;
        } else {
          newPhotoNumberString = "";
        }
      }
      if (sourceRow["@Seq"] != newSeqString || sourceRow["PhotoNumber"] != newPhotoNumberString) {
        revisedRow["PhotoID"] = sourceRow["PhotoID"];
        revisedRow["@Seq"] = newSeqString;
        revisedRow["PhotoNumber"] = newPhotoNumberString;
        await update(revisedRow);
      }
    }
  }

  Future<void> renumberWithFixedGroups() async {
    // The following fields are set during photo input and reordering:
    //  @Seq                   - Sequence in list.
    //  InspectionNumber       - The original InspectionNumber
    //  @GroupNumber           - Number of group from original inspection
    //  @DisplayInGroupNumber  - Number of the group for display, which can be different in carry forward photos
    //  PhotoNumber            - Number within the group. Retained for carry forward photos.
    //
    //  Renumber logic:
    //   - Photo reference numbers consist of InspectionNumber.GroupNumber.PhotoNumber  OR  GroupNumber.PhotoNumber
    //   - The InspectionNumber and GroupNumber are the numbers from the original inspection and are not changed for photos from previous inspections.
    //   - For photos in the current inspection, the @GroupNumber and PhotoNumber are updated in this method
    //   - renumber is done for:  reorder, Used change, deletes

    debugPrint("===== GroupNames for $collectionName:\n$groups");

    final currentInspectionNumber = EBDatabase.collections["Inspections"]!.selectedRow()["InspectionNumber"];

    int newSeq = 0;
    String newSeqString = "";
    int lastPhotoNumber = 0;
    String newPhotoNumberString = "";
    String lastGroupNumber = "";
    String newGroupNumberString = "";
    final Map<String, String> revisedRow = {};

    for (final sourceRow in rowsMatchingParent().sortByProperty("@Seq")) {
      // @Seq is assigned sequentially to all rows
      newSeqString = newSeq.toString().padLeft(4, "0");
      newSeq += 1;

      // @DisplayInGroupNumber is set by reorder. Photo numbering is reset for new group
      if (!sourceRow.containsKey("@GroupNumber")) sourceRow["@GroupNumber"] = "";
      if (!sourceRow.containsKey("@DisplayInGroupNumber")) sourceRow["@DisplayInGroupNumber"] = "";

      if (sourceRow["@DisplayInGroupNumber"] != lastGroupNumber) {
        lastGroupNumber = sourceRow["@GroupNumber"];
        lastPhotoNumber = 0;
      }

      // Update GroupNumber & PhotoNumber if in current inspection
      newGroupNumberString = sourceRow["@GroupNumber"];
      debugPrint(
          "===== Update Group Number?  ${sourceRow["PhotoID"]} ${sourceRow["InspectionNumber"]}  =? $currentInspectionNumber  Set to ${sourceRow["@DisplayInGroupNumber"]}");

      newPhotoNumberString = sourceRow["PhotoNumber"];
      if (sourceRow["InspectionNumber"] == currentInspectionNumber) {
        newGroupNumberString = sourceRow["@DisplayInGroupNumber"];
        debugPrint("----- Set to $newGroupNumberString");

        if (sourceRow["Used"] != "Yes") {
          newPhotoNumberString = "";
        } else {
          newPhotoNumberString = (lastPhotoNumber + 1).toString();
          lastPhotoNumber += 1;
        }
      }

      // Update if changed
      if (sourceRow["@Seq"] != newSeqString || sourceRow["PhotoNumber"] != newPhotoNumberString || sourceRow["GroupNumber"] != newGroupNumberString) {
        revisedRow["PhotoID"] = sourceRow["PhotoID"];
        revisedRow["@Seq"] = newSeqString;
        revisedRow["PhotoNumber"] = newPhotoNumberString;
        revisedRow["@GroupNumber"] = newGroupNumberString;
        await update(revisedRow);
        debugPrint("----- row ${revisedRow["PhotoID"]} saved.\n      $revisedRow");
      }
    }
  }

  Future<void> renumberWithParentGroups() async {
    final bool trace = false;
    final parentQuery = EBQuery(parent!.collectionName);
    parentQuery.loadRowsForParentWithoutParentData();
    parentQuery.sortOnText("@Seq", true);

    if (trace) debugPrint("=============== parentQuery ===============\n${parentQuery.rows}\n===============");

    final childQuery = EBQuery(collectionName);
    childQuery.sortOnText("@Seq", true);

    final saveSelectedParentKey = parent!.selectedRowKey;
    final saveSelectedRowKey = selectedRowKey;
    int nextSeq = 0;
    int nextPhotoNumber = 1;

    for (var parentRow in parentQuery.rows) {
      if (trace) debugPrint("----- Area: ${parentRow["AreaID"]} - ${parentRow["AreaName"]} - ${parentRow["SectionNumber"]}}");
      parent!.selectedRowKey = parentRow[parent!.keyName];
      childQuery.loadRowsForParentWithoutParentData();
      if (trace) debugPrint("=============== childQuery ===============\n${childQuery.rows}\n===============");

      for (var childRow in childQuery.rows) {
        if (trace) debugPrint("--- Photo: ${childRow["AreaID"]} ${childRow["PhotoID"]} ${childRow["@Seq"]}}}");
        if (childRow["Used"] == "Yes") {
          childRow["PhotoNumber"] = "$nextPhotoNumber";
          nextPhotoNumber += 1;
        } else {
          childRow["PhotoNumber"] = "";
        }

        childRow["@Seq"] = "$nextSeq".padLeft(4, "0");
        if (trace) debugPrint("--- Set to PhotoNumber: ${childRow["PhotoNumber"]}  @Seq: ${childRow["@Seq"]}");
        final Map<String, String> updatedRow = {"PhotoID": childRow["PhotoID"]!, "@Seq": childRow["@Seq"]!, "PhotoNumber": childRow["@Seq"]!};
        await EBDatabase.collections["Photos"]!.update(childRow);
        nextSeq += 1;
      }
    }
    // Restore selected rows
    parent!.selectedRowKey = saveSelectedParentKey;
    selectedRowKey = saveSelectedRowKey;
  }

  String? last(String? fieldName) {
    // Returns the last value for fieldName, using the sequence property (a field name) to determine last row
    if (sequence!.isEmpty) {
      print("*** sequence not defined for $collectionName ***");
      print("*** last value can not be determined");
      return "";
    }

    var highest = 0;
    String? parentKeyName;
    String? parentKeyValue;
    String? result = "";

    if (isChild) {
      parentKeyName = parent!.keyName;
      parentKeyValue = parent!.selectedRowKey;
      if (parentKeyValue!.isEmpty) return "";
    }

    for (var row in rows) {
      if (isChild) {
        // Skip rows that don't match the parent
        if (row[parentKeyName] != parentKeyValue) continue;
      }

      if (!row.containsKey(sequence)) continue;

      if (row[sequence]!.leadingDigits() > highest) {
        highest = row[sequence]!.leadingDigits();
        if (row.containsKey(fieldName)) result = row[fieldName];
      }
    }
    return result;
  }

  String next(String fieldName) {
    var highest = 0;
    String? parentKeyName;
    String? parentKeyValue;
    if (isChild) {
      parentKeyName = parent!.keyName;
      parentKeyValue = parent!.selectedRowKey;
      if (parentKeyValue!.isEmpty) return "1";
    }

    for (var row in rows) {
      if (isChild) {
        // Skip rows that don't match the parent
        if (row[parentKeyName] != parentKeyValue) {
          continue;
        }
      }

      if (!row.containsKey(fieldName)) continue;
      if (row[fieldName]!.leadingDigits() > highest) {
        highest = row[fieldName]!.leadingDigits();
      }
    }
    var nextVal = (highest + 1).toString();
    if (fieldName == "@Seq") nextVal = nextVal.padLeft(4, "0");
    return nextVal;
  }

  String nextWithFilter(String? fieldName, String? filterField, String? filterValue) {
    var highest = 0;
    String? parentKeyName;
    String? parentKeyValue;
    if (isChild) {
      parentKeyName = parent!.keyName;
      parentKeyValue = parent!.selectedRowKey;
      if (parentKeyValue!.isEmpty) return "1";
    }

    for (var row in rows) {
      if (isChild) {
        // Skip rows that don't match the parent
        if (row[parentKeyName] != parentKeyValue) {
          continue;
        }
      }
      // Skip rows that don't match the filter
      if (row[filterField] != filterValue) continue;

      if (!row.containsKey(fieldName)) continue;
      if (row[fieldName]!.leadingDigits() > highest) {
        highest = row[fieldName]!.leadingDigits();
      }
    }
    var nextVal = (highest + 1).toString();
    if (fieldName == "@Seq") nextVal = nextVal.padLeft(4, "0");
    return nextVal;
  }

  void moveNext() {
    var found = false;
    for (var row in rows) {
      if (row[keyName] == selectedRowKey) {
        found = true;
      } else if (found) {
        selectedRowKey = row[keyName];
      }
    }
  }

  int childCount(String? key) {
    var iCount = 0;
    if (isParent) {
      for (EBDirective childRow in child!.rows) {
        if (childRow[keyName] == key) iCount += 1;
      }
    }
    return iCount;
  }

  EBDirective lastRow() {
    //print("lastRow");
    //print("Sequence = $sequence");
    if (rows.isEmpty) return {};
    if (sequence == null) return rows.last;
    if (sequence == "") return rows.last;
    var highest = 0;
    var highestRow = <String, dynamic>{};
    String? thisVal;
    String? parentKeyName = "";
    if (isChild) {
      if (parent!.selectedRowKey!.isEmpty) return {};
      parentKeyName = parent!.keyName;
    }
    for (EBDirective row in rows) {
      if (isChild) {
        if (row[parentKeyName] != parent!.selectedRowKey) continue;
      }
      thisVal = row[sequence];
      if (thisVal == null) continue;
      //print("Row=${row["InspectionNumber"]}  ${isNumeric(thisVal)}  ${isFloat(thisVal)}");
      if (!isNumeric(thisVal) && !isFloat(thisVal)) continue;
      if (thisVal.contains("E") || thisVal.contains("e")) continue;
      if (!isNumeric(row[sequence])) continue;
      if (int.parse(row[sequence]) > highest) {
        highest = int.parse(row[sequence]);
        highestRow = row;
      }
    }
    //print("highest = $highest");
    return highestRow;
  }

  bool _exists(String key) {
    for (var row in rows) {
      if (row[keyName] == key) {
        return true;
      }
    }
    return false;
  }

  bool exists(String key) {
    for (var row in rows) {
      if (row[keyName] == key) {
        return true;
      }
    }
    return false;
  }

  Future<List<Map<String, String?>>> getAllRows() async {
    final getRows = <Map<String, String?>>[];
    Map<String, String?> row;

    final query = fsCollection!.limit(9999);
    await query.get().then((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        row = {};
        for (var key in doc.data().keys) {
          row[key] = doc.data()[key];
        }
        getRows.add(row);
      }
    });
    return getRows;
  }

  void setSelectedRow() {
    if (selected!.isNotEmpty) {
      final List<String> parts = selected!.split("=");
      final String fieldName = parts[0];
      final String value = parts[1];
      for (var row in rows) {
        if (row[fieldName] == value) {
          selectedRowKey = row[keyName];
          return;
        }
      }
    }
  }

  void countChildRows() {
    String? childParentKey = "";
    childRowCounts = {};
    for (EBDirective row in rows) {
      childRowCounts[row[keyName] ?? ""] = 0;
    }
    if (isParent) {
      for (final childRow in child!.rows) {
        if (childRow.containsKey(keyName)) {
          childParentKey = childRow[keyName]!;
          if (childRowCounts.containsKey(childParentKey)) {
            childRowCounts[childParentKey] = childRowCounts[childParentKey]! + 1;
          }
        }
      }
    }
  }

  Map<String, String?> rowWithDefaults() {
    // This is only used for Photos form defaults in EBListBuilder
    final formTemplate = "${collectionName.substring(0, collectionName.length - 1)}Form";
    final row = <String, String?>{};
    for (var directive in EBAppController.compiledTemplate[formTemplate]!) {
      if (directive["action"].startsWith("draw") && directive.containsKey("name")) {
        String name = directive["name"];
        if (name.contains("#")) name = EBDatabase.evaluate(directive["name"])!;
        if (directive.containsKey("default")) {
          String? value = "";
          switch (directive["default"].toLowerCase()) {
            case "next":
              value = next(name);
              break;

            case "last":
              value = last(name);
              break;

            case "today":
              value = DateFormat(EBAuth.dateFormat).format(DateTime.now());
              break;

            case "now":
              value = DateFormat('hh:mm a').format(DateTime.now());
              break;

            default:
              value = EBDatabase.evaluate(directive["default"]);
          }
          row[name] = value;
        } else {
          row[name] = "";
        }
      }
    }
    return row;
  }

  Future<bool> addBulk(Map<String, String> newRow) async {
    //await  [EBUtil alert:"EBCollection.addBulk is disabled"];
    final newKey = newRow[keyName];
    //rows.add(new Map.from(newRow));

    //await fsCollection.doc(newRow[keyName]).set(row);
    return true;
  }

  Future<void> add(Map<String, String?> newRow) async {
    // uploadName = DateFormat('yyyyMMdd_hhmmssS').format(DateTime.now()) + "_" + file.name;
    // final fbfile = await firebase_storage.FirebaseStorage.instance.ref("${EBStorage.bucketName}/$uploadName").putData(imageData);
    // var url = await fbfile.ref.getDownloadURL();

    // Set the primary key
    //  - For the Accounts collection in the sysAdmin template, the AccountID is an input.
    //  - In EBDatabase.testMode, the key is generated using the keyPrefix and the next sequential number.
    //  - Otherwise, a 10 character key is generated
    String? keyValue = "";
    if (collectionName == "Accounts" && EBAuth.templateName == "sysAdmin" && newRow.containsKey("AccountID")) {
      keyValue = newRow["AccountID"];
    } else if (!newRow.containsKey(keyName)) {
      if (EBDatabase.testMode) {
        String? key;
        var maxKey = 0;
        for (EBDirective row in rows) {
          key = row[keyName];
          if (key!.startsWith(keyPrefix!)) {
            if (!isNumeric(key.substring(keyPrefix!.length))) continue;
            maxKey = max(maxKey, int.parse(key.substring(keyPrefix!.length)));
          }
        }
        keyValue = "$keyPrefix${maxKey + 1}";
      } else {
        keyValue = EBUtil.generateKey();
      }
    } else {
      keyValue = newRow[keyName];
    }

    final addRow = <String, String?>{keyName!: keyValue};

    // Set foreign key to selected parent row, if child
    if (isChild) {
      addRow[parent!.keyName!] = parent!.selectedRowKey;
    }

    // Copy remaining fields
    for (String? key in newRow.keys) {
      if (key != keyName) addRow[key!] = newRow[key];
    }

    if (EBDatabase.online) {
      addRow["@Timestamp"] = "${EBUtil.timeStamp()}";
    } else {
      addRow["SyncReqd"] = "Yes";
    }

    if (EBAuth.demoUser) {
      add2(addRow);
    } else if (EBDatabase.online) {
      final isConnected = await EBUtil.isConnected();
      if (isConnected) {
        await fsCollection!.doc(keyValue).set(addRow);
        debugPrint("--- Added to Firestore, usingListeners = ${EBDatabase.usingListeners}");
        if (!EBDatabase.usingListeners) add2(addRow);
      } else {
        await fsCollection!.doc(keyValue).set(addRow);
        //await add2(addRow);
      }
    } else if (!EBDatabase.online) {
      await EBDatabase.sqfLite.add(collectionName, addRow);
      add2(addRow);
    }
    lastAddedRow = addRow;

    // Add the listener if required
    if (childOndemandLoading) {
      //await child!.loadAndListen("", "", keyValue!);
    }
    //EBDatabase.scriptObj.executeScript("${collectionName}_Add");
  }

  void add2(Map<String, String?> newRow) {
    // async removed 2022-08-28
    rows.add(newRow);
    //EBDatabase.applyDatabaseFilters();

    ///selectedRowKey = newRow[keyName];

    ///clearChildSelectedRows();
    //       image = await s.getFromOnline(fn);
    //       await s.saveToDevicePhotos(image, fn);

    ///notifyListeners();
  }

  Map<String, String?>? _find(String? key) {
    for (Map<String, String?> row in rows) {
      if (row[keyName] == key) {
        return row;
      }
    }
    print("*** _find: $key not found in $collectionName length = ${rows.length}");
    return null;
  }

  bool rowExists(Map<String, String?> findRow) {
    final findKey = findRow[keyName];

    for (EBDirective row in rows) {
      if (row[keyName] == findKey) {
        return true;
      }
    }
    return false;
  }

  Future<bool> update(Map<String, String?> revisedRow0) async {
    if (isParent) {
      // Check that child data isn't present (Due to unknown defect)
      if (revisedRow0.containsKey(child!.keyName)) {
        if (!kReleaseMode) {
          //await alert(context: EBAppController.context!, title: "Warning", message: "Projects collection contains Inspection fields.");
          debugPrint("********** Warning: $collectionName contains child ${child!.collectionName} keyName ${child!.keyName}. **********");
          debugPrint("$revisedRow0");
        }
      }
    }
    final revisedRow = Map<String, String>.from(revisedRow0);
    // Save defineVars
    for (String? key in revisedRow0.keys) {
      if (key!.startsWith("#") && key.endsWith("#")) {
        EBDatabase.defineVars[key] = revisedRow0[key]!;
        revisedRow.remove(key);
      }
    }

    // Find the row
    final row = Map<String, String?>.from(_find(revisedRow[keyName])!);

    // If update has been called with the EBCollection row (which shouldn't be done),
    // then the update is required, since it is not possible to determine if there is a change.
    final msg = "@Seq=${row["@Seq"]} PhotoID=${row["PhotoID"]} PhotoNumber=${row["PhotoNumber"]}";
    if (identical(revisedRow0, row)) {
      debugPrint("UPDATED(EBCollection row passed) $msg");
    } else {
      // Compare fields in revisedRow to existing row
      var match = true;
      for (var key in revisedRow.keys) {
        if (!row.containsKey(key)) {
          //debugPrint("UPDATED(Missing field $key) $msg");
          match = false;
          break;
        } else {
          if (row[key] != revisedRow[key]) {
            //debugPrint("UPDATED($key revised ${row[key]} to ${revisedRow[key]} $msg");
            match = false;
            break;
          }
        }
      }

      if (match) {
        return true;
      }
    }

    // Only the provided fields are changed
    for (var key in revisedRow.keys) {
      row[key] = revisedRow[key];
    }

    if (EBDatabase.online) {
      row["@Timestamp"] = "${EBUtil.timeStamp()}";
    } else {
      row["SyncReqd"] = "Yes";
    }

    final isConnected = await EBUtil.isConnected();
    if (batchUpdateActive) {
      update2(row);
      batchRows[row[keyName]!] = row;
    } else if (EBAuth.demoUser) {
      update2(row);
    } else if (EBDatabase.online) {
      if (isConnected) {
        final keyValue = revisedRow[keyName];
        await fsCollection!.doc(keyValue).set(row);
        if (!EBDatabase.usingListeners) update2(row);
      } else {
        await fsCollection!.doc(revisedRow[keyName]).set(row);
      }
    } else if (!EBDatabase.online) {
      await EBDatabase.sqfLite.update(collectionName, row);
      update2(row);
    } else {
      update2(row);
    }
    //await EBUtil.logDatabaseMetrics("Update", collectionName, revisedRow);
    notifyListeners();
    return true;
  }

  //Future<bool> update2(Map<String, String> revisedRow) async {
  bool update2(Map<String, String?> revisedRow) {
    // Find the row
    final allRow = _find(revisedRow[keyName]);

    if (allRow == null) {
      print("*** EBCollection.update2 error - row not found $revisedRow");
      return false;
    }

    // Update row and save any urls that may require download
    for (String key in revisedRow.keys) {
      allRow[key] = revisedRow[key]!;
    }

    //EBDatabase.applyDatabaseFilters();

    //print("--- EBCollection: document updated = $collectionName-${revisedRow[keyName]}");

    ///notifyListeners();
    return true;
  }

  Future<bool> delete(Map<String, String?> deleteRow) async {
    // Find the row
    int iRow;
    var found = false;
    final deleteKey = deleteRow[keyName];
    Map<String, String?> rowBeforeDelete;
    for (iRow = 0; iRow < rows.length; iRow++) {
      if (rows[iRow][keyName] == deleteKey) {
        found = true;
        rowBeforeDelete = rows[iRow];
        break;
      }
    }

    if (!found) {
      print("*** EBCollection.delete error - row $deleteKey not found\n$deleteRow");
      return false;
    }

    if (isParent) {
      // Delete child rows, moving from last to first so that deleted rows don't mess up index references
      // Child delete is recursive, working through all child collections.
      for (var iChildRow = child!.rows.length - 1; iChildRow >= 0; iChildRow--) {
        if (child!.rows[iChildRow][keyName] == deleteRow[keyName]) {
          await child!.delete(child!.rows[iChildRow]);
        }
      }
    }
    if (EBAuth.demoUser) {
      delete2(deleteRow);
    } else if (EBDatabase.online) {
      final isConnected = await EBUtil.isConnected();
      if (isConnected) {
        await fsCollection!.doc(deleteKey).delete();
        if (!EBDatabase.usingListeners) delete2(deleteRow);
      } else {
        await fsCollection!.doc(deleteKey).delete();
      }
    } else {
      // Offline
      await EBDatabase.sqfLite.delete(collectionName, deleteRow);
      delete2(deleteRow);
    }
    return true;
  }

  void startBatch() {
    batchUpdateActive = EBDatabase.online; // Batch updates are only allowed in online
    batchRows = {};
  }

  Future<void> updateBatch() async {
    if (!batchUpdateActive) return;
    final batch = FirebaseFirestore.instance.batch();
    var nTotal = 0;
    Map<String, String?>? doc;
    for (String? key in batchRows.keys) {
      doc = batchRows[key];
      batch.update(fsCollection!.doc(doc![keyName]), doc);
      nTotal += 1;
    }
    await batch.commit();
    batchUpdateActive = false;
    batchRows = {};
  }

  bool delete2(EBDirective deleteRow) {
    // Find the row
    int iRow;
    var found = false;
    final String? deleteKey = deleteRow[keyName];
    for (iRow = 0; iRow < rows.length; iRow++) {
      if (rows[iRow][keyName] == deleteKey) {
        found = true;
        break;
      }
    }

    if (!found) {
      print("*** EBCollection.delete2 error - row not found $deleteRow");
      return false;
    }

    // if (isParent) {
    //   // Delete child rows, moving from last to first so that deleted rows don't mess up index references
    //   // Child delete is recursive, working through all child collections.
    //   for (int iChildRow = child.rows.length - 1; iChildRow >= 0; iChildRow--) {
    //     if (child.rows[iChildRow][keyName] == deleteRow[keyName]) {
    //       child.delete(child.rows[iChildRow]);
    //     }
    //   }
    // }

    //allRows.removeAt(iRow);
    rows.removeAt(iRow);

    //EBDatabase.applyDatabaseFilters();
    return true;
  }

  Future<void> clearSyncReqd(Map<String, String?> row) async {
    if (!EBDatabase.online) {
      row["SyncReqd"] = "No";
      await EBDatabase.sqfLite.update(collectionName, row);
      update2(row);
    }
  }

  static Future<ImageInfo> getImageInfo(Image img) async {
    final c = Completer<ImageInfo>();
    img.image.resolve(ImageConfiguration()).addListener(ImageStreamListener((ImageInfo i, bool _) {
      c.complete(i);
    }));
    return c.future;
  }

  Future<void> setImageSize() async {
    // Called from list onSelect to set any missing url size prefixes.
    if (selectedRowKey!.isEmpty) return;

    final row = selectedRow();
    for (var fld in row.keys) {
      if (row[fld]!.startsWith("http")) {
        final image = Image.network(row[fld]!);
        final info = await getImageInfo(image);
        row[fld] = "size:${info.image.width},${info.image.height};${row[fld]}";
        await update(row.cast());
        //print("==== SetImageSize - Updated $fld = ${row[fld]}");
      }
    }
  }

  Future<void> preloadImages() async {
    var row = selectedRow();
    final s = EBStorage();
    String imageName;
    for (String? key in row.keys) {
      if (row[key]!.isImage()) {
        imageName = row[key]!.filenameFromUrl();
        if (!EBDatabase.preloadedImages.containsKey(imageName)) {
          EBDatabase.preloadedImages[imageName] = await s.getFromOnline(imageName);
        }
      }
    }
    if (isParent) {
      final imageNames = <String>[];
      for (row in child!.rowsMatchingParent() as Iterable<Map<String, String?>>) {
        for (String? key in row.keys) {
          if (row[key]!.isImage()) {
            imageName = row[key]!.filenameFromUrl();
            if (!EBDatabase.preloadedImages.containsKey(imageName)) {
              imageNames.add(imageName);
            }
          }
        }
      }
      var n = 0;
      final nTotal = imageNames.length;
      for (var imageName in imageNames) {
        n += 1;
        print("Preloading image $n of $nTotal");
        EBDatabase.preloadedImages[imageName] = await s.getFromOnline(imageName);
      }
    }
  }

  Future<void> clear() async {
    rows = [];
    if (EBDatabase.online) await deleteAllFirestoreRows();
  }

  Future<void> copyChildRows(String? fromKey, String? toKey, String filter, String first) async {
    // Copies all child rows to any number of levels, using recursive calls.
    var thisFilter = "";
    var remainingFilters = "";
    if (filter.isNotEmpty) {
      // Filter = "Groups: GroupNumber IN 2,3,4; Photos: Used=Yes"
      thisFilter = filter.split(";")[0];
      if (filter.split(";").length > 1) remainingFilters = filter.replaceAll("$thisFilter;", "").trim();
      final childFilterCollectionName = thisFilter.split(":")[0];
      thisFilter = thisFilter.split(":")[1];
    }
    if (!isParent) return;
    final parentKeyName = keyName!;

    final sourceRows = <EBDirective>[];
    final childRowsShouldBeCopied = <bool>[];
    final sourceRowsFound = false; // Indicates if there are any source child rows before the filter is applied.
    // If there are no source rows, then the first attribute is used to create default child rows (e.g. groups for the first inspection)
    for (EBDirective childRow in child!.rows) {
      if (childRow[parentKeyName] == fromKey) {
        // Apply filter
        var matchFound = false;

        if (thisFilter.isEmpty) {
          matchFound = true;
        } else if (thisFilter.contains(" IN ")) {
          final List<String> parts = thisFilter.split(" IN ");
          final String fieldName = parts[0].trim();
          final List<String> matchingValues = parts[1].split(",");
          for (var i = 0; i < matchingValues.length; i++) {
            matchingValues[i] = matchingValues[i].trim();
          }

          if (childRow.containsKey(fieldName)) {
            matchFound = matchingValues.contains(childRow[fieldName]);
          }
        } else if (thisFilter.contains("=")) {
          final List<String> parts = thisFilter.split("=");
          final String fieldName = parts[0].trim();
          final String requiredValue = parts[1].trim();
          if (childRow.containsKey(fieldName)) {
            matchFound = childRow[fieldName] == requiredValue;
          }
        } else if (thisFilter.contains("!=")) {
          final List<String> parts = thisFilter.split("=");
          final String fieldName = parts[0].trim();
          final String requiredValue = parts[1].trim();
          if (childRow.containsKey(fieldName)) {
            matchFound = childRow[fieldName] != requiredValue;
          }
        }

        if (remainingFilters.isNotEmpty) {
          // if this is a parent filter, then it applies to the child rows
          // e.g. For Groups & Photos, a filter on the Group means that the photos aren't copied.  The Group row is still required
          sourceRows.add(childRow);
          childRowsShouldBeCopied.add(matchFound);
        } else {
          if (matchFound) sourceRows.add(childRow);
        }
      }
    }

    var newChildRow = <String, String?>{};

    if (sourceRows.isNotEmpty) {
      var iRow = 0;
      for (var childRow in sourceRows) {
        newChildRow = Map.from(childRow);
        newChildRow[parentKeyName] = toKey;
        await child!.add(newChildRow);
        //if (isParent && childRowsShouldBeCopied[iRow]) {
        await child!.copyChildRows(childRow[child!.keyName], child!.selectedRowKey, remainingFilters, "");
        //}
        iRow += 1;
      }
    } else if (first.isNotEmpty) {
      // The first parameters defines rows to be added if there are no child rows
      //  e.g. "GroupNumber,GroupName=1,Discussion Items;2,Action Items"
      final fieldNames = first.split("=")[0].split(",");
      final rowValues = first.split("=")[1].split(";");

      for (var rowValue in rowValues) {
        var iField = 0;
        newChildRow = {};
        newChildRow[parentKeyName] = toKey;
        for (var fieldName in fieldNames) {
          newChildRow[fieldName] = rowValue.split(",")[iField];
          iField += 1;
        }
        await child!.add(newChildRow);
      }
    }
  }

  Map<String, String?> cvt(doc) {
    // Converts a query document to Map, and gets missing image names
    var row = <String, String?>{};
    final EBDirective d = doc.data();
    row = {};
    for (var fld in d.keys) {
      try {
        row[fld] = doc[fld];
      } catch (e) {
        row[fld] = "";
        debugPrint("*** Firestore error getting Photos for CopyPhotos $fld $e ***");
      }
    }
    return row;
  }

  Future<void> copyPhotos(String type, String? filterFieldName, String? exclude, String? prefix, String? selectedGroups, bool? setUsed) async {
    type = type.toLowerCase();
    if (type == "none") return;
    if (type != "last" && type != "all") return;

    if (filterFieldName!.isNotEmpty && exclude!.isNotEmpty) {
      // The exclude parameter defines a condition where the copy should not be done.
      // Used for Aqua-coast:  exclude='InspectionType=Window test'
      // The exclude argument can be:
      //    A value only, in which case it is for the filterFieldName (Use unknown)
      //    A field name and value such as "RoofType=Window Test"
      String? excludeFieldName;
      String? excludeValue;
      if (exclude.contains("=")) {
        excludeFieldName = exclude.split("=")[0].trim();
        excludeValue = exclude.split("=")[1].trim();
      } else {
        excludeFieldName = filterFieldName;
        excludeValue = exclude;
      }
      if (lastAddedRow[excludeFieldName] == excludeValue) return;
    }

    // The filter field is used to define a field that must match in the source photo rows.
    // This is used in Aqua-Coast where the source photos must have a matching InspectionType.

    // The filter field can also be an expression, containing '=' or '!='

    final sourcePhotos = <Map<String, String?>>[];
    if (type.toLowerCase() == "last") {
      // Find the last inspection, using the collection sequence field.
      var maxSequence = 0;
      int thisSequence;
      var inspectionFound = false;
      late Map<String, String?> inspectionRow;
      for (var row in rows) {
        if (row[parent!.keyName] != parent!.selectedRowKey) continue; // Skip if not in current project
        if (row[keyName] == lastAddedRow[keyName]) continue; // Skip if it is the added inspections
        if (filterFieldName.isNotEmpty) {
          // Skip if it is not in the filter (i.e. same InspectionType)
          if (row[filterFieldName] != lastAddedRow[filterFieldName]) continue;
        }
        if (!isNumeric(row[sequence]!) && !isFloat(row[sequence]!)) continue;
        thisSequence = int.parse(row[sequence]!);
        if (thisSequence > maxSequence) {
          maxSequence = thisSequence;
          inspectionFound = true;
          inspectionRow = row;
        }
      }
      if (!inspectionFound) return;

      final sourceRowKey = inspectionRow["InspectionID"];

      // Photos documents are loaded from Firestore if onDemandLoading is used.
      if (EBAuth.ondemandLoading!.isNotEmpty) {
        var query = EBDatabase.collections["Photos"]!.fsCollection!.where("InspectionID", isEqualTo: sourceRowKey);
        query = query.where("Used", isEqualTo: "Yes");
        final nPhotos = 0;
        await query.get().then((QuerySnapshot querySnapshot) async {
          for (var doc in querySnapshot.docs) {
            sourcePhotos.add(cvt(doc));
          }
        });
      } else {
        // Get the photos from EBCollection
        for (var sourcePhoto in child!.rows) {
          if (sourcePhoto["Used"] != "Yes") continue;
          if (sourcePhoto["InspectionID"] != sourceRowKey) continue;
          sourcePhotos.add(sourcePhoto);
        }
      }

      // Create new Photos rows
      final selectSave = selectedRowKey;
      final photos = EBDatabase.collections["Photos"];
      Map<String, String?> newRow;
      final prefixText = EBDatabase.evaluate(prefix);
      for (var row in sourcePhotos) {
        if (filterFieldName.contains("=")) {
          String operator = "=";
          if (filterFieldName.contains("!=")) operator = "!=";
          final String fieldName = filterFieldName.split(operator)[0];
          final String value = filterFieldName.split(operator)[1];
          if (operator == "=") {
            if (row[fieldName] != value) continue;
          } else {
            if (row[fieldName] == value) continue;
          }
        }

        newRow = Map.from(row);
        newRow["PhotoID"] = EBUtil.generateKey();
        newRow["InspectionID"] = lastAddedRow["InspectionID"];

        if (prefix!.isNotEmpty) {
          newRow["Annotation"] = prefixText! + newRow["Annotation"]!;
          newRow["Annotation"] = newRow["Annotation"]!.replaceAll("*cr*", "\n");
        }
        if (selectedGroups!.isNotEmpty) {
          final List<String> groups = selectedGroups.split(",");
          if (!groups.contains(newRow["@DisplayInGroupNumber"])) continue;
        }
        newRow["Used"] = setUsed! ? "Yes" : "No";
        await photos!.add(newRow);
      }
      selectedRowKey = selectSave;
    } else {
      // type == "all"  - Used for NRH only to copy photos from all previous inspections

      // List all inspections sorted by InspectionNumber
      final inspections = EBDatabase.collections["Inspections"];
      final photos = EBDatabase.collections["Photos"];
      final inspectionQuery = EBQuery(collectionName);
      inspectionQuery.loadRowsForParent();
      inspectionQuery.sortOnText("InspectionNumber", true);
      Map<String, String?> newRow;
      var nSeq = 0;
      final selectSave = selectedRowKey;
      for (var inspection in inspectionQuery.rows) {
        //if (inspection[keyName] == lastAddedRow[keyName]) continue; // Skip if it is the added inspections
        //print("-- Inspection # ${inspection["InspectionNumber"]}");
        inspections!.selectedRowKey = inspection["InspectionID"];
        final photoQuery = EBQuery("Photos");
        photoQuery.loadRowsForParent();
        photoQuery.sortOnText("@Seq", true);

        for (var photo in photoQuery.rows) {
          if (photo["Used"] != "Yes") continue;
          //print("- Photo ${photo["@Seq"]} inspection=${inspection["InspectionNumber"]}-${photo["InspectionNumber"]} photo=${photo["PhotoNumber"]}");
          if (photo["InspectionNumber"] != inspection["InspectionNumber"]) continue;
          nSeq += 1;
          newRow = Map.from(photo);
          newRow["PhotoID"] = EBUtil.generateKey();
          newRow["InspectionID"] = lastAddedRow["InspectionID"];
          newRow["@Seq"] = nSeq.toString().padLeft(4, "0");
          newRow["@GroupNumber"] = photo["@GroupNumber"];
          newRow["@DisplayGroupNumber"] = photo["@DisplayGroupNumber"];
          newRow["Annotation"] = photo["Annotation"];
          newRow["DoNotIncludeInReport"] = photo["DoNotIncludeInReport"];
          newRow["FileName"] = photo["FileName"];
          newRow["PhotoMarkup"] = photo["PhotoMarkup"];
          newRow["PhotoSize"] = photo["PhotoSize"];
          newRow["Used"] = "Yes";
          await photos!.add(newRow);
        }
      }
      selectedRowKey = selectSave;
    }
  }

  void alignParents() {
    // Set parent collection's selected row
    if (isChild) {
      parent!.selectedRowKey = selectedRow()[parent!.keyName];
      if (parent!.isChild) parent!.alignParents();
    }
  }

  void list([heading]) {
    heading ??= "";
    var msg = "\n\n$heading\n${"=" * heading.length}\n";

    var iRow = 0;
    for (EBDirective row in rows) {
      msg += "$iRow: $row\n";
      iRow += 1;
    }
    if (rows.isEmpty) {
      print("  Empty.");
    } else {
      print(msg);
    }
  }

  Future<void> listFirestore([heading]) async {
    print(" ");
    if (heading != null) print(heading + ":");
    var rowsFound = false;
    await fsCollection!.get().then((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        final row = <String, String?>{};
        for (String? key in doc.data().keys) {
          row[key!] = doc.data()[key];
        }
        print("${row[keyName]}: $row");
        rowsFound = true;
      }
    });

    if (!rowsFound) {
      print("  Empty.");
    }
  }

  void listProperties() {
    var childName = "";
    var parentName = "";
    String? parentKeyName = "";
    if (isChild) {
      parentName = parent!.collectionName;
      parentKeyName = parent!.keyName;
    }
    if (isParent) {
      childName = child!.collectionName;
    }

    print("---- PROPERTIES: COLLECTIONNAME: $collectionName  KEYNAME:$keyName SELECTED ROW:$selectedRowKey   "
        "ISPARENT:$isParent  CHILD:$childName    ISCHILD:$isChild PARENT:$parentName  PARENTKEY:$parentKeyName ");
  }

  // ========== Firestore methods
  Future<List<String>> firestoreKeys() async {
    final keys = <String>[];
    await fsCollection!.get().then((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        keys.add(doc.data()[keyName]);
      }
    });
    return keys;
  }

  Future<List<Map<String, String?>>> firestoreRows() async {
    final fsRows = <Map<String, String?>>[];
    await fsCollection!.get().then((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        final row = <String, String?>{};
        for (String? key in doc.data().keys) {
          row[key!] = doc.data()[key];
        }
        fsRows.add(row);
      }
    });
    return fsRows;
  }

  Future<void> deleteAllFirestoreRows() async {
    await fsCollection!.get().then((querySnapshot) {
      var n = 0;
      for (var doc in querySnapshot.docs) {
        doc.reference.delete();
        n += 1;
        if (n % 100 == 0) print(n);
      }
    });
  }

  Future<bool> validate([String? heading]) async {
    // Validates that the Firestore rows match the in-memory collection rows
    //   - Check that row counts match
    //   - For each row in collection.rows
    //     - get the document.
    //     - Check that all field in row are in the Firestore row
    //     - Check that field contains match.
    print(" ");
    if (heading != null) print("$heading:");
    final List<Map<String, String?>> fsRows = await firestoreRows();
    if (fsRows.length != rows.length) {
      print("*** validate error($collectionName) - row counts don't match.  Collection=${rows.length}  Firestore=${fsRows.length} ");
      return false;
    }
    EBDirective? fsRow = {};
    var errorFound = false;
    for (EBDirective row in rows) {
      fsRow = (await fsCollection!.doc(row[keyName]).get()).data();
      if (fsRow == null) {
        print("*** validateFirestore error($collectionName) - Missing Firestore row '${row[keyName]}'");
        errorFound = true;
      } else {
        for (var key in row.keys as Iterable<String?>) {
          if (!fsRow.containsKey(key)) {
            print("*** validateFirestore error($collectionName) - Missing field '$key' in row '${row[keyName]}'");
            errorFound = true;
          } else {
            if (fsRow[key] != row[key]) {
              print("*** validateFirestore error($collectionName) - Value mismatch in row '${row[keyName]}  Memory=${row[key]}  Firestore=${fsRow[key]}'");
              errorFound = true;
            }
          }
        }
      }
    }
    if (!errorFound) print("*** Validation succeeded");
    return !errorFound;
  }
}
