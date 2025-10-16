import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../Database/EBAuth.dart';
import '../UI/EBExecute.dart';
import '../UI/EBForm.dart';

class CalendarButton extends StatefulWidget {
  const CalendarButton({super.key, this.x, this.y, this.directive});
  final double? x;
  final double? y;
  final Map<String, dynamic>? directive;

  @override
  _CalendarButtonState createState() => _CalendarButtonState();
}

class _CalendarButtonState extends State<CalendarButton> {
  DateTime currentDate = DateTime.now();
  Future<void> _selectDate(BuildContext context) async {
    final pickedDate = await showDatePicker(context: context, initialDate: currentDate, firstDate: DateTime(1980), lastDate: DateTime(2050));
    if (pickedDate != null && pickedDate != currentDate) {
      setState(() {
        currentDate = pickedDate;
        //final sDate = DateFormat("MMM dd yyyy").format(DateTime.parse(pickedDate.toString()));
        final sDate = DateFormat(EBAuth.dateFormat).format(DateTime.parse(pickedDate.toString()));
        EBForm.formData[widget.directive!["name"]] = sDate; // pickedDate.toString();
        EBExecute.executeOnChangeDirectives();
        EBForm.textBoxControllers[widget.directive!["name"]]!.text = sDate; //pickedDate.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: widget.x! * 72 - 10, top: widget.y! * 72 - 10),
      child: TextButton(
        //child: RaisedButton(
        onPressed: () => _selectDate(context),
        child: Container(color: Colors.white, width: 30, child: Icon(Icons.calendar_today_outlined)),
      ),
    );
  }
}
