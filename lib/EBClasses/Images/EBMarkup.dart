import 'dart:convert';
import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../Compiler/EBTypes.dart';
import '../Database/EBDatabase.dart';
import '../Other/EBAppController.dart';
import '../Other/EBUtil.dart';
import '../UI/EBForm.dart';
import 'EBDraw.dart';
import 'EBSelector.dart';

class FormPainter2 extends CustomPainter {
  FormPainter2(this.d);
  final EBDraw d;
  Canvas? canvas;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Rect.fromPoints(Offset.zero, Offset(size.width, size.height)));
    d.canvas = canvas;
    d.draw();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ============================= Markup widget ========================================================
class EBMarkup extends StatefulWidget {
  const EBMarkup({super.key, this.x, this.y, this.width, this.height, required this.directives, this.viewOnly, this.sourceName});
  final double? x;
  final double? y;
  final double? width;
  final double? height;
  final EBDirectives? directives;
  final bool? viewOnly;
  final String? sourceName;

  @override
  _EBMarkupState createState() => _EBMarkupState();
}

class _EBMarkupState extends State<EBMarkup> {
  int? selectedObject;
  bool panActive = false;
  bool settingDirection = false;
  late Offset lastPanPosition;
  EBDraw d = EBDraw();

  @override
  void initState() {
    d.width = widget.width;
    d.height = widget.height;
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  void redraw() {
    setState(() {});
  }

  void updateData() {
    if (d.selectedObject == -1) return;
    final dir = d.directives[d.selectedObject];
    final String? action = dir["action"];
    final json2 = json.encode(EBUtil.scaleFromMarkup(d.directives, widget.width!));
    if (action == "drawphotolocn" && dir.containsKey("sourcecollection")) {
      updatePhotoLocn(dir);
    } else {
      EBForm.formData[widget.sourceName!] = json2;
    }
    setState(() {});
  }

  Future<void> updatePhotoLocn(EBDirective dir) async {
    final widthInInches = widget.width! / 72;
    final collection = EBDatabase.collections[dir["sourcecollection"]]!;
    var x = double.parse(dir["location"].split(",")[0]) * 1000 / widthInInches;
    var y = double.parse(dir["location"].split(",")[1]) * 1000 / widthInInches;
    final maxY = widget.height! / widget.width! * 1000.0 - 20.0;
    if (x < 10) x = 10;
    if (x > 990) x = 990;
    if (y < 10) y = 10;
    if (y > maxY) y = maxY;

    final locn = "${x.toStringAsFixed(0)},${y.toStringAsFixed(0)}";
    final String? direction = dir["direction"].toStringAsFixed(0);

    // If this photoLocn is for the current form, then update formData
    if (dir["id"] == EBForm.formData[collection.keyName]) {
      EBForm.formData["PhotoLocation"] = locn;
      EBForm.formData["PhotoDirection"] = direction;
    }

    final row = <String, String?>{collection.keyName!: dir["id"], "PhotoLocation": locn, "PhotoDirection": direction};
    await collection.update(row.cast());
  }

  @override
  Widget build(BuildContext context) {
    d.directives = widget.directives!;
    d.setPoints();
    final widgets = <Widget>[];

    // widgets.add(Draggable(
    //     feedback: CustomPaint(size: Size(widget.width, widget.height), painter: FormPainter2(d)), //const SizedBox(),
    //     child: CustomPaint(size: Size(widget.width, widget.height), painter: FormPainter2(d)),
    //     onDragUpdate: (details) {print("drag");}
    // ));

    widgets.add(
      CustomPaint(size: Size(widget.width!, widget.height!), painter: FormPainter2(d)),
    );

    final nSel = d.selectedObject;
    if (nSel != -1 && !widget.viewOnly!) {
      final EBDirective directive = d.directives[nSel];
      var iPoint = 0;
      for (var p in d.selectorPoints[nSel]) {
        widgets.add(EBSelector(
          point: p,
          directive: directive,
          source: d.selectorSource[nSel][iPoint],
          callBack: redraw,
          updateData: updateData,
        ));
        iPoint += 1;
      }
    }

    final Widget w = Padding(
        padding: EdgeInsets.only(left: widget.x!, top: widget.y!),
        child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (TapUpDetails details) async {
              if (widget.viewOnly!) return;
              setState(() {
                d.findSelected(details.localPosition);
              });
              // String newText = await showUpdateMemoDialog(context, "Init Val");

              //String newText = await showUpdateMemoDialog(context, d.directives[d.selectedObject]["text"]);
            },
            onPanStart: (details) {
              panActive = d.inSelected(details.localPosition);
              if (panActive) {
                lastPanPosition = details.localPosition;
                settingDirection = false;
              } else if (d.selectedObject != -1) {
                settingDirection = (d.directives[d.selectedObject]["action"] == "drawphotolocn");
              }
            },
            onPanUpdate: (details) {
              final nSel = d.selectedObject;
              if (widget.viewOnly! || nSel == -1) return;

              if (settingDirection) {
                final EBDirective dir = widget.directives![nSel];
                final location = Offset(double.parse(dir["location"].split(",")[0]) * 72, double.parse(dir["location"].split(",")[1]) * 72);
                final dx = details.localPosition.dx - location.dx;
                final dy = details.localPosition.dy - location.dy;
                double angle;

                if (dy == 0) {
                  angle = 90;
                } else {
                  angle = double.parse((atan(dy.abs() / dx.abs()) * 57.2958).toStringAsFixed(0));
                }
                double direction;

                if (dx > 0 && dy < 0) {
                  direction = 90.0 - angle;
                } else if (dx > 0 && dy > 0) {
                  direction = angle + 90;
                } else if (dx < 0 && dy > 0) {
                  direction = 270.0 - angle;
                } else {
                  direction = angle + 270;
                }

                dir["direction"] = double.parse(direction.toStringAsFixed(0));

                setState(() {});
                return;
              }

              if (!panActive) {
                return;
              } else {
                setState(() {
                  String newX, newY;
                  final adj = details.delta;
                  final EBDirective dir = widget.directives![nSel];
                  final String? action = dir["action"];

                  if (["drawline", "drawarrow", "drawrect"].contains(action)) {
                    EBUtil.adjustPoint(dir, "from", adj);
                    EBUtil.adjustPoint(dir, "to", adj);
                  } else if (action == "drawcircle") {
                    EBUtil.adjustPoint(dir, "center", adj);
                  } else if (action == "drawphotolocn") {
                    EBUtil.adjustPoint(dir, "location", adj);
                  } else if (action == "drawpolygon") {
                    final newPoints = [];
                    for (String pt in dir["points"].split(";")) {
                      newX = (double.parse(pt.split(",")[0]) + adj.dx / 72).toStringAsFixed(2);
                      newY = (double.parse(pt.split(",")[1]) + adj.dy / 72).toStringAsFixed(2);
                      newPoints.add("$newX,$newY");
                    }
                    dir["points"] = newPoints.join(";");
                  }
                  lastPanPosition = Offset(lastPanPosition.dx + adj.dx, lastPanPosition.dy + adj.dy);
                });
              }
            },
            onPanEnd: (details) {
              //if (lastPanPosition == null) return;  // Removed 2022-07-21

              panActive = false;
              if (settingDirection) {
                //updatePhotoLocns();
                updateData();
              } else {
                // Pan done to move object.
                // If it has been moved out of the drawing area, then delete
                final x = lastPanPosition.dx;
                final y = lastPanPosition.dy;
                if ("$lastPanPosition" == "null") return;
                if (x < 0 || x > d.width! || y < 0 || y > d.height!) {
                  d.directives.removeAt(d.selectedObject);
                  d.selectedObject = -1;
                  var json2 = "";
                  if (d.directives.isNotEmpty) {
                    json2 = json.encode(EBUtil.scaleFromMarkup(d.directives, widget.width!));
                  }
                  EBForm.formData[widget.sourceName!] = json2;
                  appController.reloadApp();
                } else {
                  updateData();
                }
              }
            },
            child: Stack(children: widgets)));
    return w;
  }
}
