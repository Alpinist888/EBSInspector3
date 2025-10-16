import 'package:flutter/material.dart';

import '../Compiler/EBTypes.dart';
import '../Database/EBDatabase.dart';
import '../Other/EBAppController.dart';
import '../UI/EBExecute.dart';
import '../UI/EBForm.dart';

class OptionsButton extends StatelessWidget {
  const OptionsButton({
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

    if (options.startsWith("#") || options.startsWith("?") || options.toLowerCase().startsWith("setting")) options = EBDatabase.evaluate(options)!;
    if (options.toLowerCase().startsWith("only ")) options = options.substring(5);
    var secondField = "";
    if (options.toLowerCase().startsWith("splitto ")) {
      options = options.substring(8).trim();
      if (options.contains(" ")) {
        secondField = options.substring(0, options.indexOf(" "));
        options = options.substring(options.indexOf(" ")).trim();
      }
      options = EBDatabase.evaluate(options)!;

      for (var line in options.split("\n")) {
        var selectValue = line;
        if (line.contains("/")) {
          selectValue = line.substring(0, line.indexOf("/")).trim();
        }
        items.add(PopupMenuItem<String>(value: line, height: 30, child: Text(selectValue)));
      }
    } else if (options.contains(",")) {
      for (var option in options.split(',')) {
        option = option.replaceAll("%dqt", '"').replaceAll("%qt", "'");
        items.add(PopupMenuItem<String>(value: option.trim(), height: 30, child: Text(option.trim())));
      }
    } else if (options.contains(".")) {
      final List<String> parts = options.split(".");

      if (parts.length == 2) {
        final String refValue = parts[0].toLowerCase();
        final String fieldName = parts[1];

        if (EBDatabase.collectionsByReference.containsKey(refValue)) {
          if (EBDatabase.collectionsByReference[refValue]!.optionLists.containsKey(fieldName)) {
            for (String val in EBDatabase.collectionsByReference[refValue]!.optionLists[fieldName]) {
              val = val.replaceAll("%dqt", '"').replaceAll("%qt", "'");
              items.add(PopupMenuItem<String>(value: val, height: 30, child: Text(val)));
            }
          }
        }
      }
    }
    return Padding(
        padding: EdgeInsets.only(left: x! * 72, top: y! * 72),
        child: PopupMenuButton(
            child: Icon(Icons.arrow_upward),
            onSelected: (dynamic value) {
              String name = directive!["name"];
              if (name.contains("#")) name = EBDatabase.evaluate(directive!["name"])!;
              if (secondField.isNotEmpty) {
                String? value1 = value;
                String? value2 = "";
                if (value.contains("/")) {
                  value1 = value.substring(0, value.indexOf("/")).trim();
                  value2 = value.substring(value.indexOf("/") + 1).trim().replaceAll("/", "\n");
                }
                EBForm.formData[name] = value1;
                EBForm.formData[secondField] = value2;
                EBForm.textBoxControllers[name]!.text = value1!;
                EBForm.textBoxControllers[secondField]!.text = value2!;
              } else {
                EBForm.formData[name] = value;
                EBExecute.executeOnChangeDirectives();
                EBForm.textBoxControllers[name]!.text = value;
              }

              if (directive!["refreshonchange"]) {
                appController.reloadApp();
                //EBForm.formData[name] = value;
              }

              if (directive!["onselect"].isNotEmpty) {
                if (directive!["onselect"] == "MRGNB") {
                  var copyMaterial = false;
                  if (EBForm.formData.containsKey("SameAsProjectNumber")) {
                    copyMaterial = EBForm.formData["SameAsProjectNumber"]!.isNotEmpty;
                  }
                  if (copyMaterial) {
                    for (var row in EBDatabase.collections["Projects"]!.rows) {
                      if (row["ProjectNumber"] == EBForm.formData["SameAsProjectNumber"]) {
                        for (var nRow = 1; nRow < 26; nRow++) {
                          if (row.containsKey("MatlItemDesc$nRow")) EBForm.formData["MatlItemDesc$nRow"] = row["MatlItemDesc$nRow"];
                          if (row.containsKey("MatlApprovedProduct$nRow")) EBForm.formData["MatlApprovedProduct$nRow"] = row["MatlApprovedProduct$nRow"];
                        }
                        break;
                      }
                    }
                  }
                } else if (directive!["onselect"] == "MRGNB2") {
                  // Copy contact list
                  var copyContacts = false;
                  if (EBForm.formData.containsKey("SameAsProjectNumber2")) {
                    copyContacts = EBForm.formData["SameAsProjectNumber2"]!.isNotEmpty;
                  }
                  if (copyContacts) {
                    for (var row in EBDatabase.collections["Projects"]!.rows) {
                      if (row["ProjectNumber"] == EBForm.formData["SameAsProjectNumber2"]) {
                        for (var nRow = 1; nRow < 11; nRow++) {
                          if (row.containsKey("ContactFunction$nRow")) EBForm.formData["ContactFunction$nRow"] = row["ContactFunction$nRow"];
                          if (row.containsKey("ContactFirmName$nRow")) EBForm.formData["ContactFirmName$nRow"] = row["ContactFirmName$nRow"];
                          if (row.containsKey("ContactPhone$nRow")) EBForm.formData["ContactPhone$nRow"] = row["ContactPhone$nRow"];
                          if (row.containsKey("ContactName$nRow")) EBForm.formData["ContactName$nRow"] = row["ContactName$nRow"];
                          if (row.containsKey("ContactCell$nRow")) EBForm.formData["ContactCell$nRow"] = row["ContactCell$nRow"];
                          if (row.containsKey("ContactEMail$nRow")) EBForm.formData["ContactEMail$nRow"] = row["ContactEMail$nRow"];
                          if (row.containsKey("ContactSend$nRow")) EBForm.formData["ContactSend$nRow"] = row["ContactSend$nRow"];
                        }
                        break;
                      }
                    }
                  }
                }
                appController.reloadApp();
              }
            },
            itemBuilder: (context) => items));
  }
}
