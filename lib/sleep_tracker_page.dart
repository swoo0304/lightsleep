// lib/sleep_tracker_page.dart

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'alarm_service.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';

class SleepTrackerPage extends StatefulWidget {
  const SleepTrackerPage({super.key});

  @override
  State<SleepTrackerPage> createState() => _SleepTrackerPageState();
}

class _SleepTrackerPageState extends State<SleepTrackerPage> {
  // 💡 상태 변수 (스크린샷 기반 초기값)
  TimeOfDay _bedTime = const TimeOfDay(hour: 23, minute: 0);
  TimeOfDay _wakeUpTime = const TimeOfDay(hour: 8, minute: 0);
  bool _isTracking = false;
  bool _isBedtimeAlarmEnabled = false;
  bool _isWakeUpAlarmEnabled = false;

  // 💡 _currentSleepSessionKey 변수 제거됨. (DB에서 직접 최신 세션을 찾으므로 불필요)

  // Firebase Realtime Database 참조
  final DatabaseReference _modeRef = FirebaseDatabase.instance.ref('control/mode');


  @override
  void initState() {
    super.initState();
    _checkInitialAlarmState();
    _listenToControlMode(); // 수면 트래킹 상태 모니터링 추가
  }

  // Firebase 'control/mode' 값 변화를 실시간으로 모니터링
  void _listenToControlMode() {
    _modeRef.onValue.listen((event) {
      if (event.snapshot.exists && event.snapshot.value is num) {
        int mode = (event.snapshot.value as num).toInt();
        // mode 2: 트래킹 중, mode 0: 트래킹 중단 (사용자 정의 모드)
        final newTrackingState = mode == 2;
        if (_isTracking != newTrackingState) {
          setState(() {
            _isTracking = newTrackingState;
          });
          // 선택 사항: 외부 변화에 대한 사용자 알림
          if (newTrackingState) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('트래킹 모드가 Firebase에 의해 시작되었습니다 (모드 2).')),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('트래킹 모드가 Firebase에 의해 중단되었습니다 (모드 0).')),
            );
          }
        }
      }
    });
  }

  // 초기 알람 상태 확인 로직
  Future<void> _checkInitialAlarmState() async {
    final isBedtimeScheduled = await AlarmService.isAlarmScheduled(AlarmService.bedtimeAlarmId);
    final isWakeupScheduled = await AlarmService.isAlarmScheduled(AlarmService.wakeupAlarmId);

    setState(() {
      _isBedtimeAlarmEnabled = isBedtimeScheduled;
      _isWakeUpAlarmEnabled = isWakeupScheduled;
    });

    if (_isBedtimeAlarmEnabled) _scheduleBedtimeAlarm(_bedTime);
    if (_isWakeUpAlarmEnabled) _scheduleWakeUpAlarm(_wakeUpTime);
  }

  // 🚀 Realtime Database의 control/mode 값을 업데이트하는 핵심 함수 (currentSession 제거)
  Future<void> _toggleSleepTracking(bool startTracking) async {
    // 수면 시작: mode 2, 수면 종료: mode 0
    int newMode = startTracking ? 2 : 0;

    try {
      // 1. control/mode 노드만 업데이트합니다. (currentSession 로직 완전 제거)
      await _modeRef.set(newMode);

      // 2. UI 상태 업데이트 (DB 리스너에 의해 업데이트되지만, 즉각적인 피드백을 위해 수동 업데이트 가능)
      setState(() {
        _isTracking = startTracking;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                startTracking
                    ? '수면 트래킹 시작 (모드 2). 데이터는 tes5에 저장됩니다.'
                    : '수면 트래킹 종료 (모드 0).'
            )
        ),
      );

    } catch (e) {
      print('Firebase DB 업데이트 오류: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Firebase 데이터베이스 업데이트 중 오류가 발생했습니다.')),
      );
    }
  }


  // 💡 알람 예약/해제 및 시간 선택 함수 (기존 코드 유지)
  void _toggleBedtimeAlarm(bool newValue) async {
    if (newValue) {
      bool granted = await AlarmService.requestExactAlarmPermission();
      if (!granted) return;
      setState(() => _isBedtimeAlarmEnabled = true);
      AlarmService.cancelAlarm(AlarmService.bedtimeAlarmId);
      _scheduleBedtimeAlarm(_bedTime);
    } else {
      setState(() => _isBedtimeAlarmEnabled = false);
      AlarmService.cancelAlarm(AlarmService.bedtimeAlarmId);
    }
  }

  void _scheduleBedtimeAlarm(TimeOfDay bedTime) {
    AlarmService.scheduleAlarm(
      id: AlarmService.bedtimeAlarmId,
      timeOfDay: bedTime,
    );
  }

  void _toggleWakeUpAlarm(bool newValue) async {
    if (newValue) {
      bool granted = await AlarmService.requestExactAlarmPermission();
      if (!granted) return;
      setState(() => _isWakeUpAlarmEnabled = true);
      AlarmService.cancelAlarm(AlarmService.wakeupAlarmId);
      _scheduleWakeUpAlarm(_wakeUpTime);
    } else {
      setState(() => _isWakeUpAlarmEnabled = false);
      AlarmService.cancelAlarm(AlarmService.wakeupAlarmId);
    }
  }

  void _scheduleWakeUpAlarm(TimeOfDay wakeUpTime) {
    AlarmService.scheduleAlarm(
      id: AlarmService.wakeupAlarmId,
      timeOfDay: wakeUpTime,
    );
  }

  Future<void> _selectTime(BuildContext context, bool isBedTime) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: isBedTime ? _bedTime : _wakeUpTime,
      helpText: isBedTime ? '취침 시간을 선택하세요' : '기상 시간을 선택하세요',
    );
    if (picked != null) {
      setState(() {
        if (isBedTime) {
          _bedTime = picked;
        } else {
          _wakeUpTime = picked;
        }
      });
      if (isBedTime && _isBedtimeAlarmEnabled) {
        AlarmService.cancelAlarm(AlarmService.bedtimeAlarmId);
        _scheduleBedtimeAlarm(_bedTime);
      }
      if (!isBedTime && _isWakeUpAlarmEnabled) {
        AlarmService.cancelAlarm(AlarmService.wakeupAlarmId);
        _scheduleWakeUpAlarm(_wakeUpTime);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('수면 트래커'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. 취침 시간 설정 카드
            _buildTimeCard(
              title: '취침 시간',
              icon: FontAwesomeIcons.moon,
              time: _bedTime.format(context),
              onTap: () => _selectTime(context, true),
            ),
            const SizedBox(height: 20),

            // 2. 기상 시간 설정 카드
            _buildTimeCard(
              title: '기상 시간',
              icon: FontAwesomeIcons.sun,
              time: _wakeUpTime.format(context),
              onTap: () => _selectTime(context, false),
            ),

            const SizedBox(height: 40),

            // 3. 취침 시간 알림 스위치
            _buildSwitchTile(
              title: '취침 시간 알림 받기',
              value: _isBedtimeAlarmEnabled,
              onChanged: _toggleBedtimeAlarm,
            ),

            // 4. 기상 시간 알림 스위치
            const Divider(height: 1, thickness: 0.5),
            _buildSwitchTile(
              title: '기상 시간 알림 받기',
              value: _isWakeUpAlarmEnabled,
              onChanged: _toggleWakeUpAlarm,
            ),

            const SizedBox(height: 40),

            // 5. 수면 시작/종료 버튼 (DB 로직 연결)
            ElevatedButton(
              onPressed: () => _toggleSleepTracking(!_isTracking),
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

            const SizedBox(height: 20),
            Center(
              child: Text(
                _isTracking ? '현재 수면 트래킹 중입니다.' : '트래킹이 중단되었습니다.',
                style: TextStyle(
                  color: _isTracking ? Colors.blue.shade700 : Colors.grey.shade600,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 💡 _buildTimeCard 위젯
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
          IconButton(
            icon: const FaIcon(FontAwesomeIcons.plus, color: Colors.blue),
            onPressed: onTap,
          ),
        ],
      ),
    );
  }

  // 💡 _buildSwitchTile 위젯
  Widget _buildSwitchTile({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: Colors.blue,
          ),
        ],
      ),
    );
  }
}