import 'package:flutter/material.dart';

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
