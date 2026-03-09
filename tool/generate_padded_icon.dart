import 'dart:io';
import 'package:image/image.dart' as img;

void main() {
  const inputPath = 'assets/icons/logo_v2.png';
  const outputPath = 'assets/icons/app_icon_centered.png';
  const size = 1024;
  const scale = 0.62; // visible padding around logo

  final inputFile = File(inputPath);
  if (!inputFile.existsSync()) {
    stderr.writeln('Input icon not found: $inputPath');
    exit(1);
  }

  final source = img.decodeImage(inputFile.readAsBytesSync());
  if (source == null) {
    stderr.writeln('Failed to decode input image.');
    exit(1);
  }

  final canvas = img.Image(width: size, height: size, numChannels: 4);
  img.fill(canvas, color: img.ColorRgba8(0, 0, 0, 0));

  final targetSize = (size * scale).round();
  final resized = img.copyResize(
    source,
    width: targetSize,
    height: targetSize,
    interpolation: img.Interpolation.average,
  );

  final x = ((size - resized.width) / 2).round();
  final y = ((size - resized.height) / 2).round();
  img.compositeImage(canvas, resized, dstX: x, dstY: y);

  final out = File(outputPath);
  out.createSync(recursive: true);
  out.writeAsBytesSync(img.encodePng(canvas, level: 9));
  stdout.writeln('Generated: $outputPath');
}
