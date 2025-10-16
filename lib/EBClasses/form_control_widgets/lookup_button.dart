import 'package:flutter/material.dart';

import '../Compiler/EBTypes.dart';
import '../Database/EBDatabase.dart';
import '../UI/EBExecute.dart';
import '../UI/EBForm.dart';

class LookupButton extends StatelessWidget {
  const LookupButton({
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
    return Padding(
        padding: EdgeInsets.only(left: x! * 72, top: y! * 72),
        child: PopupMenuButton(
            child: Icon(Icons.arrow_upward),
            onSelected: (dynamic value) {
              final String? name = directive!["name"];
              EBForm.formData[name!] = value;
              EBExecute.executeOnChangeDirectives();
              EBForm.textBoxControllers[name]!.text = value;
            },
            itemBuilder: (context) {
              final items = <PopupMenuEntry<String>>[];
              final List<String> parts = directive!["lookup"].split(".");

              if (parts.length == 2) {
                final String refValue = parts[0].toLowerCase();
                final String fieldName = parts[1];
                String? val;
                final String? inputFieldName = directive!["name"];
                final inputFieldValue = EBForm.formData[inputFieldName]!.toLowerCase().trim();
                final vals = <String?>[];
                if (EBDatabase.collectionsByReference.containsKey(refValue)) {
                  bool matches;
                  for (var nRow = 0; nRow < EBDatabase.collectionsByReference[refValue]!.rows.length; nRow++) {
                    matches = false;
                    final row = EBDatabase.collectionsByReference[refValue]!.rows[nRow];
                    if (row.containsKey(fieldName)) {
                      if (row[fieldName]!.isNotEmpty) {
                        if (row[fieldName]!.toLowerCase().startsWith(inputFieldValue)) {
                          matches = true;
                        }
                      }
                    } else {
                      matches = true;
                    }
                    if (matches) {
                      vals.add(EBDatabase.collectionsByReference[refValue]!.rows[nRow][fieldName]);
                    }
                  }

                  vals.sort();
                  for (val in vals) {
                    items.add(PopupMenuItem<String>(value: val, height: 30, child: Text(val!)));
                  }
                }
              } else {
                debugPrint("*** Invalid lookup attribute, must be collection.fieldName = ${directive!["lookup"]}");
              }
              return items;
            }));
  }
}
