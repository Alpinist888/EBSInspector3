import 'package:flutter/material.dart';

import 'EBClasses/Compiler/EBTypes.dart';

class Position {
  const Position(int l, int c);
}

class Codemirror extends StatefulWidget {
  const Codemirror({
    super.key,
    this.initialValue,
    this.onChange,
    this.options = const {},
    this.enabled = true,
    this.position,
    this.head,
  });

  final String? initialValue;
  final VoidCallback? onChange;
  final EBDirective options;
  final bool enabled;
  final Position? position;
  final Position? head;

  @override
  CodemirrorState createState() => CodemirrorState();
}

class CodemirrorState extends State<Codemirror> {
  String get value => '';

  @override
  Widget build(BuildContext context) {
    return Center(child: Text('Editor only available with WEB'));
  }
}
