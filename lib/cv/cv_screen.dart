import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../menu/back_to_menu_button.dart';
import 'detection.dart';

/// Modul 1: Computer Vision (YOLOv11 TFLite) - deteksi gambar dari galeri/kamera.
class CvScreen extends StatefulWidget {
  const CvScreen({super.key});

  @override
  State<CvScreen> createState() => _CvScreenState();
}

class _CvScreenState extends State<CvScreen> {
  static const double _confThreshold = 0.40;
  static const double _iouThreshold = 0.50;

  Interpreter? _interpreter;
  List<String> _labels = <String>[];

  // Konfigurasi model (dibaca otomatis dari tensor model).
  int _inputSize = 640;
  int _outChannels = 7; // 4 bbox + jumlah kelas
  int _outCandidates = 8400;
  bool _transposed = false; // true jika output [1, N, C]

  File? _image;
  int _origW = 0;
  int _origH = 0;
  List<Detection> _detections = <Detection>[];

  bool _modelReady = false;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _interpreter?.close();
    super.dispose();
  }

  Future<void> _init() async {
    await _loadLabels();
    await _loadModel();
  }

  Future<void> _loadLabels() async {
    try {
      final String data = await rootBundle.loadString('assets/labels.txt');
      final List<String> labels = data
          .split('\n')
          .map((String e) => e.trim())
          .where((String e) => e.isNotEmpty)
          .toList();
      if (!mounted) return;
      setState(() => _labels = labels);
    } catch (e) {
      debugPrint('ERROR LOAD LABELS: $e');
    }
  }

  Future<void> _loadModel() async {
    try {
      final Interpreter interpreter =
          await Interpreter.fromAsset('assets/best.tflite');
      final List<int> inShape = interpreter.getInputTensor(0).shape;
      final List<int> outShape = interpreter.getOutputTensor(0).shape;
      debugPrint('MODEL LOADED in=$inShape out=$outShape');

      if (inShape.length != 4 || inShape[3] != 3) {
        interpreter.close();
        throw Exception('Input model tidak didukung: $inShape');
      }
      if (outShape.length != 3 || outShape[0] != 1) {
        interpreter.close();
        throw Exception('Output model tidak didukung: $outShape');
      }

      final bool transposed = outShape[1] > outShape[2];
      if (!mounted) {
        interpreter.close();
        return;
      }
      setState(() {
        _interpreter = interpreter;
        _inputSize = inShape[1];
        _transposed = transposed;
        _outChannels = transposed ? outShape[2] : outShape[1];
        _outCandidates = transposed ? outShape[1] : outShape[2];
        _modelReady = true;
        _message = null;
      });
    } catch (e) {
      debugPrint('ERROR LOAD MODEL: $e');
      if (!mounted) return;
      setState(() {
        _modelReady = false;
        _message =
            'Model belum dapat dimuat. Pastikan file assets/best.tflite ada.\n$e';
      });
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_busy) return;
    try {
      final XFile? picked = await ImagePicker().pickImage(source: source);
      if (picked == null) return;

      setState(() {
        _busy = true;
        _message = null;
      });
      // beri kesempatan UI menampilkan loading sebelum proses berat
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final File file = File(picked.path);
      final Uint8List bytes = await file.readAsBytes();
      final img.Image? decoded = img.decodeImage(bytes);
      if (decoded == null) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _message = 'Gagal membaca gambar.';
        });
        return;
      }
      final img.Image image = img.bakeOrientation(decoded);

      if (!mounted) return;
      setState(() {
        _image = file;
        _origW = image.width;
        _origH = image.height;
        _detections = <Detection>[];
      });

      await _runModel(image);
    } catch (e) {
      debugPrint('ERROR PICK IMAGE: $e');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'Terjadi kesalahan: $e';
      });
    }
  }

  Float32List _preprocess(img.Image image) {
    final img.Image resized = img.copyResize(
      image,
      width: _inputSize,
      height: _inputSize,
    );
    final Float32List input = Float32List(_inputSize * _inputSize * 3);
    int index = 0;
    for (int y = 0; y < _inputSize; y++) {
      for (int x = 0; x < _inputSize; x++) {
        final img.Pixel pixel = resized.getPixel(x, y);
        input[index++] = pixel.r / 255.0;
        input[index++] = pixel.g / 255.0;
        input[index++] = pixel.b / 255.0;
      }
    }
    return input;
  }

  Future<void> _runModel(img.Image image) async {
    final Interpreter? interpreter = _interpreter;
    if (interpreter == null || !_modelReady) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message =
            'Model belum siap. Pastikan assets/best.tflite sudah ditambahkan.';
      });
      return;
    }

    try {
      final Float32List input = _preprocess(image);

      final List<List<List<double>>> output = _transposed
          ? List<List<List<double>>>.generate(
              1,
              (int _) => List<List<double>>.generate(
                _outCandidates,
                (int _) => List<double>.filled(_outChannels, 0.0),
              ),
            )
          : List<List<List<double>>>.generate(
              1,
              (int _) => List<List<double>>.generate(
                _outChannels,
                (int _) => List<double>.filled(_outCandidates, 0.0),
              ),
            );

      interpreter.run(
        input.reshape(<int>[1, _inputSize, _inputSize, 3]),
        output,
      );

      double value(int channel, int candidate) => _transposed
          ? output[0][candidate][channel]
          : output[0][channel][candidate];

      final int numClasses = _outChannels - 4;
      final List<Detection> results = <Detection>[];

      for (int i = 0; i < _outCandidates; i++) {
        double maxScore = 0.0;
        int classIndex = -1;
        for (int c = 0; c < numClasses; c++) {
          final double score = value(4 + c, i);
          if (score > maxScore) {
            maxScore = score;
            classIndex = c;
          }
        }
        if (classIndex < 0 || maxScore < _confThreshold) continue;

        double x = value(0, i);
        double y = value(1, i);
        double w = value(2, i);
        double h = value(3, i);

        if (x.abs() <= 1.5 && y.abs() <= 1.5 && w.abs() <= 1.5 && h.abs() <= 1.5) {
          // koordinat ternormalisasi 0..1
          x *= _origW;
          y *= _origH;
          w *= _origW;
          h *= _origH;
        } else {
          // koordinat piksel input model
          x *= _origW / _inputSize;
          y *= _origH / _inputSize;
          w *= _origW / _inputSize;
          h *= _origH / _inputSize;
        }

        w = math.max(0.0, w);
        h = math.max(0.0, h);
        if (w <= 1 || h <= 1) continue;

        results.add(Detection(
          x: x,
          y: y,
          w: w,
          h: h,
          confidence: maxScore,
          classIndex: classIndex,
        ));
      }

      final List<Detection> finalDetections = _nonMaxSuppression(results);
      debugPrint('Raw: ${results.length}  Final: ${finalDetections.length}');

      if (!mounted) return;
      setState(() {
        _detections = finalDetections;
        _busy = false;
        _message =
            finalDetections.isEmpty ? 'Tidak ada objek terdeteksi.' : null;
      });
    } catch (e) {
      debugPrint('ERROR RUN MODEL: $e');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'Gagal menjalankan model: $e';
      });
    }
  }

  List<Detection> _nonMaxSuppression(List<Detection> boxes) {
    if (boxes.isEmpty) return <Detection>[];
    final List<Detection> sorted = List<Detection>.of(boxes)
      ..sort((Detection a, Detection b) => b.confidence.compareTo(a.confidence));

    final List<Detection> selected = <Detection>[];
    for (final Detection box in sorted) {
      bool keep = true;
      for (final Detection existing in selected) {
        if (box.classIndex != existing.classIndex) continue;
        if (_iou(box, existing) > _iouThreshold) {
          keep = false;
          break;
        }
      }
      if (keep) selected.add(box);
    }
    return selected;
  }

  double _iou(Detection a, Detection b) {
    final double x1 = math.max(a.left, b.left);
    final double y1 = math.max(a.top, b.top);
    final double x2 = math.min(a.right, b.right);
    final double y2 = math.min(a.bottom, b.bottom);
    final double interW = math.max(0.0, x2 - x1);
    final double interH = math.max(0.0, y2 - y1);
    final double intersection = interW * interH;
    final double union = a.area + b.area - intersection;
    if (union <= 0) return 0.0;
    return intersection / union;
  }

  String _labelOf(int index) =>
      index >= 0 && index < _labels.length ? _labels[index] : 'class_$index';

  Widget _buildImageWithBoxes() {
    final File? file = _image;
    if (file == null || _origW == 0 || _origH == 0) {
      return const Center(child: Text('Belum ada gambar'));
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double widgetW = constraints.maxWidth;
        final double widgetH = constraints.maxHeight;
        final double imageAspect = _origW / _origH;
        final double widgetAspect = widgetW / widgetH;

        double displayW;
        double displayH;
        double offsetX = 0;
        double offsetY = 0;

        if (imageAspect > widgetAspect) {
          displayW = widgetW;
          displayH = widgetW / imageAspect;
          offsetY = (widgetH - displayH) / 2;
        } else {
          displayH = widgetH;
          displayW = widgetH * imageAspect;
          offsetX = (widgetW - displayW) / 2;
        }

        final double scaleX = displayW / _origW;
        final double scaleY = displayH / _origH;

        return Stack(
          children: <Widget>[
            Positioned(
              left: 0,
              top: 0,
              width: widgetW,
              height: widgetH,
              child: Image.file(file, fit: BoxFit.contain),
            ),
            ..._detections.map((Detection d) {
              final String text =
                  '${_labelOf(d.classIndex)} ${(d.confidence * 100).toStringAsFixed(1)}%';
              return Positioned(
                left: d.left * scaleX + offsetX,
                top: d.top * scaleY + offsetY,
                width: d.w * scaleX,
                height: d.h * scaleY,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.red, width: 2),
                  ),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Container(
                      color: Colors.red,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Text(
                        text,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const BackToMenuButton(),
        title: const Text('Computer Vision (YOLOv11)'),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: <Widget>[
                ElevatedButton.icon(
                  onPressed: _busy ? null : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Gallery'),
                ),
                ElevatedButton.icon(
                  onPressed: _busy ? null : () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Camera'),
                ),
              ],
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                _message!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(child: _buildImageWithBoxes()),
          if (_detections.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text('Terdeteksi: ${_detections.length} objek'),
            ),
        ],
      ),
    );
  }
}
