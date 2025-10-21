import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import 'sleep_tracker_page.dart';
import 'sleep_data_page.dart';
import 'profile_page.dart';
import 'light_control_page.dart'; // LightControlPage 임포트 확인

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4, // 탭 개수 유지
      child: Scaffold(
        body: TabBarView(
          children: [
            // ✅ 1. 조명 제어 페이지 (첫 번째)
            const LightControlPage(),

            // 2. 수면 트래커 (두 번째)
            const SleepTrackerPage(),

            // 3. 수면 기록 및 통계 (세 번째)
            const SleepDataPage(),

            // 4. 프로필 (네 번째)
            const ProfilePage(
              userName: '방문자',
              userEmail: 'guest@lightsleep.com',
            ),
          ],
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
              // ✅ 조명 제어 탭 (첫 번째)
              Tab(
                icon: FaIcon(FontAwesomeIcons.lightbulb, size: 22),
                text: '조명',
              ),
              // 2. 트래커 탭 (두 번째)
              Tab(
                icon: FaIcon(FontAwesomeIcons.bed, size: 22),
                text: '트래커',
              ),
              // 3. 데이터 탭 (세 번째)
              Tab(
                icon: FaIcon(FontAwesomeIcons.chartLine, size: 22),
                text: '데이터',
              ),
              // 4. 프로필 탭 (네 번째)
              Tab(
                icon: FaIcon(FontAwesomeIcons.user, size: 22),
                text: '프로필',
              ),
            ],
          ),
        ),
      ),
    );
  }
}