import 'package:flutter/cupertino.dart';

import '../../extensions.dart';
import '../Compiler/EBCompile.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Database/EBDatabase.dart';
import '../Database/EBDatabaseScripts.dart';
import '../Offline/EBOffline.dart';
import '../Other/EBAppController.dart';
import '../Other/EBRunCode.dart';
import '../UI/EBExecute.dart';
import '../UI/EBForm.dart';

class Button extends StatelessWidget {
  const Button({
    super.key,
    this.x,
    this.y,
    this.directive,
  });
  static bool buttonDisabled = false;
  final double? x;
  final double? y;
  final Map<String, dynamic>? directive;

  @override
  Widget build(BuildContext context) {
    final Color btnColor = CupertinoColors.activeBlue;
    final buttonPressed = false;

    String? runCode = "";
    if (directive!["runcode"].isNotEmpty) {
      runCode = EBDatabase.evaluate(directive!["runcode"]);
    }

    var runDatabaseScript = false;
    var runOfflineScript = false;
    var runOfflineScript2 = false;
    EBDirectives? databaseScript;
    List<Map<String, dynamic>> offlineScript = [];
    if (directive!.containsKey("databasescript") && directive!["memo"].isEmpty) {
      runDatabaseScript = true;
      databaseScript = directive!["directives"];

    } else if (directive!.containsKey("databasescript") && directive!["memo"].isNotEmpty) {
      var source = EBForm.formData[directive!["memo"]];
      runDatabaseScript = true;
      source ??= "";
      source = source.removeComments();
      EBCompile.compileErrors = [];
      databaseScript = EBCompile.compileSection(source, "TestForm", "Form");

      if (EBCompile.compileErrors.isNotEmpty) {
        EBAppController.debugMessage = "";
        for (var err in EBCompile.compileErrors as Iterable<String>) {
          EBAppController.debugMessage += "$err\n";
        }
        print("*** Errors");
      }
    } else if (directive!.containsKey("offlinescript") && directive!["memo"].isEmpty) {
      runOfflineScript = true;
      offlineScript = directive!["directives"];

    } else if (directive!.containsKey("offlinescript2") && directive!["memo"].isEmpty) {
      runOfflineScript2 = true;
      offlineScript = directive!["directives"];
    }

    Function? onPressed = () async {
      // debugPrint("Button pressed $buttonPressed");
      // if (buttonPressed) {debugPrint("Repeat press not allowed"); return;}
      // buttonPressed = true;

      if (runDatabaseScript) {
        await EBDatabaseScripts.run(databaseScript!);
      
      } else if (runOfflineScript2) {
        final script = EBOffline();
        await script.run(offlineScript);
      } else if (runCode == "Authenticate") {
        if (!buttonDisabled) {
          buttonDisabled = true;
          // Button is enabled if authenticate fails.
          await EBRunCode.run(runCode!);
        }
      } else if (runCode!.isNotEmpty) {
        await EBRunCode.run(runCode);
      } else if (EBAuth.templateName == "authenticate" || EBAuth.templateName == "register") {
        EBAppController.context = context;
        await EBAuth.authenticate(EBForm.get("UserName"), EBForm.get("Password"));
      } else if (directive!.containsKey("directives")) {
        EBExecute.processFormDirectives(directive!["directives"]);
      }
    };
    if (directive!.containsKey("disabled")) {
      if (directive!["disabled"]) onPressed = null;
    }
    return Padding(
      padding: EdgeInsets.only(left: x! * 72, top: y! * 72),
      child: SizedBox(
        width: directive!["width"].toDouble() * 72,
        height: directive!["height"].toDouble() * 72,
        child: CupertinoButton(
            padding: EdgeInsets.all(2.0),
            color: CupertinoColors.activeBlue,
            disabledColor: CupertinoColors.inactiveGray,
            pressedOpacity: 0.6,
            borderRadius: const BorderRadius.all(Radius.circular(4.0)),
            onPressed: onPressed as void Function()?, minimumSize: Size(60, 60),
            child: Text(EBDatabase.evaluate(directive!["text"])!, style: TextStyle(color: CupertinoColors.white))),
      ),
    );
  }
}
