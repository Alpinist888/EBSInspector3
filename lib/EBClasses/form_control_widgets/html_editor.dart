import 'dart:convert';

import 'package:fleather/fleather.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:html/dom.dart' as ht;
import 'package:html/dom_parsing.dart' as ht;
import 'package:html/parser.dart' as ht;
import 'package:parchment/codecs.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class HtmlEditor extends StatefulWidget {
  const HtmlEditor({
    super.key,
    required this.initialContent,
    required this.onChanged,
    this.enabled = true,
  });

  final String? initialContent;

  final ValueChanged<String> onChanged;

  final bool enabled;

  @override
  State<HtmlEditor> createState() => _HtmlEditorState();
}

class _HtmlEditorState extends State<HtmlEditor> {
  late FleatherController _controller;
  final _focusNode = FocusNode();

  @override
  void initState() {
    final document = parchmentHtml.decode(widget.initialContent!);
    _controller = FleatherController(document: document);
    _controller.addListener(_updated);
    _focusNode.addListener(_changeFocus);
    super.initState();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _changeFocus() {
    setState(() {});
  }

  @override
  void didUpdateWidget(HtmlEditor oldWidget) {
    if (widget.initialContent != oldWidget.initialContent) {
      final document = parchmentHtml.decode(widget.initialContent!);
      _controller = FleatherController(document: document);
      _controller.addListener(_updated);
    }
    super.didUpdateWidget(oldWidget);
  }

  void _updated() {
    if (widget.enabled) {
      widget.onChanged(parchmentHtml.encode(_controller.document));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.enabled)
            Container(
              color: theme.colorScheme.surface,
              alignment: Alignment.topLeft,
              child: FleatherToolbar.basic(
                controller: _controller,
                // padding: EdgeInsets.zero,
                hideBoldButton: false,
                hideItalicButton: false,
                hideUnderLineButton: false,
                hideStrikeThrough: false,
                hideCodeBlock: true,
                hideDirection: true,
                hideAlignment: true,
                hideHorizontalRule: true,
                hideIndentation: true,
                hideInlineCode: true,
                hideListChecks: true,
                hideLink: true,
                hideListBullets: true,
                hideListNumbers: true,
                hideQuote: true,
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Container(
                decoration: BoxDecoration(
                    color: widget.enabled
                        ? CupertinoColors.white
                        : CupertinoColors.systemGrey6,
                    border: Border.all(color: Colors.black, width: 1.0)),
                child: FleatherEditor(
                  controller: _controller,
                  focusNode: _focusNode,
                  expands: true,
                  readOnly: !widget.enabled,
                  enableInteractiveSelection: widget.enabled,
                  showCursor: widget.enabled,
                  embedBuilder: (context, node) {
                    switch (node.value.type) {
                      case 'image':
                        final src = node.value.data['source'];
                        if (src == null ||
                            src is! String ||
                            !src.startsWith(
                              RegExp(r'^data:image/.+;base64,'),
                            )) {
                          break;
                        }
                        final dynamic dataStart = src.indexOf(',') + 1;
                        final image = base64.decode(src.substring(dataStart));
                        return Image.memory(image);
                    }
                    return const Placeholder(
                      fallbackHeight: 100,
                      fallbackWidth: 100,
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Visitor extends ht.TreeVisitor {
  _Visitor();

  var children = <pw.InlineSpan>[];

  @override
  void visitText(ht.Text node) {
    children.add(pw.TextSpan(text: node.data));
  }

  @override
  void visitElement(ht.Element node) {
    if (ht.isVoidElement(node.localName)) {
    } else {
      final saved = children;
      children = <pw.InlineSpan>[];
      visitChildren(node);
      var style = pw.TextStyle();
      switch (node.localName) {
        case 'strong':
          style = pw.TextStyle(fontWeight: pw.FontWeight.bold);
          break;
        case 'em':
          style = pw.TextStyle(fontStyle: pw.FontStyle.italic);
          break;
        case 'u':
          style = pw.TextStyle(decoration: pw.TextDecoration.underline);
          break;
        case 'del':
          style = pw.TextStyle(decoration: pw.TextDecoration.lineThrough);
          break;
        case 'h1':
          style = pw.TextStyle(fontSize: 20);
          break;
        case 'h2':
          style = pw.TextStyle(fontSize: 17);
          break;
        case 'h3':
          style = pw.TextStyle(fontSize: 14);
          break;
      }
      children = [...saved, pw.TextSpan(children: children, style: style)];
      switch (node.localName) {
        case 'p':
        case 'h1':
        case 'h2':
        case 'h3':
          children.add(pw.TextSpan(text: '\n\n'));
          break;
      }
    }
  }

  @override
  void visitChildren(ht.Node node) {
    for (var child in node.nodes) {
      visit(child);
    }
  }
}

Future<pw.Widget> drawHtml(String? html,
    {pw.TextStyle? style, pw.TextAlign? textAlign}) async {
  final document = ht.parse(html);
  final visitor = _Visitor();
  visitor.visit(document);
  final span = pw.TextSpan(
    children: visitor.children,
    style: style,
  );
  return pw.RichText(text: span, textAlign: textAlign);
}

// --------------------

void main() {
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      appBar: AppBar(
        title: Text('HtmlEditor Demo'),
      ),
      body: _Demo(),
    ),
  ));
}

class _Demo extends StatefulWidget {
  @override
  State<_Demo> createState() => _DemoState();
}

class _DemoState extends State<_Demo> {
  var html = '''
<p>The 2012 spy film <em>Skyfall</em> won <strong>37 awards from 107 nominations</strong>, with particular recognition for Daniel Craig (<em>pictured</em>), Javier Bardem, and Judi Dench's performances as well as its cinematography, sound effects, and musical score.</p><p>It received five nominations at the 85th Academy Awards, including <strong>Best Cinematography</strong>. The film won Best Sound Editing and <u>Best Original Song</u> ("<em>Skyfall</em>").</p><p>At the 66th British Academy Film Awards, Skyfall was nominated for Best Actor in a Supporting Role (<em>Bardem</em>), Best Actress in a Supporting Role (<em>Dench</em>), Best Cinematography, Best Editing, Best Production Design, and Best Sound; and won <strong>Best British Film</strong> and Best Film Music.</p><p><br></p><h1>h1</h1><h2>h2</h2><h3>h3</h3>
''';

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: HtmlEditor(
            initialContent: html,
            enabled: false,
            onChanged: (value) {
              setState(() {
                html = value;
                print(html);
              });
            },
          ),
        ),
        VerticalDivider(),
        Flexible(
          child: PdfPreview(
            shouldRepaint: true,
            build: (format) async {
              final pdf = pw.Document();
              final pdfHtml = await drawHtml(html);
              pdf.addPage(pw.MultiPage(
                  build: (context) => [
                        // pw.Text(html),
                        // pw.Divider(),
                        pdfHtml,
                      ]));
              return pdf.save();
            },
          ),
        ),
      ],
    );
  }
}
