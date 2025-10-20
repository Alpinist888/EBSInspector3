import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../extensions.dart';
import '../../spellchecker/spell_checker.dart';
import '../Other/EBAppController.dart';
import '../UI/EBExecute.dart';
import '../UI/EBForm.dart';
import 'html_editor.dart';
import 'list_english_words.dart';

List<String> listErrorTexts = [];
// class CustomTextEdittingController extends TextEditingController {
//   //final List<String> listErrorTexts;
//   CustomTextEdittingController({String text, listErrorTexts = const []})
//       : super(text: text);

//   @override
//   TextSpan buildTextSpan(
//       {BuildContext context,
//       TextStyle style,
//       bool withComposing}) {
//     final List<TextSpan> children = [];
//     if (listErrorTexts.isEmpty) {
//       return TextSpan(text: text, style: style);
//     }
//     try {
//       debugPrint("=== Errors = $listErrorTexts");
//       text.splitMapJoin(

//           RegExp(r'\b(' + listErrorTexts.join('|').toString() + r')+\b'),
//           onMatch: (m) {
//         children.add(TextSpan(
//           text: m[0],
//           style: style.copyWith(
//               decoration: TextDecoration.underline,
//               decorationStyle: TextDecorationStyle.wavy,
//               decorationColor: Colors.red),
//         ));
//         return "";
//       }, onNonMatch: (n) {
//         children.add(TextSpan(text: n, style: style));
//         return n;
//       });
//     } on Exception catch (e) {
//       return TextSpan(text: text, style: style);
//     }
//     return TextSpan(children: children, style: style);
//   }
// }

class MemoControl extends StatelessWidget {
  const MemoControl(
      {super.key,
      this.x,
      this.y,
      this.width,
      this.height,
      this.text,
      this.fontSize,
      required this.name,
      this.disabled,
      this.isFocus,
      this.noCaps,
      this.html,
      this.spellcheck});
  final double? x;
  final double? y;
  final double? width;
  final double? height;
  final String? text;
  final double? fontSize;
  final String name;
  final bool? disabled;
  final bool? isFocus;
  final bool? noCaps;
  final bool? html;
  final String? spellcheck;

  @override
  Widget build(BuildContext context) {
    final text = this.text!.replaceSpecialChars();
    EBForm.textBoxControllers[name] = TextEditingController(text: text);

    Color? backgroundColor = CupertinoColors.lightBackgroundGray;
    backgroundColor = disabled! ? CupertinoColors.systemGrey6 : CupertinoColors.white;
    if (EBForm.errorMessages.containsKey(name)) backgroundColor = Color.fromARGB(100, 243, 158, 158); //CupertinoColors.systemRed;
    if (isFocus!) backgroundColor = Colors.yellow[400];
    // Capitalization works for IOS only.
    final textCap = noCaps! ? TextCapitalization.none : TextCapitalization.sentences;

    Widget child;
    if (html!) {
      child = HtmlEditor(
          enabled: !disabled!,
          initialContent: EBForm.formData[name],
          onChanged: (value) {
            EBForm.formData[name] = value;
            EBExecute.executeOnChangeDirectives();
          });
    } else if (spellcheck!.isNotEmpty) {
      child = SpellcheckedTextEditor(
        initialText: text,
        backgroundColor: backgroundColor!,
        readOnly: disabled!,
        minLines: 4,
        maxLines: null,
        onChange: (text, misspelled) {
          EBForm.formData[name] = text;
          EBExecute.executeOnChangeDirectives();
        },
      );
    } else {
      child = CupertinoTextField(
          //style: TextStyle(fontSize: fontSize, fontFamily: 'Courier'),
          style: TextStyle(fontSize: 14.0, fontFamily: "Arial"),
          //style: TextStyle(fontSize: 16.0, fontFamily: 'Arial'),
          controller: EBForm.textBoxControllers[name],
          decoration: BoxDecoration(
            color: backgroundColor,
            border: Border.all(color: CupertinoColors.black, width: 1),
            borderRadius: BorderRadius.circular(2),
          ),
          //style: textStyle,
          placeholder: "", // hint text
          textCapitalization: textCap, // none, sentences, words, characters
          autofocus: false,
          minLines: 4,
          maxLines: null, //number of lines SHOWING
          //minLines: 4,
          textAlign: TextAlign.start,
          textAlignVertical: TextAlignVertical.top,
          keyboardType: TextInputType.multiline, //?
          autocorrect: true,
          cursorColor: CupertinoColors.black,
          cursorRadius: Radius.circular(10),
          cursorWidth: 2,
          enableInteractiveSelection: true, //?
          enableSuggestions: false,
          // keyboardAppearance: Brightness.dark,
          obscureText: false,
          obscuringCharacter: "*",
          readOnly: disabled!, //false,
          // scrollController: ScrollController(),
          //expands: true,
          onChanged: (value) {
            //_handleOnChange(value);
            EBForm.formData[name] = value;
            EBExecute.executeOnChangeDirectives();
          },
          onTap: () {
            if (EBAppController.developerMode) {
              final DocumentReference fsRequest = FirebaseFirestore.instance.collection("requests").doc("EditorSelectControl");
              fsRequest.update({"control": name});
            }
          });
    }

    return Padding(
      padding: EdgeInsets.only(left: x! * 72, top: y! * 72),
      child: SizedBox(
        width: width! * 72,
        height: height! * 72,
        // child: CupertinoScrollbar(
        //   isAlwaysShown: false,
        child: child,
        // ),
      ),
    );
  }
}

void _handleOnChange(String text) {
  _handleSpellCheck(text, true);
}

void _handleSpellCheck(String text, bool ignoreLastWord) {
  if (!text.contains(' ')) {
    return;
  }
  final arr = text.split(' ');
  if (ignoreLastWord) {
    arr.removeLast();
  }
  for (var word in arr) {
    if (word.isEmpty) {
      continue;
    } else if (_isWordHasNumberOrBracket(word)) {
      continue;
    }
    final wordToCheck = word.replaceAll(RegExp(r"[^\s\w]"), '');
    final wordToCheckInLowercase = wordToCheck.toLowerCase();
    //debugPrint("Lower case = $wordToCheckInLowercase");
    //debugPrint("Dictionary size = ${listEnglishWords.length}");
    if (!listEnglishWords.contains(wordToCheckInLowercase)) {
      ///listEnglishWords.add(wordToCheckInLowercase);
      listErrorTexts.add(wordToCheckInLowercase);
      //debugPrint("$wordToCheck Not matching");
      if (!listEnglishWords.contains(wordToCheckInLowercase)) {
        ///listEnglishWords.add(wordToCheck);
      }
    }
  }
}

bool _isWordHasNumberOrBracket(String s) {
  return s.contains(RegExp(r'[0-9\()]'));
}
