import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../Compiler/EBTypes.dart';
import 'EBAuth.dart';
import 'EBDatabase.dart';

class EBSqfLite {
  EBSqfLite() {
    dbName = "Databases/${EBAuth.templateName}.db";
  }

  int nAddedPhotos = 0;
  int nAddedInspections = 0;
  late Database db;
  late String path;
  String? dbName;

  Future<bool> exists() async {
    debugPrint("*** sqfLite.exists may not be working??? (Mar 20 2024)");
    final databasesPath = await getDatabasesPath();
    path = join(databasesPath, dbName);
    return await databaseFactory.databaseExists(path);
  }

  Future<bool> rowExists(String collectionName, String? keyValue) async {
    //try {
      final openDB = await open();
      if (openDB == false) {
        return false;
      }

      final EBDirectives result = await db.query(
        collectionName,
        where: 'id = ?',
        whereArgs: [keyValue],
      );
      return result.isNotEmpty;
    //} catch (e) {
    //  print('Error in DB: ${e.toString()}');
    //  return false;
    //}
  }

  Future<bool> create() async {
    final databasesPath = await getDatabasesPath();
    path = join(databasesPath, dbName);
    await deleteDatabase(path);
    db = await openDatabase(path, version: 1);
    for (String? collectionName in EBDatabase.collectionList) {
      if (EBDatabase.collections[collectionName]!.onlineOnly!) continue;
      await db.execute(
          "CREATE TABLE $collectionName (id TEXT PRIMARY KEY, appData TEXT, uploadAction TEXT)");
    }
    await db.execute("CREATE TABLE _addedPhotoNames (photoName TEXT)");
    nAddedPhotos = 0;
    nAddedInspections = 0;
    EBDatabase.defineVars["#OfflineDatabase#"] = "Yes";
    return true;
  }

  Future<bool> open() async {
    final databasesPath = await getDatabasesPath();
    path = join(databasesPath, dbName);
    db = await openDatabase(path, version: 1);
    return true;
  }

  Future<void> close() async {
    await db.close();
  }

  Future<bool> openNew(String newDatabase) async {
    final databasesPath = await getDatabasesPath();
    path = join(databasesPath, "Databases/$newDatabase.db");
    db = await openDatabase(path, version: 1);
    return true;
  }

  // Update methods - load, add, update, delete
  // ==========================================
  Future<bool> load(String collectionName, row) async {
    final keyName = EBDatabase.collections[collectionName]!.keyName;
    await db.insert(collectionName,
        {"id": row[keyName], "appData": json.encode(row), "uploadAction": ""});
    return true;
  }

  void updateChangedCount(int nChange) {
    final nCurrent = int.parse(EBDatabase.defineVars["#OfflineChangeCount#"]!);
    EBDatabase.defineVars["#OfflineChangeCount#"] = "${nCurrent + nChange}";
  }

  Future<bool> add(String collectionName, Map<String, String?> row) async {
    final keyName = EBDatabase.collections[collectionName]!.keyName;

    await db.insert(collectionName, {"id": row[keyName], "appData": json.encode(row)});

    if (collectionName == "Inspections") nAddedInspections += 1;
    updateChangedCount(1);
    return true;
  }

  Future<bool> update(String collectionName, Map<String, dynamic> row) async {
    final keyName = EBDatabase.collections[collectionName]!.keyName;
    final String? keyValue = row[keyName];
    final existingAction = (await getUploadAction(collectionName, keyValue))!;
    if (existingAction.isEmpty) updateChangedCount(1);
    final newAction = (existingAction == "Add") ? "Add" : "Update";
    final newRow = json.encode(row);

    await db.update(collectionName, {"appData": newRow}, where: "id='$keyValue'");
    return true;
  }

  Future<bool> updateClearAction(
      String collectionName, Map<String, dynamic> row) async {
    final keyName = EBDatabase.collections[collectionName]!.keyName;
    final String? keyValue = row[keyName];
    final newRow = json.encode(row);
    await db.update(collectionName, {"appData": newRow, "uploadAction": ""},
        where: "id='$keyValue'");
    return true;
  }

  Future<bool> delete(String collectionName, Map<String, dynamic> row) async {
    await delete(collectionName, row);
    return true;
  }

  // Query methods - queryRaw, queryAll, queryAllExceptDeleted, queryChangedRows, getUploadAction
  // ============================================================================================

  List<Map<String, String?>> cvt(EBDirectives sqfQuery) {
    EBDirective? sourceRow;
    Map<String, String?> resultRow;
    final resultRows = <Map<String, String?>>[];
    for (Map<String, dynamic> row in sqfQuery) {
      sourceRow = json.decode(row["appData"]);
      resultRow = {};
      for (var key in sourceRow!.keys) {
        resultRow[key] = sourceRow[key].toString();
      }
      resultRow["@UploadAction"] = row["uploadAction"];
      resultRows.add(resultRow);
    }
    return resultRows;
  }

  Future<EBDirectives> queryRaw(collectionName) async {
    final EBDirectives list = await db
        .query(collectionName, columns: ["id", "appData", "uploadAction"]);
    return list;
  }

  Future<List<Map<String, String?>>> queryWithID(collectionName) async {
    // For Support transfer
    final EBDirectives list = await db
        .query(collectionName, columns: ["id", "appData", "uploadAction"]);
    return cvt(list);
  }

  Future<List<Map<String, String?>>> queryAll(collectionName) async {
    final EBDirectives list =
        await db.query(collectionName, columns: ["appData", "uploadAction"]);
    return cvt(list);
  }

  Future<List<Map<String, String?>>> queryAllExceptDeleted(
      collectionName) async {
    final EBDirectives list = await db.query(collectionName,
        columns: ["appData", "uploadAction"], where: "uploadAction!='Delete'");

    // Update #OfflineChangeCount#
    var nChanged = 0;
    for (var row in list) {
      if (row["uploadAction"].isNotEmpty) nChanged += 1;
    }

    if (!EBDatabase.defineVars.containsKey("#OfflineChangeCount#"))
      EBDatabase.defineVars["#OfflineChangeCount#"] = "0";
    final nCurrent = int.parse(EBDatabase.defineVars["#OfflineChangeCount#"]!);
    EBDatabase.defineVars["#OfflineChangeCount#"] = "${nCurrent + nChanged}";
    // List keys
    return cvt(list);
  }

  Future<List<Map<String, String?>>> queryChangedRows(collectionName) async {
    final EBDirectives list = await db.query(collectionName,
        columns: ["appData", "uploadAction"], where: "uploadAction!=''");
    return cvt(list);
  }

  Future<String?> getUploadAction(collectionName, key) async {
    final EBDirectives rows = await db.query(collectionName,
        columns: ["uploadAction"], where: "id='$key'");
    return rows[0]["uploadAction"];
  }

  // listQuery
  // =========
  
  void listQuery(
      String hdg, collectionName, List<Map<String, String?>> queryRows) {
    // For testing only, supporting Projects and Inspections tables
    final keyName = EBDatabase.collections[collectionName]!.keyName;
    final fieldName =
        collectionName == "Inspections" ? "InspectionDate" : "ProjectName";
    EBDirectives list;
    var s = "\n$hdg\n";
    var n = 0;
    for (Map<String, dynamic> row in queryRows) {
      n += 1;
      s += "$n. ${row[keyName]} ${row[fieldName]} ${row["@UploadAction"]}\n";
    }
    print(s);
  }

  // _addedPhotoNames - addPhoto, queryAddedPhotos
  // =============================================
  Future<bool> addPhoto(String photoName) async {
    await db.insert("_addedPhotoNames", {"photoName": photoName});
    nAddedPhotos += 1;
    return true;
  }

  Future<List<String>> queryAddedPhotos() async {
    final EBDirectives list =
        await db.query("_addedPhotoNames", columns: ["photoName"]);
    final result = <String>[];
    for (Map<String, dynamic> row in list) {
      result.add(row["photoName"]);
    }
    return result;
  }

}
