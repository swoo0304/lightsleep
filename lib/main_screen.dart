// main_screen.dart

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import 'sleep_tracker_page.dart';
// 💡 수정: 클래스 이름이 SensorDataPage로 변경되었으므로, 해당 클래스를 참조합니다.
import 'sleep_data_page.dart'; // 파일 임포트는 그대로 유지

import 'profile_page.dart';
import 'light_control_page.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  // 💡 페이지 목록을 별도의 리스트로 정의하여 가독성 높이기
  static const List<Widget> _widgetOptions = <Widget>[
    // 1. 조명 제어 페이지
    LightControlPage(),
    // 2. 수면 트래커
    SleepTrackerPage(),
    // 3. 수면 기록 및 통계 (클래스 이름 수정: SleepDataPage -> SensorDataPage)
    // 이전 응답에서 클래스명을 SensorDataPage로 변경했습니다.
    SleepDataPage(),
    // 4. 프로필
    ProfilePage(
      userName: '방문자',
      userEmail: 'guest@lightsleep.com',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        body: TabBarView(
          // 💡 수정: TabBarView의 children에 정의된 _widgetOptions 리스트를 사용합니다.
          children: _widgetOptions,
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.3),
                blurRadius: 5,
                offset: const Offset(0, -1),
              ),
            ],
          ),
          child: const TabBar(
            labelColor: Colors.blue,
            unselectedLabelColor: Colors.grey,
            indicatorColor: Colors.transparent,
            tabs: [
              // 1. 조명 제어 탭
              Tab(
                icon: FaIcon(FontAwesomeIcons.lightbulb, size: 22),
                text: '조명',
              ),
              // 2. 트래커 탭
              Tab(
                icon: FaIcon(FontAwesomeIcons.bed, size: 22),
                text: '트래커',
              ),
              // 3. 데이터 탭
              Tab(
                icon: FaIcon(FontAwesomeIcons.chartLine, size: 22),
                text: '데이터',
              ),
              // 4. 프로필 탭
              Tab(
                icon: FaIcon(FontAwesomeIcons.user, size: 22),
                text: '주간 분석',
              ),
            ],
          ),
        ),
      ),
    );
  }
}