// @formatter:off
import 'package:flutter/material.dart';

class ListWidget extends StatefulWidget {
  const ListWidget({super.key, this.x, this.y});
  final double? x;
  final double? y;
  @override
  _ListWidgetState createState() => _ListWidgetState();
}

class _ListWidgetState extends State<ListWidget> {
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
