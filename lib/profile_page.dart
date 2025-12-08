import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'dart:math';

// 💡 Firebase Realtime Database 및 Profile 기능에 필요한 패키지 임포트
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';


// ----------------------------------------------------------------------
// A. [sleep_data_page.dart] 에서 가져온 데이터 모델 및 분석 로직 (변경 없음)
// ----------------------------------------------------------------------

// SensorDataPoint 모델 (RTDB 데이터를 파싱)
class SensorDataPoint {
  final int timestamp;
  final int co2;
  final double humidity;
  final int light;
  final int sound;
  final double temperature;

  SensorDataPoint.fromMap(Map data)
      : timestamp = data['timestamp'] as int,
        co2 = data['co2'] as int,
        humidity = (data['humidity'] as num).toDouble(),
        light = data['light'] as int,
        sound = data['sound'] as int,
        temperature = (data['temperature'] as num).toDouble();

  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(timestamp);
}

// 수면 환경 임계값 정의
const Map<String, List<double>> _kThresholds = {
  'temperature': [22.0, 26.0], // 섭씨 (℃)
  'humidity': [40.0, 60.0],    // %
  'co2': [000.0, 1000.0],      // ppm
  'light': [0.0, 200.0],       // 럭스 (Lux)
  'sound': [0.0, 600.0],       // dB 또는 관련 단위
};

// AnalysisResult 모델 (수면 점수 포함)
class AnalysisResult {
  final Map<String, double> optimalPercentage;
  final String overallStatus;
  final IconData overallIcon;
  final Color overallColor;
  final double sleepScore;

  AnalysisResult({
    required this.optimalPercentage,
    required this.overallStatus,
    required this.overallIcon,
    required this.overallColor,
    required this.sleepScore,
  });
}

// 주간 데이터를 위한 SleepSession 모델
class SleepSession {
  final DateTime date;
  final double sleepScore;
  final String sessionKey;
  final double durationHours; // 수면 시간 (시간 단위)

  SleepSession({
    required this.date,
    required this.sleepScore,
    required this.sessionKey,
    required this.durationHours,
  });
}


// 임계값 확인 헬퍼 함수
bool _isWithinThreshold(double value, List<double> threshold) {
  return value >= threshold[0] && value <= threshold[1];
}

// 데이터 포인트를 분석하고 점수(100점 만점)를 반환하는 함수
AnalysisResult _analyzeDataPoints(List<SensorDataPoint> points) {
  if (points.isEmpty) {
    return AnalysisResult(
      optimalPercentage: {},
      overallStatus: '데이터 없음',
      overallIcon: Icons.info_outline,
      overallColor: Colors.grey,
      sleepScore: 0.0,
    );
  }

  Map<String, int> optimalCounts = {'temperature': 0, 'humidity': 0, 'co2': 0, 'light': 0, 'sound': 0,};
  final int totalPoints = points.length;
  final int numSensors = 5;

  for (var point in points) {
    if (_isWithinThreshold(point.temperature, _kThresholds['temperature']!)) optimalCounts['temperature'] = optimalCounts['temperature']! + 1;
    if (_isWithinThreshold(point.humidity, _kThresholds['humidity']!)) optimalCounts['humidity'] = optimalCounts['humidity']! + 1;
    // CO2 값은 double로 변환하여 임계값 체크
    if (_isWithinThreshold(point.co2.toDouble(), _kThresholds['co2']!)) optimalCounts['co2'] = optimalCounts['co2']! + 1;
    if (_isWithinThreshold(point.light.toDouble(), _kThresholds['light']!)) optimalCounts['light'] = optimalCounts['light']! + 1;
    if (_isWithinThreshold(point.sound.toDouble(), _kThresholds['sound']!)) optimalCounts['sound'] = optimalCounts['sound']! + 1;
  }

  Map<String, double> newPercentages = {};
  int totalOptimalPoints = 0;

  optimalCounts.forEach((key, count) {
    double percentage = (count / totalPoints) * 100.0;
    newPercentages[key] = percentage;
    totalOptimalPoints += count;
  });

  final double sleepScore = (totalOptimalPoints / (totalPoints * numSensors)) * 100.0;

  String status;
  IconData icon;
  Color color;

  if (sleepScore >= 90) {
    status = '최적';
    icon = Icons.bed_outlined;
    color = Colors.indigo.shade600;
  } else if (sleepScore >= 70) {
    status = '매우 좋음';
    color = Colors.lightGreen.shade600;
    icon = Icons.check_circle_outline;
  } else if (sleepScore >= 50) {
    status = '보통';
    icon = Icons.warning_amber_outlined;
    color = Colors.orange.shade600;
  } else {
    status = '나쁨';
    icon = Icons.cancel_outlined;
    color = Colors.red.shade600;
  }

  return AnalysisResult(
    optimalPercentage: newPercentages,
    overallStatus: status,
    overallIcon: icon,
    overallColor: color,
    sleepScore: sleepScore,
  );
}

// ----------------------------------------------------------------------
// ProfilePage 위젯 (수정됨)
// ----------------------------------------------------------------------
class ProfilePage extends StatefulWidget {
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
  // 💡 상태 변수
  List<SleepSession> _weeklyData = [];
  bool _isLoading = true;
  double _averageScore = 0.0; // 수면 점수 평균
  double _averageDurationHours = 0.0; // 평균 수면 시간
  Map<String, double> _averageSensorData = {};

  // 💡 Firebase 변수
  late final FirebaseDatabase _database;
  String _userId = 'StaticUser001';
  final String _dbRefPath = 'tes5';

  @override
  void initState() {
    super.initState();
    Intl.defaultLocale = 'ko_KR';
    _initializeFirebase();
  }

  // 💡 Firebase 초기화 (변경 없음)
  Future<void> _initializeFirebase() async {
    try {
      // 1. Firebase 초기화
      if (Firebase.apps.isEmpty) {
        final firebaseConfig = const String.fromEnvironment('firebase_config', defaultValue: '{}');
        if (firebaseConfig != '{}' && const bool.hasEnvironment('firebase_config')) {
          // 실제 환경 변수 사용 시
          // await Firebase.initializeApp(options: FirebaseOptions.fromResource(firebaseConfig));
        } else {
          await Firebase.initializeApp();
        }
      }

      _database = FirebaseDatabase.instance;
      // 2. 데이터 가져오기 시작
      _fetchWeeklySleepData();

    } catch (e) {
      print('Firebase initialization error: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  // 💡 특정 세션의 데이터를 Realtime DB에서 가져오는 헬퍼 함수 (변경 없음)
  Future<List<SensorDataPoint>> _fetchDataPoints(String sessionKey) async {
    final databaseRef = _database.ref('$_dbRefPath/$sessionKey');
    final snapshot = await databaseRef.get();
    List<SensorDataPoint> loadedData = [];

    if (snapshot.exists && snapshot.value is Map) {
      Map<dynamic, dynamic> rawData = snapshot.value as Map;

      rawData.forEach((key, value) {
        if (value is Map && key is String) {
          try {
            Map<String, dynamic> dataMap = Map<String, dynamic>.from(value);
            // RTDB의 키는 타임스탬프이므로 int로 파싱
            dataMap['timestamp'] = int.parse(key);
            loadedData.add(SensorDataPoint.fromMap(dataMap));
          } catch (e) {
            print('데이터 형식 또는 키 오류 발생: $e, 키: $key, 값: $value');
          }
        }
      });
      loadedData.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    }
    return loadedData;
  }

  // 💡 주간 수면 데이터를 Realtime DB에서 가져와 분석하는 함수 (변경 없음)
  void _fetchWeeklySleepData() async {
    final tes5Ref = _database.ref(_dbRefPath);

    try {
      final sessionsSnapshot = await tes5Ref.get();

      List<String> sortedKeys = [];
      if (sessionsSnapshot.exists && sessionsSnapshot.value is Map) {
        Map<dynamic, dynamic> sessions = sessionsSnapshot.value as Map;
        List<String> keys = sessions.keys.cast<String>().toList();
        keys.sort((a, b) => int.parse(b).compareTo(int.parse(a)));
        sortedKeys = keys.take(7).toList();
      }

      List<SleepSession> sessionsData = [];
      double totalScore = 0.0;
      double totalDurationHours = 0.0;

      // 💡 센서 데이터 합계를 위한 변수 초기화
      Map<String, double> totalSensorSums = {
        'temperature': 0.0,
        'humidity': 0.0,
        'co2': 0.0,
        'light': 0.0,
        'sound': 0.0,
      };
      int totalPointsAcrossAllSessions = 0;

      // 2. 각 세션의 상세 데이터를 로드하고 분석하여 점수를 계산
      for (String key in sortedKeys) {
        final points = await _fetchDataPoints(key);
        final analysis = _analyzeDataPoints(points);
        final date = DateTime.fromMillisecondsSinceEpoch(int.parse(key));

        if (points.isNotEmpty) {
          // 수면 시간 계산
          final durationMilliseconds = points.last.timestamp - points.first.timestamp;
          final durationHours = durationMilliseconds / (1000 * 60 * 60);

          // 💡 센서 데이터 합계 누적
          for (var point in points) {
            totalSensorSums['temperature'] = totalSensorSums['temperature']! + point.temperature;
            totalSensorSums['humidity'] = totalSensorSums['humidity']! + point.humidity;
            totalSensorSums['co2'] = totalSensorSums['co2']! + point.co2.toDouble();
            totalSensorSums['light'] = totalSensorSums['light']! + point.light.toDouble();
            totalSensorSums['sound'] = totalSensorSums['sound']! + point.sound.toDouble();
          }
          totalPointsAcrossAllSessions += points.length;

          final session = SleepSession(
            date: date,
            sleepScore: analysis.sleepScore,
            sessionKey: key,
            durationHours: durationHours,
          );
          sessionsData.add(session);
          totalScore += analysis.sleepScore;
          totalDurationHours += durationHours;
        }
      }

      // 3. 주간 평균 점수, 평균 수면 시간, 평균 센서 데이터 계산
      final count = sessionsData.length;
      final averageScore = count > 0 ? totalScore / count : 0.0;
      final averageDurationHours = count > 0 ? totalDurationHours / count : 0.0;

      Map<String, double> finalAverages = {};
      if (totalPointsAcrossAllSessions > 0) {
        totalSensorSums.forEach((key, sum) {
          finalAverages[key] = sum / totalPointsAcrossAllSessions;
        });
      }

      sessionsData.sort((a, b) => a.date.compareTo(b.date));


      setState(() {
        _weeklyData = sessionsData;
        _averageScore = averageScore;
        _averageDurationHours = averageDurationHours;
        _averageSensorData = finalAverages; // 💡 평균 센서 데이터 저장
        _isLoading = false;
      });

    } catch (e) {
      print("Error fetching sleep data from RTDB: $e");
      setState(() {
        _isLoading = false;
      });
    }
  }

  // ----------------------------------------------------------------------
  // 💡 build 메서드 (UI 통일 적용)
  // ----------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // 💡 테마 색상을 직접 지정하여 통일성을 높입니다.
    const Color primaryColor = Colors.indigo;

    return Scaffold(
      appBar: AppBar(
        title: const Text('주간 수면 환경 분석'), // 제목 변경
        centerTitle: true,
        backgroundColor: primaryColor, // LightControlPage와 통일
        foregroundColor: Colors.white,
        elevation: 4,
      ),
      body: _isLoading && _weeklyData.isEmpty
          ? const Center(child: CircularProgressIndicator(color: primaryColor))
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. 주간 통계 및 그래프 섹션 타이틀
            const Padding(
              padding: EdgeInsets.only(left: 4.0, bottom: 8.0),
              child: Text(
                '주간 수면 환경 점수 변화',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: primaryColor, // 강조 색상 통일
                ),
              ),
            ),

            // 2. 차트
            SleepChartPage(
              weeklyData: _weeklyData,
              averageScore: _averageScore,
              averageDurationHours: _averageDurationHours,
            ),

            const SizedBox(height: 30),

            // 3. 주간 평균 환경 데이터 카드
            _buildSectionTitle('주간 평균 수면 환경'),
            _buildAverageSensorDataCard(),

            const SizedBox(height: 30),

            // 4. 최적 수면 환경 기준 섹션
            _buildThresholdsSection(),
          ],
        ),
      ),
    );
  }

  // 💡 섹션 제목을 통일된 스타일로 만드는 헬퍼 위젯
  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4.0, bottom: 8.0),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.black87,
        ),
      ),
    );
  }

  // 💡 주간 평균 센서 데이터를 표시하는 카드 위젯 (수정됨)
  Widget _buildAverageSensorDataCard() {
    final Map<String, String> units = {
      'temperature': '℃',
      'humidity': '%',
      'co2': 'ppm',
      'light': 'Lux',
      'sound': 'dB',
    };
    final Map<String, String> displayNames = {
      'temperature': '온도',
      'humidity': '습도',
      'co2': 'CO2',
      'light': '조도',
      'sound': '소음',
    };

    if (_averageSensorData.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)), // 카드 스타일 통일
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: GridView.count(
          crossAxisCount: 3, // 3열로 배치
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.0,
          children: _averageSensorData.entries.map((entry) {
            final key = entry.key;
            final value = entry.value;
            final displayName = displayNames[key] ?? key;
            final unit = units[key] ?? '';
            final threshold = _kThresholds[key];
            bool isOptimal = threshold != null ? _isWithinThreshold(value, threshold) : false;

            Color mainColor = isOptimal ? Colors.green.shade600 : Colors.orange.shade600;
            IconData icon = _getIconForThreshold(key);

            return Container(
              decoration: BoxDecoration(
                color: mainColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: mainColor.withOpacity(0.3)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FaIcon(icon, size: 20, color: mainColor),
                  const SizedBox(height: 4),
                  Text(
                    displayName,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${value.toStringAsFixed(1)}$unit',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: mainColor,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // 💡 최적 수면 환경 기준을 표시하는 확장 목록 위젯 (수정됨)
  Widget _buildThresholdsSection() {
    final Map<String, String> sensorDisplayNames = {
      'temperature': '온도 (℃)',
      'humidity': '습도 (%)',
      'co2': 'CO2 (ppm)',
      'light': '조도 (Lux)',
      'sound': '소음 (dB)',
    };

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)), // 카드 스타일 통일
      child: ExpansionTile(
        initiallyExpanded: false,
        leading: const FaIcon(FontAwesomeIcons.circleCheck, color: Colors.green),
        title: const Text(
          '최적 수면 환경 기준',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        subtitle: const Text('수면 환경 점수 계산 기준 확인'),
        children: _kThresholds.entries.map((entry) {
          final key = entry.key;
          final threshold = entry.value;
          final displayName = sensorDisplayNames[key] ?? key;

          final String range = threshold.length == 2
              ? '${threshold[0].toStringAsFixed(0)} ~ ${threshold[1].toStringAsFixed(0)}'
              : threshold[0].toStringAsFixed(0);

          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 30.0),
            leading: FaIcon(_getIconForThreshold(key), color: Colors.blueGrey, size: 20),
            title: Text(displayName),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.indigo.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                range,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.indigo.shade800,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // 💡 센서 타입에 따른 아이콘 반환 헬퍼 함수 (변경 없음)
  IconData _getIconForThreshold(String key) {
    switch (key) {
      case 'temperature':
        return FontAwesomeIcons.temperatureHalf;
      case 'humidity':
        return FontAwesomeIcons.cloudRain;
      case 'co2':
        return FontAwesomeIcons.smog;
      case 'light':
        return FontAwesomeIcons.lightbulb;
      case 'sound':
        return FontAwesomeIcons.volumeLow;
      default:
        return FontAwesomeIcons.sliders;
    }
  }
}

// ----------------------------------------------------------------------
// SleepChartPage (주간 수면 통계 차트 위젯) (수정됨)
// ----------------------------------------------------------------------
class SleepChartPage extends StatelessWidget {
  final List<SleepSession> weeklyData;
  final double averageScore;
  final double averageDurationHours;

  const SleepChartPage({
    super.key,
    required this.weeklyData,
    required this.averageScore,
    required this.averageDurationHours,
  });

  // 💡 통계 헤더 위젯 (스타일 통일)
  Widget _buildSummaryHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _buildStatItem(
          title: '평균 수면 점수',
          value: '${averageScore.toStringAsFixed(1)}점',
          color: Colors.indigo.shade500, // primaryColor 계열로 통일
          icon: FontAwesomeIcons.rankingStar,
        ),
        // 평균 수면 시간 표시
        _buildStatItem(
          title: '평균 수면 시간',
          value: '${averageDurationHours.toStringAsFixed(1)}시간',
          color: Colors.green.shade500, // 다른 강조 색상 사용
          icon: FontAwesomeIcons.clock,
        ),
      ],
    );
  }

  Widget _buildStatItem({
    required String title,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FaIcon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              title,
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
              fontSize: 24, fontWeight: FontWeight.bold, color: color),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (weeklyData.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Text(
            '주간 수면 데이터가 없습니다.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
        ),
      );
    }

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8, left: 16, right: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildSummaryHeader(context),
            const SizedBox(height: 20),

            SizedBox(
              height: 250,
              child: BarChart(
                _mainBarData(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  BarChartData _mainBarData(BuildContext context) {
    final List<BarChartGroupData> barGroups = [];

    for (int i = 0; i < weeklyData.length; i++) {
      final session = weeklyData[i];
      final score = session.sleepScore;
      final xIndex = i;

      barGroups.add(_makeGroup(xIndex, score));
    }

    return BarChartData(
      barTouchData: BarTouchData(
        enabled: true,
        touchTooltipData: BarTouchTooltipData(
          tooltipMargin: 10,
          getTooltipItem: (group, groupIndex, rod, rodIndex) {
            final score = rod.toY;
            return BarTooltipItem(
              '${score.toStringAsFixed(0)}점',
              const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            );
          },
        ),
      ),

      titlesData: FlTitlesData(
        show: true,
        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),

        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 22,
            getTitlesWidget: (double value, TitleMeta meta) {
              final index = value.toInt();
              if (index >= 0 && index < weeklyData.length) {
                final dateForDay = weeklyData[index].date;
                final text = Text(
                  DateFormat('MM/dd').format(dateForDay),
                  style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12),
                );
                return SideTitleWidget(axisSide: meta.axisSide, space: 2, child: text);
              }
              return const Text('');
            },
          ),
        ),
      ),

      borderData: FlBorderData(show: false),
      gridData: const FlGridData(show: false),
      groupsSpace: 15,

      maxY: 100,
      minY: 0,
      alignment: BarChartAlignment.spaceAround,
      barGroups: barGroups,
    );
  }

  // BarChartGroupData 생성
  BarChartGroupData _makeGroup(int x, double score) {
    Color barColor;
    if (score >= 90) {
      barColor = Colors.indigo.shade600;
    } else if (score >= 70) {
      barColor = Colors.lightGreen.shade600;
    } else if (score >= 50) {
      barColor = Colors.orange.shade600;
    } else {
      barColor = Colors.red.shade400;
    }

    final List<BarChartRodData> rods = [
      BarChartRodData(
        toY: score,
        color: barColor,
        width: 25,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(6),
          topRight: Radius.circular(6),
        ),
      ),
    ];

    return BarChartGroupData(
      x: x,
      barRods: rods,
    );
  }
}