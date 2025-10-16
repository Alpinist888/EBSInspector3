import 'dart:async';

import 'package:flutter/material.dart';

import '../../widgets/alert.dart';
import '../Database/EBDatabase.dart';
import '../Images/EBPhoto.dart';
import '../Other/EBUtil.dart';

class PdfUpload extends StatefulWidget {
  const PdfUpload({super.key, this.x, this.y, this.name});
  final double? x;
  final double? y;
  final String? name;

  @override
  _ImageUploadState createState() => _ImageUploadState();
}

class _ImageUploadState extends State<PdfUpload> {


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

    Future<void> getPdf() async {
      // EBAppController.context = context;
      // final photo = EBPhoto();

      // final fileList = await photo.getPhoto(resolution, compressImage, context);
      // EBForm.formData[widget.name!] = fileList[0];
      // EBForm.formData["${widget.name}Backup"] = fileList[0];
      // // errorFound is set to avoid the Add form resetting to defaults.
      // EBForm.errorFound = true;
      // appController.reloadApp();
    }

    late Icon icon;
    Function? onTap;
    
    icon = Icon(Icons.arrow_upward, color: Colors.blue, size: 24.0);
    onTap = () async {
      if (await checkOnline("Upload is not available")) {
        EBPhoto.photoSource = "Upload";
       // await getImage();
      }
    };

    
    return Padding(
        padding: EdgeInsets.only(left: widget.x! * 72, top: widget.y! * 72 - 10), child: IconButton(icon: icon, onPressed: onTap as void Function()?));
  }
}
