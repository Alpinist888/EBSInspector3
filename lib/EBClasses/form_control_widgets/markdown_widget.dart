import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

class MarkDownWidget extends StatelessWidget {
  const MarkDownWidget({
    super.key,
    this.x,
    this.y,
    this.width,
    this.height,
    this.text,
  });
  final double? x;
  final double? y;
  final double? width;
  final double? height;
  final String? text;

  @override
  Widget build(BuildContext context) {
    return Padding(
        padding: EdgeInsets.only(left: x! * 72, top: y! * 72),
        child: SizedBox(
          width: width! * 72,
          height: height! * 72,
          // child: CupertinoScrollbar(
          //     isAlwaysShown: false,
          child: Markdown(data: text!
              // )
              ),
        ));
  }
}
