import 'package:flutter/cupertino.dart';
import '../UI/EBForm.dart';
//import 'codemirror_vm.dart' if (dart.library.js) 'codemirror.dart';

class EBFlutterTest {
  static Widget testWidget(
      double? x, double? y, double? w, double? h, String name) {
    Widget? widget;
    //print("--- EBFlutterTest $name");
    switch (name) {
      // Start Generated Widget Tests
      case "Text 1":
        widget = Text("Widget Test 1");
        break;

      case "Text 2":
        widget = Text("Widget Test 2");
        break;

      case "CupertinoTextField":
        widget = CupertinoTextField(
          controller: EBForm.textBoxControllers[name],
          //enabled: false, ??
          decoration: BoxDecoration(
            color: CupertinoColors.white,
            border: Border.all(color: CupertinoColors.black, width: 1),
            borderRadius: BorderRadius.circular(2),
          ),
          padding: EdgeInsets.fromLTRB(4, 4, 8, 4),
          //prefix: Text(""),
          //suffix: Text(""),
          clearButtonMode: OverlayVisibilityMode.always,
          //style: textStyle,
          placeholder: "", //"Enter Text",
          textCapitalization: TextCapitalization.none,
          autofocus: false,
          maxLines: 3,
          minLines: 1,
          textAlign: TextAlign.left,
          keyboardType: TextInputType.text,
          //inputFormatters: fmt, //[FilteringTextInputFormatter.digitsOnly],

          autocorrect: true,
          cursorColor: CupertinoColors.black,
          cursorRadius: Radius.circular(0),
          cursorWidth: 4,
          enableInteractiveSelection: true, //?
          enableSuggestions: false,
          // keyboardAppearance: Brightness.dark,
          obscureText: false,
          obscuringCharacter: "*",
          readOnly: false,
          scrollController: ScrollController(),
          expands: false,
          onChanged: (value) {
            //EBForm.formData[name] = value;
            //EBExecute.executeOnChangeDirectives();
          },
        );
        break;

      case "Text 1b":
        widget = Text("Widget Test  1121b");
        break;

      case "Base":
        widget = CupertinoTextField();
        {}
        break;

      case "Cupertino_textAlign":
        widget = Padding(
            padding: EdgeInsets.only(left: 72.0, top: 72.0),
            child: SizedBox(
                width: 288.0,
                height: 18.0,
                child: CupertinoTextField(
                  decoration: BoxDecoration(
                    color: CupertinoColors.lightBackgroundGray,
                    border: Border.all(color: CupertinoColors.black, width: 1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                )));
        break;

      case "CupertinoTextField_textAlign":
        widget = // Widget code samples will show settings for a specific property.
            // Three things are required:
            //  - Code to show property values, such as Left, Center or Right.  #left,center,right#
            //  - Run option to select a value.  Double click on the required value.
            //  - Generated code in EBFlutterTest to create with the required property.
            //    - Generate sample code for each option. May provide most flexibility.
            //    - Or, create dynamic code to set a value.

            Padding(
                padding: EdgeInsets.only(left: 72.0, top: 72.0),
                child: SizedBox(
                    width: 288.0,
                    height: 36.0,
                    child: CupertinoTextField(
                      decoration: BoxDecoration(
                        color: CupertinoColors.white,
                        border:
                            Border.all(color: CupertinoColors.black, width: 1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      textAlign: TextAlign.right, //#left,center,right#
                      expands: false,
                    )));
        break;

      case "CupertinoTextField_Border1":
        widget = // Widget code samples will show settings for a specific property.
            // Three things are required:
            //  - Code to show property values, such as Left, Center or Right.  #left,center,right#
            //  - Run option to select a value.  Double click on the required value.
            //  - Generated code in EBFlutterTest to create with the required property.
            //    - Generate sample code for each option. May provide most flexibility.
            //    - Or, create dynamic code to set a value.

            Padding(
                padding: EdgeInsets.only(left: 72.0, top: 72.0),
                child: SizedBox(
                    width: 288.0,
                    height: 36.0,
                    child: CupertinoTextField(
                      decoration: BoxDecoration(
                        color: CupertinoColors.white,
                        border:
                            Border.all(color: CupertinoColors.black, width: 1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textAlign: TextAlign.right, //#left,center,right#
                      expands: false,
                    )));
        break;

      case "CupertinoTextField_Text 1b":
        widget = Text("Widget Test  11212bcdxxxxyyy");
        break;

      case "Not used - New widgets are added before this line":
        break;
    }

    return Padding(
      padding: EdgeInsets.only(left: x! * 72.0, top: y! * 72.0),
      child: SizedBox(width: w! * 72.0, height: h! * 72.0, child: widget),
    );
  }
}
