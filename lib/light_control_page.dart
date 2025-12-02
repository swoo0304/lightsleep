import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';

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


  @override
  void initState() {
    super.initState();
    _listenToLightStatus();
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

    // 3. '/control/schedule' 예약 상태 구독
    // 이 데이터는 아두이노가 읽고 예약 시간에 맞춰 mode와 LED를 업데이트하는 데 사용됩니다.
    _dbRef.child('schedule').onValue.listen((event) {
      final data = event.snapshot.value;
      if (data != null && data is Map) {
        setState(() {
          _scheduleTime = data['time'] as String? ?? '07:00';
          _scheduleBrightnessInt = data['brightness'] as int? ?? 200;
          _isScheduleActive = data['isActive'] as bool? ?? false;
        });
      }
    });
  }


  // 💡 전원 버튼 토글 함수
  void _togglePower() async {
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
    setState(() {
      _brightnessValue = newValue;
      _isLightOn = newValue > 0;
    });

    int brightnessInt = (newValue * 255).round();

    try {
      await _dbRef.child('LED').set(brightnessInt);
    } catch (e) {
      print('밝기 제어 실패: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('밝기 제어 실패: $e')),
      );
    }
  }

  // ✅ 모드 토글 함수 (0: 자동, 1: 수동)
  void _toggleMode(int newMode) async {
    if (_currentMode == newMode) return;

    try {
      await _dbRef.child('mode').set(newMode);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(newMode == 0 ? '자동 모드로 설정되었습니다.' : '수동 모드로 설정되었습니다.')),
      );
    } catch (e) {
      print('모드 변경 실패: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('모드 변경 실패: $e')),
      );
    }
  }

  // ===============================================
  // ✅ 예약 설정 기능
  // ===============================================

  // ✅ 예약 설정을 저장하는 함수
  // 이 예약 정보는 아두이노가 읽고 (isActive가 true인 경우) 예약 시간에 맞춰
  // /control/mode를 1(수동)로, /control/LED를 설정된 brightness 값으로 업데이트합니다.
  void _saveSchedule() async {
    try {
      // Firebase에 저장할 Map 데이터
      await _dbRef.child('schedule').set({
        'time': _scheduleTime,
        'brightness': _scheduleBrightnessInt, // 0~255 값 (0이면 끄기)
        'isActive': _isScheduleActive,
        // 예약이 실행되면 mode를 1로 전환할 것이라고 가정합니다.
      });

      // 다이얼로그 닫기
      if (mounted) Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('조명 예약 설정이 저장되었습니다.')),
      );
    } catch (e) {
      print('예약 설정 저장 실패: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('예약 설정 저장 실패: $e')),
      );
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
    final buttonColor = _isLightOn ? Colors.red.shade400 : Colors.grey.shade500;
    final iconColor = _isLightOn ? Colors.white : Colors.white;

    final isManualMode = _currentMode == 1;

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
                  color: buttonColor,
                  boxShadow: _isLightOn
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
              _isLightOn ? '현재 밝기: ${(_brightnessValue * 100).round()}%' : '조명 꺼짐',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: _isLightOn ? Colors.black87 : Colors.grey.shade600,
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
                        activeColor: Colors.blue.shade400,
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
            const SizedBox(height: 50),

            // 3. 하단 제어 버튼 (자동 모드 / 예약 설정)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                // ✅ 자동/수동 모드 버튼
                _buildModeButtonItem(
                  icon: FontAwesomeIcons.lightbulb,
                  label: _modeNames[_currentMode],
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
            padding: const EdgeInsets.symmetric(vertical: 20),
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