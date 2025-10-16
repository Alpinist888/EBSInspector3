import '../Other/EBAppController.dart';
import 'EBOnlineMessage.dart';

class EBMessage {
  // Retained log content for progress messages.

  EBMessage();
  static late EBOnlineMessage o;

  String logMessage = "";
  String logMessageBeforeProgressMessage = "";

  void logMsg(String? msg, {bool online = false}) {
    String time;
    String logName;

    time = "${DateTime.now()}".substring(11);
    time = "${time.substring(0, time.indexOf("."))} ";
    logName = "ScriptLog";

    if (logMessage.isNotEmpty) logMessage += "\n";
    logMessage += "$time$msg";

    if (EBAppController.progressStreamControllers.containsKey(logName)) {
      EBAppController.progressStreamControllers[logName]!.add(logMessage);
    }
    if (online) o.msg(msg);
  }

  void startProgressMessages() {
    logMessageBeforeProgressMessage = logMessage;
  }

  void updateProgress(String msg) {
    logMessage = logMessageBeforeProgressMessage;
    logMsg(msg);
  }
}
