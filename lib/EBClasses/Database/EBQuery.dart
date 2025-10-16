import '../../extensions.dart';
import 'EBCollection.dart';
import 'EBDatabase.dart';

/*

Properties:
  - rows[]
  - filteredRows[]
  - selectList[]

Methods:
  - load
  - loadAllRowsFromCollection
  - loadRowsForParent
  - loadRowsForGrandParent
  - clearView
  - setView
  - sortOnText
  - sortOnNumeric
  - sortOnDate
  - clearFilters
  - addFilter
  - applyFilters
  - list
  - listFiltered
  - getSelectList
*/

class EBQuery {
  EBQuery(String name) {
    collection = EBDatabase.collections[name];
  }
  EBCollection? collection;
  String? fixedFilter = "";
  List<List<String>> filters = []; // {fieldName, filterValue}
  List<Map<String, String?>> rows = [];
  List<String> view = [];
  List<Map<String, String?>> filteredRows = [];

  // =========================  Load query rows ===================================

  void loadAllRowsFromCollection() {
    rows = [];
    for (var row in collection!.rows) {
      rows.add(Map.from(row));
    }
  }

  void loadRowsForParent() {
    if (!collection!.isChild) {
      loadAllRowsFromCollection();
      return;
    }
    rows = [];
    final parentKeyName = collection!.parent!.keyName;
    final parentKeyValue = collection!.parent!.selectedRowKey;
    final parentRow = collection!.parent!.selectedRow();
    Map<String, String?> newRow;
    for (var row in collection!.rows) {
      if (row[parentKeyName] == parentKeyValue) {
        newRow = {};
        newRow[collection!.keyName!] = row[collection!.keyName];

        // Add parent data
        for (String? parentKey in parentRow.keys) {
          newRow[parentKey!] = parentRow[parentKey];
        }

        // Add child data
        for (String? key in row.keys) {
          // Don't override parent data.
          // This shouldn't happen unless there is a defect that results in parent fields being in the child collection.
          //if (!newRow.containsKey(key)) {
          newRow[key!] = row[key];
          //}
        }
        rows.add(newRow);
      }
    }
  }

  void loadRowsForParentWithoutParentData() {
    if (!collection!.isChild) {
      loadAllRowsFromCollection();
      return;
    }
    rows = [];
    final parentKeyName = collection!.parent!.keyName;
    final parentKeyValue = collection!.parent!.selectedRowKey;
    final parentRow = collection!.parent!.selectedRow();
    Map<String, String?> newRow;
    for (var row in collection!.rows) {
      if (row[parentKeyName] == parentKeyValue) {
        newRow = {};
        newRow[collection!.keyName!] = row[collection!.keyName];

        // Add child data
        for (String? key in row.keys) {
          // Don't override parent data.
          // This shouldn't happen unless there is a defect that results in parent fields being in the child collection.
          if (!newRow.containsKey(key)) {
            newRow[key!] = row[key];
          }
        }
        rows.add(newRow);
      }
    }
  }

  void loadRowsForGrandParent() {
    if (!collection!.isChild) {
      loadAllRowsFromCollection();
    } else if (!collection!.parent!.isChild) {
      rows = [];
      Map<String, String?> newRow;

      // Process all parent rows
      for (var parentRow in collection!.parent!.rows) {
        // Add all rows that match this parent
        for (var row in collection!.rows) {
          if (row[collection!.parent!.keyName] == parentRow[collection!.parent!.keyName]) {
            newRow = {};
            newRow[collection!.keyName!] = row[collection!.keyName];

            // Add parent data
            for (String? parentKey in parentRow.keys) {
              newRow[parentKey!] = parentRow[parentKey];
            }

            // add child data
            for (String? key in row.keys) {
              // Don't override data.
              // This shouldn't happen unless there is a defect that results in parent fields being in the child collection.
              //if (!newRow.containsKey(key)) {
                newRow[key!] = row[key];
              //}
            }

            rows.add(newRow);
          }
        }
      }
    } else {
      rows = [];
      final gpKeyName = collection!.parent!.parent!.keyName;
      final gpKeyValue = collection!.parent!.parent!.selectedRowKey;
      final gpRow = collection!.parent!.parent!.selectedRow();
      Map<String, String?> newRow;

      // Process all parent rows that match the selected grandparent row
      for (var parentRow in collection!.parent!.rows) {
        if (parentRow[gpKeyName] == gpKeyValue) {
          // Add all rows that match this parent
          for (var row in collection!.rows) {
            if (row[collection!.parent!.keyName] == parentRow[collection!.parent!.keyName]) {
              newRow = {};
              newRow[collection!.keyName!] = row[collection!.keyName];

              // Add grandparent data
              for (String? gpKey in gpRow.keys) {
                newRow[gpKey!] = gpRow[gpKey];
              }

              // Add parent data
              for (String? parentKey in parentRow.keys) {
                // Don't override data.
                // This shouldn't happen unless there is a defect that results in parent fields being in the child collection.
                if (!newRow.containsKey(parentKey)) {
                  newRow[parentKey!] = parentRow[parentKey];
                }
              }

              // add child data
              for (String? key in row.keys) {
                // Don't override data.
                // This shouldn't happen unless there is a defect that results in parent fields being in the child collection.
                if (!newRow.containsKey(key)) {
                  newRow[key!] = row[key];
                }
              }
              rows.add(newRow);
            }
          }
        }
      }
    }
  }

  void loadAllRowsWithParentFields() {
    // This method loads all rows with all fields from all parent collections (parent... grandParent... etc)
    EBDatabase.saveSelectedRowKeys();

    void moveFields(Map<String, String?> row1, Map<String, String?> row2) {
      for (String? fldName in row1.keys) {
        row2[fldName!] = row1[fldName];
        //print("- Move $fldName ${row1[fldName]}");
      }
    }

    void addParentFields(Map<String, String?> row, EBCollection collection, Map<String, String?> childRow) {
      // If there is no parent collection, then return
      if (!collection.isChild) return;
      //print("=== Copy parent fields for ${collection.parent.collectionName}  key=${childRow[collection.parent.keyName]} ");

      // Select the parent row that matches the child
      collection.parent!.selectedRowKey = childRow[collection.parent!.keyName];

      // Copy the parent's parent
      addParentFields(row, collection.parent!, collection.parent!.selectedRow());

      // Copy fields
      moveFields(collection.parent!.selectedRow(), row);
    }

    rows = [];
    Map<String, String?> newRow;
    final nRow = 0;
    for (var row in collection!.rows) {
      //if (nRow > 50) break;
      //nRow += 1;
      //print("======= Copy row $nRow: ${collection.collectionName} ${row[collection.keyName]}  ${row["InspectionID"]}");
      newRow = {};
      addParentFields(newRow, collection!, row);
      moveFields(row, newRow);
      rows.add(Map.from(newRow));
    }

    EBDatabase.restoreSelectedRowKeys();
  }

  // ================== view ===============================
  void clearView() {
    view = [];
  }

  void setView(String fieldNames) {
    view = fieldNames.split(",");
  }

  // =========================  Sort on text, numeric or date ===================================
  void sort(String field, bool ascending) {
    if (field.endsWith("Number")) {
      sortOnNumeric(field, ascending);
    } else if (field.endsWith("Date")) {
      sortOnDate(field, ascending);
    } else {
      sortOnText(field, ascending);
    }
  }

  void sortOnText(String sortField, bool ascending) {
    for (var row in rows) {
      if (!row.containsKey(sortField)) row[sortField] = "";
    }
    //rows = ascending? rows.sortByProperty(sortField): rows.sortByPropertyDesc(sortField);
    if (ascending) {
      rows = rows..sort((a, b) => (a[sortField]!.toUpperCase()).compareTo(b[sortField]!.toUpperCase()));
    } else {
      rows = rows..sort((b, a) => (a[sortField]!.toUpperCase()).compareTo(b[sortField]!.toUpperCase()));
    }
  }

  void sortOnNumeric(String sortField, bool ascending) {
    for (var row in rows) {
      if (!row.containsKey(sortField)) row[sortField] = "";
    }
    //rows = ascending? rows.sortByProperty(sortField): rows.sortByPropertyDesc(sortField);
    if (ascending) {
      rows = rows..sort((a, b) => (a[sortField]!.toUpperCase()).toString().padNumeric().compareTo(b[sortField]!.toUpperCase().toString().padNumeric()));
    } else {
      rows = rows..sort((b, a) => (a[sortField]!.toUpperCase()).toString().padNumeric().compareTo(b[sortField]!.toUpperCase().toString().padNumeric()));
    }
  }

  void sortOnDate(String sortField, bool ascending) {
    for (var row in rows) {
      if (!row.containsKey(sortField)) row[sortField] = "";
    }
    //rows = ascending? rows.sortByProperty(sortField): rows.sortByPropertyDesc(sortField);
    if (ascending) {
      rows = rows..sort((a, b) => (a[sortField]!.toUpperCase()).toString().sortableDate().compareTo(b[sortField]!.toUpperCase().toString().sortableDate()));
    } else {
      rows = rows..sort((b, a) => (a[sortField]!.toUpperCase()).toString().sortableDate().compareTo(b[sortField]!.toUpperCase().toString().sortableDate()));
    }
  }

  // =========================  Filter on text or date ===================================
  void clearFilters() {
    fixedFilter = "";
    filters = [];
    filteredRows = rows;
  }

  void addTextFilter(String? fieldName, String filterValue) {
    filters.add(["Text", fieldName!, filterValue]);
  }

  void addDateFilter(String fieldName, String filterValue) {
    filters.add(["Date", fieldName, filterValue]);
  }

  void applyFilters() {
    filteredRows = getFilteredRows("");
  }

  List<Map<String, String?>> getFilteredRows(String exceptFieldName) {
    if (fixedFilter!.isEmpty && filters.isEmpty) {
      return rows;
    }

    var combinedFilters = <List<String>>[];
    if (fixedFilter!.isNotEmpty) {
      final fieldName = fixedFilter!.split("=")[0];
      final value = fixedFilter!.split("=")[1];
      combinedFilters = [
        ["Fixed", fieldName, value]
      ];
    }
    combinedFilters.addAll(filters);
    String? filterType;
    String? filterFieldName;
    String? filterValue;
    final resultRows = <Map<String, String?>>[];
    final months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"];

    for (var row in rows) {
      var match = true;
      // Check all filters.  If any don't match, the row is not included

      for (var iFilter = 0; iFilter < combinedFilters.length; iFilter++) {
        if (!match) break; // If a previous filter for this row failed, then skip the remaining filters.

        filterType = combinedFilters[iFilter][0];
        filterFieldName = combinedFilters[iFilter][1];
        filterValue = combinedFilters[iFilter][2];
        if (filterFieldName == exceptFieldName && filterType != "Fixed") continue;
        if (filterType == "Fixed") filterType = "Text";
        if (!row.containsKey(filterFieldName)) row[filterFieldName] = "";
        match = true;
        if (filterType == "Text") {
          if (filterValue.contains("*")) {
            final requiredMatches = filterValue.split("*");
            for (var matchVal in requiredMatches) {
              if (matchVal.isEmpty) continue;
              if (!row[filterFieldName]!.toLowerCase().contains(matchVal.toLowerCase())) {
                match = false;
                break;
              }
            }
          } else if (filterValue.toLowerCase().contains(" or ")) {
            final rowVal = row[filterFieldName].toString().toLowerCase();
            final match1 = (rowVal == filterValue.toLowerCase().split(" or ")[0]);
            final match2 = (rowVal == filterValue.toLowerCase().split(" or ")[1]);
            if (!match1 && !match2) {
              match = false;
              break;
            }
          } else if (filterValue.toLowerCase() == "notempty") {
            final rowVal = row[filterFieldName].toString();
            if (rowVal.isEmpty) {
              match = false;
              break;
            }
          } else {
            if (!row[filterFieldName].toString().toLowerCase().startsWith(filterValue.toLowerCase().trim())) {
              match = false;
              break;
            }
          }
        } else {
          // Date filter
          if (filterValue.length == 3) {
            var mm = (months.indexOf(filterValue.toLowerCase()) + 1).toString();
            if (mm == "0") continue; // If not found, then don't filter
            if (mm.length == 1) mm = "0$mm";
            final thisDate = row[filterFieldName]!.sortableDate();
            if (thisDate.substring(4, 6) != mm) {
              match = false;
              break;
            }
          } else {
            final sortableValue = filterValue.sortableDate();
            if (sortableValue.length == 8) {
              if (row[filterFieldName]!.sortableDate() != filterValue.sortableDate()) {
                match = false;
                break;
              }
            }
          }
          if (!match) break;
        }
      }
      if (match) {
        resultRows.add(row);
      }
    }

    return resultRows;
  }

  // ================ Get unique values (for filter select lists) =======================
  List<String?> getSelectList(String fieldName) {
    final selectList = <String?>[];

    // Apply all filters except current column
    final selectRows = getFilteredRows(fieldName);

    // Get unique values
    for (var row in selectRows) {
      if (!row.containsKey(fieldName)) continue;
      if (row[fieldName] == null) continue;
      if (row[fieldName]!.isEmpty) continue;
      if (!selectList.contains(row[fieldName])) {
        selectList.add(row[fieldName]);
      }
    }
    selectList.sort();
    return selectList;
  }

  // ================ Other ======================================================

  String queryView() {
    var msg = "";
    for (Map<String, dynamic> row in rows) {
      if (view.isNotEmpty) {
        msg += "{";
        for (var fld in view) {
          msg += "${fld.trim()}: ${row[fld.trim()]}, ";
        }
        msg = msg.removeLast();
        msg += "}, ";
      } else {
        msg += "$row\n";
      }
    }
    msg = msg.removeLast();

    if (rows.isEmpty) {
      return "--- Empty.";
    } else {
      return msg;
    }
  }

  String filteredQueryView() {
    var msg = "";
    for (Map<String, dynamic> row in filteredRows) {
      if (view.isNotEmpty) {
        msg += "{";
        for (var fld in view) {
          msg += "${fld.trim()}: ${row[fld.trim()]}, ";
        }
        msg = msg.removeLast();
        msg += "}, ";
      } else {
        msg += "$row\n";
      }
    }
    if (msg.isNotEmpty) msg = msg.removeLast();

    if (rows.isEmpty) {
      return "--- Empty.";
    } else {
      return msg;
    }
  }

  void list([heading]) {
    heading ??= "";
    var msg = "$heading\n${"=" * heading.length}\n";

    var iRow = 0;
    for (Map<String, dynamic> row in rows) {
      if (view.isNotEmpty) {
        msg += "$iRow: {";
        for (var fld in view) {
          msg += "${fld.trim()}: ${row[fld.trim()]}, ";
        }
        msg = msg.removeLast();
        msg += "}\n";
        iRow += 1;
      } else {
        msg += "$iRow: ";
        msg += "$row\n";
        iRow += 1;
      }
    }

    if (rows.isEmpty) {
      print("--- Empty.");
    } else {
      print(msg);
    }
  }

  void listFiltered([heading]) {
    var msg = "\n\n$heading\n${"=" * heading.length}\n";

    var iRow = 0;
    for (Map<String, dynamic> row in filteredRows) {
      msg += "$iRow: {";
      if (view.isNotEmpty) {
        for (var fld in view) {
          msg += "${fld.trim()}: ${row[fld.trim()]}, ";
        }
        msg = msg.removeLast().removeLast();
        msg += "}\n";
        iRow += 1;
      } else {
        msg += "$row\n";
        iRow += 1;
      }
    }

    if (rows.isEmpty) {
      print("--- Empty.");
    } else {
      print(msg);
      iRow += 1;
    }
  }
}
