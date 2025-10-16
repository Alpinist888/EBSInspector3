// import 'dart:async';
// //import 'dart:html' as html;
// import 'dart:ui' as ui;
// import 'package:codemirror/codemirror.dart';
// import 'package:flutter/material.dart';

// export 'package:codemirror/codemirror.dart' show Position;

// class Codemirror extends StatefulWidget {
//   Codemirror({
//     Key key,
//     this.initialValue,
//     this.onChange,
//     this.options = const {},
//     this.enabled = true,
//     this.position, // Position(line, char)
//     this.head,
//   }) : super(key: key);

//   final String initialValue;
//   final VoidCallback onChange;
//   final EBDirective options;
//   final bool enabled;
//   final Position position;
//   final Position head;

//   @override
//   CodemirrorState createState() => CodemirrorState();
// }

// class CodemirrorState extends State<Codemirror> {
//   get _id => 'cm_${hashCode.toRadixString(16)}';
//   CodeMirror _editor;
//   get value => _editor.getDoc().getValue();
//   set value(text) {
//     _editor.getDoc().setValue(text);
//     // _editor.
//   }

//   @override
//   void initState() {
//     super.initState();

//     final codeContent = html.DivElement();
//     codeContent.id = _id;

//     // ignore: undefined_prefixed_name
//     ui.platformViewRegistry.registerViewFactory(
//       _id,
//       (int viewId) => codeContent,
//     );

//     Timer.run(() {
//       codeContent.onWheel.listen((event) {
//         event.stopImmediatePropagation();
//       });

//       codeContent.onMouseWheel.listen((event) {
//         event.stopImmediatePropagation();
//       });

//       _editor = CodeMirror.fromElement(
//         html.querySelector('#$_id'),
//         options: widget.options,
//       );

//       _editor.setReadOnly(!widget.enabled);
//       _editor.getDoc().setValue(widget.initialValue);
//       _editor.onChange.listen((event) {
//         widget.onChange?.call();
//       });

//       if (widget.position != null) {
//         _editor.getDoc().setSelection(widget.position, head: widget.head);
//       }
//     });
//   }

//   @override
//   void didUpdateWidget(covariant Codemirror oldWidget) {
//     if (oldWidget.initialValue != widget.initialValue) {
//       value = widget.initialValue;
//     }

//     if (oldWidget.position != widget.position || oldWidget.head != widget.head || oldWidget.initialValue != widget.initialValue) {
//       if (widget.position != null) {
//         _editor.getDoc().setSelection(widget.position, head: widget.head);
//       } else {
//         _editor.getDoc().setSelection(Position(0, 0));
//       }
//     }

//     super.didUpdateWidget(oldWidget);
//   }

//   @override
//   Widget build(BuildContext context) {
//     return SizedBox(height: 350, child: HtmlElementView(viewType: _id));
//   }
// }

// class CodeTest extends StatelessWidget {
//   final editor = GlobalKey<CodemirrorState>();

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: Text('Editor'),
//         actions: [
//           IconButton(
//             icon: Icon(Icons.save),
//             onPressed: () {
//               print(editor.currentState.value);
//             },
//           )
//         ],
//       ),
//       body: Container(
//         padding: EdgeInsets.all(8),
//         child: Center(
//           child: Codemirror(
//             key: editor,
//             initialValue: doc,
//             onChange: () {
//               print('CHANGED: ${editor.currentState.value.length}');
//             },
//             options: {
//               'mode': 'text/html',
//               'tabMode': 'indent',
//               'indentUnit': 4,
//               'lineNumbers': true,
//               'lineWrapping': false,
//               'autoCloseTags': true,
//             },
//           ),
//         ),
//       ),
//     );
//   }
// }

// const doc = '''
// <students>
//  <student>
//    <name>Rick Grimes</name>
//    <age>35</age>
//    <subject>Maths</subject>
//    <gender>Male</gender>
//  </student>
//  <student>
//    <name>Daryl Dixon </name>
//    <age>33</age>
//    <subject>Science</subject>
//    <gender>Male</gender>
//  </student>
//  <student>
//    <name>Maggie</name>
//    <age>36</age>
//    <subject>Arts</subject>
//    <gender>Female</gender>
//  </student>
// </students>''';
