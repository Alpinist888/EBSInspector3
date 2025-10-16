import 'dart:convert';

import 'package:flutter/material.dart';

import '../Compiler/EBTypes.dart';
import '../Database/EBDatabase.dart';
import '../Other/EBAppController.dart';
import '../Other/EBUtil.dart';
import '../UI/EBForm.dart';
import 'EBDraw.dart';

class MarkupMenu extends StatelessWidget {
  const MarkupMenu({super.key, this.x, this.y, this.width, this.height, this.buttonWidth, this.spacing, this.menuDirectives, this.name});
  final double? x;
  final double? y;
  final double? width;
  final double? height;
  final double? buttonWidth;
  final double? spacing;
  final EBDirectives? menuDirectives;
  final String? name;

  @override
  Widget build(BuildContext context) {
    final top = 0.0;
    var left = 0.0;
    final menuItems = <Widget>[];
    var listCopy = <EBDirective>[];
    for (EBDirective item in menuDirectives!) {
      listCopy.add(Map.from(item));
    }
    listCopy = EBUtil.scaleToMarkup(listCopy, buttonWidth);
    var idx = 0;
    for (var item in listCopy) {
      // The button image takes up most of the button, and is 'scaled down' for the form markup.
      final item2 = EBUtil.scaleFromMenuButton(menuDirectives![idx], .2);
      if (item.containsKey("linecolor")) item["linecolor"] = EBDatabase.evaluate(item["linecolor"]);
      if (item.containsKey("fillcolor")) item["fillcolor"] = EBDatabase.evaluate(item["fillcolor"]);
      if (item2.containsKey("linecolor")) item2["linecolor"] = EBDatabase.evaluate(item2["linecolor"]);
      if (item2.containsKey("fillcolor")) item2["fillcolor"] = EBDatabase.evaluate(item2["fillcolor"]);
      menuItems.add(Padding(
          // Padding is for this menu item only. Padding is also set for the full menu (below).
          padding: EdgeInsets.only(left: left, top: top),
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4.0), // Sets square corners
              ),
              backgroundColor: Colors.white,
            ),
            onPressed: () {
              //List<Map> currentData = EBUtil.decodeJson(EBForm.formData[name]);
              var currentData = <EBDirective>[];
              if (EBForm.formData.containsKey(name)) {
                if (EBForm.formData[name]!.isNotEmpty) {
                  currentData = EBUtil.decodeJson(EBForm.formData[name]!);
                }
              }

              currentData.add(item2);
              EBForm.formData[name!] = json.encode(currentData);
              appController.reloadApp();
            },
            child: CustomPaint(size: Size(buttonWidth! * 72, height!), painter: MenuPainter(item)),
          )));

      left += (width! + spacing!) * .9;
      idx += 1;
    }

    return Padding(padding: EdgeInsets.only(left: x!, top: y!), child: Stack(children: menuItems));
  }
}

class MenuPainter extends CustomPainter {
  MenuPainter(this.directives);
  final EBDirective directives;
  Canvas? canvas;

  @override
  void paint(Canvas canvas, Size size) {
    final d = EBDraw();
    d.width = 40 * .5; //40
    d.height = 15 * .5; //15
    d.directives = [directives];
    d.setPoints();
    d.canvas = canvas;
    d.draw();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
