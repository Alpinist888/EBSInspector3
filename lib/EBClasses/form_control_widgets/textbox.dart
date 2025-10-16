import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../Compiler/EBTypes.dart';
import '../Database/EBDatabase.dart';
import '../Other/EBAppController.dart';
import '../UI/EBExecute.dart';
import '../UI/EBForm.dart';

class Textbox extends StatelessWidget {
  const Textbox({
    super.key,
    this.x,
    this.y,
    this.text,
    this.directive,
  });
  final double? x;
  final double? y;
  final String? text;
  final EBDirective? directive;

  @override
  Widget build(BuildContext context) {
    String name = directive!["name"];
    if (name.contains("#")) name = EBDatabase.evaluate(directive!["name"])!;
    final double width = directive!["width"].toDouble();
    if (directive!.containsKey("options")) {
      if (EBDatabase.evaluate(directive!["options"])!.toLowerCase().startsWith("only ")) {
        directive!["selectonly"] = true;
      }
    }
    var disabled = EBForm.formState == "Display" || directive!["selectonly"] || directive!["disabled"];
    if (directive!.containsKey("allowedit") && !disabled) disabled = !directive!["allowedit"];
    final isFocus = false;

    EBForm.textBoxControllers[name] = TextEditingController(text: text);
    List<FilteringTextInputFormatter>? fmt;
    var align = TextAlign.left;
    var kybd = TextInputType.text;
    if (directive!["numeric"]) {
      fmt = [FilteringTextInputFormatter.digitsOnly as FilteringTextInputFormatter];
      align = TextAlign.right;
      kybd = TextInputType.number;
    }
    if (!directive!.containsKey("email")) directive!["email"] = false;
    if (directive!["email"]) {
      kybd = TextInputType.emailAddress;
    }

    Color? backgroundColor = CupertinoColors.lightBackgroundGray;
    backgroundColor = disabled ? CupertinoColors.systemGrey6 : CupertinoColors.white;
    if (EBForm.errorMessages.containsKey(name)) backgroundColor = Color.fromARGB(100, 243, 158, 158); //CupertinoColors.systemRed;
    if (isFocus) backgroundColor = Colors.yellow[400];
    return Padding(
      padding: EdgeInsets.only(left: x! * 72, top: y! * 72),
      child: SizedBox(
        width: width * 72,
        child: CupertinoTextField(
            controller: EBForm.textBoxControllers[name],
            //enabled: false, ??
            decoration: BoxDecoration(
              color: backgroundColor,
              border: Border.all(color: CupertinoColors.black, width: 1),
              borderRadius: BorderRadius.circular(2),
            ),
            padding: EdgeInsets.fromLTRB(4, 4, 8, 4),
            prefix: Text(""),
            suffix: Text(""),
            clearButtonMode: OverlayVisibilityMode.always,
            //style: textStyle,
            placeholder: "", //"Enter Text",
            textCapitalization: TextCapitalization.none,
            autofocus: false,
            //maxLines: 1,
            //minLines: 2,
            textAlign: align, //TextAlign.left,
            keyboardType: kybd, //TextInputType.text, //?
            //keyboardType: TextInputType.number,
            //keyboardType: TextInputType.emailAddress,
            inputFormatters: fmt, //[FilteringTextInputFormatter.digitsOnly],

            autocorrect: true,
            cursorColor: CupertinoColors.black,
            cursorRadius: Radius.circular(0),
            cursorWidth: 4,
            enableInteractiveSelection: true, //?
            enableSuggestions: false,
            // keyboardAppearance: Brightness.dark,
            obscureText: directive!["mask"],
            obscuringCharacter: "*",
            readOnly: disabled, //false,
            //scrollController: ScrollController(), //?
            expands: false,
            onChanged: (value) async {
              final name2 = name;
              EBForm.formData[name2] = value;
              // Recalc

              for (String? resultField in EBExecute.calcSums.keys) {
                // Check if the current input field is used in this result field

                if (EBExecute.calcSums[resultField]!.contains(name)) {
                  // Recalculate
                  var sumValue = 0.0;
                  for (var sourceField in EBExecute.calcSums[resultField] as Iterable<String>) {
                    if (EBForm.formData[sourceField]!.isNotEmpty) {
                      sumValue += double.parse(EBForm.formData[sourceField]!);
                    }
                  }
                  EBForm.formData[resultField!] = "$sumValue";
                  EBForm.textBoxControllers[resultField]!.text = "$sumValue";
                }
              }

              for (String? resultField in EBExecute.calcMult.keys) {
                // Check if the current input field is used in this result field

                if (EBExecute.calcMult[resultField]!.contains(name)) {
                  // Recalculate
                  var multValue = 1.0;
                  for (var sourceField in EBExecute.calcMult[resultField] as Iterable<String>) {
                    if (EBForm.formData[sourceField]!.isNotEmpty) {
                      multValue *= double.parse(EBForm.formData[sourceField]!);
                    }
                  }
                  EBForm.formData[resultField!] = "$multValue";
                  EBForm.textBoxControllers[resultField]!.text = "$multValue";
                }
              }

              // if (directive.containsKey("geocode")) {
              //   Map<String, String> row = EBDatabase.collections["Inspections"].selectedRow();
              //   List<Location> locations = await locationFromAddress("${row["PropertyAddress"]}, ${row["City"]} PQ");
              //   EBForm.formData["LatLng"] = "${locations[0].latitude},${locations[0].longitude}";
              //   print(EBForm.formData["LatLng"]);
              // }
              EBExecute.executeOnChangeDirectives();
            },
            onTap: () {
              if (EBAppController.developerMode) {
                final DocumentReference fsRequest = FirebaseFirestore.instance.collection("requests").doc("EditorSelectControl");
                fsRequest.update({"control": name});
              }
            }),
      ),
    );
  }
}
