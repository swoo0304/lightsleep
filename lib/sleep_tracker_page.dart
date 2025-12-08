import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'alarm_service.dart';
import 'package:firebase_database/firebase_database.dart';

// UI 통일을 위한 테마 색상 및 크기 상수
// MaterialColor로 선언하여 .shade 접근자를 사용할 수 있도록 수정
const MaterialColor kPrimaryColor = Colors.indigo;
const double kCardRadius = 20.0;
const double kButtonRadius = 15.0;

class SleepTrackerPage extends StatefulWidget {
  const SleepTrackerPage({super.key});

  @override
  State<SleepTrackerPage> createState() => _SleepTrackerPageState();
}

class _SleepTrackerPageState extends State<SleepTrackerPage> {
  // 💡 상태 변수
  TimeOfDay _bedTime = const TimeOfDay(hour: 23, minute: 0);
  TimeOfDay _wakeUpTime = const TimeOfDay(hour: 8, minute: 0);
  bool _isTracking = false;
  bool _isBedtimeAlarmEnabled = false;
  bool _isWakeUpAlarmEnabled = false;

  // Firebase Realtime Database 참조
  final DatabaseReference _modeRef = FirebaseDatabase.instance.ref('control/mode');


  @override
  void initState() {
    super.initState();
    _checkInitialAlarmState();
    _listenToControlMode(); // 수면 트래킹 상태 모니터링
  }

  // Firebase 'control/mode' 값 변화를 실시간으로 모니터링
  void _listenToControlMode() {
    _modeRef.onValue.listen((event) {
      if (event.snapshot.exists && event.snapshot.value is num) {
        int mode = (event.snapshot.value as num).toInt();
        // mode 2: 트래킹 중, mode 0: 트래킹 중단
        final newTrackingState = mode == 2;
        if (_isTracking != newTrackingState) {
          setState(() {
            _isTracking = newTrackingState;
          });
          // 외부 변화에 대한 사용자 알림
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                newTrackingState
                    ? '외부에서 트래킹 모드가 시작되었습니다 (모드 2).'
                    : '외부에서 트래킹 모드가 중단되었습니다 (모드 0).',
              ),
              duration: const Duration(seconds: 2),
            ),
          );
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

    // 알람이 활성화되어 있으면, 현재 설정된 시간에 맞춰 다음 알람을 다시 예약합니다.
    if (_isBedtimeAlarmEnabled) _scheduleBedtimeAlarm(_bedTime);
    if (_isWakeUpAlarmEnabled) _scheduleWakeUpAlarm(_wakeUpTime);
  }

  // 💡 알람이 울릴 정확한 다음 DateTime을 계산하는 헬퍼 함수
  DateTime _getNextAlarmDateTime(TimeOfDay timeOfDay) {
    final now = DateTime.now();
    DateTime scheduledTime = DateTime(
      now.year,
      now.month,
      now.day,
      timeOfDay.hour,
      timeOfDay.minute,
    );

    // 오늘 시간이 지났다면 다음 날로 설정
    if (scheduledTime.isBefore(now)) {
      scheduledTime = scheduledTime.add(const Duration(days: 1));
    }

    return scheduledTime;
  }

  // 🚀 Realtime Database의 control/mode 값을 업데이트하는 핵심 함수
  Future<void> _toggleSleepTracking(bool startTracking) async {
    // 수면 시작: mode 2, 수면 종료: mode 0
    int newMode = startTracking ? 2 : 0;

    try {
      await _modeRef.set(newMode);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              startTracking
                  ? '수면 트래킹 시작 요청 (모드 2). 데이터는 tes5에 저장됩니다.'
                  : '수면 트래킹 종료 요청 (모드 0).'
          ),
          duration: const Duration(seconds: 2),
        ),
      );

    } catch (e) {
      print('Firebase DB 업데이트 오류: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Firebase 데이터베이스 업데이트 중 오류가 발생했습니다.')),
      );
    }
  }


  // 💡 취침 알람 예약/해제 및 시간 선택 함수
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
    final nextAlarmTime = _getNextAlarmDateTime(bedTime);
    AlarmService.scheduleAlarm(
      id: AlarmService.bedtimeAlarmId,
      dateTime: nextAlarmTime,
    );
  }

  // 💡 기상 알람 예약/해제 및 시간 선택 함수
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
    final nextAlarmTime = _getNextAlarmDateTime(wakeUpTime);
    AlarmService.scheduleAlarm(
      id: AlarmService.wakeupAlarmId,
      dateTime: nextAlarmTime,
    );
  }

  // 시간 선택 다이얼로그
  Future<void> _selectTime(BuildContext context, bool isBedTime) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: isBedTime ? _bedTime : _wakeUpTime,
      helpText: isBedTime ? '취침 시간을 선택하세요' : '기상 시간을 선택하세요',
      builder: (context, child) {
        // UI 통일을 위해 showTimePicker의 테마 색상 변경
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: ColorScheme.light(
              primary: kPrimaryColor, // 헤더 배경색
              onPrimary: Colors.white, // 헤더 텍스트/아이콘 색상
              surface: Colors.white,
              onSurface: Colors.black, // 다이얼 텍스트 색상
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: kPrimaryColor, // OK, Cancel 버튼 색상
              ),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        if (isBedTime) {
          _bedTime = picked;
        } else {
          _wakeUpTime = picked;
        }
      });
      // 시간 선택 후 알람이 활성화되어 있으면 즉시 재예약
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
        backgroundColor: kPrimaryColor, // UI 통일 적용
        foregroundColor: Colors.white, // UI 통일 적용
        elevation: 4,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. 취침 시간 설정 카드
            _buildTimeCard(
              title: '취침 시간',
              icon: FontAwesomeIcons.solidMoon, // Solid icon으로 변경
              time: _bedTime.format(context),
              onTap: () => _selectTime(context, true),
            ),
            const SizedBox(height: 20),

            // 2. 기상 시간 설정 카드
            _buildTimeCard(
              title: '기상 시간',
              icon: FontAwesomeIcons.solidSun, // Solid icon으로 변경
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
                // 상태에 따라 색상 명확하게 구분 (시작: Accent, 종료: Red)
                backgroundColor: _isTracking ? Colors.red.shade600 : kPrimaryColor.shade400,
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(kButtonRadius), // UI 통일 적용
                ),
                elevation: 6,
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
                _isTracking ? '현재 수면 트래킹 중입니다 (모드 2).' : '트래킹이 중단되었습니다 (모드 0).',
                style: TextStyle(
                  color: _isTracking ? kPrimaryColor.shade700 : Colors.grey.shade600, // UI 통일 적용
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 💡 시간 선택 카드 위젯 (Card 디자인으로 변경하여 UI 통일)
  Widget _buildTimeCard({
    required String title,
    required IconData icon,
    required String time,
    required VoidCallback onTap,
  }) {
    return Card( // Container에서 Card로 변경
      elevation: 6, // 그림자 추가
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kCardRadius), // UI 통일 적용
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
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
                    FaIcon(icon, size: 24, color: kPrimaryColor), // UI 통일 적용
                    const SizedBox(width: 15),
                    Text(
                      time,
                      style: const TextStyle(
                        fontSize: 28, // 텍스트 크기 증가
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            IconButton(
              // 아이콘을 시간 설정에 더 적합한 시계 아이콘으로 변경 (FontAwesomeIcons.plus 대신)
              icon: const FaIcon(FontAwesomeIcons.solidClock, color: kPrimaryColor, size: 28),
              onPressed: onTap,
            ),
          ],
        ),
      ),
    );
  }

  // 💡 스위치 타일 위젯
  Widget _buildSwitchTile({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 8.0),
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
            activeColor: kPrimaryColor.shade400, // UI 통일 적용
          ),
        ],
      ),
    );
  }
}