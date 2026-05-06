import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

void main() {
  runApp(const OcrApp());
}

class OcrApp extends StatelessWidget {
  const OcrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OCR Reader',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const OcrHomePage(),
    );
  }
}

class OcrHomePage extends StatefulWidget {
  const OcrHomePage({super.key});

  @override
  State<OcrHomePage> createState() => _OcrHomePageState();
}

class _OcrHomePageState extends State<OcrHomePage> {
  String? recognizedText;
  bool isProcessing = false;
  XFile? selectedImage;
  final ImagePicker _picker = ImagePicker();

  Future<void> pickImageAndPerformOcr(ImageSource source) async {
    setState(() {
      isProcessing = true;
    });

    try {
      final XFile? pickedFile = await _picker.pickImage(source: source);

      if (pickedFile == null) {
        setState(() {
          isProcessing = false;
        });
        return;
      }

      selectedImage = pickedFile;
      String result = await performOcrOnImage(pickedFile.path);

      setState(() {
        recognizedText = result.isNotEmpty ? result : '텍스트를 찾을 수 없습니다.';
        isProcessing = false;
      });
    } catch (e) {
      setState(() {
        isProcessing = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('오류 발생: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<String> performOcrOnImage(String path) async {
    final File imageFile = File(path);
    
    // 이미지 파일 경로에서 InputImage 생성
    final InputImage inputImage = await InputImage.fromFilePath(imageFile.path);
    
    // TextRecognizer 생성 - 옵션 없음으로 기본 사용 (단문서 텍스트 인식에 최적화됨)
    final TextRecognizer textRecognizer = TextRecognizer();

    try {
      // 텍스트 인식 수행
      final RecognizedText recognizedTextResult = 
          await textRecognizer.processImage(inputImage);
      
      print('인식된 텍스트 길이: ${recognizedTextResult.text.length}');

      // 기본으로 return 되는 텍스트 반환
      if (recognizedTextResult.text.isNotEmpty) {
        return recognizedTextResult.text;
      } else {
        return '';
      }
    } finally {
      await textRecognizer.close();
    }
  }

  Future<void> copyToClipboard() async {
    if (recognizedText == null || recognizedText!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('할 수 있는 글자가 없습니다.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      await Clipboard.setData(ClipboardData(text: recognizedText!));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('텍스트가 클립보드에 복사되었습니다.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('클립보드 복사 실패: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text('OCR 텍스트 인식'),
        actions: [
          IconButton(
            icon: const Icon(Icons.copy),
            tooltip: '클립보드에 복사',
            onPressed: copyToClipboard,
          ),
          if (isProcessing)
            const Padding(
              padding: EdgeInsets.only(right: 8.0),
              child: CircularProgressIndicator(),
            ),
        ],
      ),
      body: Column(
        children: [
          // 이미지 선택 영역
          Expanded(
            flex: 2,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(16),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildImageSourceButton(
                      source: ImageSource.camera,
                      icon: Icons.camera_alt,
                      label: '카메라',
                      onTap: () => pickImageAndPerformOcr(ImageSource.camera),
                    ),
                    _buildImageSourceButton(
                      source: ImageSource.gallery,
                      icon: Icons.photo_library,
                      label: '갤러리',
                      onTap: () => pickImageAndPerformOcr(ImageSource.gallery),
                    ),
                  ],
                ),
              ),
            ),
          ),
          
          // 결과 영역
          Expanded(
            flex: 3,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Column(
                children: [
                  // 탭바 - 텍스트 보기 / 이미지 보기
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        bottom: BorderSide(color: Colors.grey[300]!),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TabBar(
                            tabs: const [
                              Tab(text: '텍스트'),
                              Tab(text: '이미지'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // 콘텐츠 영역
                  Expanded(
                    child: TabBarView(
                      children: [
                        _buildTextResultView(),
                        _buildImageView(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageSourceButton({
    required ImageSource source,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return ElevatedButton.icon(
      onPressed: isProcessing ? null : onTap,
      icon: Icon(icon),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }

  Widget _buildTextResultView() {
    if (isProcessing) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (recognizedText == null || recognizedText!.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.text_fields, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              '텍스트가 표시됩니다\n이미지를 선택하세요',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: SelectableText(
        recognizedText!,
        style: const TextStyle(fontSize: 18),
      ),
    );
  }

  Widget _buildImageView() {
    if (isProcessing) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (selectedImage == null) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.image, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              '이미지를 선택하세요',
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
          ],
        ),
      );
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.text_fields, size: 64, color: Colors.deepPurple),
          const SizedBox(height: 16),
          Text(
            'OCR 결과가 표시됩니다\n텍스트 탭에서 확인하세요',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, fontSize: 16),
          ),
        ],
      ),
    );
  }
}
