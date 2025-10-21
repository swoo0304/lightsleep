import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
// import 'package:firebase_auth/firebase_auth.dart'; // 로그인 기능 구현 시 주석 해제

class ProfilePage extends StatefulWidget {
  // ✅ 생성자로 사용자 정보 (String)를 받도록 변경
  final String userName;
  final String userEmail;

  const ProfilePage({
    super.key,
    required this.userName,
    required this.userEmail,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {

  // 💡 로그아웃 함수 (임시 로직)
  Future<void> _signOut() async {
    // TODO: 나중에 await FirebaseAuth.instance.signOut(); 로직 추가

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('로그아웃 기능이 준비 중입니다.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('프로필 및 설정'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. 사용자 정보 카드
            _buildUserInfoCard(context),

            const SizedBox(height: 30),

            // 2. 일반 설정 목록
            const Text(
              '일반 설정',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 10),

            _buildSettingsList(),

            const SizedBox(height: 30),

            // 3. 로그아웃 버튼
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _signOut,
                icon: const FaIcon(FontAwesomeIcons.rightFromBracket, size: 20),
                label: const Text('로그아웃', style: TextStyle(fontSize: 18)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade400,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 💡 사용자 정보를 보여주는 카드 위젯
  Widget _buildUserInfoCard(BuildContext context) {
    return Card(
      elevation: 5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 35,
              backgroundColor: Colors.blue,
              child: FaIcon(FontAwesomeIcons.user, color: Colors.white, size: 30),
            ),
            const SizedBox(width: 15),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.userName, // ✅ 위젯의 userName 사용
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.userEmail, // ✅ 위젯의 userEmail 사용
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
            const Spacer(),
            IconButton(
              icon: const FaIcon(FontAwesomeIcons.penToSquare, size: 20, color: Colors.blue),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('프로필 편집 기능이 준비 중입니다.')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // 💡 설정 목록을 보여주는 위젯
  Widget _buildSettingsList() {
    return Column(
      children: [
        _buildSettingsItem(
          icon: FontAwesomeIcons.bell,
          title: '알람 설정',
          onTap: () {},
        ),
        _buildSettingsItem(
          icon: FontAwesomeIcons.chartSimple,
          title: '데이터 백업',
          onTap: () {},
        ),
        _buildSettingsItem(
          icon: FontAwesomeIcons.shieldHalved,
          title: '개인정보 보호',
          onTap: () {},
        ),
        _buildSettingsItem(
          icon: FontAwesomeIcons.circleInfo,
          title: '버전 정보',
          onTap: () {
            showAboutDialog(
                context: context,
                applicationName: '스마트 수면 관리 앱',
                applicationVersion: '1.0.0',
                children: [const Text('개발자 정보 및 라이선스 정보가 표시됩니다.')]
            );
          },
        ),
      ],
    );
  }

  // 💡 단일 설정 항목 리스트 타일 위젯
  Widget _buildSettingsItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: FaIcon(icon, color: Colors.blue.shade600),
      title: Text(title),
      trailing: const FaIcon(FontAwesomeIcons.chevronRight, size: 16, color: Colors.grey),
      onTap: onTap,
    );
  }
}