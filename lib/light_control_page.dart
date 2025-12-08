import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'dart:async'; // 💡 Timer 사용을 위한 import

class LightControlPage extends StatefulWidget {
  const LightControlPage({super.key});

  @override
  State<LightControlPage> createState() => _LightControlPageState();
}

class _LightControlPageState extends State<LightControlPage> {
  // 💡 조명 제어 상태 변수
  double _brightnessValue = 0.5;
  bool _isLightOn = false;
  int _currentMode = 0; // 0: 자동, 1: 수동

  // ✅ 예약 설정 상태 변수
  String _scheduleTime = '07:00'; // HH:mm 형식
  int _scheduleBrightnessInt = 200; // 목표 밝기 (0~255), 0이면 끄기
  bool _isScheduleActive = false; // 예약 활성화 상태 (토글 스위치)

  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref('control');
  final List<String> _modeNames = ['자동 모드', '수동 모드'];

  // 💡 앱 내 예약 타이머
  Timer? _scheduleTimer;


  @override
  void initState() {
    super.initState();
    _listenToLightStatus();
  }

  @override
  void dispose() {
    // 💡 위젯이 사라질 때 타이머를 반드시 취소해야 메모리 누수를 방지할 수 있습니다.
    _scheduleTimer?.cancel();
    super.dispose();
  }


  // ✅ RTDB의 상태를 실시간으로 구독하는 리스너
  void _listenToLightStatus() {
    // 1. '/control/LED' (밝기) 경로 구독
    _dbRef.child('LED').onValue.listen((event) {
      final data = event.snapshot.value;
      if (data != null && data is int) {
        setState(() {
          _brightnessValue = (data / 255.0).clamp(0.0, 1.0);
          _isLightOn = data > 0;
        });
      }
    });

    // 2. '/control/mode' 경로 구독
    _dbRef.child('mode').onValue.listen((event) {
      final data = event.snapshot.value;
      if (data != null && data is int) {
        setState(() {
          _currentMode = data.clamp(0, 1);
        });
      }
    });

    // 3. '/control/schedule' 예약 상태 구독 및 타이머 재설정
    _dbRef.child('schedule').onValue.listen((event) {
      final data = event.snapshot.value;
      if (data != null && data is Map) {
        setState(() {
          _scheduleTime = data['time'] as String? ?? '07:00';
          _scheduleBrightnessInt = data['brightness'] as int? ?? 200;
          _isScheduleActive = data['isActive'] as bool? ?? false;
        });
        // 💡 Firebase 데이터가 업데이트될 때마다 타이머를 재설정합니다.
        _setInternalScheduleTimer();
      }
    });
  }


  // 💡 전원 버튼 토글 함수
  void _togglePower() async {
    // 수동 모드일 때만 전원 제어 허용
    if (_currentMode == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('수동 모드에서만 조명을 직접 제어할 수 있습니다.')),
      );
      return;
    }

    if (_isLightOn) {
      await _dbRef.child('LED').set(0);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('조명 껐습니다 (밝기 0)')),
      );
    } else {
      int targetBrightness = (_brightnessValue * 255).round();
      if (targetBrightness <= 5) {
        targetBrightness = 50;
      }

      await _dbRef.child('LED').set(targetBrightness);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('조명 켰습니다.')),
      );
    }
  }


  // 💡 밝기 슬라이더 값 변경 함수
  void _onBrightnessChanged(double newValue) async {
    // 수동 모드일 때만 밝기 제어 허용
    if (_currentMode == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('수동 모드에서만 밝기를 직접 제어할 수 있습니다.')),
      );
      return;
    }

    setState(() {
      _brightnessValue = newValue;
      _isLightOn = newValue > 0;
    });

    int brightnessInt = (newValue * 255).round();

    try {
      await _dbRef.child('LED').set(brightnessInt);
    } catch (e) {
      if (mounted) {
        print('밝기 제어 실패: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('밝기 제어 실패: $e')),
        );
      }
    }
  }

  // ✅ 모드 토글 함수 (0: 자동, 1: 수동)
  void _toggleMode(int newMode) async {
    if (_currentMode == newMode) return;

    try {
      await _dbRef.child('mode').set(newMode);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(newMode == 0 ? '자동 모드로 설정되었습니다.' : '수동 모드로 설정되었습니다.')),
        );
      }
    } catch (e) {
      if (mounted) {
        print('모드 변경 실패: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('모드 변경 실패: $e')),
        );
      }
    }
  }

  // ===============================================
  // ✅ 예약 설정 기능 (앱 내 타이머를 포함하도록 수정)
  // ===============================================

  // 💡 예약된 시간이 될 때 실행되는 함수
  void _executeSchedule() async {
    if (!_isScheduleActive) return;

    try {
      // 1. LED 밝기 업데이트
      await _dbRef.child('LED').set(_scheduleBrightnessInt);

      // 2. 모드를 수동(1)으로 전환 (예약 실행 후 수동 제어를 위해)
      await _dbRef.child('mode').set(1);

      if (mounted) {
        String action = _scheduleBrightnessInt == 0 ? '꺼졌습니다' : '켜졌습니다 (${_scheduleBrightnessInt})';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('💡 예약 시간(${_scheduleTime})이 되어 조명이 $action.')),
        );
      }
    } catch (e) {
      if (mounted) {
        print('예약 실행 실패: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('예약 실행 중 오류 발생: $e')),
        );
      }
    }

    // 💡 예약 실행 후, 다음 날 같은 시간에 다시 타이머를 설정합니다.
    _setInternalScheduleTimer();
  }


  // 💡 예약된 시간을 계산하고 타이머를 설정하는 핵심 로직
  void _setInternalScheduleTimer() {
    // 기존 타이머가 있다면 취소합니다.
    _scheduleTimer?.cancel();

    if (!_isScheduleActive) {
      return;
    }

    try {
      final now = DateTime.now();
      final parts = _scheduleTime.split(':');
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);

      // 오늘 예약 시간
      var scheduledDateTime = DateTime(
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );

      // 현재 시각보다 이전이라면, 다음 날로 설정합니다. (시차 보정)
      if (scheduledDateTime.isBefore(now)) {
        scheduledDateTime = scheduledDateTime.add(const Duration(days: 1));
      }

      // 예약 실행까지 남은 시간 계산
      final durationUntilExecution = scheduledDateTime.difference(now);

      if (durationUntilExecution.isNegative) {
        // 이미 지났다면 다음 날로 설정되어 durationUntilExecution은 항상 양수여야 합니다.
        // 예외 상황 발생 시 다음 날로 재설정합니다.
        print("Duration calculation error, setting timer for next day.");
        scheduledDateTime = scheduledDateTime.add(const Duration(days: 1));
        final nextDuration = scheduledDateTime.difference(now);

        _scheduleTimer = Timer(nextDuration, _executeSchedule);
        print('✅ 예약 타이머 설정 완료 (다음 날): $scheduledDateTime');
      } else {
        // 타이머 설정
        _scheduleTimer = Timer(durationUntilExecution, _executeSchedule);
        print('✅ 예약 타이머 설정 완료: $scheduledDateTime');
      }

    } catch (e) {
      print('예약 타이머 설정 실패: $e');
    }
  }


  // ✅ 예약 설정을 저장하는 함수 (Firebase에 예약 정보를 저장하고, 앱 내 타이머를 설정)
  void _saveSchedule() async {
    try {
      // Firebase에 저장할 Map 데이터
      await _dbRef.child('schedule').set({
        'time': _scheduleTime,
        'brightness': _scheduleBrightnessInt, // 0~255 값 (0이면 끄기)
        'isActive': _isScheduleActive,
      });

      // 💡 Firebase에 저장된 후, 리스너에 의해 _setInternalScheduleTimer가 호출될 것입니다.
      // (_listenToLightStatus 함수 참고)

      // 다이얼로그 닫기
      if (mounted) Navigator.of(context).pop();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('조명 예약 설정이 저장되었습니다.')),
        );
      }
    } catch (e) {
      if (mounted) {
        print('예약 설정 저장 실패: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('예약 설정 저장 실패: $e')),
        );
      }
    }
  }

  // ✅ 예약 설정 다이얼로그 표시 함수
  void _showScheduleDialog() {
    // 다이얼로그 내부에서 사용할 임시 상태 변수 초기화
    TimeOfDay initialTime;
    try {
      final parts = _scheduleTime.split(':');
      initialTime = TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    } catch (_) {
      // 파싱 실패 시 현재 시간으로 설정
      initialTime = TimeOfDay.now();
    }

    // 다이얼로그 내에서 상태를 관리하기 위한 변수들
    String tempTime = _scheduleTime;
    int tempBrightness = _scheduleBrightnessInt;
    bool tempIsActive = _isScheduleActive;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder( // 다이얼로그 내부에서 상태 변경을 허용
          builder: (context, setDialogState) {

            // 💡 TimeOfDay를 사용하여 시간을 선택하는 함수
            Future<void> pickTime() async {
              final TimeOfDay? newTime = await showTimePicker(
                context: context,
                initialTime: initialTime,
                helpText: '예약 시간 설정',
                builder: (context, child) {
                  return MediaQuery(
                    data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
                    child: child!,
                  );
                },
              );

              if (newTime != null) {
                // HH:mm 형식으로 포맷팅
                final String formattedTime = '${newTime.hour.toString().padLeft(2, '0')}:${newTime.minute.toString().padLeft(2, '0')}';
                setDialogState(() {
                  tempTime = formattedTime;
                });
              }
            }

            return AlertDialog(
              title: const Text('조명 예약 설정', style: TextStyle(fontWeight: FontWeight.bold)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // 1. 예약 활성화 토글 스위치 (맨 위로 이동)
                    ListTile(
                      title: const Text('예약 활성화'),
                      trailing: Switch(
                        value: tempIsActive,
                        onChanged: (newValue) {
                          setDialogState(() {
                            tempIsActive = newValue;
                          });
                        },
                        activeColor: Colors.green,
                      ),
                    ),
                    const Divider(),

                    // 2. 시간 설정 버튼
                    ListTile(
                      leading: const FaIcon(FontAwesomeIcons.clock, color: Colors.blue),
                      title: const Text('예약 시간'),
                      trailing: TextButton(
                        onPressed: tempIsActive ? pickTime : null, // 활성화 시에만 시간 변경 가능
                        child: Text(
                          tempTime,
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: tempIsActive ? Colors.blue : Colors.grey
                          ),
                        ),
                      ),
                    ),
                    const Divider(),

                    // 3. 밝기 설정 (슬라이더)
                    Row(
                      children: [
                        FaIcon(
                            tempBrightness == 0 ? FontAwesomeIcons.moon : FontAwesomeIcons.sun,
                            size: 20,
                            color: tempIsActive ? Colors.amber : Colors.grey
                        ),
                        Expanded(
                          child: Slider(
                            value: tempBrightness.toDouble(),
                            min: 0.0,
                            max: 255.0,
                            divisions: 255,
                            activeColor: tempIsActive ? Colors.amber : Colors.grey,
                            inactiveColor: Colors.grey.shade300,
                            // 활성화 시에만 밝기 변경 가능
                            onChanged: tempIsActive ? (newValue) {
                              setDialogState(() {
                                tempBrightness = newValue.round();
                              });
                            } : null,
                          ),
                        ),
                        Text(
                          tempBrightness == 0 ? 'OFF' : '${(tempBrightness / 255 * 100).round()}%',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: tempIsActive ? Colors.black87 : Colors.grey
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      tempBrightness == 0
                          ? '예약 시간에 조명을 끕니다.'
                          : '예약 시간에 조명을 ${tempBrightness}(0~255)로 켜고, 모드를 수동으로 전환합니다.',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  child: const Text('취소'),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
                TextButton(
                  child: const Text('저장', style: TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: () {
                    // 다이얼로그 상태를 위젯 상태로 복사
                    setState(() {
                      _scheduleTime = tempTime;
                      _scheduleBrightnessInt = tempBrightness;
                      _isScheduleActive = tempIsActive;
                    });
                    _saveSchedule();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }


  @override
  Widget build(BuildContext context) {
    // 수동 모드가 아닐 때 (자동 모드일 때) 밝기 제어 기능을 비활성화 시킵니다.
    final isManualMode = _currentMode == 1;

    // 전원 버튼 스타일 결정
    final buttonColor = _isLightOn && isManualMode ? Colors.red.shade400 : Colors.grey.shade500;
    final iconColor = Colors.white;

    // 현재 예약 정보 표시를 위한 문자열
    String scheduleInfo;
    if (_isScheduleActive) {
      String action = _scheduleBrightnessInt == 0 ? 'OFF' : '${(_scheduleBrightnessInt / 255 * 100).round()}% ON';
      scheduleInfo = '(${_scheduleTime}에 ${action} 예약됨)';
    } else {
      scheduleInfo = '(비활성화됨)';
    }


    return Scaffold(
      appBar: AppBar(
        title: const Text('조명 제어'),
        centerTitle: true,
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const SizedBox(height: 50),

            // 1. 전원 버튼
            GestureDetector(
              onTap: _togglePower,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isManualMode ? buttonColor : Colors.grey.shade400,
                  boxShadow: _isLightOn && isManualMode
                      ? [
                    BoxShadow(
                      color: Colors.red.withOpacity(0.6),
                      blurRadius: 25,
                      spreadRadius: 8,
                    ),
                  ]
                      : [],
                ),
                child: Center(
                  child: FaIcon(
                    FontAwesomeIcons.powerOff,
                    size: 50,
                    color: iconColor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              isManualMode
                  ? (_isLightOn ? '현재 밝기: ${(_brightnessValue * 100).round()}%' : '조명 꺼짐')
                  : '자동 모드 실행 중',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: isManualMode && _isLightOn ? Colors.black87 : Colors.grey.shade600,
              ),
            ),

            const SizedBox(height: 60),

            // 2. 밝기 슬라이더
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
                child: Row(
                  children: [
                    const FaIcon(FontAwesomeIcons.solidSun, size: 24, color: Colors.amber),
                    Expanded(
                      child: Slider(
                        value: _brightnessValue,
                        min: 0.0,
                        max: 1.0,
                        divisions: 255,
                        activeColor: isManualMode ? Colors.blue.shade400 : Colors.grey.shade400,
                        inactiveColor: Colors.grey.shade300,
                        // 수동 모드일 때만 변경 가능
                        onChanged: isManualMode ? _onBrightnessChanged : null,
                      ),
                    ),
                    Text(
                      '${(_brightnessValue * 100).round()}%',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isManualMode ? Colors.black87 : Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!isManualMode)
              const Padding(
                padding: EdgeInsets.only(top: 10.0),
                child: Text(
                  '자동 모드에서는 밝기를 수동으로 조절할 수 없습니다.',
                  style: TextStyle(color: Colors.red, fontSize: 13),
                ),
              ),
            const SizedBox(height: 50),

            // 3. 하단 제어 버튼 (자동 모드 / 예약 설정)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                // ✅ 자동/수동 모드 버튼
                _buildModeButtonItem(
                  icon: isManualMode ? FontAwesomeIcons.lightbulb : FontAwesomeIcons.robot,
                  label: isManualMode ? '수동 모드 (전환)' : '자동 모드 (전환)',
                  color: isManualMode ? Colors.green : Colors.orange,
                  onTap: () {
                    final newMode = isManualMode ? 0 : 1;
                    _toggleMode(newMode);
                  },
                  // 예약 상태 정보를 표시하지 않음
                  scheduleInfo: '',
                ),

                // ✅ 예약 설정 버튼 (클릭 시 다이얼로그 호출)
                _buildModeButtonItem(
                  icon: FontAwesomeIcons.clock,
                  label: '예약 설정',
                  color: _isScheduleActive ? Colors.blue : Colors.indigo.shade300,
                  onTap: _showScheduleDialog, // 다이얼로그 호출
                  scheduleInfo: scheduleInfo, // 현재 예약 정보 표시
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ✅ 모드/예약 설정을 위한 더 크고 강조된 버튼 위젯
  Widget _buildModeButtonItem({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    required String scheduleInfo,
  }) {
    final iconColor = Colors.white;
    final backgroundColor = color;

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.0),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            // 💡 명시적인 높이 설정으로 두 버튼의 크기를 통일
            height: 140,
            padding: const EdgeInsets.symmetric(vertical: 10), // 높이 통일을 위해 수직 패딩 조정
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.4),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FaIcon(icon, size: 36, color: iconColor),
                const SizedBox(height: 10),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                // 예약 설정 버튼에만 현재 예약 정보 표시
                if (scheduleInfo.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 5.0),
                    child: Text(
                      scheduleInfo,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withOpacity(0.8),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}