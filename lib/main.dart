// lib/main.dart

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
// TODO: 프로젝트 이름에 맞게 경로나 파일명을 확인하세요. (예: lightsleep/firebase_options.dart)
import 'package:lightsleep/firebase_options.dart';

// 💡 앱의 네 가지 탭을 관리할 메인 스크린을 가져옵니다.
import 'main_screen.dart';

// ... 기존 임포트 ...
import 'alarm_service.dart'; // ✅ 알람 서비스 임포트

import 'sleep_tracker_page.dart'; // SleepTrackerPage가 포함된 MyApp 확인

import 'sleep_data_page.dart';

// 💡 날짜 포맷팅 초기화를 위해 필요합니다!
import 'package:intl/date_symbol_data_local.dart';

void main() async {
  // 1. Flutter 엔진과 바인딩을 초기화합니다.
  WidgetsFlutterBinding.ensureInitialized();

  // 2. Firebase를 초기화합니다.
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // ✅ 알람 서비스 초기화
  await AlarmService.initialize();

  // 💡 [수정 필요]: LocaleDataException 오류 해결을 위해 추가합니다.
  // 한국어(ko) 로케일 데이터를 초기화합니다.
  await initializeDateFormatting('ko', null);

  // 3. 앱을 실행합니다.
  runApp(const MyApp());
}


class MyApp extends StatelessWidget {
// ... (MyApp 클래스는 그대로 유지)
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '스마트 수면 관리 앱',
      debugShowCheckedModeBanner: false,

      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: Colors.white,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        useMaterial3: true,
      ),
      home: const MainScreen(),
    );
  }
}