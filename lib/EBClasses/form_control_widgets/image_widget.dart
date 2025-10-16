import 'dart:io';

import 'package:flutter/material.dart';

import '../../extensions.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Database/EBDatabase.dart';

class ImageWidget extends StatelessWidget {
  const ImageWidget({
    super.key,
    this.url,
    this.x,
    this.y,
    this.height,
    this.width,
    this.rotate,
    this.directive,
  });
  final String? url;
  final double? x;
  final double? y;
  final double? height;
  final double? width;
  final int? rotate;
  final EBDirective? directive;

  @override
  Widget build(BuildContext context) {
    //debugPrint("ImageWidget build $url $rotate");
    final double? opacity = directive!["opacity"];
    bool? border = false;
    if (directive!.containsKey("border")) {
      border = directive!["border"];
    }
    final filename = url;
    dynamic fit;

    if (url == null || url!.isEmpty) {
      return SizedBox();
    }
    Widget imageWidget1;
    final fn = url!.filenameFromUrl();

    if (EBDatabase.online) {
      imageWidget1 = Image.network(url!, fit: BoxFit.fitWidth);
    } else {
      final fullName = "${EBDatabase.deviceDocuments}/Photos/${EBAuth.templateName}/$fn";
      imageWidget1 = Image.file(File(fullName), fit: BoxFit.fitWidth);
      // Get the size
      // Uint8List imageData = await s.getFromDevicePhotos(fullName);
      //   String url = await s.saveToOnline(imageData, name);
      //     final imageSize = ImageSizeGetter.getSize(MemoryInput(imageData));

      // final Size imageSize = ImageSizeGetter.getSize(File(fullName));
      // final double width = imageSize.width;
      // final double height = imageSize.height;
    }

    //debugPrint("ImageWidget rotate = $rotate");
    var revisedWidth = width;
    var revisedHeight = height;
    if (rotate! > 0) {
      imageWidget1 = Transform.rotate(angle: (90 * (3.141592653589793 / 180)) * rotate!, child: imageWidget1);
      revisedWidth = height;
      revisedHeight = width;
    }

    if (border!) {
      final blueBorder = BoxDecoration(border: Border.all(color: Colors.blueAccent));
      imageWidget1 = Padding(
          padding: EdgeInsets.only(left: x! * 72, top: y! * 72),
          child: Container(width: revisedWidth, height: revisedHeight, decoration: blueBorder, child: imageWidget1));
    } else {
      imageWidget1 =
          Padding(padding: EdgeInsets.only(left: x! * 72, top: y! * 72), child: SizedBox(width: revisedWidth, height: revisedHeight, child: imageWidget1));
    }

    //

    //if (!kIsWeb) imageWidget = InteractiveViewer(child: imageWidget);
    // return Transform.rotate(
    //   angle: 1.571,
    //   child: imageWidget1
    // );
    return imageWidget1;
  }
}
