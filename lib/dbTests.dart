//
// import 'dart:convert';
// import 'dart:typed_data';
// import 'EBClasses/EBAppController.dart';
// import 'EBClasses/EBCollection.dart';
// import 'EBClasses/EBDatabase.dart';
// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:firebase_core/firebase_core.dart' as firebase_core;
// import 'package:firebase_storage/firebase_storage.dart' as firebase_storage;
// import 'EBClasses/EBUtil.dart';
// import 'dbTests.dart';
//
// dbTests() async {
//
//   // expect() - Validates EBCollection.rows against expected
//   expect(String title, EBCollection result, String expected) async {
//     String msg = "$title: ";
//
//     if ("${result.rows}" == expected) {
//       if (EBDatabase.databaseMode == "Firestore") {
//         if (await result.validate()) {
//           msg += "Ok";
//         } else {
//           msg += "Firestore error";
//         }
//
//       } else {
//         msg += "Ok";
//       }
//
//     } else {
//       String sp = "                  ".substring(0, title.length);
//       msg += "*** Error ***\n$sp  Expected: $expected\n$sp  Result:   ${result.rows}";
//     }
//     print(msg);
//   }
//
//   // expectValue() - Validates a value against expected
//   expectValue(String title, String result, String expected ) {
//     String msg = "$title: ";
//
//     if (result == expected) {
//       msg += "Ok";
//
//     } else {
//       String sp = "                  ".substring(0, title.length);
//       msg += "*** Error ***\n$sp  Expected: $expected\n$sp  Result:   $result";
//     }
//     print(msg);
//   }
//
//   dbTest1() async {
//
//     // List k = await projects.firestoreKeys();
//     // projects.deleteAllFirestoreRows();
//     print("dbTest1");
//     EBCollection projects = EBCollection(collectionName: "Projects", keyName: "ProjectID", keyPrefix: "P");
//     // await projects.clear();
//     // await projects.addWithKey({"ProjectID": "P1", "ProjectName": "Proj1"});
//     // await projects.addWithKey({"ProjectID": "P2", "ProjectName": "Proj2"});
//     // await expect("AddWithKey", projects, "[{ProjectID: P1, ProjectName: Proj1}, {ProjectID: P2, ProjectName: Proj2}]");
//
//     print("loadAppData");
//     await EBDatabase.loadAppData("Assets", "david");
//     print("Done");
//     return;
//
//     await projects.add({"ProjectName": "Proj2"});
//     await projects.add({"ProjectName": "Proj3"});
//     await expect("Add", projects, "[{ProjectID: P1, ProjectName: Proj1}, {ProjectID: P2, ProjectName: Proj2}, {ProjectID: P3, ProjectName: Proj3}]");
//
//     await projects.update({"ProjectID": "P3", "ProjectName": "Proj3Rev"});
//     await expect("Update", projects, "[{ProjectID: P1, ProjectName: Proj1}, {ProjectID: P2, ProjectName: Proj2}, {ProjectID: P3, ProjectName: Proj3Rev}]");
//
//     await projects.delete({"ProjectID": "P1", "ProjectName": "Proj3Rev"});
//     await expect("Delete", projects, "[{ProjectID: P2, ProjectName: Proj2}, {ProjectID: P3, ProjectName: Proj3Rev}]");
//
//
//     await projects.clear();
//     projects.add({"ProjectNumber": "123"});
//     projects.add({"ProjectNumber": "111"});
//     expectValue("last()", projects.last("ProjectNumber"), "123");
//     expectValue("next()", projects.next("ProjectNumber"), "124");
//
//     // --- Add foreign key for parent selected row
//     await projects.clear();
//     await projects.add({"ProjectName": "Proj1"});
//     await projects.add({"ProjectName": "Proj2"});
//     await projects.add({"ProjectName": "Proj3"});
//
//     EBCollection inspections = EBCollection(collectionName: "Inspections", keyName: "InspectionID", keyPrefix: "I", parent: projects);
//     await inspections.clear();
//     projects.selectedRowKey = "P1";
//     await inspections.add({"InspectionNumber": "Proj1-1"});
//     await expect("Child add", inspections, "[{InspectionID: I1, ProjectID: P1, InspectionNumber: Proj1-1}]");
//
//     // --- Cascading deletes
//     await inspections.add({"InspectionNumber": "Proj1-2"});
//     projects.selectedRowKey = "P2";
//     await inspections.add({"InspectionNumber": "Proj2-1"});
//     await projects.delete({"ProjectID": "P1"});
//
//     await expect("Cascading delete", inspections, "[{InspectionID: I3, ProjectID: P2, InspectionNumber: Proj2-1}]");
//   }
//
//   // ---- Firestore API coding examples
//
//   // Delete all rows
//   fsClear(fsCollection) async {
//     List keys = [];
//     await fsCollection.getDocuments()
//         .then((snapshot) {
//           for (DocumentSnapshot ds in snapshot.documents) {
//             ds.reference.delete();
//           }
//         });
//   }
//
//
//   dbTest2() async {
//     String result;
//     EBCollection projects = EBCollection(collectionName: "Projects", keyName: "ProjectID", keyPrefix: "P");
//     await projects.add({"ProjectName": "Proj1"});
//     await projects.add({"ProjectName": "Proj2"});
//     await projects.add({"ProjectName": "Proj3"});
//     projects.rows.add({"ProjectID": "P4"});
//     await projects.validate();
//
//     // Add 2 test projects
//     //await fsProjects.doc("P1").set({"ProjectID": "P1", "ProjectName": "Proj1xx"});
//     //await fsProjects.doc("P2").set({"ProjectID": "P2", "ProjectName": "Proj2xx"});
//     //print(await projects.firestoreRows());
//
//     return;
//
//     // // Load all rows
//     // Map<String, String> row;
//     // await fsProjects.get()
//     //   .then((QuerySnapshot querySnapshot) {
//     //     querySnapshot.docs.forEach((doc) {
//     //       row = {};
//     //       for (String key in doc.data().keys) {
//     //         row[key] = doc.data()[key];
//     //       }
//     //       projects.addWithKey(row);
//     //     });
//     // });
//     // expect("Load all", projects, "[{ProjectID: P1, ProjectName: Proj1}, {ProjectName: Proj2, ProjectID: P2}]");
//     //
//     // // Get row P1
//     // print("P1=${await fsProjects.doc("P1").get()}");
//     //
//     // // Add row P3
//     // await fsProjects.doc("P3").set({"ProjectID": "P3", "ProjectName": "Proj3"});
//     // await expectFs("fsAdd", fsProjects, "[{ProjectID: P1, ProjectName: Proj1}, {ProjectName: Proj2, ProjectID: P2}, {ProjectID: P3, ProjectName: Proj3}]");
//     //
//     // // Update row P3
//     // await fsProjects.doc("P3").set({"ProjectID": "P3", "ProjectName": "Proj3Rev"});
//     // await expectFs("fsUpdate", fsProjects, "[{ProjectID: P1, ProjectName: Proj1}, {ProjectID: P2, ProjectName: Proj2}, {ProjectID: P3, ProjectName: Proj3Rev}]");
//     //
//     // // Delete row P3
//     // await fsProjects.doc("P3").delete();
//     // await expectFs("fsDelete", fsProjects, "[{ProjectID: P1, ProjectName: Proj1}, {ProjectID: P2, ProjectName: Proj2}");
//     //
//     // // Delete remaining rows - returning test collection to empty
//     // await fsProjects.doc("P1").delete();
//     // await fsProjects.doc("P2").delete();
//   }
//
//   await dbTest1();
// }
//
//
//
//

// ==================== added Oct 8, 2021 (from main)

//
// EBCollection t1 = EBDatabase.collections["Test1"];
// EBCollection t2 = EBDatabase.collections["Test2"];
// EBCollection t3 = EBDatabase.collections["Test3"];
// t1.clear();
// t2.clear();
// t3.clear();
//
// await t1.add({"N1":"1"});
//   await t2.add({"N2": "11", "GroupNumber": "1"});
//     await t3.add({"N3": "111", "PhotoNumber": "1", "Used": "Yes"});
//     await t3.add({"N3": "222", "PhotoNumber": "2", "Used": "No"});
//   await t2.add({"N2": "22", "GroupNumber": "2"});
//     await t3.add({"N3": "333", "PhotoNumber": "3", "Used": "Yes"});
//     await t3.add({"N3": "444", "PhotoNumber": "4", "Used": "No"});
//   await t2.add({"N2": "33", "GroupNumber": "3"});
//     await t3.add({"N3": "333", "PhotoNumber": "3", "Used": "Yes"});
//     await t3.add({"N3": "444", "PhotoNumber": "4", "Used": "Yes"});
//   await t2.add({"N2": "44", "GroupNumber": "4"});
//     await t3.add({"N3": "333", "PhotoNumber": "3", "Used": "Yes"});
//     await t3.add({"N3": "444", "PhotoNumber": "4", "Used": "Yes"});
// await t1.add({"N1":"2"});
// await t1.add({"N1":"3"});
// t1.list(); t2.list(); t3.list();
//
// await t1.copyChildRows("A2", "A3", "Test2:GroupNumber IN 2,3,4;Test3:Used=Yes", "GroupNumber,GroupName=1,Discussion Items;2,Action Items");
// print("=== Result:");
// t1.list(); t2.list(); t3.list();
//
// return;

//print("load TestData from bundle");
//await EBDatabase.loadAppData("Assets", "mte");
