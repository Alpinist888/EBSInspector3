import 'package:flutter/material.dart';

import '../../extensions.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBDatabase.dart';
import '../UI/EBExecute.dart';
import '../UI/EBForm.dart';

class MemoOptionsButton extends StatelessWidget {
  const MemoOptionsButton({
    super.key,
    this.x,
    this.y,
    this.directive,
  });
  final double? x;
  final double? y;
  final EBDirective? directive;

  @override
  Widget build(BuildContext context) {
    final items = <PopupMenuEntry<String>>[];
    String options = directive!["options"];
    if (options.contains(",")) {
      options = EBDatabase.evaluate(options)!;
      for (var option in options.split(',')) {
        option = option.replaceAll("%dqt", '"').replaceAll("%qt", "'");
        items.add(PopupMenuItem<String>(value: option.trim(), height: 30, child: Text(option.trim())));
      }
    } else {
      final lines = EBDatabase.evaluate(options)!.split("\n");
      var firstFound = false;
      var sectionName = "";
      var sectionContent = "";
      for (var line in lines) {
        if (line.trim().startsWith("//")) continue;
        if (line.trim().startsWith("#")) {
          // Add previous section to select items
          if (sectionContent.isNotEmpty) {
            items.add(PopupMenuItem<String>(value: sectionContent, height: 30, child: Text(sectionName)));
            sectionContent = "";
          }
          sectionName = line.trim().substring(1);
          firstFound = true;
        } else {
          if (firstFound) sectionContent += "$line\n";
        }
      }
      if (sectionContent.isNotEmpty) {
        items.add(PopupMenuItem<String>(value: sectionContent, height: 30, child: Text(sectionName)));
      }
    }
    return Padding(
        padding: EdgeInsets.only(left: x! * 72, top: y! * 72),
        child: PopupMenuButton(
            child: Icon(Icons.arrow_upward),
            onSelected: (dynamic value) {
              final varName = "${directive!["name"]}_$value";
              if (EBDatabase.defineMemos.containsKey(varName)) {
                value = EBDatabase.defineMemos[varName];
                value = EBDatabase.replaceMergeFields(value);
                value = value.replaceAll("*cr*", "\n");
                value = value.replaceAll("\n", "\n");
                value = value.toString().replaceSpecialChars();
              } else {
                value = EBDatabase.replaceMergeFields(value);
                //value = EBDatabase.evaluate(value);
              }
              EBForm.formData[directive!["name"]] = value;
              EBExecute.executeOnChangeDirectives();
              EBForm.textBoxControllers[directive!["name"]]!.text = value;
            },
            itemBuilder: (context) => items));
  }
}
