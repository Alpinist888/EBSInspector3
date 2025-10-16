import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../Compiler/EBTypes.dart';
import '../Other/EBAppController.dart';
import '../UI/EBForm.dart';
import 'memo_control.dart';

class ProgressMemo extends StatefulWidget {
  const ProgressMemo(this.x, this.y, this.directive, {super.key});
  final double? x;
  final double? y;
  final EBDirective directive;
  @override
  _ProgressMemoState createState() => _ProgressMemoState();
}

class _ProgressMemoState extends State<ProgressMemo> {
  String? message;
  @override
  void initState() {
    super.initState();
    message = "";
    final String? name = widget.directive["name"];
    //print("==== progressMemo initState $name keys=${EBAppController.progressStreamControllers.keys}");
    EBAppController.progressStreamControllers[name!] = StreamController<String>();
    EBAppController.progressStreamControllers[name]!.stream.listen((value) {
      setState(() {
        message = value;
      });
    });
  }

  @override
  void dispose() {
    super.dispose();
    final String? name = widget.directive["name"];
    if (EBAppController.progressStreamControllers.containsKey(name)) {
      EBAppController.progressStreamControllers[name]!.close();
      EBAppController.progressStreamControllers.remove(name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? name = widget.directive["name"];
    final String? text = widget.directive["text"];
    EBForm.textBoxControllers[name!] = TextEditingController(text: text);

    return MemoControl(
        x: widget.x,
        y: widget.y,
        width: widget.directive["width"],
        height: widget.directive["height"],
        text: message,
        name: "",
        disabled: EBForm.formState == "Display",
        isFocus: false,
        noCaps: false,
        html: false,
        spellcheck: "");

    // Widget child = CupertinoTextField(
    //   style: TextStyle(fontSize: 12, fontFamily: "Arial"),
    //   decoration: BoxDecoration(
    //     color: Colors.white,
    //     border: Border.all(color: CupertinoColors.black, width: 1),
    //     borderRadius: BorderRadius.circular(2),
    //   ),
    //   controller: EBForm.textBoxControllers[name],
    //   placeholder: "", // hint text
    //   autofocus: false,
    //   minLines: 4,
    //   maxLines: null,
    //   textAlign: TextAlign.start,
    //   textAlignVertical: TextAlignVertical.top,
    //   keyboardType: TextInputType.multiline, //?
    //   autocorrect: true,
    //   cursorColor: CupertinoColors.black,
    //   cursorRadius: Radius.circular(10),
    //   cursorWidth: 2,
    //   enableInteractiveSelection: true, //?
    //   enableSuggestions: false,
    //   readOnly: true ,
    // );

    // return Padding(
    //   padding: EdgeInsets.only(left: widget.x * 72, top: widget.y * 72),
    //   child: SizedBox(
    //     width: widget.directive["width"] * 72.0,
    //     height: widget.directive["height"] * 72.0,
    //     child: child,
    //     // ),
    //   ),
    // );
  }
}
