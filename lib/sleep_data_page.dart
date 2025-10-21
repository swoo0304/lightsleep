import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
// ✅ fl_chart 패키지 임포트
import 'package:fl_chart/fl_chart.dart';

// 예시 수면 데이터를 위한 모델
class SleepData {
  final DateTime date;
  final Duration duration;
  final String quality; // 수면 품질: 좋음, 보통, 나쁨 등

  SleepData({
    required this.date,
    required this.duration,
    required this.quality,
  });
}

class SleepDataPage extends StatefulWidget {
  const SleepDataPage({super.key});

  @override
  State<SleepDataPage> createState() => _SleepDataPageState();
}

class _SleepDataPageState extends State<SleepDataPage> {
  // 💡 예시 데이터 (하드코딩)
  final SleepData _exampleData = SleepData(
    date: DateTime.now().subtract(const Duration(days: 1)),
    duration: const Duration(hours: 7, minutes: 45),
    quality: '좋음',
  );

  // 💡 그래프에 사용할 주간 예시 데이터 (지난 7일간의 수면 시간: 시간 단위)
  final List<double> _weeklySleepHours = [
    6.5, // 7일 전
    7.0, // 6일 전
    7.5, // 5일 전
    8.0, // 4일 전
    6.0, // 3일 전
    7.8, // 2일 전
    7.4, // 1일 전 (가장 최근)
  ];

  // 💡 X축 레이블 (요일)
  final List<String> _weekdays = ['월', '화', '수', '목', '금', '토', '일'];


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('수면 기록 및 통계'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ------------------------------------
            // 1. 통계 요약 섹션
            // ------------------------------------
            const Text(
              '주간 수면 통계',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 15),

            Row(
              children: [
                // 평균 수면 시간
                _buildStatCard(
                  context,
                  icon: FontAwesomeIcons.clock,
                  title: '평균 수면',
                  value: '7h 14m', // _weeklySleepHours의 평균값으로 계산 가능
                  color: Colors.blueAccent,
                ),
                const SizedBox(width: 10),
                // 평균 수면 품질
                _buildStatCard(
                  context,
                  icon: FontAwesomeIcons.star,
                  title: '수면 품질',
                  value: '매우 좋음', // 예시 데이터
                  color: Colors.green,
                ),
              ],
            ),

            const SizedBox(height: 30),

            // ------------------------------------
            // 2. 수면 그래프 섹션 (추가됨)
            // ------------------------------------
            const Text(
              '주간 수면 시간 추이',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 15),

            Container(
              height: 250, // 그래프 높이 설정
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: _buildSleepBarChart(),
            ),

            const SizedBox(height: 30),

            // ------------------------------------
            // 3. 최근 수면 기록 섹션
            // ------------------------------------
            const Text(
              '최근 기록',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 15),

            _buildRecentSleepRecord(context, _exampleData),

          ],
        ),
      ),
    );
  }

  // 💡 주간 수면 시간을 위한 막대 그래프 위젯 (fl_chart 사용)
  Widget _buildSleepBarChart() {
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: 10, // Y축 최대값을 10시간으로 설정 (수면 시간의 일반적인 범위)
        barTouchData: BarTouchData(enabled: false), // 터치 비활성화
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                // X축 레이블 (요일) 설정
                return Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    _weekdays[value.toInt() % _weekdays.length],
                    style: const TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                        fontSize: 14
                    ),
                  ),
                );
              },
              reservedSize: 30,
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 35,
              getTitlesWidget: (value, meta) {
                // Y축 레이블 (시간) 설정
                if (value == 0) return const Text('0h', style: TextStyle(fontSize: 12));
                if (value % 2 == 0) {
                  return Text('${value.toInt()}h', style: const TextStyle(fontSize: 12));
                }
                return Container(); // 홀수 시간은 표시하지 않아 깔끔하게 유지
              },
            ),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: const FlGridData(show: false), // 그래프 내부 격자 제거
        borderData: FlBorderData(
          show: false, // 테두리 제거
        ),
        barGroups: _weeklySleepHours.asMap().entries.map((entry) {
          int index = entry.key;
          double yValue = entry.value;

          return BarChartGroupData(
            x: index,
            barRods: [
              BarChartRodData(
                toY: yValue,
                color: yValue >= 7.0 ? Colors.blue.shade400 : Colors.red.shade400, // 7시간 이상이면 파란색, 미만이면 빨간색
                width: 15,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(6),
                  topRight: Radius.circular(6),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }


  // 💡 통계 요약을 위한 카드 위젯 (이전 코드와 동일)
  Widget _buildStatCard(
      BuildContext context, {
        required IconData icon,
        required String title,
        required String value,
        required Color color,
      }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FaIcon(icon, size: 24, color: color),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              value,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 💡 최근 수면 기록을 보여주는 위젯 (이전 코드와 동일)
  Widget _buildRecentSleepRecord(BuildContext context, SleepData data) {
    // Duration을 '7시간 45분' 형식으로 변환
    String durationString =
        '${data.duration.inHours}시간 ${data.duration.inMinutes.remainder(60)}분';

    // 날짜를 'MM월 dd일' 형식으로 변환
    String dateString = '${data.date.month}월 ${data.date.day}일';

    return Card(
      elevation: 5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              dateString,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.blueGrey,
              ),
            ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildRecordDetail(
                  icon: FontAwesomeIcons.bed,
                  label: '총 수면 시간',
                  value: durationString,
                  color: Colors.blue.shade800,
                ),
                _buildRecordDetail(
                  icon: FontAwesomeIcons.solidStar,
                  label: '수면 품질',
                  value: data.quality,
                  color: Colors.amber.shade800,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // 💡 기록 상세 위젯 (총 수면 시간, 품질 등) (이전 코드와 동일)
  Widget _buildRecordDetail({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            FaIcon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 14, color: Colors.black54),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}