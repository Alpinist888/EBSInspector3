import 'dart:async';

import 'package:flutter/material.dart';

import '../../widgets/alert.dart';
import '../Database/EBDatabase.dart';
import '../Other/EBAppController.dart';
import '../Other/EBUtil.dart';
import '../UI/EBForm.dart';

class ImageRotate extends StatefulWidget {
  const ImageRotate({super.key, this.x, this.y, this.name});
  final double? x;
  final double? y;
  final String? name;

  @override
  _ImageUploadState createState() => _ImageUploadState();
}

class _ImageUploadState extends State<ImageRotate> {
  // Should be stateLess
  // checkOnline
  // getImage
  // onTap

  @override
  Widget build(BuildContext context) {
    // Move into state method
    Future<bool> checkOnline(String message) async {
      if (EBDatabase.online && !(await EBUtil.isConnected())) {
        await alert(
            context: context,
            title: message,
            message: "No Internet connection.");
        return false;
      }
      return true;
    }

    final icon = Icon(Icons.rotate_90_degrees_cw_rounded,
        color: Colors.blue, size: 24.0);
    Future<void> onTap() async {
      var url = EBForm.formData[widget.name]!;
      if (url.startsWith("size:")) {
        url = url.substring(5);
        final iPt = url.indexOf(";");
        final size = url.substring(0, iPt);
        url = url.substring(iPt);
        final imageWidth = size.split(",")[0];
        final imageHeight = size.split(",")[1];
        var imageRotate = 0;
        if (size.split(",").length == 3)
          imageRotate = int.parse(size.split(",")[2]);
        imageRotate += 1;
        if (imageRotate == 4) imageRotate = 0;
        EBForm.formData[widget.name!] =
            "size:$imageWidth,$imageHeight,$imageRotate$url";
        appController.reloadApp();
      }
    }

    return Padding(
        padding:
            EdgeInsets.only(left: widget.x! * 72, top: widget.y! * 72 - 10),
        child: IconButton(icon: icon, onPressed: onTap as void Function()?));
  }
}
