import 'package:flutter/cupertino.dart';

import '../Compiler/EBTypes.dart';
import '../Other/EBAppController.dart';
import '../UI/EBForm.dart';

class SignatureClearButton extends StatelessWidget {
  const SignatureClearButton({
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
      child: SizedBox(
        width: 72,
        height: 26,
        child: CupertinoButton(
          padding: EdgeInsets.all(2.0),
          color: CupertinoColors.activeBlue,
          disabledColor: CupertinoColors.inactiveGray,
          pressedOpacity: 0.6,
          borderRadius: const BorderRadius.all(Radius.circular(4.0)),
          onPressed: () {
            EBForm.formData[directive!["name"]] = "";
            appController.reloadApp();
          }, minimumSize: Size(60, 60),
          child: Text("Clear"),
        ),
      ),
    );
  }
}
