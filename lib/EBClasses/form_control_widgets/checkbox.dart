import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../widgets/alert.dart';
import '../Database/EBDatabase.dart';
import '../Other/EBAppController.dart';
import '../Other/EBUtil.dart';
import '../UI/EBExecute.dart';
import '../UI/EBForm.dart';

class CheckBox extends StatefulWidget {
  const CheckBox(
      {super.key,
      this.x,
      this.y,
      this.value,
      this.name,
      this.disabled,
      this.updateDatabase,
      this.updateCollectionName,
      this.updateKeyValue,
      this.clear});
  final double? x;
  final double? y;
  final bool? value;
  final String? name;
  final bool? disabled;
  final bool? updateDatabase;
  final String? updateCollectionName;
  final String? updateKeyValue;
  final String? clear;

  @override
  _CheckBoxState createState() => _CheckBoxState();
}

class _CheckBoxState extends State<CheckBox> {
  bool? checked;

  void setValues() {}

  @override
  void initState() {
    checked = widget.value;
    setValues();
    super.initState(); // Must be after to not override
  }

  @override
  void didUpdateWidget(oldWidget) {
    super.didUpdateWidget(oldWidget);
    checked = widget.value;
  }

  @override
  Widget build(BuildContext context) {
    ValueChanged<bool?>? onChangedMethod;
    if (!widget.disabled!) {
      onChangedMethod = (bool? value) async {
        checked = !checked!;
        if (widget.updateDatabase!) {
          if (EBDatabase.online && !(await EBUtil.isConnected())) {
            await alert(
                context: context,
                title: "Checkbox can not be changed",
                message: "No Internet connection.");
            return;
          } else if (widget.name!.endsWith("@Expanded")) {
            //   if (EBForm.collectionName != null) {
            //     String collectionName = EBDatabase.collections[EBForm.collectionName].collectionName;
            //     String keyName = EBDatabase.collections[collectionName].keyName;
            //     String key = widget.name.replaceAll("_@Expanded", "");
            //     EBDatabase.collections[collectionName].update({keyName: key, "@Expanded": checked ? "Yes" : "No"});
            //   }
          } else {
            final c = EBDatabase.collections[widget.updateCollectionName]!;
            await c.update({
              c.keyName!: widget.updateKeyValue!,
              widget.name!: checked! ? "Yes" : "No"
            });
            final isPhotos = (widget.updateCollectionName == "Photos");
            if (isPhotos && widget.name == "Used") await c.renumber();
          }
          appController.reloadApp();
        } else {
          EBForm.formData[widget.name!] = checked! ? "Yes" : "No";
          if (checked! & widget.clear!.isNotEmpty) {
            final clear = widget.clear!;
            for (String? fld in clear.split(",")) {
              if (fld!.contains("#")) fld = EBDatabase.evaluate(clear);
              debugPrint("====2= '$fld'");
              EBForm.formData[fld!] = "No";
            }
            appController.reloadApp();
          }
          EBExecute.executeOnChangeDirectives();
          setState(() {});
        }
      };
    }

    // Adjust position to line up with drawLabel
    var adjustedX = widget.x;
    var adjustedY = widget.y;
    if (widget.x! >= .1) adjustedX = adjustedX! - .1;
    if (widget.y! >= .2) adjustedY = adjustedY! - .2;

    return Padding(
      padding: EdgeInsets.only(left: adjustedX! * 72, top: adjustedY! * 72),
      child: Checkbox(
        //value: widget.value,
        value: checked,
        onChanged: onChangedMethod,
        activeColor: CupertinoColors.activeGreen,
      ),
    );
  }
}
