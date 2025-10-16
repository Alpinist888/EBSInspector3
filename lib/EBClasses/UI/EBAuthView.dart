import 'package:flutter/material.dart';

import 'EBForm.dart';

class EbAuthView extends StatelessWidget {
  const EbAuthView({super.key});

  @override
  Widget build(BuildContext context) {
    final Widget formWidget = EBForm(
        x: 0.0,
        y: 0.0,
        height: 10.0,
        width: 15.0,
        title: "",
        templateName: "AccountForm",
        navBar: false,
        scroll: true,
        withoutSplitView: true);

    return Scaffold(
      body: Padding(
        padding: EdgeInsets.only(left: 0.0, top: 0.0),
        child: Stack(
          fit: StackFit.expand,
          children: [formWidget],
        ),
      ),
    );
  }
}
