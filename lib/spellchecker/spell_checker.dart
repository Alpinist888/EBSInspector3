import 'package:flutter/material.dart';
import '../EBClasses/Database/EBDatabase.dart';
import 'list_english_words.dart';

class CustomTextEdittingController extends TextEditingController {
  CustomTextEdittingController({super.text, this.listErrorTexts = const []});
  final List<String> listErrorTexts;

  @override
  TextSpan buildTextSpan(
      {BuildContext? context, TextStyle? style, bool? withComposing}) {
    final children = <TextSpan>[];
    if (listErrorTexts.isEmpty) {
      return TextSpan(text: text, style: style);
    }
    try {
      text.splitMapJoin(
          RegExp(r'\b(' + listErrorTexts.join('|').toString() + r')+\b'),
          onMatch: (m) {
        children.add(TextSpan(
          text: m[0],

          ///style: style!.copyWith(
          style: style!.copyWith(
              decoration: TextDecoration.underline,
              decorationStyle: TextDecorationStyle.wavy,
              decorationColor: Colors.red),
        ));
        return "";
      }, onNonMatch: (n) {
        children.add(TextSpan(text: n, style: style));
        return n;
      });
    } on Exception {
      return TextSpan(text: text, style: style);
    }
    return TextSpan(children: children, style: style);
  }
}

class SpellcheckedTextEditor extends StatefulWidget {
  const SpellcheckedTextEditor(
      {super.key,
      required this.initialText,
      required this.backgroundColor,
      required this.onChange});
  final String initialText;
  final Color backgroundColor;
  final void Function(String text, List<String> misspelled) onChange;

  @override
  State<SpellcheckedTextEditor> createState() => _SpellcheckedTextEditorState();
}

class _SpellcheckedTextEditorState extends State<SpellcheckedTextEditor> {
  final List<String> listErrorTexts = [];
  final List<String> listTexts = [];
  CustomTextEdittingController _controller = CustomTextEdittingController();

  final _ms = <String>[];

  @override
  void initState() {
    _controller = CustomTextEdittingController(listErrorTexts: listErrorTexts);
    _controller.text = widget.initialText;
    super.initState();
  }

  @override
  void didUpdateWidget(oldWidget) {
    _controller.text = widget.initialText;
    super.didUpdateWidget(oldWidget);
  }

  void _handleOnChange(String text) {
    _handleSpellCheck(text, true);
    //   EBForm.formData[name] = text;
    //   EBExecute.executeOnChangeDirectives();
    // },

    widget.onChange(text, _ms);
  }

  void _handleSpellCheck(String text, bool ignoreLastWord) {
    final addlWords =
        EBDatabase.evaluate("settings.SelectLists.AdditionalWords")!;
    final additionalWords = <String>[];
    for (var w in addlWords.split(",")) {
      additionalWords.add(w.trim().toLowerCase());
    }
    if (!text.contains(' ')) {
      return;
    }
    _ms.clear();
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
      if (!listTexts.contains(wordToCheckInLowercase)) {
        listTexts.add(wordToCheckInLowercase);
        if (!listEnglishWords.contains(wordToCheckInLowercase) &&
            !additionalWords.contains(wordToCheckInLowercase)) {
          listErrorTexts.add(wordToCheck);
          _ms.add(wordToCheck);
        }
      }
    }
  }

  bool _isWordHasNumberOrBracket(String s) {
    return s.contains(RegExp(r'[0-9\()]'));
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (hasFocus) {
        if (!hasFocus) {
          _handleSpellCheck(_controller.text, false);
        }
      },
      child: TextFormField(
          controller: _controller,
          onChanged: _handleOnChange,
          minLines: 20,
          maxLines: 20,
          decoration: InputDecoration(
              fillColor: widget.backgroundColor,
              filled: true,
              focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.black)),
              enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.black)),
              disabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.black)))),
    );
  }
}
