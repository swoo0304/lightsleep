import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class LightControlPage extends StatefulWidget {
  const LightControlPage({super.key});

  @override
  State<LightControlPage> createState() => _LightControlPageState();
}

class _LightControlPageState extends State<LightControlPage> {
  // 💡 상태 변수
  bool _isLightOn = false; // 조명 켜짐/꺼짐 상태
  double _brightnessValue = 50.0; // 조명 밝기 (0~100)

  // 💡 상태 관리를 위한 함수 (나중에 Firebase 연동 시 여기에 로직 추가)
  void _toggleLight() {
    setState(() {
      _isLightOn = !_isLightOn;
    });
    // TODO: 여기에 실제 조명 장치 및 Firebase에 명령을 보내는 로직 추가
    print('Light Toggled: $_isLightOn');
  }

  void _setBrightness(double value) {
    setState(() {
      _brightnessValue = value;

    });
    // TODO: 여기에 Firebase에 밝기 값을 전송하는 로직 추가
    print('Brightness Set: $_brightnessValue');
  }

  @override
  Widget build(BuildContext context) {
    // 현재 조명 상태에 따른 색상 정의
    Color lightColor = _isLightOn ? Colors.grey.shade600 : Colors.red.shade700;
    Color iconColor = _isLightOn ? Colors.white : Colors.white;

    return Scaffold(
      appBar: AppBar(
        title: const Text('조명 제어'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            // ------------------------------------
            // 1. 큰 원형 전원 버튼 (토글 영역)
            // ------------------------------------
            Expanded(
              child: Center(
                child: GestureDetector(
                  onTap: _toggleLight,
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      color: lightColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: lightColor.withOpacity(0.4),
                          blurRadius: 20,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.power_settings_new,
                      color: iconColor,
                      size: 80,
                    ),
                  ),
                ),
              ),
            ),

            // ------------------------------------
            // 2. 빛 세기 조절 슬라이더
            // ------------------------------------
            const SizedBox(height: 30),
            Row(
              children: [
                // 최소 밝기 아이콘
                FaIcon(
                  FontAwesomeIcons.sun,
                  size: 20,
                  color: Colors.grey.shade400,
                ),
                Expanded(
                  child: Slider(
                    value: _brightnessValue,
                    min: 0,
                    max: 100,
                    divisions: 100, // 정밀도 1% 단위
                    label: _brightnessValue.round().toString(),
                    onChanged: _setBrightness,
                    activeColor: Colors.blue.shade400,
                    inactiveColor: Colors.grey.shade200,
                  ),
                ),
                // 최대 밝기 아이콘
                FaIcon(
                  FontAwesomeIcons.solidSun,
                  size: 28,
                  color: Colors.blue.shade400,
                ),
              ],
            ),
            const SizedBox(height: 30),

            // ------------------------------------
            // 3. 하단 추가 기능 아이콘 (Row)
            // ------------------------------------
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildActionButton(FontAwesomeIcons.lightbulb, '모드 변경'),
                _buildActionButton(FontAwesomeIcons.clock, '예약 설정'),
                _buildActionButton(FontAwesomeIcons.tint, '색상 조절'),
                _buildActionButton(FontAwesomeIcons.cog, '자동화'),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // 재사용 가능한 버튼 위젯 함수
  Widget _buildActionButton(IconData icon, String label) {
    return Column(
      children: [
        InkWell(
          onTap: () {
            // TODO: 각 버튼에 맞는 기능 실행 로직
            print('$label 버튼 클릭');
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: FaIcon(
              icon,
              size: 24,
              color: Colors.blue,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
      ],
    );
  }
}