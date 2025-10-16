import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../Compiler/EBTypes.dart';
import '../Database/EBDatabase.dart';
import '../Other/EBAppController.dart';
import '../Other/EBUtil.dart';

// ============================= EBDraw class ========================================================
class EBDraw {
  double? width;
  double? height;
  bool showContainer = false;
  EBDirectives directives = [];
  List<List<Offset?>> objectPoints = []; // Used to render objects
  List<List<Offset?>> selectorPoints = []; // Selector points
  List<List<String>> selectorSource = []; // Source field or code for each selector
  List<List<Offset?>> containerPoints = []; // Container bounds for object selection
  List<Offset> intersectPoints = [];

  int selectedObject = -1;
  late Canvas canvas;
  late PdfGraphics pdfCanvas;
  late PdfPage pdfPage;
  bool drawToPDF = false;

  Offset getOffset(String attr) {
    final x = double.parse(attr.split(",")[0]) * 72;
    final y = double.parse(attr.split(",")[1]) * 72;
    return Offset(x, y);
  }

  double getX(String attr) {
    return double.parse(attr.split(",")[0]) * 72;
  }

  double getY(String attr) {
    return double.parse(attr.split(",")[1]) * 72;
  }

  PdfColor cvtColorR(String c, double opacity) {
    switch (c.toLowerCase()) {
      case "white":
        return PdfColors.white; //.withOpacity(opacity);
        break;
      case "red":
        return PdfColors.red; //.withOpacity(opacity);
        break;
      case "green":
        return PdfColors.green; //.withOpacity(opacity);
        break;
      case "blue":
        return PdfColors.blue; //.withOpacity(opacity);
        break;
      case "yellow":
        return PdfColors.yellow; //.withOpacity(opacity);
        break;
      default:
        return PdfColors.black;
    }
  }

  Map<String, dynamic> colors = {
    "clear": null,
    "white": PdfColors.white,
    "black": PdfColors.black,
    "gray": PdfColors.grey,
    "lightgray": PdfColors.grey,
    "blue": PdfColors.blue,
    "red": PdfColors.red,
    "green": PdfColors.green,
    "yellow": PdfColors.yellow
  };

  void addLineContainer(Offset p1, Offset p2) {
    // --- Calculate container points
    final xDist = p2.dx - p1.dx;
    final yDist = p2.dy - p1.dy;
    final length = sqrt((xDist * xDist) + (yDist * yDist));
    final ratio = 20 / length;
    final dx = ratio * (p2.dy - p1.dy);
    final dy = ratio * (p2.dx - p1.dx);
    final c1 = Offset(p1.dx - dx, p1.dy + dy);
    final c2 = Offset(p1.dx + dx, p1.dy - dy);
    final c3 = Offset(p2.dx + dx, p2.dy - dy);
    final c4 = Offset(p2.dx - dx, p2.dy + dy);
    containerPoints.add([c1, c2, c3, c4]);
  }

  void setPoints() {
    // Points are set for drawing, selectors and selection
    //
    //
    objectPoints = []; // Points used to draw the object
    containerPoints = []; // Points for a container region
    selectorPoints = []; // Points for the selectors.
    selectorSource = []; // Selector source

    /*             objectPoints   containerPoints      selectorPoints      selectorSource
     * Line        p1, p2         Rect around line     p1, p2              from, to
     * Arrow       p1, p2, .. p6  Rect around line     p1, p2              from, to
     * Rectangle   p1, p2         The rectangle        p1, p2, p3, p4      from, upperLeft, to, bottomRight
     * Polygon     p1.. pn        Same                 Same + mid-points   points-p1, points-m1, ...
     * Circle      p1, p2         Rect around circle   p1, p2              center, radius
     * PhotoLocn   p1, p2         Rect around circle   p1, p2              center, direction
     * Symbol      Varies         Rect around locn     p1                  location
     */

    for (var dir in directives as Iterable<Map<dynamic, dynamic>?>) {
      switch (dir!["action"]) {
        case "drawline":
          final p1 = getOffset(dir["from"]);
          final p2 = getOffset(dir["to"]);
          objectPoints.add([p1, p2]);
          selectorPoints.add([p1, p2]);
          selectorSource.add(["from", "to"]);
          addLineContainer(p1, p2);
          //print("Line: $p1 $p2");
          break;

        case "drawarrow":
          final p1 = getOffset(dir["from"]);
          final p2 = getOffset(dir["to"]);

          // Calculate the points for the arrow, Draw the line and arrow
          //   p1->p2              - The line
          //   p2->p3->p5->p4->p2  - The arrow
          //
          // Following comments are for a line that moves down    |
          //   p1  - Line start                                   |
          //   p2  - Line end  (the end with arrow)               V
          Offset p3; // Right arrow point
          Offset p4; // left arrow point
          Offset p5; // Point where arrow joins the line
          Offset p6; // Point on the line that is perpendicular to arrow points

          final xDist = p2.dx - p1.dx;
          final yDist = p2.dy - p1.dy;
          final lineLength = sqrt((xDist * xDist) + (yDist * yDist));
          if (drawToPDF) {
            dir["linewidth"] *= .5;
            dir["arrowlength"] *= .5;
            dir["arrowindent"] *= .5;
            dir["arrowwidth"] *= .5;
          }
          // Brent fix
          dir["linewidth"] = 2;
          dir["arrowlength"] = 10;
          dir["arrowindent"] = 3;
          dir["arrowwidth"] = 4;

          // p5 - The point where the arrow meets the line
          final double ratio1 = (dir["arrowlength"] - dir["arrowindent"]) / lineLength;
          p5 = Offset(p2.dx - xDist * ratio1, p2.dy - yDist * ratio1);

          // p6 - The point on the line that is perpendicular to the arrow ends
          final double ratio2 = dir["arrowlength"] / lineLength;
          p6 = Offset(p2.dx - xDist * ratio2, p2.dy - yDist * ratio2);

          // p3 - Right side arrow point (for downward arrow)
          // p4 - Left side arrow point (for downward arrow)
          final dx = xDist / lineLength;
          final dy = yDist / lineLength;
          p3 = Offset(p6.dx + dir["arrowwidth"] * dy, p6.dy - dir["arrowwidth"] * dx);
          p4 = Offset(p6.dx - dir["arrowwidth"] * dy, p6.dy + dir["arrowwidth"] * dx);
          objectPoints.add([p1, p2, p3, p4, p5, p6]);
          // Selector points are the end points
          selectorPoints.add([p1, p2]);
          selectorSource.add(["from", "to"]);
          addLineContainer(p1, p2);
          break;

        case "drawrect":
          final p1 = getOffset(dir["from"]);
          final p2 = getOffset(dir["to"]);
          objectPoints.add([p1, p2]);
          final p3 = Offset(p2.dx, p1.dy);
          final p4 = Offset(p1.dx, p2.dy);
          selectorPoints.add([p1, p2, p3, p4]);
          selectorSource.add(["from", "to", "topRight", "bottomLeft"]);
          containerPoints.add([p1, p3, p2, p4]);
          //print("Rect: $p1 $p2 $p3 $p4");
          break;

        case "drawpolygon":
          final List<String> aPoints = dir["points"].split(";");
          double x, y, midX, midY;
          Offset? thisPoint, lastPoint;
          final objPoints = <Offset?>[];
          final selPoints = <Offset?>[];
          final selSource = <String>[];

          var first = true;
          late Offset firstPoint;
          var iPt = 1;
          for (var pt in aPoints) {
            x = double.parse(pt.split(",")[0]) * 72;
            y = double.parse(pt.split(",")[1]) * 72;
            thisPoint = Offset(x, y);

            // Add mid-point if not first point
            if (first) {
              firstPoint = Offset(x, y);
              first = false;
            } else {
              midX = (lastPoint!.dx + x) / 2;
              midY = (lastPoint.dy + y) / 2;
              selPoints.add(Offset(midX, midY));
              selSource.add("point-m${iPt - 1}");
            }

            objPoints.add(thisPoint);
            selPoints.add(thisPoint);
            selSource.add("point-p$iPt");
            lastPoint = thisPoint;
            iPt += 1;
          }

          // Add mid-point between last and first
          midX = (lastPoint!.dx + firstPoint.dx) / 2;
          midY = (lastPoint.dy + firstPoint.dy) / 2;
          selPoints.add(Offset(midX, midY));
          selSource.add("point-m${iPt - 1}");

          objectPoints.add(objPoints);
          containerPoints.add(objPoints);
          selectorPoints.add(selPoints);
          selectorSource.add(selSource);
          break;

        case "drawcircle":
          final p1 = getOffset(dir["center"]);
          final double r = dir["radius"] * 72;
          final p2 = Offset(p1.dx + r, p1.dy);
          objectPoints.add([p1, p2]);
          //selectorPoints.add([p1, p2]);
          selectorPoints.add([p2]);
          //selectorSource.add(["center", "radius"]);
          selectorSource.add(["radius"]);
          final c1 = Offset(p1.dx - r, p1.dy - r);
          final c2 = Offset(p1.dx + r, p1.dy - r);
          final c3 = Offset(p1.dx + r, p1.dy + r);
          final c4 = Offset(p1.dx - r, p1.dy + r);
          containerPoints.add([c1, c2, c3, c4]);
          break;

        case "drawphotolocn":
          final p1 = getOffset(dir["location"]);
          final double r = dir["radius"];
          final p2 = Offset(p1.dx + r, p1.dy);

          // Direction indicator
          final double direction = dir["direction"];
          final length = sqrt(3.5 * r * r); // 2.0
          var direction1 = direction - 45.0;
          if (direction1 < 0) direction1 = direction1 + 360;
          var direction2 = direction + 45;
          if (direction2 > 359) direction2 = direction2 - 360;
          final r2 = r + 1.0;
          final p3 = Offset(r2 * sin(direction1 / 57.2957795), r2 * cos(direction1 / 57.2957795));
          final p4 = Offset(length * sin(direction / 57.2957795), length * cos(direction / 57.2957795));
          final p5 = Offset(r2 * sin(direction2 / 57.2957795), r2 * cos(direction2 / 57.2957795));
          objectPoints.add([p1, p2, p3, p4, p5]);

          selectorPoints.add([p1]);
          selectorSource.add(["location", "direction"]);

          // set container to square around the circle
          final c1 = Offset(p1.dx - r, p1.dy - r);
          final c2 = Offset(p1.dx + r, p1.dy - r);
          final c3 = Offset(p1.dx + r, p1.dy + r);
          final c4 = Offset(p1.dx - r, p1.dy + r);
          containerPoints.add([c1, c2, c3, c4]);
          break;

        case "drawsymbol":
          switch (dir["shape"].toLowerCase()) {
            case "circle":
              break;
            case "triangle":
              break;
            case "square":
              break;
            case "hexagon":
              // https://rechneronline.de/pi/hexagon.php
              break;
            default:
              print("*** Invalid drawSymbol shape = ${dir["shape"]}");
              return;
          }

          final p1 = getOffset(dir["location"]);
          final double r = dir["size"] / 2.0;
          final p2 = Offset(p1.dx + r, p1.dy);

          selectorPoints.add([p1]);
          selectorSource.add(["location", "direction"]);

          // set container to square around the symbol
          final c1 = Offset(p1.dx - r, p1.dy - r);
          final c2 = Offset(p1.dx + r, p1.dy - r);
          final c3 = Offset(p1.dx + r, p1.dy + r);
          final c4 = Offset(p1.dx - r, p1.dy + r);
          containerPoints.add([c1, c2, c3, c4]);
          break;
      }
    }
  }

  void findSelected(Offset p) {
    // This method finds the first object container that contains point p
    //  - A point is within a polygon if it crosses an odd number of line segments.
    //  - A horizontal line is used.
    //  - Each line segment (p1 to p2) in each container is tested to see if a
    //    horizontal line from the clicked point crosses the line.
    //
    //       p1(x1,y1)  x
    //                 /
    //                /
    // --------------/-----------------------x  p3(x3,y3)  (The clicked point)
    //              / \ p4(x4,y4)
    //   p2(x2,y2) x
    //

    double x1, y1, x2, y2, x3, y3, x4, y4;
    bool above, below;
    Offset? nextPoint;
    int nIntersects;
    int nSegment;
    x3 = p.dx;
    y3 = p.dy;

    intersectPoints = [];

    var nObj = 0;
    for (var container in containerPoints) {
      nIntersects = 0;
      nSegment = 0;

      for (var iPt = 0; iPt < container.length; iPt++) {
        x1 = container[iPt]!.dx;
        y1 = container[iPt]!.dy;
        if (iPt == container.length - 1) {
          nextPoint = container[0];
        } else {
          nextPoint = container[iPt + 1];
        }
        x2 = nextPoint!.dx;
        y2 = nextPoint.dy;
        above = y1 < y3 && y2 < y3;
        below = y1 > y3 && y2 > y3;

        if (!above && !below) {
          y4 = y3;
          if (y1 == y2) {
            x4 = x3;
          } else {
            //x4 = x2 + (y3-y2) * (x2-x1) / (y1-y2);
            x4 = x2 + (y2 - y3) * (x1 - x2) / (y2 - y1);
          }
          //print("--- Segment $iPt-$nSegment ($x1,$y1 - $x2,$y2) intersects $x3,$y3 at  $x4,$y4  = $x2 + ($y3-$y2) * ($x1-$x1) / ($y1-$y2)  ");

          if (x4 < x3) {
            nIntersects += 1;
            intersectPoints.add(Offset(x4, y4));
            //print("--- Segment $nObj-$nSegment intersects at $x4,$y4   x4 = $x2 + ($y3-$y2) * ($x1-$x1) / ($y1-$y2)  ");
          } else {
            //print("--- Segment $nObj-$nSegment does not intersect");
          }
        }
        nSegment += 1;
      }

      if (nIntersects % 2 == 1) {
        selectedObject = nObj;
        return;
      }
      nObj += 1;
    }
    selectedObject = -1;
  }

  bool inSelected(Offset p) {
    final selectedSave = selectedObject;
    findSelected(p);
    final newSelected = selectedObject;
    selectedObject = selectedSave;
    return newSelected == selectedObject;
  }

  void draw() {
    final paint = Paint();

    // if (border) {
    //   paint.color = Colors.grey.withOpacity(.5);
    //   paint.strokeWidth = 2;
    //   canvas.drawLine(Offset(0,0),           Offset(width,0), paint);
    //   canvas.drawLine(Offset(width, 0),      Offset(width,height), paint);
    //   canvas.drawLine(Offset(width, height), Offset(0, height), paint);
    //   canvas.drawLine(Offset(0, height),     Offset(0, 0), paint);
    // }

    var nDir = 0;
    for (var dir in directives as Iterable<Map<dynamic, dynamic>?>) {
      // Set common values
      Color? lineColor, fillColor;
      double? lineWidth;
      // The MTE import resulted in numeric linecolor values of 1.0.
      if (dir!.containsKey("linecolor")) {
        if ("${dir["linecolor"].runtimeType}" == "int") dir["linecolor"] = "Black";
      }
      if (dir.containsKey("linecolor")) lineColor = EBUtil.cvtColor(dir["linecolor"], 1.0);
      if (dir.containsKey("fillcolor")) fillColor = EBUtil.cvtColor(dir["fillcolor"], dir["opacity"].toDouble());
      if (dir.containsKey("linewidth")) lineWidth = dir["linewidth"].toDouble();
      final List<dynamic> p = objectPoints[nDir];

      switch (dir["action"]) {
        case "drawline":
          paint.style = PaintingStyle.stroke;
          paint.color = lineColor!;
          paint.strokeWidth = lineWidth!;
          canvas.drawLine(p[0], p[1], paint);
          break;

        case "drawarrow":
          final path = Path();
          path.moveTo(p[0].dx, p[0].dy);
          path.lineTo(p[1].dx, p[1].dy);
          path.lineTo(p[2].dx, p[2].dy);
          path.lineTo(p[4].dx, p[4].dy);
          path.lineTo(p[3].dx, p[3].dy);
          path.lineTo(p[1].dx, p[1].dy);
          path.close();

          paint.style = PaintingStyle.fill;
          paint.strokeWidth = 1.0;
          paint.color = fillColor!;
          canvas.drawPath(path, paint);

          // Draw the full width line
          final path2 = Path();
          path2.moveTo(p[0].dx, p[0].dy);
          path2.lineTo(p[5].dx, p[5].dy); // was 4
          path2.close();
          paint.style = PaintingStyle.stroke;
          paint.strokeWidth = lineWidth!; //4.0; //2.0; // Should be set from directive
          paint.color = fillColor;
          canvas.drawPath(path2, paint);

          // Border
          paint.style = PaintingStyle.stroke;
          paint.color = lineColor!;
          canvas.drawPath(path, paint);
          break;

        case "drawrect":
          paint.style = PaintingStyle.fill;
          paint.color = fillColor!;
          final rect = Rect.fromPoints(p[0], p[1]);
          canvas.drawRect(rect, paint);

          // Border lines
          paint.style = PaintingStyle.stroke;
          paint.color = lineColor!;
          paint.strokeWidth = lineWidth!;
          canvas.drawRect(rect, paint);

          // Draw text
          // Color fontColor = EBUtil.cvtColor("Black", 1); //EBUtil.cvtColor(dir["fontcolor"], 1);
          // double fontSize = 12.0; //dir["fontsize"];
          // final textStyle = ui.TextStyle(
          //   color: fontColor,
          //   fontSize: fontSize,
          // );

          // final paragraphStyle = ui.ParagraphStyle(
          //   textAlign: TextAlign.left,
          // );
          // final paragraphBuilder = ui.ParagraphBuilder(paragraphStyle)
          //   ..pushStyle(textStyle)
          //   //..addText(EBDatabase.evaluate("T")); //dir["text"]
          //   ..addText(dir["text"]);
          // const constraints = ui.ParagraphConstraints(width: 100);
          // final paragraph = paragraphBuilder.build();
          // paragraph.layout(constraints);
          // // canvas.drawParagraph(paragraph, Offset(p[0].dx - paragraph.width / 2, p[0].dy - paragraph.height / 2.0));
          // canvas.drawParagraph(paragraph, Offset(p[0].dx, p[0].dy));
          break;

        case "drawpolygon":
          final path = Path();
          var first = true;
          for (var pt in p as Iterable<ui.Offset?>) {
            if (first) {
              path.moveTo(pt!.dx, pt.dy);
              first = false;
            } else {
              path.lineTo(pt!.dx, pt.dy);
            }
          }
          path.close();

          // Fill
          paint.style = PaintingStyle.fill;
          paint.color = fillColor!;
          canvas.drawPath(path, paint);

          // Border
          paint.style = PaintingStyle.stroke;
          paint.color = lineColor!;
          paint.strokeWidth = lineWidth!;
          canvas.drawPath(path, paint);
          break;

        case "drawcircle":
          final double r = p[1].dx - p[0].dx;
          paint.style = PaintingStyle.fill;
          paint.color = fillColor!;
          canvas.drawCircle(p[0], r, paint);

          // Perimeter circle
          paint.style = PaintingStyle.stroke;
          paint.color = lineColor!;
          canvas.drawCircle(p[0], r, paint);
          break;

        case "drawphotolocn":
          if (dir["directionindicators"]) {
            // Draw direction indicator
            final path = Path();
            path.moveTo(p[0].dx + p[2].dx, p[0].dy - p[2].dy);
            path.lineTo(p[0].dx + p[3].dx, p[0].dy - p[3].dy);
            path.lineTo(p[0].dx + p[4].dx, p[0].dy - p[4].dy);
            path.lineTo(p[0].dx + p[2].dx, p[0].dy - p[2].dy);
            path.close();

            paint.style = PaintingStyle.fill;
            paint.color = lineColor!; //fillColor;
            canvas.drawPath(path, paint);
          }

          // Circle
          final double r = p[1].dx - p[0].dx;
          paint.style = PaintingStyle.fill;
          paint.color = fillColor!;
          canvas.drawCircle(p[0], r, paint);

          // Perimeter circle
          paint.style = PaintingStyle.stroke;
          paint.color = lineColor!;
          paint.strokeWidth = lineWidth!;
          canvas.drawCircle(p[0], r, paint);

          // Draw text
          final fontColor = EBUtil.cvtColor(dir["fontcolor"], 1);
          final double? fontSize = dir["fontsize"];
          final textStyle = ui.TextStyle(
            color: fontColor,
            fontSize: fontSize,
          );

          final paragraphStyle = ui.ParagraphStyle(
            //textDirection: TextDirection.LTR,
            textAlign: TextAlign.center,
          );
          final paragraphBuilder = ui.ParagraphBuilder(paragraphStyle)
            ..pushStyle(textStyle)
            ..addText(EBDatabase.evaluate(dir["text"])!);
          const constraints = ui.ParagraphConstraints(width: 100);
          final paragraph = paragraphBuilder.build();
          paragraph.layout(constraints);
          canvas.drawParagraph(paragraph, Offset(p[0].dx - paragraph.width / 2, p[0].dy - paragraph.height / 2.0));
          break;

        case "drawsymbol":
          // Draw circle, triangle, rect and hexagon
          break;
      }

      // Draw container
//       paint.strokeWidth = 4;
//       List<Offset> c = containerPoints[nDir];
//       for (int n = 0; n < c.length; n++) {
//         if (n == 0)  paint.color = Colors.red;
//         if (n == 1)  paint.color = Colors.green;
//         if (n == 2)  paint.color = Colors.blue;
//         if (n > 2)   paint.color = Colors.white;
//         if (n < c.length-1) {
//           canvas.drawLine(c[n], c[n+1], paint);

//         } else {
//           canvas.drawLine(c[n], c[0], paint);
//         }
//       }

      nDir += 1;
    }

    // Show intersection points (testing only)
    //     paint.style = PaintingStyle.fill;
    //     paint.color = Colors.green;
    //     for (Offset p in intersectPoints) {
    //       canvas.drawCircle(p, 10, paint);
    //     }
  }

  Offset flip(Offset p) {
    return Offset(p.dx, 11 * 72 - p.dy);
  }

  void drawPDF() {
    var nDir = 0;
    for (var dir in directives as Iterable<Map<dynamic, dynamic>?>) {
      // Set common values
      PdfColor? lineColor, fillColor;
      var lineWidth = 1.0;
      // The MTE import resulted in numeric linecolor values of 1.0.
      if (dir!.containsKey("linecolor")) {
        if ("${dir["linecolor"].runtimeType}" == "int") dir["linecolor"] = "Black";
      }
      if (dir.containsKey("linecolor")) lineColor = EBUtil.cvtPDFColor(EBDatabase.evaluate(dir["linecolor"]), 1.0);
      if (!dir.containsKey("opacity")) dir["opacity"] = 1.0;
      if (dir.containsKey("fillcolor")) fillColor = EBUtil.cvtPDFColor(EBDatabase.evaluate(dir["fillcolor"]), dir["opacity"]);
      if (dir.containsKey("linewidth")) {
        if ("${dir["linewidth"].runtimeType}" == "int") {
          dir["linewidth"] = dir["linewidth"].toDouble();
        }
        lineWidth = dir["linewidth"];
      }

      final List<dynamic> p = objectPoints[nDir];

      switch (dir["action"]) {
        case "drawline":
          final p1 = flip(p[0]);
          final p2 = flip(p[1]);
          pdfCanvas
            ..moveTo(p1.dx, p1.dy)
            ..lineTo(p2.dx, p2.dy)
            ..setStrokeColor(lineColor)
            ..setLineWidth(lineWidth)
            ..strokePath();
          break;

        case "drawarrow":
          final p1 = flip(p[0]);
          final p2 = flip(p[1]);
          final p3 = flip(p[2]);
          final p4 = flip(p[3]);
          final p5 = flip(p[4]);

          pdfCanvas
            ..moveTo(p2.dx, p2.dy)
            ..lineTo(p3.dx, p3.dy)
            ..lineTo(p5.dx, p5.dy)
            ..lineTo(p4.dx, p4.dy)
            ..lineTo(p2.dx, p2.dy)
            ..setStrokeColor(lineColor)
            ..setLineWidth(1.0)
            ..setFillColor(fillColor)
            ..fillAndStrokePath()
            ..moveTo(p1.dx, p1.dy)
            ..lineTo(p5.dx, p5.dy)
            ..setLineWidth(lineWidth)
            ..strokePath();

          // Draw the full width line
          break;

        case "drawrect":
          final p1 = flip(p[0]);
          final p2 = flip(p[1]);

          pdfCanvas
            ..saveContext()
            ..setGraphicState(PdfGraphicState(opacity: 1.0))
            ..drawRect(p1.dx, p1.dy, p2.dx - p1.dx, p2.dy - p1.dy)
            ..setStrokeColor(lineColor)
            ..setLineWidth(lineWidth)
            ..strokePath()
            ..setGraphicState(PdfGraphicState(opacity: dir["opacity"]))
            ..drawRect(p1.dx, p1.dy, p2.dx - p1.dx, p2.dy - p1.dy)
            ..setFillColor(fillColor)
            ..fillPath()
            ..restoreContext();
          break;
// //dir["opacity"]
        case "drawpolygon":
          // Fill
          var first = true;
          Offset pt2;
          for (var pt in p as Iterable<ui.Offset?>) {
            pt2 = flip(pt!);
            if (first) {
              pdfCanvas.moveTo(pt2.dx, pt2.dy);
              first = false;
            } else {
              pdfCanvas.lineTo(pt2.dx, pt2.dy);
            }
          }
          pt2 = flip(p[0]);
          pdfCanvas
            ..lineTo(pt2.dx, pt2.dy)
            ..setGraphicState(PdfGraphicState(opacity: dir["opacity"]))
            ..setFillColor(fillColor)
            ..fillPath()
            ..restoreContext();

          // Lines
          first = true;
          pdfCanvas.setStrokeColor(EBUtil.cvtPDFColor("Black", 1.0)); //lineColor
          pdfCanvas.setLineWidth(4.0); //
          for (var pt in p as Iterable<ui.Offset?>) {
            pt2 = flip(pt!);
            if (first) {
              pdfCanvas.moveTo(pt2.dx, pt2.dy);
              first = false;
            } else {
              pdfCanvas.lineTo(pt2.dx, pt2.dy);
            }
          }
          pt2 = flip(p[0]);
          pdfCanvas
            ..lineTo(pt2.dx, pt2.dy)
            ..setGraphicState(PdfGraphicState(opacity: 1.0))
            ..setLineWidth(lineWidth)
            ..setStrokeColor(lineColor)
            ..strokePath()
            ..restoreContext();

          break;

        case "drawcircle":
          final double radius = p[1].dx - p[0].dx;
          final center = flip(p[0]);
          pdfCanvas
            ..saveContext()
            ..setGraphicState(PdfGraphicState(opacity: 1.0))
            ..drawEllipse(center.dx, center.dy, radius, radius)
            ..setStrokeColor(lineColor)
            ..setLineWidth(lineWidth)
            ..strokePath()
            ..setGraphicState(PdfGraphicState(opacity: dir["opacity"]))
            ..drawEllipse(center.dx, center.dy, radius, radius)
            ..setStrokeColor(lineColor)
            ..setFillColor(fillColor)
            ..setLineWidth(lineWidth)
            ..fillAndStrokePath()
            ..restoreContext();
          break;

        case "drawphotolocn":
          lineColor = EBUtil.cvtPDFColor(dir["linecolor"], 1.0);
          final fontColor = EBUtil.cvtPDFColor(EBDatabase.evaluate(dir["fontcolor"]), 1.0);
          p[0] = flip(p[0]);
          p[1] = flip(p[1]);
          final double r = dir["radius"] * 1.1; // Adjustment is done to report only, to get indicators formatted correctly.
          // p[2, 3 and 4] are offsets from p[0], so they are not flipped

          // Direction indicator
          if (dir["directionindicators"]) {
            pdfCanvas
              ..moveTo(p[0].dx + p[2].dx, p[0].dy + p[2].dy)
              ..lineTo(p[0].dx + p[3].dx, p[0].dy + p[3].dy)
              ..lineTo(p[0].dx + p[4].dx, p[0].dy + p[4].dy)
              ..lineTo(p[0].dx + p[2].dx, p[0].dy + p[2].dy)
              ..setStrokeColor(lineColor)
              ..setFillColor(lineColor)
              ..setLineWidth(lineWidth)
              ..fillAndStrokePath();
          }

          // Circle
          debugResult("colors", "$lineColor,$fillColor,$fontColor");
          pdfCanvas
            ..drawEllipse(p[0].dx, p[0].dy, r, r)
            ..setStrokeColor(lineColor)
            ..setFillColor(fillColor)
            ..setLineWidth(lineWidth)
            ..fillAndStrokePath(close: true);

          // Draw text
          final double? fontSize = dir["fontsize"];

          final text = pw.Text(EBDatabase.evaluate(dir["text"])!,
              style: pw.TextStyle(
                color: fontColor,
                fontSize: fontSize,
              ));
          final size = pw.Widget.measure(
            text,
            page: pdfPage,
            canvas: pdfCanvas,
            constraints: pw.BoxConstraints(maxWidth: 100),
          );
          pw.Widget.draw(
            text,
            offset: PdfPoint(p[0].dx - size.x / 2, p[0].dy - size.y / 2),
            page: pdfPage,
            canvas: pdfCanvas,
            constraints: pw.BoxConstraints(maxWidth: 100),
          );
          break;
      }
      nDir += 1;
    }
  }
}
