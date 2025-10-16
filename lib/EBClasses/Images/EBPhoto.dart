// @formatter:off
import 'dart:async';
import 'dart:io';

import 'package:exif/exif.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as image;
import 'package:image_picker/image_picker.dart';
import 'package:image_size_getter/image_size_getter.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:validators/validators.dart';

import '../../widgets/progress.dart';
import '../Database/EBDatabase.dart';
import '../Other/EBAppController.dart';
import '../Other/EBUtil.dart';
import 'EBPhotoPicker.dart';
import 'EBStorage.dart';

//import 'package:flutter_exif_rotation/flutter_exif_rotation.dart';

/*
Purpose:
 - Get a photo from the camera or photo album on mobile devices.
 - Upload a photo if using webApp.
 - Compress the photo.
 - Save to Google Storage
 - Return to Google Storage URL

Usage:
  var photo = EBPhoto();
  if (await photo.getPhoto(resolution, compressImage)) {
     Create new document in database with photo.photoUrl
   }
*/

class EBPhoto {
  static double maxWidth = 1024.0;
  static double maxHeight = 768.0;
  static int imageQuality = 90; // 0 to 100
  static bool allowMultipleSelect = true;
  static late String photoSource;
  static String uploadLogMessage = "";

  Image? _image;
  final picker = ImagePicker();
  String filename = "";
  late Uint8List imageData;

  Future<ImageInfo> getImageInfo(Image img) async {
    final c = Completer<ImageInfo>();
    img.image.resolve(ImageConfiguration()).addListener(ImageStreamListener((ImageInfo i, bool _) {
      c.complete(i);
    }));
    return c.future;
  }

  Future<Uint8List> compressList(Uint8List list) async {
    final result = await FlutterImageCompress.compressWithList(
      list,
      minHeight: 1048,
      minWidth: 768,
      quality: 96,
      rotate: 0,
      format: CompressFormat.jpeg,
    );
    return result;
  }

  Future<List<String>> getPhoto(resolution, compressImage, context) async {
    final typeGroup = XTypeGroup(label: 'Images', extensions: ['jpg', 'jpeg', 'png']);
    var source = EBPhoto.photoSource.toLowerCase();
    if (kIsWeb) {
      source = "upload";
    } else {
      source ??= "import";
    }

    // Get resolution from app settings if not provided
    if (resolution.isEmpty) resolution = EBDatabase.evaluate("settings.preferences.PhotoResolution");
    if (resolution.isEmpty || !resolution.contains("x")) resolution = "768x1024";
    maxHeight = double.parse(resolution.split("x")[0]);
    maxWidth = double.parse(resolution.split("x")[1]);

    // Get PhotoQuality from settings form
    final photoQuality = 50;
    final settingsPhotoQuality = EBDatabase.evaluate("settings.script.PhotoQuality")!;
    if (isNumeric(settingsPhotoQuality)) imageQuality = int.parse(settingsPhotoQuality);

    // var pickedFile;
    List<XFile?>? files;
    bool useEBPhotoPicker = false;
    //var files;
    switch (source) {
      case "upload":
        if (allowMultipleSelect) {
          files = await openFiles(acceptedTypeGroups: [typeGroup]);
        } else {
          final file = await openFile(acceptedTypeGroups: [typeGroup]);
          files = [file];
        }
        if (files == null) {
          return [];
        }
        break;

      case "camera":
        final file = await picker.pickImage(source: ImageSource.camera, maxWidth: maxWidth, maxHeight: maxHeight, imageQuality: imageQuality);
        if (file == null) {
          return [];
        }

        final dateMap = <XFile, String>{};
        final data = await file.readAsBytes();
        final exif = await readExifFromBytes(data);
        dateMap[file] = exif['EXIF DateTimeOriginal'].toString();
        files = [file];
        break;

      case "import":
        if (allowMultipleSelect) {
          useEBPhotoPicker = !EBDatabase.evaluate("settings.preferences.ThumbnailsPerRow")!.startsWith("settings");
          final List<AssetEntity>? files2;
          if (useEBPhotoPicker) {
            files2 = await showEBPhotoPicker(context);
            files = [];
            for (final photo in files2!) {
              final File? file = await photo.file; // Get the photo as a File
              if (file != null) {
                files.add(XFile(file.path)); // Convert File to XFile
                final int fileSize = await file.length(); // Get the size in bytes
              }
            }
          } else {
            files = await picker.pickMultiImage(maxWidth: maxWidth, maxHeight: maxHeight, imageQuality: imageQuality);

            final dateMap = <XFile, String>{};
            for (final file in files) {
              final data = await file!.readAsBytes();
              final exif = await readExifFromBytes(data);
              dateMap[file] = exif['EXIF DateTimeOriginal'].toString();
            }

            files.sort(((a, b) => dateMap[a]!.compareTo(dateMap[b]!)) as int Function(XFile?, XFile?)?);
          }
        } else {
          final file = await picker.pickImage(source: ImageSource.gallery, maxWidth: maxWidth, maxHeight: maxHeight, imageQuality: imageQuality);
          files = [file];
        }
        if ("$files" == "[null]") {
          return []; // For unknown reasons, if (files == [null]) doesn't work.
        }
        break;
    }
    if (files!.isEmpty) {
      return [];
    }

    final a = StreamController<double>();
    final b = StreamController<Widget>();
    final c = Completer<void>();
    final isConnected = await EBUtil.isConnected();
    if (isConnected && EBDatabase.online) {
      unawaited(progress(
        context: EBAppController.context!,
        title: const Text("Uploading photos"),
        value: a.stream,
        message: b.stream,
        result: c.future,
      ));
      a.add(1);
    }

    // Compress, upload and return List of Google Storage urls
    final fileList = <String>[];
    String fileName;
    final s = EBStorage();
    String url;

    var nImage = 0;
    final progressCount = files.length;

    int imageSize;
    for (final file in files) {
      imageData = await file!.readAsBytes();
      imageSize = (imageData.length / 1000).round();

      // Compress if required:
      if (kIsWeb || useEBPhotoPicker) {
        if (imageData.lengthInBytes > 50000 && compressImage) {
          final img = image.decodeImage(imageData)!;
          imageData = image.encodeJpg(image.copyResize(img, width: maxWidth.toInt()), quality: imageQuality);
          imageSize = (imageData.length / 1000).round();
        }
      }

      if (!EBDatabase.online) {
        // Save to device
        //imageData = await file.readAsBytes();
        final fileName = "${EBUtil.generateKey()}.jpg";
        await s.saveToDevicePhotos(imageData, fileName);
        final imageSize = ImageSizeGetter.getSizeResult(MemoryInput(imageData)).size;
        final imageWidth = imageSize.width.toDouble();
        final imageHeight = imageSize.height.toDouble();
        final url2 = "size:$imageWidth,$imageHeight;PendingUpload:$fileName";
        fileList.add(url2);
      } else {
        // Upload to Storage
        String uploadName = EBUtil.generateKey();

        if (file.name.toLowerCase().endsWith(".jpg") || file.name.toLowerCase().endsWith(".jpeg")) uploadName += ".jpg";
        if (file.name.toLowerCase().endsWith(".png")) uploadName += ".png";

        String url;
        if (await EBUtil.isConnected()) {
          url = await s.saveToOnline(imageData, uploadName);

          final image2 = Image.network(url);
          final info = await getImageInfo(image2);
          url = "size:${info.image.width},${info.image.height};$url";
          nImage += 1;
          b.add(Text("Uploading photo $nImage of $progressCount"));
          a.add(nImage / progressCount);
        } else {
          url = "size:640,480;/${EBStorage.bucketName}/$uploadName?alt";
        }
        fileList.add(url);
      }
    }

    if (isConnected && EBDatabase.online) {
      c.complete();
    }

    return fileList;
  }
}
