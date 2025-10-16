import 'dart:async';
import 'package:flutter/material.dart';
import '../Other/EBAppController.dart';

// class ProgressBar extends StatefulWidget {
//   ProgressBar(this.x, this.y, this.name, this.width, this.height);
//   final double x;
//   final double y;
//   final String name;
//   final double width;
//   final double height;
//   @override
//   _ProgressBarState createState() => _ProgressBarState();
// }

// class _ProgressBarState extends State<ProgressBar> {
//   double progressPercent;

//   @override
//   void initState() {
//     super.initState();
//     progressPercent = 0.0;
//     print("==== progressBar initState ${widget.name}");
//     if (widget.name.startsWith("LoadingProgressBarInfraRed")) {
//       String name = "${widget.name}${EBAuth.progressBarNumber}";
//       EBAuth.progressBarNumber +=1; // Remove from EBAuth 2023-03-06
//       print("*** name = $name");
//       EBAppController.progressStreamControllers[name] = StreamController<String>();
//       EBAppController.progressStreamControllers[name].stream.listen((value) {
//         setState(() {
//           progressPercent = double.parse(value);
//         });
//       });
//     }

//   }

//   @override
//   void dispose() {
//     super.dispose();
//     // if (EBAppController.progressStreamControllers.containsKey(widget.name)) {
//     //   //print("---- progressBar dispose ${widget.name}");
//     //   EBAppController.progressStreamControllers[widget.name].close();
//     //   EBAppController.progressStreamControllers.remove(widget.name);
//     // }
//   }

//   @override
//   Widget build(BuildContext context) {
//     double barWidth = (progressPercent == 0.0) ? 0.0 : widget.width;
//     return Padding(
//         padding: EdgeInsets.only(left: widget.x * 72, top: widget.y * 72),
//         child: SizedBox(
//           width: barWidth * 72,
//           height: widget.height * 72,
//           child: LinearProgressIndicator(value: progressPercent),
//         ));
//   }
// }

class progressBar extends StatefulWidget {
  const progressBar(this.x, this.y, this.name, this.width, this.height,
      {super.key});
  final double? x;
  final double? y;
  final String name;
  final double? width;
  final double? height;
  @override
  _progressBarState createState() => _progressBarState();
}

class _progressBarState extends State<progressBar> {
  double? progressPercent;
  @override
  void initState() {
    progressPercent = 0.0;
    super.initState();
  }

  @override
  //void didUpdateWidget(oldWidget) {
  //  super.didUpdateWidget(oldWidget);
  //}

  @override
  Widget build(BuildContext context) {
    if (EBAppController.progressStreamControllers.containsKey(widget.name)) {
      EBAppController.progressStreamControllers[widget.name]!.close();
      EBAppController.progressStreamControllers.remove(widget.name);
    }

    EBAppController.progressStreamControllers[widget.name] =
        StreamController<String>();
    EBAppController.progressStreamControllers[widget.name]!.stream
        .listen((value) {
      setState(() {
        progressPercent = double.parse(value);
      });
    });

    final barWidth = (progressPercent == 0.0) ? 0.0 : widget.width!;
    return Padding(
        padding: EdgeInsets.only(left: widget.x! * 72, top: widget.y! * 72),
        child: SizedBox(
          width: barWidth * 72,
          height: widget.height! * 72,
          child: LinearProgressIndicator(value: progressPercent),
        ));
  }
}
