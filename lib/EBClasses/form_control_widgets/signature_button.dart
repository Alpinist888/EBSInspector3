import 'package:flutter/cupertino.dart';
import 'package:image_size_getter/image_size_getter.dart';

import '../../widgets/signature.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBDatabase.dart';
import '../Images/EBStorage.dart';
import '../Other/EBAppController.dart';
import '../Other/EBUtil.dart';
import '../UI/EBForm.dart';

class SignatureButton extends StatelessWidget {
  const SignatureButton({
    super.key,
    this.x,
    this.y,
    this.directive,
  });
  final double? x;
  final double? y;
  final EBDirective? directive;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: x! * 72, top: y! * 72),
      child: SizedBox(
        width: 72,
        height: 26,
        child: CupertinoButton(
          padding: EdgeInsets.all(2.0),
          color: CupertinoColors.activeBlue,
          minSize: 60,
          disabledColor: CupertinoColors.inactiveGray,
          pressedOpacity: 0.6,
          borderRadius: const BorderRadius.all(Radius.circular(4.0)),
          onPressed: () async {
            final imageData = (await Signature.show(context))!;
            if (imageData.isNotEmpty) {
              final s = EBStorage();
              final uploadName = EBUtil.generateKey();
              String url;
              if (EBDatabase.online) {
                url = await s.saveToOnline(imageData, uploadName);
                final image2 = Image.network(url);
                final info = await EBUtil.getImageInfo(image2);
                url = "size:720,260;$url";
              } else {
                await s.saveToDevicePhotos(imageData, uploadName);
                final imageSize = ImageSizeGetter.getSizeResult(MemoryInput(imageData)).size;
                url = "size:720,260;PendingUpload:$uploadName";
              }
              EBForm.formData[directive!["name"]] = url;
              appController.reloadApp();
            }
          },
          child: Text("Sign"),
        ),
      ),
    );
  }
}
