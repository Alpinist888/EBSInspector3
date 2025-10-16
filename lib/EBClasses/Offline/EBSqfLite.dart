import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Database/EBDatabase.dart';

class EBSqfLite {
  EBSqfLite() {
    dbName = "Databases/${EBAuth.templateName}.db";
  }

  late Database db;
  late String path;
  String? dbName;

  Future<bool> exists() async {
    debugPrint("*** sqfLite.exists may not be working??? (Mar 20 2024)");
    final databasesPath = await getDatabasesPath();
    path = join(databasesPath, dbName);
    return await databaseFactory.databaseExists(path);
  }

  Future<bool> create() async {
    final databasesPath = await getDatabasesPath();
    path = join(databasesPath, dbName);
    await deleteDatabase(path);
    db = await openDatabase(path, version: 1);
    for (String? collectionName in EBDatabase.collectionList) {
      if (EBDatabase.collections[collectionName]!.onlineOnly!) continue;
      await db.execute("CREATE TABLE $collectionName (id TEXT PRIMARY KEY, appData TEXT)");
    }

    // _addedPhotoNames table is created to support EBPhoto name adds as done in Offline.v1
    await db.execute("CREATE TABLE _addedPhotoNames (photoName TEXT)");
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

  // Update methods - add, update, delete
  // ====================================

  Future<bool> load(String collectionName, row) async {
    final keyName = EBDatabase.collections[collectionName]!.keyName;
    await db.insert(collectionName,
        {"id": row[keyName], "appData": json.encode(row)});
    return true;
  }
  
  Future<bool> add(String collectionName, Map<String, String?> row) async {
    final keyName = EBDatabase.collections[collectionName]!.keyName;
    await db.insert(collectionName, {"id": row[keyName], "appData": json.encode(row)});
    return true;
  }

  Future<bool> update(String collectionName, Map<String, dynamic> row) async {
    final keyName = EBDatabase.collections[collectionName]!.keyName;
    final String? keyValue = row[keyName];
    await db.update(collectionName, {"appData": json.encode(row)}, where: "id='$keyValue'");
    return true;
  }

  Future<bool> delete(String collectionName, Map<String, dynamic> row) async {
    final keyName = EBDatabase.collections[collectionName]!.keyName;
    final String keyValue = row[keyName];
    await db.delete(collectionName, where: "id='$keyValue'");
    return true;
  }

  // Query methods - queryRaw, queryAll, queryAllExceptDeleted, queryChangedRows
  // ===========================================================================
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
      resultRows.add(resultRow);
    }
    return resultRows;
  }

  Future<List<Map<String, String?>>> queryAll(collectionName) async {
    final EBDirectives list = await db.query(collectionName, columns: ["appData"]);
    return cvt(list);
  }

  // For compatability with Offline.v1
  Future<List<Map<String, String?>>> queryAllExceptDeleted(collectionName) async {
    final EBDirectives list = await db.query(collectionName, columns: ["appData"]);
    return cvt(list);
  }
}
