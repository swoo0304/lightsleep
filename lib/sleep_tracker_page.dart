import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class SleepTrackerPage extends StatefulWidget {
  const SleepTrackerPage({super.key});

  @override
  State<SleepTrackerPage> createState() => _SleepTrackerPageState();
}

class _SleepTrackerPageState extends State<SleepTrackerPage> {
  // 💡 상태 변수
  // 임시로 시간을 문자열로 설정했습니다. (나중에 DateTime 객체로 변경 가능)
  String _bedTime = '10:30 PM';
  String _wakeUpTime = '7:30 AM';
  bool _isTracking = false; // 수면 트래킹 시작/종료 상태

  // 💡 취침 시간 선택 함수 (TimePicker를 표시)
  void _selectBedTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked != null) {
      setState(() {
        // 선택된 시간을 문자열로 포맷 (임시)
        _bedTime = picked.format(context);
      });
    }
  }

  // 💡 기상 시간 선택 함수 (TimePicker를 표시)
  void _selectWakeUpTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked != null) {
      setState(() {
        // 선택된 시간을 문자열로 포맷 (임시)
        _wakeUpTime = picked.format(context);
      });
    }
  }

  // 💡 수면 트래킹 시작/종료 함수
  void _toggleTracking() {
    setState(() {
      _isTracking = !_isTracking;
    });
    // TODO: 여기에 Firebase에 수면 시작/종료 시간을 기록하는 로직 추가
    print('Sleep Tracking Toggled: $_isTracking');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('수면 트래커'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ------------------------------------
            // 1. 취침 시간 설정 카드
            // ------------------------------------
            _buildTimeCard(
              title: '취침 시간',
              icon: FontAwesomeIcons.moon,
              time: _bedTime,
              onTap: _selectBedTime,
            ),
            const SizedBox(height: 20),

            // ------------------------------------
            // 2. 기상 시간 설정 카드
            // ------------------------------------
            _buildTimeCard(
              title: '기상 시간',
              icon: FontAwesomeIcons.sun,
              time: _wakeUpTime,
              onTap: _selectWakeUpTime,
            ),
            const SizedBox(height: 50),

            // ------------------------------------
            // 3. 수면 시작/종료 버튼
            // ------------------------------------
            ElevatedButton(
              onPressed: _toggleTracking,
              style: ElevatedButton.styleFrom(
                backgroundColor: _isTracking ? Colors.red : Colors.blue,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                _isTracking ? '수면 종료' : '수면 시작',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 💡 시간 설정을 위한 재사용 가능한 카드 위젯
  Widget _buildTimeCard({
    required String title,
    required IconData icon,
    required String time,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  FaIcon(icon, size: 20, color: Colors.blue),
                  const SizedBox(width: 10),
                  Text(
                    time,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
          // 시간 변경 버튼 (+)
          IconButton(
            icon: const FaIcon(FontAwesomeIcons.plus, color: Colors.blue),
            onPressed: onTap,
          ),
        ],
      ),
    );
  }
}