import 'package:flutter/material.dart';

import '../Compiler/EBTypes.dart';
import '../Other/EBUtil.dart';

// ============================= Selector widget ======================================================
class EBSelector extends StatefulWidget {
  EBSelector({super.key, this.point, this.directive, this.source, this.callBack, this.updateData});
  final Offset? point;
  EBDirective? directive;
  String? source;
  final Function? callBack;
  final Function? updateData;

  @override
  _EBSelectorState createState() => _EBSelectorState();
}

class _EBSelectorState extends State<EBSelector> {
  double? x;
  double? y;
  double? size;
  late bool splitWasLast;

  @override
  void initState() {
    if (widget.source!.startsWith("point-m")) {
      size = 20;
      x = widget.point!.dx - 10;
      y = widget.point!.dy - 10;
    } else {
      size = 30;
      x = widget.point!.dx - 15;
      y = widget.point!.dy - 15;
    }
    splitWasLast = false;
    super.initState();
  }

  @override
  void didUpdateWidget(oldWidget) {
    if (widget.source!.startsWith("point-m")) {
      size = 20;
      x = widget.point!.dx - 10;
      y = widget.point!.dy - 10;
    } else {
      size = 30;
      x = widget.point!.dx - 15;
      y = widget.point!.dy - 15;
    }
    //splitWasLast = false;
    super.didUpdateWidget(oldWidget);
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: x,
      top: y,
      child: Draggable(
          feedback: const SizedBox(),
          onDragUpdate: (details) {
            final adj = details.delta;
            final dir = widget.directive;

            if (["from", "to", "center", "location"].contains(widget.source)) {
              EBUtil.adjustPoint(dir!, widget.source, adj);
            } else if (widget.source == "topRight") {
              double prevX, prevY, newX, newY;
              prevX = double.parse(dir!["from"].split(",")[0]);
              prevY = double.parse(dir["from"].split(",")[1]);
              newY = prevY + adj.dy / 72;
              dir["from"] = "$prevX,${newY.toStringAsFixed(2)}";

              prevX = double.parse(dir["to"].split(",")[0]);
              prevY = double.parse(dir["to"].split(",")[1]);
              newX = prevX + adj.dx / 72;
              dir["to"] = "${newX.toStringAsFixed(2)},$prevY";
            } else if (widget.source == "bottomLeft") {
              double prevX, prevY, newX, newY;
              prevX = double.parse(dir!["from"].split(",")[0]);
              prevY = double.parse(dir["from"].split(",")[1]);
              newX = prevX + adj.dx / 72;
              dir["from"] = "${newX.toStringAsFixed(2)},$prevY";

              prevX = double.parse(dir["to"].split(",")[0]);
              prevY = double.parse(dir["to"].split(",")[1]);
              newY = prevY + adj.dy / 72;
              dir["to"] = "$prevX,${newY.toStringAsFixed(2)}";
            } else if (widget.source!.startsWith("point-p")) {
              // || (widget.source.startsWith("point-p") && splitWasLast)) {
              final iPt = int.parse(widget.source!.substring(7));
              final List<String> aPoints = dir!["points"].split(";");
              final String prevPt = aPoints[iPt - 1];
              final newX = (double.parse(prevPt.split(",")[0]) + adj.dx / 72).toStringAsFixed(2);
              final newY = (double.parse(prevPt.split(",")[1]) + adj.dy / 72).toStringAsFixed(2);
              aPoints[iPt - 1] = "$newX,$newY";
              dir["points"] = aPoints.join(";");
              splitWasLast = false;
            } else if (widget.source!.startsWith("point-m")) {
              // Moving a mid-point adds a new point
              if (splitWasLast) {
                final iPt = int.parse(widget.source!.substring(7));
                final List<String> aPoints = dir!["points"].split(";");
                final String prevPt = aPoints[iPt];
                final newX = (double.parse(prevPt.split(",")[0]) + adj.dx / 72).toStringAsFixed(2);
                final newY = (double.parse(prevPt.split(",")[1]) + adj.dy / 72).toStringAsFixed(2);
                aPoints[iPt] = "$newX,$newY";
                dir["points"] = aPoints.join(";");
              } else {
                final iPt = int.parse(widget.source!.substring(7));
                final List<String> aPoints = dir!["points"].split(";");
                final String prevPt = aPoints[iPt - 1];
                final String nextPt = aPoints[(iPt == aPoints.length) ? 0 : iPt];

                final x1 = double.parse(prevPt.split(",")[0]);
                final y1 = double.parse(prevPt.split(",")[1]);
                final x2 = double.parse(nextPt.split(",")[0]);
                final y2 = double.parse(nextPt.split(",")[1]);
                final x = ((x1 + x2) / 2).toStringAsFixed(2);
                final y = ((y1 + y2) / 2).toStringAsFixed(2);
                aPoints.insert(iPt, "$x,$y");
                dir["points"] = aPoints.join(";");
                widget.source = widget.source!.replaceAll("-p", "-m");
                splitWasLast = true;
              }
            } else if (widget.source == "radius") {
              dir!["radius"] = double.parse((dir["radius"] + adj.dx / 72).toStringAsFixed(2));
            }

            widget.callBack!();
          },
          onDragEnd: (details) {
            splitWasLast = false;
            widget.updateData!();
          },
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.yellow.withValues(alpha: 0.5),
              border: const Border.fromBorderSide(BorderSide(color: Colors.black)),
            ),
          )),
    );
  }
}
