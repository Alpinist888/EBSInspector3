// /*
// EBCharts - Using charts_flutter
// - Date ranges - Today, This week, This month, All and Date range.
// - Resolve repeat problem using name and values.
// - Dynamic heights?
// - Sort by count or name.
// - sysAdmin metrics - sort and filter.
// - Browser vs web charts for sessions and crashes.
// - Change bar colors.
// - Offline crash reporting and metrics
// - Storage charts - Better approach to calculating bucket total storage. Enter from console?
// - Storage charts - Retain counts & sizes in Firestore.
// */

// // For compatibility with flutter web.
// import 'package:community_charts_flutter/community_charts_flutter.dart'
//     as charts;
// import 'package:flutter/material.dart';

// import '../Database/EBDatabase.dart';
// import '../UI/EBExecute.dart';

// int chartGetRowCount(String chartType, String account) {
//   return 5;
// }

// List<List> getCounts(String? chartType, String? account) {
//   final counts = <String, int>{};
//   String? rowAccount;
//   String? rowUser;
//   String? rowCollection;
//   final data = <List>[];
//   final rows = EBDatabase.collections["Metrics"]!.rows;

//   var collection = "";
//   if (chartType == "Inspections") {
//     chartType = "Database";
//     collection = "Inspections";
//   } else if (chartType == "Photos") {
//     chartType = "Database";
//     collection = "Photos";
//   }

//   if (account != "All" && account!.isNotEmpty) {
//     // Create counts for each user
//     for (var row in rows) {
//       rowAccount = row["Account"];
//       rowCollection = row["EventTopic"];
//       if (row["Event"] != chartType || rowAccount != account) continue;
//       if (chartType == "Database" &&
//           (rowCollection != collection || row["EventType"] != "Add")) continue;
//       rowUser = row["User"];
//       if (rowUser == null) continue;
//       if (!counts.containsKey(rowUser)) counts[rowUser] = 0;
//       counts[rowUser] = counts[rowUser]! + 1;
//     }
//   } else {
//     // Create counts for each account
//     for (var row in rows) {
//       if (row["Event"] == chartType) {
//         rowAccount = row["Account"];
//         if (rowAccount == null) continue;
//         if (chartType == "Database" &&
//             (row["EventTopic"] != collection || row["EventType"] != "Add"))
//           continue;
//         if (!counts.containsKey(rowAccount)) counts[rowAccount] = 0;
//         counts[rowAccount] = counts[rowAccount]! + 1;
//       }
//     }
//   }
//   for (var key in counts.keys) {
//     data.add([key, counts[key]]);
//   }
//   return data;
// }

// // List<List> getStorageCounts(String chartType, String account) async {
// //   List<String> accounts = ["appleDemo", "authenticate", "corbett"];
// //   List<List> data = [];
// //   EBStorage s = EBStorage();
// //   for (String account in accounts) {
// //     EBAuth.accountName = account;
// //     int nFiles = (await s.getFileListFromOnline()).length;
// //     data.add([account, nFiles]);
// //   }
// //   return data;
// // }

// class MetricsChart extends StatelessWidget {
//   const MetricsChart(
//       {super.key,
//       this.type,
//       this.account,
//       this.x,
//       this.y,
//       this.width,
//       this.height});
//   static List<List> storageFileCounts = [];
//   static List<List> storageFileSizes = [];
//   final String? type;
//   final String? account;
//   final double? x;
//   final double? y;
//   final double? width;
//   final double? height;
//   @override
//   Widget build(BuildContext context) {
//     List<List> data;
//     switch (type!.toLowerCase()) {
//       case "storagefilecount":
//         data = storageFileCounts;
//         break;
//       case "storagefilesize":
//         data = storageFileSizes;
//         break;

//       default:
//         data = getCounts(type, account);
//     }

//     // if (type == "StorageCounts") {
//     //   //data = await
//     // }
//     String rowAccount;
//     String rowUser;
//     final rows = EBDatabase.collections["Metrics"]!.rows;

//     final series = <charts.Series<List, String>>[
//       charts.Series(
//           id: "crashes",
//           data: data,
//           domainFn: (List series, _) => "${series[0]}-${series[1]}",
//           measureFn: (List series, _) => series[1],
//           colorFn: (List series, _) =>
//               charts.ColorUtil.fromDartColor(Colors.red))
//     ];
//     final chartHeight = height! + data.length * .3;
//     EBExecute.cursor["y"] += chartHeight + .3 + 5;
//     return Padding(
//       padding: EdgeInsets.only(left: x! * 72, top: y! * 72),
//       child: SizedBox(
//         width: width! * 72,
//         height: chartHeight * 72,
//         //child: charts.BarChart(series, animate: true),

//         child: Column(
//           children: <Widget>[
//             Expanded(
//               child: charts.BarChart(series, animate: true, vertical: false),
//             )
//           ],
//         ),
//       ),
//     );
//   }
// }
