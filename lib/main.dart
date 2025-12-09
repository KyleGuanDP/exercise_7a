import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'firebase_options.dart';

// ----------------------------------------------------------
// 🔔 处理后台消息
// ----------------------------------------------------------
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print('📩 处理后台消息: ${message.notification?.title}');
}

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

// ----------------------------------------------------------
// 🚀 主函数
// ----------------------------------------------------------
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ✅ 初始化 Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // ✅ 注册后台消息处理器
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // ✅ 初始化本地通知
  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');
  const InitializationSettings initializationSettings =
      InitializationSettings(android: initializationSettingsAndroid);
  await flutterLocalNotificationsPlugin.initialize(initializationSettings);

  // ✅ 请求通知权限
  final messaging = FirebaseMessaging.instance;
  NotificationSettings settings = await messaging.requestPermission();
  print('🔔 通知权限状态: ${settings.authorizationStatus}');

  // ✅ 打印 FCM Token（用于测试）
  String? token = await messaging.getToken();
  print('📱 当前设备 FCM Token: $token');

  // ✅ 监听前台推送
  FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
    print('📩 收到前台消息: ${message.notification?.title}');
    if (message.notification != null) {
      print('通知内容: ${message.notification?.body}');

      // 🔔 显示系统通知
      const AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
        'high_importance_channel', // 通道 ID
        'High Importance Notifications', // 通道名称
        importance: Importance.max,
        priority: Priority.high,
        ticker: 'ticker',
      );
      const NotificationDetails platformChannelSpecifics =
          NotificationDetails(android: androidPlatformChannelSpecifics);

      await flutterLocalNotificationsPlugin.show(
        0,
        message.notification!.title,
        message.notification!.body,
        platformChannelSpecifics,
      );
    }
  });

  // ✅ 监听用户点击通知时的行为
  FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
    print('🚀 用户点击了通知: ${message.notification?.title}');
  });

  // ✅ 初始化相机
  final cameras = await availableCameras();
  final firstCamera = cameras.first;

  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: TakePictureScreen(camera: firstCamera),
    ),
  );
}

// ----------------------------------------------------------
// 📷 拍照主界面
// ----------------------------------------------------------
class TakePictureScreen extends StatefulWidget {
  final CameraDescription camera;
  const TakePictureScreen({super.key, required this.camera});

  @override
  TakePictureScreenState createState() => TakePictureScreenState();
}

class TakePictureScreenState extends State<TakePictureScreen> {
  late CameraController _controller;
  late Future<void> _initializeControllerFuture;

  @override
  void initState() {
    super.initState();
    _controller = CameraController(widget.camera, ResolutionPreset.medium);
    _initializeControllerFuture = _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Take a Picture')),
      body: FutureBuilder<void>(
        future: _initializeControllerFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return CameraPreview(_controller);
          } else {
            return const Center(child: CircularProgressIndicator());
          }
        },
      ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.camera_alt),
        onPressed: () async {
          try {
            await _initializeControllerFuture;
            final image = await _controller.takePicture();

            if (!context.mounted) return;

            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => DisplayPictureScreen(imagePath: image.path),
              ),
            );
          } catch (e) {
            print('❌ 拍照错误: $e');
          }
        },
      ),
    );
  }
}

// ----------------------------------------------------------
// ☁️ 上传图片 & 人脸检测界面
// ----------------------------------------------------------
class DisplayPictureScreen extends StatefulWidget {
  final String imagePath;
  const DisplayPictureScreen({super.key, required this.imagePath});

  @override
  State<DisplayPictureScreen> createState() => _DisplayPictureScreenState();
}

class _DisplayPictureScreenState extends State<DisplayPictureScreen> {
  bool _uploading = false;

  Future<void> _uploadAndDetect() async {
    setState(() => _uploading = true);

    try {
      final file = File(widget.imagePath);

      // ---------- 上传到 Firebase Storage ----------
      final ref = FirebaseStorage.instance
          .ref()
          .child('uploads/${DateTime.now().millisecondsSinceEpoch}.jpg');
      await ref.putFile(file);
      final downloadUrl = await ref.getDownloadURL();

      print('✅ 图片已上传: $downloadUrl');

      // ---------- 人脸检测 ----------
      final options = FaceDetectorOptions(
        enableContours: true,
        enableClassification: true,
      );
      final faceDetector = FaceDetector(options: options);
      final inputImage = InputImage.fromFile(file);
      final faces = await faceDetector.processImage(inputImage);
      await faceDetector.close();

      final hasFace = faces.isNotEmpty;

      // ---------- 显示 Snackbar ----------
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(hasFace
                ? '✅ 检测到人脸！'
                : '❌ 没检测到人脸。'),
          ),
        );
      }
    } catch (e) {
      print('❌ 错误: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('上传或检测失败: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Display the Picture')),
      body: Stack(
        children: [
          Center(child: Image.file(File(widget.imagePath))),
          if (_uploading)
            const Center(child: CircularProgressIndicator()),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _uploading ? null : _uploadAndDetect,
        label: const Text('Upload & Detect'),
        icon: const Icon(Icons.cloud_upload),
      ),
    );
  }
}
