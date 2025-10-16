// This class process EBList reorder events
import '../../widgets/alert.dart';
import '../Database/EBAuth.dart';
import '../Database/EBDatabase.dart';
import '../Other/EBUtil.dart';
import 'EBList.dart';

class EBListReorder {
  EBListReorder(EBList l) {
    list = l;
  }
  late EBList list;
  //EBCollection photos = EBDatabase.collections["Photos"]!;
  Future<void> reorder(int oldIndex, int newIndex) async {
    if (EBDatabase.online && !(await EBUtil.isConnected())) {
      await alert(context: list.context!, title: "List row move is not available", message: "No Internet connection.");
      return;
    }

    if (list.fixedGroups || list.parentGroups) {
      await reorderWithGroups(oldIndex, newIndex);
    } else {
      await reorderNoGroups(oldIndex, newIndex);
    }
    await list.collection!.renumber();
  }

  Future<void> reorderNoGroups(int oldIndex, int newIndex) async {
    final Map<String, String?> sourceRow = list.query.rows[oldIndex];
    final String keyName = list.collection!.keyName!;
    final Map<String, String> revisedRow = {};

    // ----- Carry Forward Error checks -----------------
    bool carryForward = false;
    if (EBAuth.templateName!.startsWith("aquacoast")) carryForward = true;
    if (EBAuth.templateName == "northEast") carryForward = true;
    if (EBAuth.templateName == "travelers") carryForward = true;
    if (EBAuth.templateName == "erc") carryForward = true;
    if (EBAuth.templateName == "testReorder02") carryForward = true;
    if (carryForward) {
      // Check that the move is not for a previous inspection photo
      final currentInspectionNumber = EBDatabase.collections["Inspections"]!.selectedRow()["InspectionNumber"];
      if (sourceRow["InspectionNumber"] != currentInspectionNumber) {
        await alert(context: list.context!, title: "INVALID PHOTO MOVE", message: "Previous inspection photos can not be moved");
        return;
      }
      // Check that it is not within previous inspection photos, if moved up.
      if (newIndex < oldIndex) {
        final Map<String, String?> nextRow = list.query.rows[newIndex];
        if (nextRow["InspectionNumber"] != currentInspectionNumber) {
          await alert(context: list.context!, title: "INVALID PHOTO MOVE", message: "Photo must be moved after previous inspection photos");
          return;
        }
      }
    }

    // newSeq is set to the @Seq for the preceeding row + "01" i.e. 000401
    // If the move is to the top, there is no preceeding row. Set to "00" to sort before "0000".
    String newSeq = "00";
    if (newIndex > 0) {
      newSeq = "${list.query.rows[newIndex - 1]["@Seq"]}01";
    }

    revisedRow[keyName] = sourceRow[keyName]!;
    revisedRow["@Seq"] = newSeq;
    await list.collection!.update(revisedRow);
  }

  Future<void> reorderWithGroups(int oldIndex, int newIndex) async {
    // ==================== Fixed groups ==============
    // displayedRows[] contains the rows in the EBList display, with group rows and data rows.
    //   {"RowType": "Group", "@GroupNumber": "n"}
    //   {"RowType": "Data", "@Seq": "000n", "RowID": key, "@DisplayInGroupNumber": "n", "InspectionNumber": "n", "Used": "Yes/No"}
    //
    // The following fields are updated in the moved row:
    //   @Seq                  - Renumbered rows.
    //   @DisplayInGroupNumber - Updated for the moved row, if it is moved to a new group

    // ==================== Parent groups =============
    // displayedRows[]:
    //   {RowType:"Group", ParentID: key}
    //   {RowType:"Data", ParentID: key, @Seq: s, RowID: s}

    final Map<String, String?> sourceRow = list.displayedRows[oldIndex];
    final String keyName = list.collection!.keyName!;
    final Map<String, String> revisedRow = {};

    // ===== Error checks ===================
    if (sourceRow["RowType"] == "Group") {
      await alert(context: list.context!, title: "INVALID PHOTO MOVE", message: "Group rows can not be moved");
      return;
    }

    if (newIndex == 0) {
      await alert(context: list.context!, title: "INVALID PHOTO MOVE", message: "First row must be a Group row");
      return;
    }

    // newSeq is set to the @Seq for the preceeding row + "01" i.e. 000401
    // If the move is to the top, there is no preceeding row. Set to "00" to sort before "0000".
    final String newSeq = "${list.displayedRows[newIndex - 1]["@Seq"]}01";

    revisedRow[keyName] = sourceRow["RowID"]!;
    revisedRow["@Seq"] = newSeq;

    // Fixed groups - Update @DisplayInGroupNumber
    if (list.fixedGroups) {
      String newDisplayInGroupNumber = "0";
      // Find last group row
      for (int idx = newIndex - 1; idx >= 0; idx--) {
        if (list.displayedRows[idx]["RowType"] == "Group") {
          newDisplayInGroupNumber = list.displayedRows[idx]["@GroupNumber"]!;
          break;
        }
      }
      revisedRow["@DisplayInGroupNumber"] = newDisplayInGroupNumber;
    } else {
      String newParentID = "0";
      // Find last group row
      for (int idx = newIndex - 1; idx >= 0; idx--) {
        if (list.displayedRows[idx]["RowType"] == "Group") {
          newParentID = list.displayedRows[idx]["ParentID"]!;
          break;
        }
      }
      revisedRow["AreaID"] = newParentID;
    }

    await list.collection!.update(revisedRow);
    return;
  }
}
