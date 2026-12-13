import 'dart:io';
import 'package:image/image.dart' as img;
void main() {
 final source = img.decodePng(File('assets/logos/movielog_logo.png').readAsBytesSync())!;
 Directory('assets/icon').createSync(recursive:true);
 final foreground = img.Image(width:1024,height:1024,numChannels:4);
 img.compositeImage(foreground,img.copyResize(source,width:676,height:676),dstX:174,dstY:174);
 File('assets/icon/app_icon_foreground.png').writeAsBytesSync(img.encodePng(foreground));
 final icon=img.Image(width:1024,height:1024,numChannels:4);
 img.fill(icon,color:img.ColorRgba8(250,249,245,255));
 img.compositeImage(icon,foreground);
 File('assets/icon/app_icon.png').writeAsBytesSync(img.encodePng(icon));
}
