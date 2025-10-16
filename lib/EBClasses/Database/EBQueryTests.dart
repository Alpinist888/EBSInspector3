import 'EBCollection.dart';
import 'EBDatabase.dart';
import 'EBQuery.dart';

/*
Methods:
  - loadAllRowsFromCollection
  - loadAllRowsForParent
  - loadAllRowsForGrandParent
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
  - setSelectList

Enhancements:
- Error checks - Collection names, field names, applyFilter with no filters.
- Add test for multiple filters.

 */

class EBQueryTests {
  EBCollection? proj, ins, areas, photos;
  late EBQuery query;

  void runAllTests() {
    sortTests();
    filterTests();
    parentQueryTests();
    selectListTests();
  }

  void expectQuery(String title, String expectedQuery) {
    var msg = "$title: ";
    expectedQuery = expectedQuery.trim();
    final result = query.queryView();

    if (result == expectedQuery) {
      msg += "Ok";
    } else {
      final sp = " " * title.length;
      msg += "*** Error ***\n$sp  Expected: $expectedQuery\n$sp  Result:   $result";
    }
    print(msg);
  }

  void expectFiltered(String title, String expectedQuery) {
    var msg = "$title: ";
    final result = query.filteredQueryView();
    if (result == expectedQuery) {
      msg += "Ok";
    } else {
      final sp = " " * title.length;
      msg += "*** Error ***\n$sp  Expected: $expectedQuery\n$sp  Result:   $result";
    }
    print(msg);
  }

  void expectList(String title, List<String> result, String expected) {
    var msg = "$title: ";

    if (result.toString() == expected.toString()) {
      msg += "Ok";
    } else {
      final sp = " " * title.length;
      msg += "*** Error ***\n$sp  Expected: $expected\n$sp  Result:   $result";
    }
    print(msg);
  }

  void loadProjects() {
    final dbTemplate = <Map<String, String?>>[
      {"name": "Projects", "keyPrefix": "P", "key": "ProjectID", "parent": ""},
      {"name": "Inspections", "keyPrefix": "I", "key": "InspectionID", "parent": "Projects"},
      {"name": "Areas", "keyPrefix": "A", "key": "AreaID", "parent": "Inspections"},
      {"name": "Photos", "keyPrefix": "PH", "key": "PhotoID", "parent": "Areas"}
    ];
    //EBDatabase.databaseMode = "Demo";
    EBDatabase.initialize(dbTemplate);

    proj = EBDatabase.collections["Projects"];
    proj!.add({"ProjectNumber": "101", "ClientName": "ABC Corp", "StartDate": "Jan 12 2019", "City": "Toronto"});
    proj!.add({"ProjectNumber": "1", "ClientName": "Z Industries", "StartDate": "3.12.2020", "City": "Vancouver"});
    proj!.add({"ProjectNumber": "2", "ClientName": "Bell Properties", "StartDate": "10.10.2019", "City": "Chicago"});
    proj!.add({"ProjectNumber": "31", "ClientName": "Bell Properties", "StartDate": "Mar 3 2019", "City": "Oakville"});

    query = EBQuery("Projects");
    query.loadAllRowsFromCollection();
  }

  void loadOtherCollections() {
    ins = EBDatabase.collections["Inspections"];
    proj!.selectedRowKey = "P1";
    ins!.add({"InspectionNumber": "1-1", "ClientName": "Acme2"});
    ins!.add({"InspectionNumber": "1-2"});
    ins!.add({"InspectionNumber": "1-3"});

    proj!.selectedRowKey = "P2";
    ins!.add({"InspectionNumber": "2-1"});
    ins!.add({"InspectionNumber": "2-2"});

    areas = EBDatabase.collections["Areas"];
    proj!.selectedRowKey = "P1";
    ins!.selectedRowKey = "I1";
    areas!.add({"AreaName": "I1-1"});
    areas!.add({"AreaName": "I1-2"});
    areas!.add({"AreaName": "I1-3"});
    ins!.selectedRowKey = "I2";
    areas!.add({"AreaName": "I2-1"});
    areas!.add({"AreaName": "I2-2"});

    proj!.selectedRowKey = "P2";
    ins!.selectedRowKey = "I4";
    areas!.add({"AreaName": "I4-1"});
    areas!.add({"AreaName": "I4-2"});
    areas!.add({"AreaName": "I4-3"});
    ins!.selectedRowKey = "I5";
    areas!.add({"AreaName": "I5-1"});
    areas!.add({"AreaName": "I5-2"});
  }

  void loadDateExamples() {
    final proj = EBDatabase.collections["Projects"]!;
    proj.clear();
    // Dates must have 3 sections, which can me separated by any of " ,./" characters.
    // Alpha months are matched on first 3 characters only.
    // If the month is alpha, it can be either 1st or 2nd as in Feb 1 2021  or 1 Feb 2021
    // If month and day are both numeric and <= 12 then the month is assumed to be first.
    // The year must be last.  If 2 digits, then "20" is added.

    proj.add({"StartDate": "Jan 12 2021"});
    proj.add({"StartDate": "1/13/2021"});
    proj.add({"StartDate": "1.14.2021"});
    proj.add({"StartDate": "1.15.21"});
    proj.add({"StartDate": "16 Jan 2019"});
    proj.add({"StartDate": "Feb 12 2019"});
    proj.add({"StartDate": "Mar 12 2019"});
    proj.add({"StartDate": "Apr 12 2019"});
    proj.add({"StartDate": "Jun 12 2019"});
    proj.add({"StartDate": "July 12 2019"});
    proj.add({"StartDate": "Aug 12 2019"});
    proj.add({"StartDate": "Sept 12 2019"});
    proj.add({"StartDate": "Oct 12 2019"});
    proj.add({"StartDate": "Nov 12 2019"});
    proj.add({"StartDate": "Dec 12 2019"});
    query.loadAllRowsFromCollection();
  }

  void sortTests() {
    loadProjects();

    // Sort on ClientName
    query.setView("ClientName");
    query.sortOnText("ClientName", true);
    expectQuery(
        "Sort01 SortOnText - ClientName ascending",
        "{ClientName: ABC Corp}, "
            "{ClientName: Bell Properties}, "
            "{ClientName: Bell Properties}, "
            "{ClientName: Z Industries}");

    query.sortOnText("ClientName", false);
    expectQuery(
        "Sort02 SortOnText - ClientName descending",
        "{ClientName: Z Industries}, "
            "{ClientName: Bell Properties}, "
            "{ClientName: Bell Properties}, "
            "{ClientName: ABC Corp}");

    // Sort on City
    query.setView("City");
    query.sortOnText("City", true);
    expectQuery(
        "Sort03 SortOnText - City",
        "{City: Chicago}, "
            "{City: Oakville}, "
            "{City: Toronto}, "
            "{City: Vancouver}");

    query.sortOnText("City", false);
    expectQuery(
        "Sort04 SortOnText - City",
        "{City: Vancouver}, "
            "{City: Toronto}, "
            "{City: Oakville}, "
            "{City: Chicago}");

    // Sort on ClientName + City
    query.setView("ClientName,City");
    query.sortOnText("City", true);
    query.sortOnText("ClientName", true);
    expectQuery(
        "Sort05 SortOnText - ClientName ascending + City",
        "{ClientName: ABC Corp, City: Toronto}, "
            "{ClientName: Bell Properties, City: Chicago}, "
            "{ClientName: Bell Properties, City: Oakville}, "
            "{ClientName: Z Industries, City: Vancouver}");

    query.sortOnText("City", true);
    query.sortOnText("ClientName", false);
    expectQuery(
        "Sort06 SortOnText - ClientName descending + City",
        "{ClientName: Z Industries, City: Vancouver}, "
            "{ClientName: Bell Properties, City: Chicago}, "
            "{ClientName: Bell Properties, City: Oakville}, "
            "{ClientName: ABC Corp, City: Toronto}");

    query.setView("ProjectNumber");
    query.sortOnNumeric("ProjectNumber", true);
    expectQuery(
        "Sort07 SortOnNumeric - ProjectNumber ascending",
        "{ProjectNumber: 1}, "
            "{ProjectNumber: 2}, "
            "{ProjectNumber: 31}, "
            "{ProjectNumber: 101}");

    query.sortOnNumeric("ProjectNumber", false);
    expectQuery(
        "Sort08 SortOnNumeric - ProjectNumber descending",
        "{ProjectNumber: 101}, "
            "{ProjectNumber: 31}, "
            "{ProjectNumber: 2}, "
            "{ProjectNumber: 1}");

    query.setView("StartDate");
    query.sortOnDate("StartDate", true);
    expectQuery(
        "Sort09 SortOnDate - StartDate ascending",
        "{StartDate: Jan 12 2019}, "
            "{StartDate: Mar 3 2019}, "
            "{StartDate: 10.10.2019}, "
            "{StartDate: 3.12.2020}");

    query.sortOnDate("StartDate", false);
    expectQuery(
        "Sort10 SortOnDate - StartDate descending",
        "{StartDate: 3.12.2020}, "
            "{StartDate: 10.10.2019}, "
            "{StartDate: Mar 3 2019}, "
            "{StartDate: Jan 12 2019}");

    loadDateExamples();
    query.sortOnDate("StartDate", true);
    expectQuery(
        "Sort11 SortOnDate - StartDate ascending",
        "{StartDate: 16 Jan 2019}, "
            "{StartDate: Feb 12 2019}, "
            "{StartDate: Mar 12 2019}, "
            "{StartDate: Apr 12 2019}, "
            "{StartDate: Jun 12 2019}, "
            "{StartDate: July 12 2019}, "
            "{StartDate: Aug 12 2019}, "
            "{StartDate: Sept 12 2019}, "
            "{StartDate: Oct 12 2019}, "
            "{StartDate: Nov 12 2019}, "
            "{StartDate: Dec 12 2019}, "
            "{StartDate: Jan 12 2021}, "
            "{StartDate: 1/13/2021}, "
            "{StartDate: 1.14.2021}, "
            "{StartDate: 1.15.21} ");
  }

  void filterTests() {
    loadProjects();
    query.setView("ClientName");
    query.addTextFilter("ClientName", "Be");
    query.applyFilters();
    expectFiltered(
        "Filter01 Filter on ClientName starting with 'Be'",
        "{ClientName: Bell Properties}, "
            "{ClientName: Bell Properties}");

    query.clearFilters();
    query.addTextFilter("ClientName", "*e");
    query.applyFilters();
    expectFiltered(
        "Filter02 Filter on ClientName containing 'e'",
        "{ClientName: Z Industries}, "
            "{ClientName: Bell Properties}, "
            "{ClientName: Bell Properties}");

    loadDateExamples();
    query.setView("StartDate");
    query.clearFilters();
    query.addDateFilter("StartDate", "Jan 16 2019");
    query.applyFilters();
    expectFiltered("Filter03 Filter on StartDate Jan 12 2021", "{StartDate: 16 Jan 2019}");

    query.clearFilters();
    query.addDateFilter("StartDate", "Jan");
    query.applyFilters();
    expectFiltered(
        "Filter03 Filter on StartDate Jan",
        "{StartDate: Jan 12 2021}, "
            "{StartDate: 1/13/2021}, "
            "{StartDate: 1.14.2021}, "
            "{StartDate: 1.15.21}, "
            "{StartDate: 16 Jan 2019}");
    return;
  }

  void parentQueryTests() {
    // Parent queries get all rows for the selected parent, merging the parent row fields.
    // Grandparent queries load all rows for the selected grandparent, with all matching parent and child rows, with grandparent and parent fields merged.
    // If a field appears in more that one collection, then the lower level collection overrides a high-level value.

    loadProjects();
    loadOtherCollections();
    query = EBQuery("Inspections");
    query.setView("ClientName,InspectionNumber");

    proj!.selectedRowKey = "P1";
    query.loadRowsForParent();
    // Note - The ClientName is override in inspection 1-1
    expectQuery(
        "Parent01 Inspections for Project P1",
        "{ClientName: Acme2, InspectionNumber: 1-1}, "
            "{ClientName: ABC Corp, InspectionNumber: 1-2}, "
            "{ClientName: ABC Corp, InspectionNumber: 1-3}");

    proj!.selectedRowKey = "P2";
    query.loadRowsForParent();
    expectQuery(
        "Parent02 Inspections for Project P2",
        "{ClientName: Z Industries, InspectionNumber: 2-1}, "
            "{ClientName: Z Industries, InspectionNumber: 2-2}");

    query = EBQuery("Areas");
    query.setView("AreaName,ClientName,InspectionNumber");

    proj!.selectedRowKey = "P1";
    query.loadRowsForGrandParent();
    // Note - The ClientName is override in inspection 1-1
    expectQuery(
        "Parent03 Inspections for Project P1",
        "{AreaName: I1-1, ClientName: Acme2, InspectionNumber: 1-1}, "
            "{AreaName: I1-2, ClientName: Acme2, InspectionNumber: 1-1}, "
            "{AreaName: I1-3, ClientName: Acme2, InspectionNumber: 1-1}, "
            "{AreaName: I2-1, ClientName: ABC Corp, InspectionNumber: 1-2}, "
            "{AreaName: I2-2, ClientName: ABC Corp, InspectionNumber: 1-2}");
  }

  void selectListTests() {
    loadProjects();
    query = EBQuery("Projects");
    query.loadAllRowsFromCollection();
    final a = query.getSelectList("ClientName");
    //expectList("LSelectList01 selectList with ClientNames", query.getSelectList("ClientName"), "[ABC Corp, Bell Properties, Z Industries]");
  }
}
