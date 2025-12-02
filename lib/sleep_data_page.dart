import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:math';

// --------------------
// A. 데이터 모델 정의
// --------------------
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

// D. 수면 환경 임계값 정의
// CO2 임계값을 1000 ppm 이하를 정상(최적 범위)으로 간주하도록 수정했습니다.
const Map<String, List<double>> _kThresholds = {
  'temperature': [22.0, 26.0], // 온도 (°C)
  'humidity': [40.0, 60.0],    // 습도 (%)
  'co2': [000.0, 1000.0],      // CO2 (PPM): 0000~1000 ppm을 최적 범위로 설정 (1000 이하를 정상으로 간주)
  'light': [100.0, 300.0],     // 조도 (Lux)
  'sound': [300.0, 400.0],     // 소음 (dB)
};

// --------------------
// B. 분석 결과 및 세션 요약 데이터 모델
// --------------------

class AnalysisResult {
  final Map<String, double> optimalPercentage;
  final String overallStatus;
  final IconData overallIcon;
  final Color overallColor;
  // 필드명을 grandAveragePercentage -> sleepScore로 변경
  final double sleepScore;

  AnalysisResult({
    required this.optimalPercentage,
    required this.overallStatus,
    required this.overallIcon,
    required this.overallColor,
    required this.sleepScore, // 필드명 변경
  });
}

class SessionSummary {
  final String sessionKey;
  final String dateText;
  final AnalysisResult analysis;

  SessionSummary({
    required this.sessionKey,
    required this.dateText,
    required this.analysis,
  });
}


class SleepDataPage extends StatefulWidget {
  const SleepDataPage({super.key});

  @override
  State<SleepDataPage> createState() => _SleepDataPageState();
}

class _SleepDataPageState extends State<SleepDataPage> with SingleTickerProviderStateMixin {
  // 현재 선택된 세션의 상세 데이터
  List<SensorDataPoint> _currentDataPoints = [];
  bool _isLoading = true;

  // 전체 세션 요약 데이터 (최근 7개)
  List<SessionSummary> _sessionSummaries = [];

  // 현재 선택된 세션 정보
  String? _selectedSessionKey;
  AnalysisResult? _currentAnalysisResult;


  // 모든 센서 이름과 색상 정의 (UI 표시명 기준)
  final Map<String, Color> _sensorConfigs = {
    'CO2 (PPM)': Colors.redAccent,
    '온도 (°C)': Colors.blueAccent,
    '습도 (%)': Colors.green,
    '조도 (Lux)': Colors.amber,
    '소음 (dB)': Colors.purple,
  };

  // 현재 선택된 탭의 센서 이름 상태 변수 (UI 표시명 기준)
  late String _currentSensorType;

  // 탭 컨트롤러
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    Intl.defaultLocale = 'ko_KR';
    _tabController = TabController(length: _sensorConfigs.length, vsync: this);
    _currentSensorType = _sensorConfigs.keys.first;

    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {
          _currentSensorType = _sensorConfigs.keys.elementAt(_tabController.index);
        });
      }
    });

    _loadRecentSessionsAndSelectLatest();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // E. 단일 값이 임계값 범위 내에 있는지 확인하는 헬퍼 함수
  bool _isWithinThreshold(double value, List<double> threshold) {
    return value >= threshold[0] && value <= threshold[1];
  }

  // 센서 유형 문자열(UI 표시명)을 Firebase 데이터 포인트 필드 이름(소문자)으로 변환
  String _mapSensorTypeToFieldName(String sensorType) {
    if (sensorType.contains('CO2')) return 'co2';
    if (sensorType.contains('온도')) return 'temperature';
    if (sensorType.contains('습도')) return 'humidity';
    if (sensorType.contains('조도')) return 'light';
    if (sensorType.contains('소음')) return 'sound';
    return '';
  }

  // F. 데이터 포인트를 분석하고 결과를 AnalysisResult 객체로 반환하는 함수 (수면 점수 100점 만점으로 변경)
  AnalysisResult _analyzeDataPoints(List<SensorDataPoint> points) {
    if (points.isEmpty) {
      return AnalysisResult(
        optimalPercentage: {},
        overallStatus: '데이터 없음',
        overallIcon: Icons.info_outline,
        overallColor: Colors.grey,
        sleepScore: 0.0, // 점수 0점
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

    // 전체 평균 백분율을 수면 점수 (100점 만점)로 사용
    final double sleepScore = (totalOptimalPoints / (totalPoints * numSensors)) * 100.0;

    String status;
    IconData icon;
    Color color;

    // 평균 백분율에 따른 전체 상태 분류 (점수 기준으로 변경)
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
      sleepScore: sleepScore, // 점수 반환
    );
  }

  // 1. 특정 세션의 데이터를 Firebase에서 가져오는 헬퍼 함수
  Future<List<SensorDataPoint>> _fetchDataPoints(String sessionKey) async {
    final databaseRef = FirebaseDatabase.instance.ref('tes5/$sessionKey');
    final snapshot = await databaseRef.get();
    List<SensorDataPoint> loadedData = [];

    if (snapshot.exists && snapshot.value is Map) {
      Map<dynamic, dynamic> rawData = snapshot.value as Map;

      rawData.forEach((key, value) {
        if (value is Map && key is String) {
          try {
            Map<String, dynamic> dataMap = Map<String, dynamic>.from(value);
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


  // 2. 최근 7개 세션의 요약을 로드하고, 가장 최신 세션을 선택하여 상세 데이터를 로드
  Future<void> _loadRecentSessionsAndSelectLatest() async {
    setState(() {
      _isLoading = true;
    });

    final tes5Ref = FirebaseDatabase.instance.ref('tes5');
    final sessionsSnapshot = await tes5Ref.get();

    List<String> sortedKeys = [];
    if (sessionsSnapshot.exists && sessionsSnapshot.value is Map) {
      Map<dynamic, dynamic> sessions = sessionsSnapshot.value as Map;
      List<String> keys = sessions.keys.cast<String>().toList();
      // 세션 키(타임스탬프)를 기준으로 내림차순 정렬
      keys.sort((a, b) => int.parse(b).compareTo(int.parse(a)));
      // 최근 7개만 선택
      sortedKeys = keys.take(7).toList();
    }

    List<SessionSummary> summaries = [];

    // 각 세션의 요약 정보 병렬로 로드
    for (String key in sortedKeys) {
      final points = await _fetchDataPoints(key);
      final analysis = _analyzeDataPoints(points);
      final date = DateTime.fromMillisecondsSinceEpoch(int.parse(key));

      summaries.add(SessionSummary(
        sessionKey: key,
        dateText: DateFormat('MM/dd HH:mm').format(date),
        analysis: analysis,
      ));
    }

    String? latestKey = sortedKeys.isNotEmpty ? sortedKeys.first : null;

    setState(() {
      _sessionSummaries = summaries;
      _selectedSessionKey = latestKey;
    });

    // 가장 최신 세션의 상세 데이터 로드
    if (latestKey != null) {
      await _loadSensorDataForSession(latestKey);
    } else {
      setState(() {
        _isLoading = false;
        _currentDataPoints = [];
        _currentAnalysisResult = _analyzeDataPoints([]);
      });
    }
  }


  // 3. 선택된 세션의 상세 데이터를 로드하고 상태 업데이트
  Future<void> _loadSensorDataForSession(String sessionKey) async {
    setState(() {
      // 선택된 세션이 바뀌면 로딩 표시
      if (_selectedSessionKey != sessionKey) {
        _isLoading = true;
        _selectedSessionKey = sessionKey;
      }
    });

    // 이전에 로드된 요약에서 AnalysisResult 가져오기
    final summary = _sessionSummaries.firstWhere(
            (s) => s.sessionKey == sessionKey,
        orElse: () => throw Exception('Session summary not found for key: $sessionKey')
    );

    // 상세 데이터 로드
    final loadedData = await _fetchDataPoints(sessionKey);

    setState(() {
      _currentDataPoints = loadedData;
      _currentAnalysisResult = summary.analysis; // 요약에서 분석 결과 사용
      _isLoading = false;
    });
  }

  // G. 단일 데이터 포인트의 수면 점수(5점 만점)를 계산하는 함수 (상세 리스트용 - 현재는 사용 안 함)
  /*
  Map<String, dynamic> _calculateDataPointScore(SensorDataPoint point) {
    int normalCount = 0;

    if (_isWithinThreshold(point.temperature, _kThresholds['temperature']!)) normalCount++;
    if (_isWithinThreshold(point.humidity, _kThresholds['humidity']!)) normalCount++;
    // CO2 값은 double로 변환하여 임계값 체크
    if (_isWithinThreshold(point.co2.toDouble(), _kThresholds['co2']!)) normalCount++;
    if (_isWithinThreshold(point.light.toDouble(), _kThresholds['light']!)) normalCount++;
    if (_isWithinThreshold(point.sound.toDouble(), _kThresholds['sound']!)) normalCount++;

    return {
      'score': normalCount,
      'status': normalCount == 5 ? '정상' : '비정상'
    };
  }
  */


  // 4. 센서 데이터 타입에 따라 FlSpot 리스트와 최대/최소 Y값을 반환하는 함수
  Map<String, dynamic> getSensorData(String sensorType) {
    if (_currentDataPoints.isEmpty) {
      return {'spots': <FlSpot>[], 'maxY': 1.0, 'minY': 0.0, 'maxX': 1.0, 'timeUnit': ''};
    }

    final int startTime = _currentDataPoints.first.timestamp;

    double maxVal = double.negativeInfinity;
    double minVal = double.infinity;
    double maxX = 0.0;

    List<FlSpot> spots = _currentDataPoints.map((point) {
      double elapsedTimeMinutes = (point.timestamp - startTime) / 60000.0;
      double value;

      switch (sensorType) {
        case 'CO2 (PPM)':
          value = point.co2.toDouble();
          break;
        case '온도 (°C)':
          value = point.temperature;
          break;
        case '습도 (%)':
          value = point.humidity;
          break;
        case '조도 (Lux)':
          value = point.light.toDouble();
          break;
        case '소음 (dB)':
          value = point.sound.toDouble();
          break;
        default:
          value = 0.0;
      }

      maxVal = max(maxVal, value);
      minVal = min(minVal, value);
      maxX = max(maxX, elapsedTimeMinutes);

      return FlSpot(elapsedTimeMinutes, value);
    }).toList();

    double paddingY = max(10.0, maxVal * 0.1);

    return {
      'spots': spots,
      'maxY': maxVal.isFinite ? maxVal + paddingY : 1.0,
      'minY': minVal.isFinite ? max(0.0, minVal - paddingY) : 0.0,
      'maxX': maxX.isFinite ? maxX : 1.0,
      'timeUnit': '분'
    };
  }


  // 5. 단일 센서에 대한 LineChartData를 생성하는 함수
  LineChartData getChartData(String sensorType, Color lineColor) {
    final data = getSensorData(sensorType);
    final List<FlSpot> spots = data['spots'];
    final double maxY = data['maxY'];
    final double minY = data['minY'];
    final double maxXMinutes = data['maxX'];

    double minX = 0;

    double xInterval;
    String timeUnit;

    if (maxXMinutes > 180) {
      xInterval = (maxXMinutes / 5).ceilToDouble();
      if (xInterval < 30) xInterval = 30;
      timeUnit = '시간';
    } else {
      xInterval = (maxXMinutes / 5).ceilToDouble();
      if (xInterval < 1) xInterval = 1;
      timeUnit = '분';
    }

    double yInterval = (maxY - minY) / 5;
    if (yInterval < 1) yInterval = 1;

    return LineChartData(
      gridData: FlGridData(
        show: true,
        drawVerticalLine: true,
        horizontalInterval: yInterval,
        verticalInterval: xInterval,
        getDrawingHorizontalLine: (value) => FlLine(color: Colors.grey.withOpacity(0.3), strokeWidth: 1),
        getDrawingVerticalLine: (value) => FlLine(color: Colors.grey.withOpacity(0.3), strokeWidth: 1),
      ),
      titlesData: FlTitlesData(
        show: true,
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(
          axisNameWidget: Text('경과 시간 ($timeUnit)'),
          axisNameSize: 20,
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 30,
            interval: xInterval,
            getTitlesWidget: (value, meta) {
              String labelText;
              if (timeUnit == '시간') {
                labelText = (value / 60.0).toStringAsFixed(1);
              } else {
                labelText = value.toStringAsFixed(0);
              }
              return SideTitleWidget(
                axisSide: meta.axisSide,
                child: Text(labelText, style: const TextStyle(fontSize: 10)),
              );
            },
          ),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 40,
            interval: yInterval,
            getTitlesWidget: (value, meta) {
              return Text(value.toStringAsFixed(1), style: const TextStyle(fontSize: 10));
            },
          ),
        ),
      ),
      borderData: FlBorderData(
        show: true,
        border: Border.all(color: const Color(0xff37434d), width: 1),
      ),
      minX: minX,
      maxX: maxXMinutes,
      minY: minY,
      maxY: maxY,
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: true,
          color: lineColor,
          barWidth: 2,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(show: false),
        ),
      ],
    );
  }

  // 6. 최근 세션 선택기 위젯
  Widget _buildSessionSelector() {
    if (_sessionSummaries.isEmpty) {
      return const SizedBox(
        height: 100,
        child: Center(
          child: Text('최근 수면 세션 기록이 없습니다.'),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '최근 7개 수면 세션',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 120, // 카드의 높이
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: _sessionSummaries.length,
            itemBuilder: (context, index) {
              final summary = _sessionSummaries[index];
              final isSelected = summary.sessionKey == _selectedSessionKey;
              final analysis = summary.analysis;
              final Color borderColor = isSelected ? analysis.overallColor : Colors.transparent;

              return GestureDetector(
                onTap: () {
                  if (!isSelected) {
                    _loadSensorDataForSession(summary.sessionKey);
                  }
                },
                child: Card(
                  margin: const EdgeInsets.only(right: 12),
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: borderColor, width: isSelected ? 3 : 1),
                  ),
                  child: Container(
                    width: 150,
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '#${_sessionSummaries.length - index}', // 최신순으로 1, 2, 3..
                          style: TextStyle(
                              fontSize: 12,
                              color: isSelected ? analysis.overallColor : Colors.grey,
                              fontWeight: FontWeight.bold
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          summary.dateText,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            Icon(analysis.overallIcon, color: analysis.overallColor, size: 20),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                analysis.overallStatus, // '최적', '매우 좋음' 등 표시
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: analysis.overallColor,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        // 점수 표시로 변경
                        Text(
                          '${analysis.sleepScore.toStringAsFixed(0)}점',
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const Divider(height: 25),
      ],
    );
  }

  // 7. 현재 선택된 세션의 상세 분석 카드 위젯
  Widget _buildSessionAnalysisCard(String currentSensorType) {
    if (_currentAnalysisResult == null || _selectedSessionKey == null) {
      return const SizedBox.shrink();
    }

    final AnalysisResult analysis = _currentAnalysisResult!;

    // 현재 선택된 센서의 필드명 찾기 (예: '온도 (°C)' -> 'temperature')
    final String fieldName = _mapSensorTypeToFieldName(currentSensorType);

    // 현재 센서의 최적 비율 값
    final double currentPercentage = analysis.optimalPercentage[fieldName] ?? 0.0;

    // 백분율에 따른 색상 결정
    Color indicatorColor;
    if (currentPercentage >= 80) {
      indicatorColor = Colors.lightGreen.shade600;
    } else if (currentPercentage >= 50) {
      indicatorColor = Colors.amber.shade600;
    } else {
      indicatorColor = Colors.redAccent;
    }

    // 센서의 임계값 및 단위
    String thresholdRange = 'N/A';
    String unit = '';

    List<double>? threshold;
    if (fieldName.isNotEmpty) {
      threshold = _kThresholds[fieldName];
    }

    if (threshold != null) {
      thresholdRange = '${threshold[0].toStringAsFixed(0)}~${threshold[1].toStringAsFixed(0)}';
    }

    if (fieldName == 'co2') unit = 'PPM';
    else if (fieldName == 'temperature') unit = '°C';
    else if (fieldName == 'humidity') unit = '%';
    else if (fieldName == 'light') unit = 'Lux';
    else if (fieldName == 'sound') unit = 'dB';


    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      margin: const EdgeInsets.only(bottom: 20),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. 수면 점수 요약 섹션
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(analysis.overallIcon, size: 40, color: analysis.overallColor),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 제목 변경
                      const Text(
                        '수면 환경 점수 (100점 만점)',
                        style: TextStyle(fontSize: 14, color: Colors.grey),
                      ),
                      Text(
                        // 상태명 변경 없음 (최적, 보통 등)
                        analysis.overallStatus,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: analysis.overallColor,
                        ),
                      ),
                    ],
                  ),
                ),
                // 점수 표시로 변경
                Text(
                  '${analysis.sleepScore.toStringAsFixed(0)}점',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),

            const Divider(height: 30, thickness: 1),

            // 2. 현재 탭 센서의 상세 분석 섹션
            const Text(
              '선택 항목 최적 범위 유지 비율',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),

            Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: indicatorColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 현재 센서 이름 및 최적 범위 표시
                      Text(
                        // CO2의 경우 이제 '400~1000 PPM'으로 표시됩니다.
                        '$currentSensorType (최적: $thresholdRange $unit)',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                      // 현재 센서의 유지 비율 표시 (이 부분은 백분율 유지)
                      Text(
                        '총 시간의 ${currentPercentage.toStringAsFixed(1)}% 만족',
                        style: TextStyle(fontSize: 20, color: indicatorColor, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    if (_sessionSummaries.isEmpty && !_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('수면 데이터 시각화')),
        body: const Center(
          child: Text('Firebase tes5 노드에 기록된 수면 세션이 없습니다.'),
        ),
      );
    }

    // 앱바 제목에 수면 점수 추가 (선택된 세션이 있을 경우)
    String appBarTitle = '수면 환경 데이터';
    if (_selectedSessionKey != null && _currentAnalysisResult != null) {
      final score = _currentAnalysisResult!.sleepScore.toStringAsFixed(0);
      final date = DateFormat('MM월 dd일 HH:mm').format(DateTime.fromMillisecondsSinceEpoch(int.parse(_selectedSessionKey!)));
      // 점수 표시
      appBarTitle = '$date 세션 (점수: $score점)';
    }

    return DefaultTabController(
      length: _sensorConfigs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(appBarTitle), // 점수 포함된 제목으로 변경
          centerTitle: true,
          bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabs: _sensorConfigs.keys.map((name) => Tab(text: name)).toList(),
          ),
        ),
        body: _isLoading && _currentDataPoints.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
          controller: _tabController,
          children: _sensorConfigs.entries.map((entry) {
            String sensorType = entry.key;
            Color lineColor = entry.value;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. 최근 세션 선택기
                  _buildSessionSelector(),

                  // 2. 현재 세션 요약 및 상세 분석 카드
                  _buildSessionAnalysisCard(sensorType),

                  if (_selectedSessionKey != null)
                    Text(
                      '선택 세션: tes5/$_selectedSessionKey',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),

                  // 3. 그래프 제목
                  const SizedBox(height: 20),
                  Text(
                    '$sensorType 변화 그래프',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),

                  // 4. 시각화 차트 영역
                  AspectRatio(
                    aspectRatio: 1.70,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 18, left: 12, top: 24, bottom: 12),
                      child: LineChart(
                        getChartData(sensorType, lineColor),
                      ),
                    ),
                  ),

                  // 5. 로드된 데이터 목록 (사용자 요청에 따라 제거됨)
                  // const Divider(),
                  // _buildDataList(sensorType),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

// 8. 로드된 데이터 목록 표시 위젯 (사용자 요청으로 제거됨)
/*
  Widget _buildDataList(String currentSensorType) {
    if (_currentDataPoints.isEmpty) {
      return const SizedBox.shrink();
    }

    // 현재 센서 타입에 해당하는 필드 이름과 단위 가져오기
    String fieldName = _mapSensorTypeToFieldName(currentSensorType);
    String unit = '';

    if (currentSensorType.contains('CO2')) unit = 'PPM';
    else if (currentSensorType.contains('온도')) unit = '°C';
    else if (currentSensorType.contains('습도')) unit = '%';
    else if (currentSensorType.contains('조도')) unit = 'Lux';
    else if (currentSensorType.contains('소음')) unit = 'dB';


    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('\n--- 로드된 데이터 목록 (최신 10개) - $currentSensorType ---', style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),

        ..._currentDataPoints.reversed.take(10).map((point) {
          final pointScoreResult = _calculateDataPointScore(point);
          final pointStatus = pointScoreResult['status'] as String;
          final pointScore = pointScoreResult['score'] as int;

          // 현재 선택된 센서의 값만 추출
          dynamic sensorValue;
          bool isOptimal = false;

          if (fieldName == 'co2') {
            sensorValue = point.co2;
            isOptimal = _isWithinThreshold(point.co2.toDouble(), _kThresholds['co2']!);
          } else if (fieldName == 'temperature') {
            sensorValue = point.temperature;
            isOptimal = _isWithinThreshold(point.temperature, _kThresholds['temperature']!);
          } else if (fieldName == 'humidity') {
            sensorValue = point.humidity;
            isOptimal = _isWithinThreshold(point.humidity, _kThresholds['humidity']!);
          } else if (fieldName == 'light') {
            sensorValue = point.light;
            isOptimal = _isWithinThreshold(point.light.toDouble(), _kThresholds['light']!);
          } else if (fieldName == 'sound') {
            sensorValue = point.sound;
            isOptimal = _isWithinThreshold(point.sound.toDouble(), _kThresholds['sound']!);
          }

          // 표시할 상세 값 문자열 (소수점 처리)
          String valueText = sensorValue is double
              ? sensorValue.toStringAsFixed(1)
              : sensorValue.toString();

          // 최적 범위 텍스트 및 색상
          Color detailColor = isOptimal ? Colors.green.shade600 : Colors.redAccent;

          return Card(
            margin: const EdgeInsets.only(bottom: 8.0),
            child: ListTile(
              leading: Icon(
                isOptimal ? Icons.check_circle_outline : Icons.warning_amber_outlined,
                color: isOptimal ? Colors.green.shade600 : Colors.redAccent,
              ),
              title: Text(DateFormat('M월 d일 HH:mm:ss').format(point.dateTime)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$currentSensorType: $valueText $unit',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: detailColor
                    ),
                  ),
                  Text(
                      '환경 만족 항목: $pointScore/5 ($pointStatus)',
                      style: const TextStyle(fontSize: 12, color: Colors.grey)
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ],
    );
  }
  */
}