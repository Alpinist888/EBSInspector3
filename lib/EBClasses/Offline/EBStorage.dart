import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart' as fs;
import 'package:path_provider/path_provider.dart' as pp;

import '../Database/EBAuth.dart';

class EBStorage {
  EBStorage();
  static Map<String, Uint8List?> cache = {};

// ===== Google Storage methods
  Future<List<String>> getFileListFromOnline() async {
    final storageRef = fs.FirebaseStorage.instance.ref(EBAuth.templateName);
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

  Future<String> saveToOnline(Uint8List bytes, String? fileName) async {
    final result = await fs.FirebaseStorage.instance.ref("$EBAuth.templateName/$fileName").putData(bytes);
    final url = await result.ref.getDownloadURL();
    return url;
  }

  Future<Uint8List?> getFromOnline(String fileName) async {
    return await fs.FirebaseStorage.instance.ref("$EBAuth.templateName/$fileName").getData();
  }

  // ===== Device storage methods
  static Future<String> deviceDirectory() async {
    final dir = await pp.getApplicationDocumentsDirectory();
    return dir.path;
  }

  static Future<void> createFolder(String folderName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final folder = Directory("${dir.path}/$folderName");
    if (!folder.existsSync()) folder.createSync();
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

  Future<List<String>> getPhotoListFromDevice() async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final files = Directory("${dir.path}/Photos/${EBAuth.templateName}").listSync();
    final fileNames = files.map((file) => file.path.split('/').last).toList();
    return fileNames;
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

  Future<bool> saveToDeviceTemplates(String templateSource, String fileName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final file = File("${dir.path}/Templates/$fileName");
    await file.writeAsString(templateSource);
    return true;
  }

  Future<String> getFromDeviceTemplates(String fileName) async {
    final dir = await pp.getApplicationDocumentsDirectory();
    final file = File("${dir.path}/Templates/$fileName");
    return await file.readAsString();
  }
}
