//import 'codemirror_vm.dart' if (dart.library.js) 'codemirror.dart';
import '../../extensions.dart';
import 'EBAppController.dart';

class EBDartTest {
  static void expect(
      String description, String testValue, String expectedValue) {
    String msg;
    if (testValue == expectedValue) {
      msg = "--- Ok $description.  Result=$testValue";
    } else {
      msg =
          "--- Error $description.  Result=$testValue, Expected=$expectedValue ";
    }

    print("--- EBDartTest expect message = $msg");
    EBAppController.debugMessage += "$msg\n";
  }

  static void dartTest() {
    // Dart Test Start ======================================
    expect("padTo", "${"abc".padTo(10)}x", "abc       x");
    expect("removeFirst", "abc".removeFirst(), "ab");
    expect("removeLast", "abc".removeLast(), "bc");
    expect("removeFrom", "abcdef".removeFrom("d"), "abc");
    expect("proper", "abc".proper(), "Abc");
    expect("removeComments", "// Line 1\nLine2\nLine3\n".removeComments(),
        "Line1\nLine3\n");
    //indexOfNonQuotedCharacter
    //expandRanges
    // getContents
    //removeReference
    //hasReference
    //leadingDigits
    //padNumeric

    // Dart Test End ========================================
  }
}
