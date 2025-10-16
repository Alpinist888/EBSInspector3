//https://blogmarch.com/create-tab-inside-body-widget/

/* 
Next
- Content from tab directives.
- sysAdmin charts
*/

import 'package:flutter/material.dart';

class EBTabBar extends StatelessWidget {
  const EBTabBar({super.key, this.tabNames, this.contentWidgets, this.x, this.y, this.width, this.height});
  final List<String>? tabNames;
  final List<Widget>? contentWidgets;
  final double? x;
  final double? y;
  final double? width;
  final double? height;
  @override
  Widget build(BuildContext context) {
    print("# content = $contentWidgets");
    final tabText = <Widget>[];
    for (var tab in tabNames!) {
      tabText.add(Center(child: Text(tab, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold))));
    }
    final side = BorderSide(color: Colors.grey, width: .5);
    final b = Border(top: side, right: side, bottom: side, left: side);
    Widget w = DefaultTabController(
        length: tabNames!.length, // # of tabs
        initialIndex: 0,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
          TabBar(
            tabs: tabText,
            labelColor: Colors.white,
            labelStyle: TextStyle(fontSize: 6.0),
            unselectedLabelColor: Colors.black,
            indicator: BoxDecoration(border: b, color: Colors.grey),
          ),
          Container(
              height: height! * 72 - 40.0, //height of TabBarView
              decoration: BoxDecoration(
                border: b,
              ),
              child: TabBarView(children: contentWidgets!))
        ]));

    w = Padding(
        padding: EdgeInsets.only(left: x! * 72, top: y! * 72),
        child: SizedBox(
          width: width! * 72,
          height: height! * 72,
          child: w,
        ));
    return w;
  }
}

// class MyApp extends StatelessWidget {
//   // This widget is the root of your application.
//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       title: 'Tab inside body widget',
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(
//         primarySwatch: Colors.green,
//         visualDensity: VisualDensity.adaptivePlatformDensity,
//       ),
//       home: MyHomePage(),
//     );
//   }
// }

// class MyHomePage extends StatefulWidget {
//   @override
//   _MyHomePageState createState() => _MyHomePageState();
// }

// class _MyHomePageState extends State<MyHomePage> {

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: Text('Tabs Example'),
//       ),
//       body: Container(
//         child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
//           SizedBox(height: 20.0),
//           Text('Tabs Inside Body', textAlign: TextAlign.center, style: TextStyle(fontSize: 22)),
//           DefaultTabController(
//             length: 4, // length of tabs
//             initialIndex: 0,
//             child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
//               Container(
//                 child: TabBar(
//                   labelColor: Colors.green,
//                   unselectedLabelColor: Colors.black,
//                   tabs: [
//                     Tab(text: 'Tab 1'),
//                     Tab(text: 'Tab 2'),
//                     Tab(text: 'Tab 3'),
//                     Tab(text: 'Tab 4'),
//                   ],
//                 ),
//               ),
//               Container(
//                 height: 400, //height of TabBarView
//                 decoration: BoxDecoration(
//                   border: Border(top: BorderSide(color: Colors.grey, width: 0.5))
//                 ),
//                 child: TabBarView(children: <Widget>[
//                   Container(
//                     child: Center(
//                       child: Text('Display Tab 1', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
//                     ),
//                   ),
//                   Container(
//                     child: Center(
//                       child: Text('Display Tab 2', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
//                     ),
//                   ),
//                   Container(
//                     child: Center(
//                       child: Text('Display Tab 3', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
//                     ),
//                   ),
//                   Container(
//                     child: Center(
//                       child: Text('Display Tab 4', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
//                     ),
//                   ),
//                 ])
//               )
//             ])
//           ),
//         ]),
//       ),
//     );
//   }
// }
