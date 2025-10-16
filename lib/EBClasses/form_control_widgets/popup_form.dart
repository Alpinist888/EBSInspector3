import 'dart:async';
import 'package:flutter/material.dart';

class PopupForm extends StatefulWidget {
  PopupForm({super.key, this.x, this.y, this.popupControls});
  final double? x;
  final double? y;
  List<Widget>? popupControls;

  @override
  _PopupFormState createState() => _PopupFormState();
}

class _PopupFormState extends State<PopupForm> {
  Future<void> onPress(BuildContext context) async {
    final value = await showDialog<String>(
        context: context,
        builder: (BuildContext context) {
          final te = TextEditingController(
            text: "",
          );

          return AlertDialog(
            title: Text("Settings"),
            content: Stack(children: widget.popupControls!),
            actions: [
              TextButton(
                  child: Text('SAVE'),
                  onPressed: () {
                    Navigator.of(context).pop(te.text);
                  })
            ],
          );
        });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
        padding:
            EdgeInsets.only(left: widget.x! * 72, top: widget.y! * 72 - 10),
        child: IconButton(
          icon: const Icon(Icons.edit),
          onPressed: () {
            onPress(context);
          },
        ));
  }
}
