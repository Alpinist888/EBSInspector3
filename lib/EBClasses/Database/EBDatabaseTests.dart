import 'EBCollection.dart';
import 'EBDatabase.dart';

/*

Tasks:
- Implement views
- Basic tests.
- ParentChild tests.
- Batch saves.
- copychildRows
- EBParse redesign * ILD data import.
- getDataValues from queries?
- Linking queries back to EBCollection.rows?

Methods:


Enhancements:

*/

class EBDatabaseTests {
  EBCollection? projects, inspections, areas, photos;

  Future<void> runAllTests() async {
    print("Database Test");
    await defineDatabase();
    loadProjects();

    //basicTests();
    //parentChildTests();
    // ebs2ImportTests();
    //await parseTests();
    //evaluateMethodTests();
  }

  // ===== Load test data
  Future<void> defineDatabase() async {
    final dbTemplate = <Map<String, String?>>[
      {"name": "Projects", "keyPrefix": "P", "key": "ProjectID", "parent": "", "sequence": "ProjectName"},
      {"name": "Inspections", "keyPrefix": "I", "key": "InspectionID", "parent": "Projects", "sequence": "InspectionNumber"},
      {"name": "Photos", "keyPrefix": "PH", "key": "PhotoID", "parent": "Inspections", "sequence": "PhotoNumber"}
    ];
    // EBDatabase.databaseMode = "Demo";
    await EBDatabase.initialize(dbTemplate);
    projects = EBDatabase.collections["Projects"];
    inspections = EBDatabase.collections["Inspections"];
    photos = EBDatabase.collections["Photos"];
  }

  void loadProjects() {
    projects!.clear();
    projects!.add({"ProjectNumber": "101", "ClientName": "ABC Corp", "StartDate": "Jan 12 2019", "City": "Toronto"});
    projects!.add({"ProjectNumber": "1", "ClientName": "Z Industries", "StartDate": "3.12.2020", "City": "Vancouver"});
    projects!.add({"ProjectNumber": "2", "ClientName": "Bell Properties", "StartDate": "10.10.2019", "City": "Chicago"});
    projects!.add({"ProjectNumber": "31", "ClientName": "Bell Properties", "StartDate": "Mar 3 2019", "City": "Oakville"});
  }

  void loadInspections() {
    projects!.selectedRowKey = "P1";
    inspections!.add({"InspectionNumber": "1-1", "ClientName": "Acme2"});
    inspections!.add({"InspectionNumber": "1-2"});
    inspections!.add({"InspectionNumber": "1-3"});

    projects!.selectedRowKey = "P2";
    inspections!.add({"InspectionNumber": "2-1"});
    inspections!.add({"InspectionNumber": "2-2"});
  }

  void loadPhotos() {}

  // ===== expect methods
  Future<void> expectCollection(String title, String collectionName, String expected) async {
    var msg = "$title: ";
    final result = "${EBDatabase.collections[collectionName]!.rows}".replaceAll("[", "").replaceAll("]", "");

    if ("[$result]" == "[$expected]") {
      msg += "Ok";
    } else {
      final sp = "                  ".substring(0, title.length);
      msg += "*** Error ***\n$sp  Expected: $expected\n$sp  Result:   $result";
    }
    print(msg);
  }

  void expectValue(String title, String result, String expected) {
    var msg = "$title: ";

    if (result.trim() == expected.trim()) {
      msg += "Ok";
    } else {
      final sp = " " * title.length;
      msg += "*** Error ***\n$sp  Expected: $expected\n$sp  Result:   $result";
    }
    print(msg);
  }

  Future<void> initializationTest() async {
    // EBDatabase is a class with static methods, with the database in EBDatabase.collections.
    // Each collection is an EBCollection object with the data in rows property.
    // Each row is a Map<String, String>.  All data is saved as Strings.
    // The database is created using EBDatabase.initialize(directives), as below.

    final dbTemplate = <Map<String, String?>>[
      {"name": "Projects", "keyPrefix": "P", "key": "ProjectID", "parent": "", "sequence": "ProjectName"},
      {"name": "Inspections", "keyPrefix": "I", "key": "InspectionID", "parent": "Projects", "sequence": "InspectionNumber"},
      {"name": "Photos", "keyPrefix": "PH", "key": "PhotoID", "parent": "Inspections", "sequence": "PhotoNumber"}
    ];

    await EBDatabase.initialize(dbTemplate);
    var c = projects!;
    var result = "${c.collectionName}, ${c.keyName}, ${c.keyPrefix}, ${c.sequence}, ${c.isParent}, {c.isChild}, ${c.child!.collectionName}";
    var expect = "Projects, ProjectID, P, , true, {c.isChild}, Inspections";
    expectValue("INIT01 Projects", result, expect);

    c = inspections!;
    result =
        "${c.collectionName}, ${c.keyName}, ${c.keyPrefix}, ${c.sequence}, ${c.isParent}, {c.isChild}, ${c.parent!.collectionName}, ${c.child!.collectionName}";
    expect = "Inspections, InspectionID, I, , true, {c.isChild}, Projects, Photos";
    expectValue("INIT02 Inspections", result, expect);

    c = photos!;
    result = "${c.collectionName}, ${c.keyName}, ${c.keyPrefix}, ${c.sequence}, ${c.isParent}, ${c.isChild}, ${c.parent!.collectionName} ";
    expect = "Photos, PhotoID, P, , false, true, Inspections";
    expectValue("INIT03 Photos", result, expect);
  }

  Future<void> singleCollectionTests() async {
    await defineDatabase();

    // Add documents
    await projects!.clear();
    await projects!.add({"ProjectName": "Proj1", "City": "Toronto"});
    await projects!.add({"ProjectName": "Proj2", "City": "Vancouver"});
    await projects!.add({"ProjectName": "Proj3", "City": "Chicago"});

    await expectCollection(
        "SC04 Add",
        "Projects",
        "{ProjectID: P1, ProjectName: Proj1, City: Toronto}, "
            "{ProjectID: P2, ProjectName: Proj2, City: Vancouver}, "
            "{ProjectID: P3, ProjectName: Proj3, City: Chicago}");

    // Update documents
    await projects!.update({"ProjectID": "P3", "ProjectName": "Proj3Rev"});
    await expectCollection(
        "SC05 Update",
        "Projects",
        "{ProjectID: P1, ProjectName: Proj1, City: Toronto}, "
            "{ProjectID: P2, ProjectName: Proj2, City: Vancouver}, "
            "{ProjectID: P3, ProjectName: Proj3Rev, City: Chicago}");

    // Delete documents
    await projects!.delete({"ProjectID": "P2"});
    await expectCollection(
        "SC06 Delete",
        "Projects",
        "{ProjectID: P1, ProjectName: Proj1, City: Toronto}, "
            "{ProjectID: P3, ProjectName: Proj3Rev, City: Chicago}");
  }

  void parentChildTests() {
    // - Parent key automatically added using selected parent row.
    // - Cascading deletes.
  }
  void ebs2ImportTests() {
    // List<Map<String, String>> docs = [];
    // for (int i = 0; i < 5000; i++) {
    //   docs.add({"ProjectID": "P$i", "ProjectName": "Project $i"});
    // }

    // EBDatabaseScripts.createFirestoreCollection("testAccount", "projects", "ProjectID", docs);
  }
}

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
