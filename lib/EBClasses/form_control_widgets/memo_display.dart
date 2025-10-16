import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';

class MemoDisplay extends StatelessWidget {
  const MemoDisplay({
    super.key,
    this.x,
    this.y,
    this.width,
    this.height,
    this.directive,
    this.text,
  });
  final double? x;
  final double? y;
  final double? width;
  final double? height;
  final EBDirective? directive;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final backgroundColor = CupertinoColors.lightBackgroundGray;

    Widget child = CupertinoTextField(
      controller: TextEditingController(text: text),
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border.all(color: CupertinoColors.black, width: 1),
        borderRadius: BorderRadius.circular(2),
      ),
      maxLines: null,
      textAlign: TextAlign.justify,
      textAlignVertical: TextAlignVertical.top,
      readOnly: true,
      expands: false,
    );

    if (EBAuth.templateName == "erc" || EBAuth.templateName == "bha" || EBAuth.templateName == "apex") {
      double? fontSize = 6.0;
      if (directive!.containsKey("fontsize")) fontSize = directive!["fontsize"];
      child = Text(text!,
          style: TextStyle(
            fontSize: fontSize,
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ));
    }

    if (EBAuth.templateName == "travelers" || EBAuth.templateName == "sov" || EBAuth.templateName!.startsWith("pacint")) {
      double? fontSize = 10;
      if (directive!.containsKey("fontsize")) fontSize = directive!["fontsize"];
      child = Text(text!,
          style: TextStyle(
            fontSize: fontSize,
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ));
    }

    if (EBAuth.templateName!.startsWith("aquacoast") ||
        EBAuth.templateName!.startsWith("eleblanc") ||
        EBAuth.templateName!.startsWith("roof1") ||
        EBAuth.templateName!.startsWith("jocelyn") ||
        EBAuth.templateName!.startsWith("ild")) {
      double? fontSize = 12;
      if (directive!.containsKey("fontsize")) fontSize = directive!["fontsize"];
      child = Text(text!,
          style: TextStyle(
            fontSize: fontSize,
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ));
    }

    return Padding(
      padding: EdgeInsets.only(left: x! * 72, top: y! * 72),
      child: SizedBox(
        width: width! * 72,
        height: height! * 72,
        child: CupertinoScrollbar(
            // isAlwaysShown: false,
            // child: CupertinoTextField(
            //   controller: TextEditingController(text: text),
            //   decoration: BoxDecoration(
            //     color: backgroundColor,
            //     border: Border.all(color: CupertinoColors.black, width: 1),
            //     borderRadius: BorderRadius.circular(2),
            //   ),
            //   maxLines: null,
            //   textAlign: TextAlign.justify,
            //   textAlignVertical: TextAlignVertical.top,
            //   readOnly: true,
            //   expands: false,
            // ),

            child: child),
      ),
    );
  }
}
