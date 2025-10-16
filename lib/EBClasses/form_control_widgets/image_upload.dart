import 'dart:async';

import 'package:flutter/material.dart';

import '../../widgets/alert.dart';
import '../Database/EBDatabase.dart';
import '../Images/EBPhoto.dart';
import '../Other/EBAppController.dart';
import '../Other/EBUtil.dart';
import '../UI/EBForm.dart';

class ImageUpload extends StatefulWidget {
  const ImageUpload({super.key, this.x, this.y, this.type, this.name, this.resolution, this.compressRequired});
  final double? x;
  final double? y;
  final String? type;
  final String? name;
  final String? resolution;
  final String? compressRequired;

  @override
  _ImageUploadState createState() => _ImageUploadState();
}

class _ImageUploadState extends State<ImageUpload> {
  // Should be stateLess
  // checkOnline
  // getImage
  // onTap

  @override
  Widget build(BuildContext context) {
    // Move into state method
    Future<bool> checkOnline(String message) async {
      if (EBDatabase.online && !(await EBUtil.isConnected())) {
        await alert(context: context, title: message, message: "No Internet connection.");
        return false;
      }
      return true;
    }

    Future<void> getImage() async {
      EBAppController.context = context;
      final photo = EBPhoto();
      EBPhoto.allowMultipleSelect = false;
      final resolution = widget.resolution!;
      var compressImage = true;
      compressImage = (EBDatabase.evaluate(widget.compressRequired) == "Yes");

      final fileList = await photo.getPhoto(resolution, compressImage, context);
      EBForm.formData[widget.name!] = fileList[0];
      EBForm.formData["${widget.name}Backup"] = fileList[0];
      // errorFound is set to avoid the Add form resetting to defaults.
      EBForm.errorFound = true;
      appController.reloadApp();
    }

    late Icon icon;
    Function? onTap;
    switch (widget.type!.toLowerCase()) {
      case "import":
        icon = Icon(Icons.photo_album_rounded, color: Colors.blue, size: 24.0);
        onTap = () async {
          if (await checkOnline("Photo import is not available")) {
            EBPhoto.photoSource = "Import";
            await getImage();
          }
        };
        break;
      case "camera":
        icon = Icon(Icons.camera_alt_rounded, color: Colors.blue, size: 24.0);
        onTap = () async {
          if (await checkOnline("The camera is not available")) {
            EBPhoto.photoSource = "Camera";
            await getImage();
          }
        };
        break;

      case "upload":
        icon = Icon(Icons.arrow_upward, color: Colors.blue, size: 24.0);
        onTap = () async {
          if (await checkOnline("Upload is not available")) {
            EBPhoto.photoSource = "Upload";
            await getImage();
          }
        };
        break;
    }
    return Padding(
        padding: EdgeInsets.only(left: widget.x! * 72, top: widget.y! * 72 - 10), child: IconButton(icon: icon, onPressed: onTap as void Function()?));
  }
}
