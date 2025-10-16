import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart' as fs;
import 'package:flutter/cupertino.dart';
import 'package:path_provider/path_provider.dart' as pp;

import '../Database/EBAuth.dart';

class EBStorage {
  EBStorage();
  static Map<String, Uint8List?> cache = {};
  static String? bucketName;

// ===== Google Storage methods

  Future<String> getConfigDate() async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final String configName = "eleblancMRGNB.config";
    final file = File("${dir.path}/Config/$configName");
    final DateTime lastModified = await file.lastModified();
    return "$lastModified";
  }

  Future<List<String>> getFileListMRGNB() async {
    final storageRef = fs.FirebaseStorage.instance.ref("roof1MRGNB");
    final listResult = await storageRef.listAll();

    final fileNames = <String>[];
    int nFiles1 = 0;
    int nFiles2 = 0;
    for (var item in listResult.items) {
      if (item.name.startsWith(".")) continue;
      if (!item.name.startsWith("PhotosSizes")) {
        nFiles1 += 1;
        final metadata = await item.getMetadata();
        final createDate = "${metadata.timeCreated}";
        if (createDate.startsWith("2024-12-")) {
          fileNames.add(item.name);
          debugPrint("${item.name} ${metadata.timeCreated} $nFiles2 of $nFiles1");
          nFiles2 += 1;
        } else {
          //debugPrint("${item.name} ${metadata.timeCreated}");
        }
      }
    }
    debugPrint("December files found = $nFiles2 of $nFiles1");
    return fileNames;
  }

  Future<List<String>> getFileListFromOnline() async {
    final storageRef = fs.FirebaseStorage.instance.ref(bucketName);
    final listResult = await storageRef.listAll();

    final fileNames = <String>[];
    for (var item in listResult.items) {
      if (item.name.startsWith(".")) continue;
      if (!item.name.startsWith("PhotosSizes")) {
        fileNames.add(item.name);
      }
    }
    return fileNames;
  }

  Future<List<dynamic>> getStats(String accountName) async {
    final storageRef = fs.FirebaseStorage.instance.ref(accountName);
    final listResult = await storageRef.listAll();

    var nFiles = 0;
    var totalSize = 0;
    fs.FullMetadata metaData;
    for (var item in listResult.items) {
      nFiles += 1;
      final metaData = await item.getMetadata();
      totalSize += metaData.size!;
    }
    return [nFiles, totalSize];
  }

  Future<String> getDownloadURL(String fn) async {
    return await fs.FirebaseStorage.instance.ref("$bucketName/$fn").getDownloadURL();
  }

  Future<String> getSize(String fn) async {
    //https://firebase.google.com/docs/storage/flutter/file-metadata
    final ref = await fs.FirebaseStorage.instance.ref("$bucketName/$fn").getMetadata();
    return "${(ref.size! / 1000).toStringAsFixed(0)}k";
  }

  Future<String> saveToOnline(Uint8List bytes, String? fileName) async {
    final result = await fs.FirebaseStorage.instance.ref("$bucketName/$fileName").putData(bytes);
    final url = await result.ref.getDownloadURL();
    return url;
  }

  Future<bool> existsOnline(String fileName) async {
    try {
      await fs.FirebaseStorage.instance.ref("$bucketName/$fileName").getDownloadURL();
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<Uint8List?> getFromOnline(String fileName) async {
    return await fs.FirebaseStorage.instance.ref("$bucketName/$fileName").getData();
  }

  Future<void> loadCache(String fileName) async {
    cache[fileName] = await fs.FirebaseStorage.instance.ref("$bucketName/$fileName").getData();
    //print("=== $fileName cached - size = ${cache[fileName].length}");
  }

  Future<void> compressImage(fn) async {
    // Uint8List imageData = await getFromOnline(fn);
    // imageData = image.encodeJpg(image.copyResize(img, width: maxWidth.toInt()), quality: imageQuality);
    // imageSize = (imageData.length / 1000).round();
  }

  Future<void> deleteOnline(String fileName) async {
    try {
      final result = await fs.FirebaseStorage.instance.ref("$bucketName/$fileName").delete();
    } catch (e) {
      debugPrint("deleteOnline error");
    }
  }

  // Access using prefix (characters before "_").  Used for AcquaCoast only
  Future<Map<String, int>> getOnlinePrefixList() async {
    String thisPrefix;
    final List<String> fileList = await getFileListFromOnline();
    final prefixList = <String, int>{};
    for (var fn in fileList as Iterable<String>) {
      if (fn.split("_").length == 1) {
        thisPrefix = "None";
      } else {
        thisPrefix = fn.split("_")[0];
      }
      if (prefixList.containsKey(thisPrefix)) {
        prefixList[thisPrefix] = prefixList[thisPrefix]! + 1;
      } else {
        prefixList[thisPrefix] = 1;
      }
    }
    prefixList["Total"] = fileList.length;
    return prefixList;
  }

  Future<void> deleteOnlineWithPrefix(String prefix) async {
    String thisPrefix;
    var nDeletes = 0;
    final List<String> fileList = await getFileListFromOnline();
    print("There are ${fileList.length} files in $bucketName bucket");
    for (var fn in fileList as Iterable<String>) {
      if (fn.split("_").length == 2) {
        thisPrefix = fn.split("_")[0];
        if (thisPrefix == prefix) {
          await fs.FirebaseStorage.instance.ref("$bucketName/$fn").delete();
          nDeletes += 1;
          print("$nDeletes. $fn deleted.");
        }
      }
    }
    print("$nDeletes files with prefix $prefix deleted.");
  }

  Future<void> saveTextToOnline(String text, String fileName) async {
    await fs.FirebaseStorage.instance.ref("$bucketName/$fileName").putString(text);
  }

  Future<String> getTextFromOnline(String fileName) async {
    //final u8 = await (fs.FirebaseStorage.instance.ref("$bucketName/$fileName").getData(50000000) as FutureOr<Uint8List>);
    final Uint8List? u8 = await fs.FirebaseStorage.instance.ref("$bucketName/$fileName").getData(50000000);
    final String temp = String.fromCharCodes(u8 as Iterable<int>);
    return temp;
    //return String.fromCharCodes(await (fs.FirebaseStorage.instance.ref("$bucketName/$fileName").getData()));
  }

  // Future<String> getTextFromOnline2(String fileName) async {
  //   final text = await fs.FirebaseStorage.instance.ref("$bucketName/$fileName").getData(50000000);
  //   final temp = String.fromCharCodes(u8);
  //   return temp;
  //   //return String.fromCharCodes(await (fs.FirebaseStorage.instance.ref("$bucketName/$fileName").getData()));
  // }

  // ===== Device storage methods
  static Future<void> createFolder(String folderName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final folder = Directory("${dir.path}/$folderName");
    if (!folder.existsSync()) folder.createSync();
  }

  static Future<bool> folderExists(String folderName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final folder = Directory("${dir.path}/$folderName");
    return folder.existsSync();
  }

  static Future<String> deviceDirectory() async {
    final dir = await pp.getApplicationDocumentsDirectory();
    return dir.path;
  }

  Future<bool> existsInDevicePhotos(String fileName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final file = File("${dir.path}/Photos/${EBAuth.templateName}/$fileName");
    return file.existsSync();
  }

  Future<bool> saveToDevicePhotos(Uint8List bytes, String fileName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final file = File("${dir.path}/Photos/${EBAuth.templateName}/$fileName");
    await file.writeAsBytes(bytes);
    return true;
  }

  Future<Uint8List> getFromDevicePhotos(String? fileName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final file = File("${dir.path}/Photos/${EBAuth.templateName}/$fileName");
    return await file.readAsBytes();
  }

  Future<bool> saveToDeviceDatabase(Uint8List bytes, String fileName) async {
    var dir = (await pp.getApplicationDocumentsDirectory()).path;
    if (dir.startsWith("/data/user/0")) dir = dir.replaceAll("app_flutter", "databases");
    final file = File("$dir/Databases/$fileName");
    await file.writeAsBytes(bytes);
    return true;
  }

  Future<bool> saveToOnlineDatabase(Uint8List bytes, String fileName) async {
    final result = await fs.FirebaseStorage.instance.ref("$bucketName/$fileName").putData(bytes);
    return true;
  }

  Future<Uint8List> getDeviceDatabase(String fileName) async {
    var dir = (await pp.getApplicationDocumentsDirectory()).path;
    if (dir.startsWith("/data/user/0")) dir = dir.replaceAll("app_flutter", "databases");
    final file = File("$dir/Databases/$fileName");
    return await file.readAsBytes();
  }

  Future<Uint8List?> getOnlineDatabase(String? fileName) async {
    return await fs.FirebaseStorage.instance.ref("$bucketName/$fileName").getData(25485760);
  }

  // Future<void> backupDevice() async {
  //   final dateTime = DateFormat('MMM dd yyyy HH:mm').format(DateTime.now());

  //   bucketName = "${bucketName!}/-Backup $dateTime";
  //   // Backup the sqfLite database.
  //   final bytes = await getDeviceDatabase("${EBAuth.templateName}.db");
  //   final result = await fs.FirebaseStorage.instance.ref("$bucketName/_database").putData(bytes);

  //   // Backup the added photos
  //   final addedPhotoNames = await EBDatabase.sqfLite.queryAddedPhotos();
  //   final nTotal = addedPhotoNames.length;
  //   Uint8List imageData;
  //   var n = 0;
  //   for (var name in addedPhotoNames) {
  //     n += 1;
  //     imageData = await getFromDevicePhotos(name);
  //     final url = await saveToOnline(imageData, name);
  //   }
  //   bucketName = EBAuth.templateName;
  //   debugPrint("$n photos backed up.");
  //   return;
  // }

  Future<void> restoreDeviceDatabase(String fileName) async {
    final bucketName = EBAuth.templateName;
    final bytes = await (fs.FirebaseStorage.instance.ref("$bucketName/$fileName").getData() as FutureOr<Uint8List>);
    await saveToDeviceDatabase(bytes, "${EBAuth.templateName}.db");
    debugPrint("${EBAuth.templateName}.db} restored from $fileName");
  }

  Future<List<String>> getPhotoListFromDevice() async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final files = Directory("${dir.path}/Photos/${EBAuth.templateName}").listSync();
    final fileNames = files.map((file) => file.path.split('/').last).toList();
    return fileNames;
  }

  Future<List<String>> getFileListFromConfig() async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final folder = Directory("${dir.path}/Config");
    if (!folder.existsSync()) return [];
    final files = folder.listSync();
    final fileNames = files.map((file) => file.path.split('/').last).toList();
    final list2 = <String>[];
    for (var item in fileNames) {
      if (item.startsWith(".")) continue; // .DS_STORAGE
      list2.add(item);
    }
    return list2;
  }

  Future<List<String>> getPhotoListFromDeviceFolder(String folderName) async {
    List<String> fileNames;
    final dir = await pp.getApplicationDocumentsDirectory();
    final folder = Directory("${dir.path}/$folderName");
    if (!folder.existsSync()) return ["Missing folder $folder"];
    final files = Directory("${dir.path}/$folderName").listSync();
    fileNames = files.map((file) => file.path.split('/').last).toList();
    return fileNames;
  }

  Future<void> deleteDevicePhoto(String fileName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final file = File("${dir.path}/Photos/${EBAuth.templateName}/$fileName");
    file.deleteSync();
  }

  Future<void> deleteDeviceConfig(String fileName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final file = File("${dir.path}/Config/${EBAuth.templateName}/$fileName");
    file.deleteSync();
  }

  Future<bool> existsInDeviceTemplates(String fileName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final file = File("${dir.path}/Templates/$fileName");
    return file.existsSync();
  }

  Future<bool> existsInDeviceConfig(String fileName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final file = File("${dir.path}/Config/$fileName");
    return file.existsSync();
  }

  Future<bool> saveToDeviceTemplates(String templateSource, String fileName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final file = File("${dir.path}/Templates/$fileName");
    await file.writeAsString(templateSource);
    return true;
  }

  Future<bool> saveToDeviceConfig(String text, String fileName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final file = File("${dir.path}/Config/$fileName");
    await file.writeAsString(text);
    return true;
  }

  Future<String> getFromDeviceConfig(String fileName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final file = File("${dir.path}/Config/$fileName");
    return await file.readAsString();
  }

  Future<String> getFromDeviceTemplates(String fileName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final file = File("${dir.path}/Templates/$fileName");
    return await file.readAsString();
  }

  Future<void> deleteDeviceTemplate(String fileName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final file = File("${dir.path}/Templates/$fileName");
    file.deleteSync();
  }

  Future<void> downloadImages(List<String> filesToDownload) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final downloadFutures = filesToDownload.map((fileName) async {
      try {
        final data = await (fs.FirebaseStorage.instance.ref("$bucketName/$fileName").getData() as FutureOr<Uint8List>);
        final file = File("${dir.path}/Photos/${EBAuth.templateName}/$fileName");
        await file.writeAsBytes(data);
      } catch (e) {
        debugPrint("*** downloadImages error $e on $fileName ***");
      }
    });
    await Future.wait(downloadFutures);
  }

  // moveDevicePhotos is used to move the Brent offline photos into the Photos/acquacoast or erc folder
  Future<void> moveDevicePhotos(String templateName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final files = Directory("${dir.path}/Photos").listSync();
    final fileNames = files.map((file) => file.path.split('/').last).toList();
    debugPrint("# of photos to move = ${fileNames.length}");

    var n = 0;
    for (var fileName in fileNames) {
      if (fileName.startsWith(".")) continue;
      final folder = Directory("${dir.path}/Photos/$fileName");
      if (folder.existsSync()) {
        debugPrint("*** moveDevicePhotos - folder $fileName skipped");
        continue;
      }

      n += 1;
      debugPrint("$n. Deleting $fileName");
      try {
        final file = File("${dir.path}/Photos/$fileName");
        final file2 = File("${dir.path}/Photos/$templateName/$fileName");

        final bytes = await file.readAsBytes();
        await file2.writeAsBytes(bytes);
      } catch (e, s) {
        debugPrint("*** moveDevicePhotos Error $e");
        debugPrint("*** $s");
        debugPrint("*** $fileName");
      }
      //file.delete();
    }
    return;
  }
}
