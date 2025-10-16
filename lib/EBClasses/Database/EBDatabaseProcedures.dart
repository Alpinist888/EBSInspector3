import 'dart:async';
import 'dart:core';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../Compiler/EBTypes.dart';
import 'EBDatabase.dart';

class EBDatabaseProcedures {
  static Future<void> createFirestoreCollection(String? accountName, String collectionName, String? keyName, List<Map<String, String?>> documents) async {
    // Delete logic: https://stackoverflow.com/questions/47860812/deleting-all-documents-in-firestore-collection
    final fsCollection = FirebaseFirestore.instance.collection("appData").doc(accountName).collection(collectionName);

    var batch = FirebaseFirestore.instance.batch();
    var nTotal = 0;
    var nSaved = 0;
    for (var doc in documents) {
      batch.set(fsCollection.doc(doc[keyName]), doc);
      nSaved += 1;
      if (nSaved == 500) {
        await batch.commit();
        batch = FirebaseFirestore.instance.batch();
        nTotal += nSaved;
        nSaved = 0;
      }
    }
    await batch.commit();
    nTotal += nSaved;
  }

  static Future<void> testLoad(String collectionName) async {
    print("${DateTime.now()} Start $collectionName");
    final fsCollection = FirebaseFirestore.instance.collection("appData").doc("aquacoast").collection(collectionName);
    final rows = <Map<String, String?>>[];
    Map<String, String?> row;
    var n = 0;
    await fsCollection.get().then((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        n += 1;
        final d = doc.data();
        row = {};
        for (var key in d.keys) {
          row[key] = d[key];
        }
        rows.add(row);
      }
      print("${DateTime.now()} Completed. # rows = ${rows.length}");
    });
  }

  static Future<void> createFirestoreBackupCollection(String backupName, String collectionName, String keyName, List<Map<String, String?>> documents) async {
    // Delete logic: https://stackoverflow.com/questions/47860812/deleting-all-documents-in-firestore-collection
    final fsBackup = FirebaseFirestore.instance.collection("backup").doc(backupName).collection(collectionName);
    var batch = FirebaseFirestore.instance.batch();
    var nTotal = 0;
    var nSaved = 0;
    for (var doc in documents) {
      batch.set(fsBackup.doc(doc[keyName]), doc);
      nSaved += 1;
      if (nSaved == 500) {
        await batch.commit();
        batch = FirebaseFirestore.instance.batch();
        nTotal += nSaved;
        nSaved = 0;
      }
    }
    await batch.commit();
    nTotal += nSaved;
    //if (trace) print("--- $nTotal $collectionName documents backed up.");
  }

  static Future<void> deleteFirestoreCollection(String? accountName, String collectionName) async {
    final fsCollection = FirebaseFirestore.instance.collection("appData").doc(accountName).collection(collectionName.toLowerCase());
    final querySnapshot = await fsCollection.get();
    var batch = FirebaseFirestore.instance.batch();
    var nDeletes = 0;
    var nTotal = 0;
    for (final doc in querySnapshot.docs) {
      batch.delete(doc.reference);
      nDeletes += 1;
      if (nDeletes == 100) {
        await batch.commit();
        batch = FirebaseFirestore.instance.batch();
        nTotal += nDeletes;
        nDeletes = 0;
      }
    }
    await batch.commit();
    //if (trace) print("--- $nTotal $collectionName documents deleted.");
  }

  static Future<void> deleteMetrics() async {
    final fsCollection = FirebaseFirestore.instance.collection("metrics");
    final querySnapshot = await fsCollection.get();
    var batch = FirebaseFirestore.instance.batch();
    var nDeletes = 0;
    var nTotal = 0;
    for (final doc in querySnapshot.docs) {
      batch.delete(doc.reference);
      nDeletes += 1;
      if (nDeletes == 100) {
        await batch.commit();
        batch = FirebaseFirestore.instance.batch();
        nTotal += nDeletes;
        nDeletes = 0;
        print("Deleted $nTotal");
      }
    }
    await batch.commit();
  }

  static Future<void> deleteDirectives() async {
    final fsCollection = FirebaseFirestore.instance.collection("directives");
    final querySnapshot = await fsCollection.get();
    var batch = FirebaseFirestore.instance.batch();
    var nDeletes = 0;
    var nTotal = 0;
    for (final doc in querySnapshot.docs) {
      batch.delete(doc.reference);
      nDeletes += 1;
      if (nDeletes == 100) {
        await batch.commit();
        batch = FirebaseFirestore.instance.batch();
        nTotal += nDeletes;
        nDeletes = 0;
        print("Deleted $nTotal");
      }
    }
    await batch.commit();
  }

  static Future<void> backupAppData(String accountName, String backupName, String collectionName, String keyName) async {
    final fsCollection = FirebaseFirestore.instance.collection("appData").doc(accountName).collection(collectionName.toLowerCase());
    final rows = <Map<String, String?>>[];
    Map<String, String?> row;
    final n = 0;
    await fsCollection.get().then((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        final d = doc.data();
        row = {};
        for (var key in d.keys) {
          row[key] = d[key];
        }
        rows.add(row);
      }
      print("Collection $accountName-$collectionName backed up. # rows = ${rows.length}");
    });
    await EBDatabaseProcedures.createFirestoreBackupCollection(backupName, collectionName, keyName, rows);
  }

  static Future<void> restoreAppData(String accountName, String backupName, String collectionName, String keyName) async {
    final fsCollection = FirebaseFirestore.instance.collection("backup").doc(backupName).collection(collectionName);
    final rows = <Map<String, String?>>[];
    Map<String, String?> row;
    final n = 0;
    await fsCollection.get().then((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        final d = doc.data();
        row = {};
        for (var key in d.keys) {
          row[key] = d[key];
        }
        rows.add(row);
      }
    });
    await EBDatabaseProcedures.createFirestoreCollection(accountName, collectionName, keyName, rows);
    print("Collection $accountName-$collectionName restored. # rows = ${rows.length}");
  }

  static Future<void> copyAppData(String fromAccountName, String toAccountName, String collectionName, String keyName) async {
    final fsCollection = FirebaseFirestore.instance.collection("appData").doc(fromAccountName).collection(collectionName.toLowerCase());
    final rows = <Map<String, String?>>[];
    Map<String, String?> row;
    final n = 0;
    await fsCollection.get().then((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        final d = doc.data();
        row = {};
        for (var key in d.keys) {
          row[key] = d[key];
        }
        rows.add(row);
      }
    });
    await EBDatabaseProcedures.createFirestoreCollection(toAccountName, collectionName, keyName, rows);
    print("Collection $fromAccountName-$collectionName copied to $toAccountName. # rows = ${rows.length}");
  }

  static Future<void> saveCollectionToFirestore(String collectionName, String keyName, String? accountName) async {
    await EBDatabaseProcedures.createFirestoreCollection(accountName, collectionName.toLowerCase(), keyName, EBDatabase.collections[collectionName]!.rows);
    print("Collection $collectionName saved to $accountName. # rows = ${EBDatabase.collections[collectionName]!.rows.length}");
  }

  static Future<ImageInfo> getImageInfo(Image img) async {
    final c = Completer<ImageInfo>();
    img.image.resolve(ImageConfiguration()).addListener(ImageStreamListener((ImageInfo i, bool _) {
      c.complete(i);
    }));
    return c.future;
  }

  static Future<void> backupTemplates(String backupDate) async {
    final fsTemplates = FirebaseFirestore.instance.collection("templates");
    final fsBackup = FirebaseFirestore.instance.collection("backupTemplates$backupDate");
    final rows = <Map<String, String>>[];
    Map<String, String?> row;

    await fsTemplates.get().then((querySnapshot) {
      var n = 0;
      querySnapshot.docs.forEach((doc) async {
        final d = doc.data();
        row = {};
        for (var key in d.keys) {
          row[key] = d[key];
        }
        n += 1;
        print("$n. Backup ${row["TemplateID"]}");
        await fsBackup.doc(row["TemplateID"]).set(row);
      });
    });
  }

  static Future<void> restoreTemplate(String backupDate, String templateName) async {
    final fsTemplates = FirebaseFirestore.instance.collection("templates");
    final fsBackup = FirebaseFirestore.instance.collection("backupTemplates$backupDate");
    final rows = <Map<String, String>>[];
    Map<String, String?> row;

    await fsBackup.get().then((querySnapshot) {
      var n = 0;
      querySnapshot.docs.forEach((doc) async {
        final d = doc.data();
        row = {};
        for (var key in d.keys) {
          row[key] = d[key];
        }
        n += 1;
        if (row["TemplateID"] == templateName) {
          print("Restoring ${row["TemplateID"]}");
          await fsTemplates.doc(row["TemplateID"]).set(row);
        }
      });
    });
  }

  static Future<void> backupMetrics(String backupDate) async {
    print(backupDate);
    final fsMetrics = FirebaseFirestore.instance.collection("metrics");
    final fsBackup = FirebaseFirestore.instance.collection("backupMetrics$backupDate");
    final rows = <Map<String, String>>[];
    Map<String, String?> row;

    await fsMetrics.get().then((querySnapshot) {
      var n = 0;
      querySnapshot.docs.forEach((doc) async {
        final d = doc.data();
        row = {};
        for (var key in d.keys) {
          row[key] = d[key];
        }
        n += 1;
        await fsBackup.doc(row["MetricID"]).set(row);
      });
    });
  }

  // Not used
  static Future<void> backupTransactions() async {
    final fsTransactions = FirebaseFirestore.instance.collection("transactions");
    final fsBackup = FirebaseFirestore.instance.collection("backupTransactions");
    final rows = <Map<String, String>>[];
    Map<String, String?> row;

    await fsTransactions.get().then((querySnapshot) {
      var n = 0;
      querySnapshot.docs.forEach((doc) async {
        final d = doc.data();
        row = {};
        for (var key in d.keys) {
          row[key] = d[key];
        }
        n += 1;
        print("$n. Backup ${row["TransactionID"]}");
        await fsBackup.doc(row["TransactionID"]).set(row);
      });
    });
  }

  static Future<List<Map<String, String?>>> loadFirestoreCollection(String? accountName, String collectionName) async {
    final fsCollection = FirebaseFirestore.instance.collection("appData").doc(accountName).collection(collectionName.toLowerCase());
    final rows = <Map<String, String?>>[];
    Map<String, String?> row;
    await fsCollection.get().then((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        final d = doc.data();
        row = {};
        for (var fld in d.keys) {
          row[fld] = doc[fld];
        }
        rows.add(row);
      }
    });
    return rows;
  }

  static Future<List<Map<String, String?>>> loadFirestoreQuery(Query<EBDirective> query) async {
    final rows = <Map<String, String?>>[];
    Map<String, String?> row;
    await query.get().then((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        final d = doc.data();
        row = {};
        for (var fld in d.keys) {
          row[fld] = doc[fld];
        }
        rows.add(row);
      }
    });
    return rows;
  }

  static Future<void> loadFirestoreCollectionToDatabase(String accountName, String collectionName) async {
    final fsCollection = FirebaseFirestore.instance.collection("appData").doc(accountName).collection(collectionName.toLowerCase());
    final rows = EBDatabase.collections[collectionName]!.rows;
    Map<String, String?> row;
    await fsCollection.get().then((querySnapshot) {
      for (var doc in querySnapshot.docs) {
        final d = doc.data();
        row = {};
        for (var fld in d.keys) {
          row[fld] = doc[fld];
        }
        rows.add(row);
      }
    });
  }
}
