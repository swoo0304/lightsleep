import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
// TODO: 프로젝트 이름에 맞게 경로나 파일명을 확인하세요. (예: lightsleep/firebase_options.dart)
import 'package:lightsleep/firebase_options.dart';

// 💡 앱의 네 가지 탭을 관리할 메인 스크린을 가져옵니다.
import 'main_screen.dart';


void main() async { // 1. main 함수를 반드시 비동기(async)로 선언합니다.

  // Flutter 엔진과 바인딩을 초기화합니다.
  WidgetsFlutterBinding.ensureInitialized();

  // 2. Firebase를 초기화합니다.
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 3. 앱을 실행합니다.
  runApp(const MyApp());
}


class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '스마트 수면 관리 앱', // 앱 제목 설정
      debugShowCheckedModeBanner: false, // 오른쪽 상단 DEBUG 배지 제거

      theme: ThemeData(
        // 앱의 주요 색상 테마 설정
        primarySwatch: Colors.blue,
        // 앱 전반의 배경색을 디자인에 맞춰 설정할 수 있습니다.
        scaffoldBackgroundColor: Colors.white,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        useMaterial3: true, // 최신 디자인 적용 (선택 사항)
      ),

      // 앱이 시작될 때 MainScreen을 홈으로 설정하여 탭 바를 보여줍니다.
      home: const MainScreen(),
    );
  }
}