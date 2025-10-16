import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../Compiler/EBTypes.dart';
import '../Other/EBAppController.dart';
import '../Other/EBUtil.dart';
import 'EBDatabase.dart';
import 'EBDatabaseProcedures.dart';
import 'EBParse.dart';

class EBDatabaseScripts {
  static Map<String, EBDirectives?> scripts = {}; // Pre-loaded scripts (Load etc)

  static Future<void> run(EBDirectives directives) async {
    final mode = "Test";
    String? collectionName = "";

    for (var directive in directives) {
      switch (directive["action"]) {
        case "dbcopy":
          final fsCollection = FirebaseFirestore.instance.collection("appData").doc(directive["from"]).collection(directive["collection"].toLowerCase());
          final rows = <Map<String, String?>>[];
          Map<String, String?> row;
          var nAdded = 0;
          await fsCollection.get().then((QuerySnapshot querySnapshot) {
            for (var doc in querySnapshot.docs) {
              final d = doc.data() as Map<dynamic, dynamic>;
              row = {};
              for (var fld in d.keys as Iterable<String>) {
                row[fld] = doc[fld];
              }
              rows.add(row);
              nAdded += 1;
            }
          });
          debugPrint("${rows.length} ${directive["collection"]} rows copied to ${directive["to"]}");
          await EBDatabaseProcedures.createFirestoreCollection(directive["to"], directive["collection"].toLowerCase(), directive["key"], rows);
          break;

        case "dbtest":
          debugPrint("EBDatabaseScripts dbTest");
          break;

        case "dbcreate": // name(r), key(r), parent(=), sequence(=), database(=), groups(=), database(=)
          print("dbCreate");
          EBDatabase.createCollection(directive);
          print(EBDatabase.collectionList);
          break;

        case "dblistx":
          print("dbList");
          break;

        case "dbuse":
          print("dbUse ${directive["collection"]}");
          collectionName = directive["collection"];
          break;

        case "dbselect":
          print("dbSelect ${directive["row"]}");
          break;

        case "dbfind":
          print("dbFind $directive");
          var found = false;
          for (var row in EBDatabase.collections["Projects"]!.rows) {
            if (row["ProjectName"] == directive["projectname"]) {
              print("--- Found ${row["ProjectID"]}");
              EBDatabase.collections["Projects"]!.selectedRowKey = row["ProjectID"];
              found = true;
              break;
            }
          }
          print("--- Not found");
          break;

        case "dbnext":
          print("dbNext");
          EBDatabase.collections[collectionName]!.moveNext();
          break;

        case "dbadd":
          debugPrint("dbAdd $directive");
          await EBDatabase.collections["Projects"]!.add({"ProjectName": "Proj 3"});

          // print("dbAdd");
          // print(EBDatabase.collections.keys);
          // EBDatabase.demoMode = true;
          // Map<String, String> row = {};
          // for (String fld in directive.keys) {
          //   if (fld == "action") continue;
          //   row[fld] = directive[fld];
          // }
          // //dbCollection.add(row);
          // //debugResult("dbaction", "dbAdd");
          // EBDatabase.collections["test1"].add(row);
          // print("====== dbAdd ${EBDatabase.collections["Tests"].rows}");
          break;

        case "dbupdate":
          print("bdUpdate");
          //debugResult("dbaction", "dbUpdate");
          break;

        case "dbdelete":
          // print("dbDelete");
          // List<Map<String,dynamic>> deleteRows = [];
          // for (Map<String, String> row in EBDatabase.collections["Projects"].rows) {
          //   if (row["ProjectName"] == "Proj 3") deleteRows.add(row);
          // }

          // for (Map<String, String> row in deleteRows) {
          //   EBDatabase.collections["Projects"].delete(row);
          // }
          // //debugResult("dbaction", "dbDelete");
          break;

        case "dbclear":
          print("dbClear");
          debugResult("dbaction", "dbClear");
          break;

        // case "dblist":
        //   String dir = "<repeat count=5><drawLabel data=abc/> <MoveDown .2/> </repeat>";
        //   EBCompile.compileErrors = [];
        //   EBLirectiveList compiled = EBCompile.compileSection(dir, "TestForm", "Form");
        //   break;

        case "dblist":
          // print("EBExecute.dbList");
          // String dbFields = "projectname";
          // if (dbFields.isNotEmpty) {
          //   EBCollection dbCollection = EBDatabase.collections["Projects"];
          //   String msg = "\n===== COLLECTION: ${dbCollection.collectionName} ===========================\n";
          //   List fldNames = ["ProjectNumber", "ProjectName"]; //dbFields.split(",");
          //   int iRow = 0;

          //   for (Map row in dbCollection.rows) {
          //     msg += "$iRow: {";
          //     bool first = true;
          //     for (String fldName in fldNames) {
          //       if (row.containsKey(fldName.trim())) {
          //         if (!first) msg += ",";
          //         first = false;
          //         msg += "$fldName:${row[fldName.trim()]}";
          //       }
          //     }
          //     msg += "}\n";
          //     iRow += 1;
          //   }
          //   print(msg);
          // } else {
          //   print("\n===== COLLECTION: ${dbCollection.collectionName}\n${dbCollection.rows.displayFormat("")}");
          // }
          break;

        case "dbload":
          // These is also dbLoad logic in EBOffline.
          // This logic handles the load Script
          final String? templateName = directive["collection"].split(".")[0];
          final String collectionName = directive["collection"].split(".")[1];
          final fsLoad = FirebaseFirestore.instance.collection("appData").doc(templateName).collection(collectionName.toLowerCase());

          Query<EBDirective> query;

          String filterField = "";
          String filterValue = "";
          query = fsLoad;
          if (directive.containsKey("filter")) {
            if (directive["filter"].split("=").length > 2) {
              // Multiple filters:   filter='Field1=Value1, Field2=Value2'
              final List<String> aFilters = directive["filter"].split(",");
              for (var filter in aFilters) {
                filterField = filter.split("=")[0].trim();
                filterValue = filter.split("=")[1].trim();
                filterValue = EBDatabase.evaluate(filterValue)!.trim();

                if (filterField.endsWith("!")) {
                  // field != exp
                  filterField = filterField.substring(0, filterField.length - 1).trim();
                  debugPrint("===== $filterField  $filterValue");
                  query = query.where(filterField, isNotEqualTo: filterValue);
                } else {
                  query = query.where(filterField, isEqualTo: filterValue);
                }
              }
            } else {
              // Single filter:   filter='Field1=Value'  OR  filder='Field1=Value1,Value2'
              filterField = directive["filter"].split("=")[0].trim();
              filterValue = directive["filter"].split("=")[1].trim();
              filterValue = EBDatabase.evaluate(filterValue)!;
              if (filterValue.contains(",")) {
                final aFilters = <String>[];
                for (var val in filterValue.split(",")) {
                  aFilters.add(val.trim());
                }
                query = fsLoad.where(filterField, whereIn: aFilters);
              } else {
                if (filterField.endsWith("!")) {
                  // field != exp
                  filterField = filterField.substring(0, filterField.length - 1).trim();
                  debugPrint("===== $filterField  $filterValue");
                  query = query.where(filterField, isNotEqualTo: filterValue);
                } else {
                  query = query.where(filterField, isEqualTo: filterValue);
                }
              }
            }
          }

          var filterToParent = false;
          final parentKeys = [];
          final c = EBDatabase.collections[collectionName]!;
          final parent = c.parent;
          if (EBDatabase.collections[collectionName]!.isChild) {
            filterToParent = true;
            for (var row in EBDatabase.collections[collectionName]!.parent!.rows) {
              parentKeys.add(row[parent!.keyName]);
            }
          }

          EBDatabase.collections[collectionName]!.rows = [];
          Map<String, String?> row;
          final p = EBParse();
          await query.get().then((querySnapshot) {
            final nRequired = querySnapshot.docs.length;
            var nLoaded = 0;
            var nConverted = 0;
            var convertMarkupRequested = false;
            var markupConverted = false;
            String? markupField = "";
            final keyName = EBDatabase.collections[collectionName]!.keyName;
            if (directive.containsKey("convertmarkup")) {
              convertMarkupRequested = true;
              markupField = directive["convertmarkup"];
            }

            for (var doc in querySnapshot.docs) {
              final d = doc.data();
              row = {};

              for (var fld in d.keys) {
                if (fld.contains(".") || fld.contains("%") || fld.contains("<")) {
                  //debugPrint("========= $collectionName  $keyName=${row[keyName]} Field=$fld Contains invalid character (.% or <)");
                } else {
                  try {
                    row[fld] = doc[fld];
                  } catch (e) {
                    row[fld] = "";
                    debugPrint("*** dbDownload data error Projects $fld $e in $collectionName ***");
                  }
                }
              }

              markupConverted = false;
              if (convertMarkupRequested) {
                if (row.containsKey(markupField)) {
                  if (row[markupField]!.length <= 15) {
                    row[markupField!] = "";
                    markupConverted = true;
                    nConverted += 1;
                  }
                  if (row[markupField]!.startsWith("v02.00")) {
                    p.cvtMarkup(row, markupField);
                    markupConverted = true;
                  }
                }
                if (markupConverted) nConverted += 1;
              }
              if (filterToParent) {
                if (parentKeys.contains(row[parent!.keyName])) {
                  EBDatabase.collections[collectionName]!.rows.add(row);
                  if (markupConverted) EBDatabase.collections[collectionName]!.update(row.cast());
                  nLoaded += 1;
                }
              } else {
                EBDatabase.collections[collectionName]!.rows.add(row);
                if (markupConverted) EBDatabase.collections[collectionName]!.update(row.cast());
                nLoaded += 1;
              }

              // if (filterMultipleValues.isNotEmpty) {

              // }
            }
            debugPrint("--- $templateName.$collectionName # rows loaded = $nLoaded,  # markup converted = $nConverted.");
          });

          // Filter with multiple values in the source rows
          //   i.e.  ClientUsers in ReportViewers:   "Jim,John" will be selected for both FullName Jim   and FullName John
          //  <dbLoad .... filterwithmultiple='ClientUsers=user.FullName'

          if (directive.containsKey("filterwithmultiple")) {
            final String? sourceField = directive["filterwithmultiple"].split("=")[0]; // i.e. ClientUsers
            String? matchValue = directive["filterwithmultiple"].split("=")[1]; // i.e. user.FullName
            matchValue = EBDatabase.evaluate(matchValue)!.toLowerCase(); // i.e. Brandon Hexham
            debugPrint("FilterWithMultiple $sourceField  $matchValue");
            final filteredRows = <Map<String, String?>>[];
            bool include;
            for (var row in EBDatabase.collections[collectionName]!.rows) {
              include = false;
              for (var sourceValue in row[sourceField]!.split(",")) {
                if (sourceValue.trim().toLowerCase() == matchValue) {
                  include = true;
                }
              }
              if (include) filteredRows.add(row);
            }
            EBDatabase.collections[collectionName]!.rows = filteredRows;
          }

          break;

        case "dbcreateaccount":
          final row = <String, String?>{};
          row["AccountID"] = directive["accountid"];
          row["AccountName"] = directive["accountname"];
          row["TemplateName"] = directive["templatename"];
          row["UserGroupList"] = directive["usergrouplist"];
          final fsAccounts = FirebaseFirestore.instance.collection("appData").doc("authenticate").collection("accounts");
          await fsAccounts.doc(row["AccountID"]).set(row);
          //logMsg("Account ${row["AccountName"]} added.");
          break;

        case "dbcreateusergroup":
          final row = <String, String?>{};
          row["UserGroupID"] = EBUtil.generateKey();
          row["AccountID"] = directive["accountid"];
          row["UserGroupName"] = directive["usergroupname"];
          row["Collections"] = "All";
          row["MenuItems"] = "All";
          final fsUserGroups = FirebaseFirestore.instance.collection("appData").doc("authenticate").collection("usergroups");
          await fsUserGroups.doc(row["UserGroupID"]).set(row);
          //logMsg("UserGroup ${row["UserGroupName"]} added.");
          break;

        case "dbcreateuser":
          final row = <String, String?>{};
          row["UserID"] = EBUtil.generateKey();
          row["AccountID"] = directive["accountid"];
          row["UserName"] = directive["username"];
          row["Password"] = directive["password"];
          row["FullName"] = directive["fullname"];
          row["UserGroup"] = directive["usergroup"];
          final fsUsers = FirebaseFirestore.instance.collection("appData").doc("authenticate").collection("users");
          await fsUsers.doc(row["UserID"]).set(row);
          //logMsg("User ${row["UserName"]} added.");
          break;

        case "dbcreatetemplate":
          final fsTemplate = FirebaseFirestore.instance.collection("templates").doc(directive["source"]);
          final templateDoc = await fsTemplate.get();
          final String? templateSource = templateDoc.data()!["source"];
          final row = <String, String?>{};
          row["TemplateID"] = directive["templateid"];
          row["AccountID"] = directive["accountid"];
          row["source"] = templateSource;
          row["devSource"] = templateSource;
          row["ebs2Source"] = "";
          row["Live"] = "No";
          final fsTemplates = FirebaseFirestore.instance.collection("templates");
          await fsTemplates.doc(row["TemplateID"]).set(row);
          //logMsg("Template ${row["TemplateID"]} copied from ${directive["source"]} template.");
          break;

        default:
          print("**** EBDatabase.run Invalid directive ${directive["action"]}");
      }
    }
  }

//   String database = "";
//   String activeCollection = "";
//   EBCollection c;
//   String msg = "";
//   bool terminated = false;
//   List<String> deviceImages = [];
//   List<String> missingImages = [];

  void loadScripts() {
    if (EBAppController.compiledTemplate.containsKey("Scripts")) {
      final scriptList = EBAppController.compiledTemplate["Scripts"]!;
      for (var script in scriptList) {
        final String scriptName = script["name"];
        EBDatabaseScripts.scripts[scriptName] = script["directives"];
      }
    }
  }

  Future<void> executeScript(String name) async {
    if (EBDatabaseScripts.scripts.containsKey(name)) {
      await EBDatabaseScripts.run(EBDatabaseScripts.scripts[name]!);
      appController.reloadApp();
    }
  }
}
// }

// static run(EBLirectiveList directives) {
//     String mode = "Test";

//     for (EBDirective directive in directives) {
//       switch (directive["action"]) {
//         case "dbcreate": // name(r), key(r), parent(=), sequence(=), database(=), groups(=), database(=)
//           print("dbCreate");
//           EBDatabase.createCollection(directive);
//           print(EBDatabase.collections.keys);
//           break;

//         case "dblistx":
//           print("dbList");
//           break;

//         case "dbuse":
//           print("dbUse ${directive["collection"]}");
//           break;

//         case "dbselect":
//           print("dbSelect ${directive["row"]}");
//           break;

//         case "dbfind":
//           print("dbFind $directive");
//           bool found = false;
//           for (Map<String, String> row in EBDatabase.collections["Projects"].rows) {
//             if (row["ProjectName"] == directive["projectname"]) {
//               print("--- Found ${row["ProjectID"]}");
//               EBDatabase.collections["Projects"].selectedRowKey = row["ProjectID"];
//               found = true;
//               break;
//             }
//           }
//           print("--- Not found");
//           break;

//         case "dbnext":
//           print("dbNext");
//           break;

//         case "dbset":
//           print("dbSet");
//           // String collection;
//           // String field;
//           // String value;
//           // Map<String, String> row;

//           // for (String attr in directive.keys) {
//           //   if (attr == "action") continue;
//           //   if (attr == "dirnum") continue;
//           //   collection = attr.split(".")[0];
//           //   field = attr.split(".")[1];
//           //   value = directive[attr];
//           //   row = EBDatabase.collectionsByReference[collection].selectedRow();
//           //   for (String fld in row.keys) {
//           //     if (field == fld.toLowerCase()) {
//           //       row[fld] = value;
//           //     }
//           //   }
//           // }
//           break;

//         case "dbadd":
//           print("dbAdd");
//           // print(EBDatabase.collections.keys);
//           // EBDatabase.demoMode = true;
//           // Map<String, String> row = {};
//           // for (String fld in directive.keys) {
//           //   if (fld == "action") continue;
//           //   row[fld] = directive[fld];
//           // }
//           // //dbCollection.add(row);
//           // //debugResult("dbaction", "dbAdd");
//           // EBDatabase.collections["test1"].add(row);
//           //print("====== dbAdd ${EBDatabase.collections["Tests"].rows}");
//           break;

//         case "dbupdate":
//           print("bdUpdate");
//           //debugResult("dbaction", "dbUpdate");
//           break;

//         case "dbdelete":
//           print("dbDelete");
//           //debugResult("dbaction", "dbDelete");
//           break;

//         case "dbclear":
//           print("dbClear");
//           debugResult("dbaction", "dbClear");
//           break;

//         // case "dblist":
//         //   String dir = "<repeat count=5><drawLabel data=abc/> <MoveDown .2/> </repeat>";
//         //   EBCompile.compileErrors = [];
//         //   EBLirectiveList compiled = EBCompile.compileSection(dir, "TestForm", "Form");
//         //   break;

//         case "dblist":
//           print("EBExecute.dbList");
//           String dbFields = "projectname";
//           if (dbFields.isNotEmpty) {
//             EBCollection dbCollection = EBDatabase.collections["Projects"];
//             String msg = "\n===== COLLECTION: ${dbCollection.collectionName} ===========================\n";
//             List fldNames = ["ProjectNumber", "ProjectName"]; //dbFields.split(",");
//             int iRow = 0;

//             for (Map row in dbCollection.rows) {
//               msg += "$iRow: {";
//               bool first = true;
//               for (String fldName in fldNames) {
//                 if (row.containsKey(fldName.trim())) {
//                   if (!first) msg += ",";
//                   first = false;
//                   msg += "$fldName:${row[fldName.trim()]}";
//                 }
//               }
//               msg += "}\n";
//               iRow += 1;
//             }
//             print(msg);
//           } else {
//             print("\n===== COLLECTION: ${dbCollection.collectionName}\n${dbCollection.rows.displayFormat("")}");
//           }
//           break;

//         case "dbload":
//           print("-----\n${directive["rows"]}");
//           print("----- ${directive["rows"].toString().toCollectionRows()}");
//           break;

//         default:
//           print("**** EBDatabase.run Invalid directive ${directive["action"]}");
//       }
//     }

//   void run(EBLirectiveList directives) async {
//     bool dbSetDone = false;
//     bool dbUseDone = false;
//     Map errorDirective;
//     bool dbSetOkay() {
//       // if (!dbSetDone) {
//       //   logMsg("*** dbSet directive required - procedure terminated ***");
//       //   logMsg("*** $errorDirective ***");
//       // }
//       // terminated = !dbSetDone;
//       // return dbSetDone;
//       return true;
//     }

//     bool dbUseOkay() {
//       if (!dbUseDone) {
//         logMsg("*** dbUse directive required - procedure terminated ***");
//         logMsg("*** $errorDirective ***");
//       }
//       terminated = !dbUseDone;
//       return dbUseDone;
//     }

//     Map<String, String> stringToMap(String row) {
//       // "ProjectNumber=123,ProjectName=Proj1"
//       // Remove extended Ascii quotes
//       // int iCode = row.codeUnitAt(0);
//       // if (iCode == 8216 || iCode == 8217 || iCode == 8220 || iCode == 8221) row = row.substring(1);
//       // iCode = row.codeUnitAt(row.length - 1);
//       // if (iCode == 8216 || iCode == 8217 || iCode == 8220 || iCode == 8221) row = row.substring(0, row.length - 1);
//       Map<String, String> result = {};
//       String fld;
//       String value;
//       for (String assign in row.split(",")) {
//         fld = assign.split("=")[0];
//         value = assign.split("=")[1];
//         result[fld] = value;
//       }
//       return result;
//     }

//     bool dbExitDirective = false;
//     for (EBDirective directive in directives) {
//       errorDirective = directive;
//       switch (directive["action"]) {
//         case "dbmode":
//           if (directive["online"]) {
//             // bool isConnected = await EBUtil.isConnected();
//             // if (!isConnected) {
//             //   logMsg("Run Online is not available - There is no Internet connection.");
//             //   return;
//             // }
//             EBDatabase.pref.setString("online", "Yes");

//           } else if (directive["offline"]) {
//             for (String collectionName in EBDatabase.collections.keys) {
//               EBDatabase.collections[collectionName].fsCollection = null;
//             }
//             FirebaseFirestore.instance.terminate();
//             EBDatabase.online = false;
//             EBDatabase.pref.setString("online", "No");
//             await dbLoad({"tables": true});
//           }
//           break;

//         case "dbload":
//           if (dbSetOkay()) {
//             //String attr1 = directive["collection"].isNotEmpty ? " Collection=${directive["collection"]}" : "";
//             //String attr2 = directive["filter"].isNotEmpty ? " Filter=${directive["filter"]}" : "";
//             //logMsg("dbLoad $attr1$attr2");
//             await dbLoad(directive);
//           }
//           break;

//         case "dbuse":
//           if (dbSetOkay()) {
//             activeCollection = directive["collection"];
//             if (!EBDatabase.collections.containsKey(activeCollection)) {
//               logMsg("*** Invalid collection name in dbUse directive ***");
//               terminated = true;
//             } else {
//               c = EBDatabase.collections[activeCollection];
//               logMsg("dbUse $activeCollection");
//               dbUseDone = true;
//             }
//           }
//           break;

//         case "dbadd":
//           if (dbSetOkay() && dbUseOkay()) {
//             await c.add(stringToMap(directive["row"]));

//           }
//           break;

//         case "dbupdate":
//           if (dbSetOkay() && dbUseOkay()) {
//             await c.update(stringToMap(directive["row"]));

//           }
//           break;

//         case "dbdelete":
//           if (dbSetOkay() && dbUseOkay()) {
//             await c.delete(stringToMap(directive["row"]));

//           }
//           break;

//         case "dbmessage":
//           logMsg(directive["message"]);
//           break;

//         case "dbupload":
//           if (dbSetOkay()) {
//             await dbUpload(directive);
//           }
//           break;

//         case "dbexit":
//           dbExitDirective = true;
//           break;

//         case "dbdefine":
//           // name(r), data(r)
//           debugPrint("dbDefine");
//           break;

//           case "dbappreload":
//             appController.reloadApp();
//             break;

//         default:
//           print("*** Invalid RunDatabaseScript directive=$directive ***");
//       }
//       if (dbExitDirective || terminated) break;
//     }
//     if (terminated) logMsg("*** Terminated due to error ***");
//   }

//     EBDatabase.demoMode = false;  // Restore

//     await dbLoad({"tables": true});
//     dbDownloadTemplate({"template": EBAuth.templateName});

//   }
// }
