// @formatter:off
import 'package:flutter/material.dart';

class EBList2 extends StatefulWidget {
  const EBList2({super.key, this.x, this.y});
  final double? x;
  final double? y;
  @override
  _EBList2State createState() => _EBList2State();
}

class _EBList2State extends State<EBList2> {
  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  void reload() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Text("Test");
  }
}
