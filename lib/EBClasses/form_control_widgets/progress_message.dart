import 'dart:async';

import 'package:flutter/material.dart';

import '../Compiler/EBTypes.dart';
import '../Other/EBAppController.dart';
import '../Other/EBUtil.dart';

class ProgressMessage extends StatefulWidget {
  const ProgressMessage(this.x, this.y, this.name, this.text, this.style, {super.key});
  final double? x;
  final double? y;
  final String? name;
  final String? text;
  final EBDirective style;
  @override
  _ProgressMessageState createState() => _ProgressMessageState();
}

class _ProgressMessageState extends State<ProgressMessage> {
  String? message;
  @override
  void initState() {
    super.initState();
    message = widget.text;
    EBAppController.progressStreamControllers[widget.name!] = StreamController<String>();
    EBAppController.progressStreamControllers[widget.name]!.stream.listen((value) {
      setState(() {
        message = value;
      });
    });
  }

  @override
  void dispose() {
    super.dispose();
    if (EBAppController.progressStreamControllers.containsKey(widget.name)) {
      EBAppController.progressStreamControllers[widget.name]!.close();
      EBAppController.progressStreamControllers.remove(widget.name);
    }
  }

  @override
  Widget build(BuildContext context) {
    var weight = FontWeight.normal;
    if (widget.style.containsKey("bold")) {
      if (widget.style["bold"]) weight = FontWeight.bold;
    }
    final color = EBUtil.cvtColor(widget.style["fontcolor"], 1.0);
    var align = TextAlign.left;
    if (widget.style["align"].toLowerCase() == "center") align = TextAlign.center;
    if (widget.style["align"].toLowerCase() == "right") align = TextAlign.right;

    final Widget labelWidget = Text(message!,
        textAlign: align,
        style: TextStyle(
          fontSize: widget.style["fontsize"].toDouble(),
          fontWeight: weight,
          color: color,
          overflow: TextOverflow.ellipsis,
        ));

    return Padding(padding: EdgeInsets.only(left: widget.x! * 72, top: widget.y! * 72), child: labelWidget);
  }
}

// // ======================== progressMessage =================================================
// class progressMessage extends StatefulWidget {
//   progressMessage(this.x, this.y, this.name, this.text, this.style);
//   final double x;
//   final double y;
//   final String name;
//   final String text;
//   final Map style;
//   @override
//   _progressMessageState createState() => _progressMessageState();
// }

// class _progressMessageState extends State<progressMessage> {
//   String message;
//   @override
//   void initState() {
//     message = widget.text;
//     super.initState();
//   }

//   @override
//   //void didUpdateWidget(oldWidget) {
//   //  super.didUpdateWidget(oldWidget);
//   //}

//   @override
//   Widget build(BuildContext context) {
//     if (EBAppController.progressStreamControllers.containsKey(widget.name)) {
//       EBAppController.progressStreamControllers[widget.name].close();
//       EBAppController.progressStreamControllers.remove(widget.name);
//     }
//     EBAppController.progressStreamControllers[widget.name] = StreamController<String>();
//     EBAppController.progressStreamControllers[widget.name].stream.listen((value) {
//       setState(() {
//         message = value;
//       });
//     });

//     FontWeight weight = FontWeight.normal;
//     if (widget.style.containsKey("bold")) {
//       if (widget.style["bold"]) weight = FontWeight.bold;
//     }
//     Color color = EBUtil.cvtColor(widget.style["fontcolor"], 1.0);
//     TextAlign align = TextAlign.left;
//     if (widget.style["align"].toLowerCase() == "center") align = TextAlign.center;
//     if (widget.style["align"].toLowerCase() == "right") align = TextAlign.right;

//     Widget labelWidget = Text(message,
//         textAlign: align,
//         style: TextStyle(
//           fontSize: widget.style["fontsize"].toDouble(),
//           fontWeight: weight,
//           color: color,
//           overflow: TextOverflow.ellipsis,
//         ));

//     return Padding(padding: EdgeInsets.only(left: widget.x * 72, top: widget.y * 72), child: labelWidget);
//   }
// }
