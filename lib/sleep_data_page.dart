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
const Map<String, List<double>> _kThresholds = {
  'temperature': [22.0, 26.0], // 온도 (°C)
  'humidity': [40.0, 60.0],    // 습도 (%)
  'co2': [000.0, 1000.0],      // CO2 (PPM)
  'light': [000.0, 200.0],     // 조도 (Lux)
  'sound': [000.0, 600.0],     // 소음 (dB)
};

// --------------------
// B. 분석 결과 및 세션 요약 데이터 모델
// --------------------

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

  // 4. 센서 데이터 타입에 따라 FlSpot 리스트와 최대/최소 Y값을 반환하는 함수
  Map<String, dynamic> getSensorData(String sensorType) {
    if (_currentDataPoints.isEmpty) {
      return {'spots': <FlSpot>[], 'maxY': 1.0, 'minY': 0.0, 'maxX': 1.0, 'timeUnit': '초'};
    }

    final int startTime = _currentDataPoints.first.timestamp;

    double maxVal = double.negativeInfinity;
    double minVal = double.infinity;
    double maxX = 0.0;

    final fieldName = _mapSensorTypeToFieldName(sensorType);

    List<FlSpot> spots = _currentDataPoints.map((point) {
      double value;
      switch (fieldName) {
        case 'co2':
          value = point.co2.toDouble();
          break;
        case 'temperature':
          value = point.temperature;
          break;
        case 'humidity':
          value = point.humidity;
          break;
        case 'light':
          value = point.light.toDouble();
          break;
        case 'sound':
          value = point.sound.toDouble();
          break;
        default:
          value = 0.0;
      }

      final xTime = (point.timestamp - startTime) / 1000.0; // 초 단위 시간
      if (xTime > maxX) maxX = xTime;
      if (value > maxVal) maxVal = value;
      if (value < minVal) minVal = value;

      return FlSpot(xTime, value);
    }).toList();

    // Max/Min 보정
    if (spots.length == 1) {
      minVal = max(0.0, maxVal - 10.0);
      maxVal = maxVal + 10.0;
    } else if (minVal == maxVal) {
      minVal = max(0.0, minVal - 10.0);
      maxVal = maxVal + 10.0;
    } else {
      double padding = (maxVal - minVal) * 0.1;
      maxVal += padding;
      minVal = max(0.0, minVal - padding);
    }

    // 데이터 포인트가 하나일 경우 차트 오류 방지를 위해 최소값 1.0으로 설정
    if (maxX == 0.0) {
      maxX = 1.0;
    }


    return {
      'spots': spots,
      'maxY': maxVal,
      'minY': minVal,
      'maxX': maxX,
      'timeUnit': '초', // x축 단위
    };
  }

  // ===============================================
  // UI 통일을 위한 커스텀 위젯
  // ===============================================

  // ✅ LightControlPage의 대형 버튼 스타일을 적용한 수면 점수 표시 카드
  Widget _buildScoreDisplayCard(AnalysisResult analysis) {
    final score = analysis.sleepScore;
    final color = analysis.overallColor;

    return Center(
      child: Container(
        width: 180,
        height: 180,
        margin: const EdgeInsets.only(bottom: 20, top: 20),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withOpacity(0.9),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.5),
              blurRadius: 20,
              spreadRadius: 5,
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // ----------------------------------------------------
            // 1. "수면 점수 / 100" 텍스트를 위로 배치 (수정됨)
            // ----------------------------------------------------
            Text(
              '수면 점수 / 100',
              style: TextStyle(
                fontSize: 15, // 크기 약간 확대
                fontWeight: FontWeight.w500,
                color: Colors.white.withOpacity(0.8),
              ),
            ),
            const SizedBox(height: 2), // 간격 줄임
            // ----------------------------------------------------
            // 2. 점수 숫자 텍스트를 크게 배치 (수정됨)
            // ----------------------------------------------------
            Text(
              '${score.toStringAsFixed(1)}',
              style: const TextStyle(
                fontSize: 60, // 크기 대폭 확대 (48 -> 60)
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            // ----------------------------------------------------
            // 3. 상태 텍스트를 점수 아래에 배치
            // ----------------------------------------------------
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(analysis.overallIcon, size: 16, color: Colors.white),
                const SizedBox(width: 4),
                Text(
                  analysis.overallStatus,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ✅ LightControlPage의 하단 제어 버튼 스타일을 적용한 세션 선택 카드
  Widget _buildSessionCard(SessionSummary summary) {
    final isSelected = summary.sessionKey == _selectedSessionKey;
    final color = isSelected ? Colors.indigo.shade700 : summary.analysis.overallColor.withOpacity(0.8);
    final borderColor = isSelected ? Colors.indigo.shade300 : Colors.transparent;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 8.0),
      elevation: isSelected ? 8 : 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: borderColor, width: 3),
      ),
      child: InkWell(
        onTap: () => _loadSensorDataForSession(summary.sessionKey),
        borderRadius: BorderRadius.circular(15),
        child: Container(
          width: 120,
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                summary.dateText.split(' ')[0], // 날짜
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              Text(
                summary.dateText.split(' ')[1], // 시간
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.white70,
                ),
              ),
              const Divider(height: 10, thickness: 1, color: Colors.white30),
              Icon(summary.analysis.overallIcon, size: 24, color: Colors.white),
              const SizedBox(height: 4),
              Text(
                summary.analysis.overallStatus,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ✅ 센서 데이터 그래프 위젯
  Widget _buildSensorLineChart(String sensorType, Color color) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: Colors.indigo));
    }

    final data = getSensorData(sensorType);
    final spots = data['spots'] as List<FlSpot>;
    final maxY = data['maxY'] as double;
    final minY = data['minY'] as double;
    final maxX = data['maxX'] as double; // 0이 아님을 보장

    if (spots.isEmpty) {
      return Center(
        child: Text(
          '선택된 세션에 데이터가 없습니다.',
          style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
        ),
      );
    }

    // ====================================================================
    // LineChartBarData 구성
    // ====================================================================

    List<LineChartBarData> bars = [];

    // 1. 메인 데이터 라인 및 선 아래 전체 영역 채우기
    bars.add(LineChartBarData(
      spots: spots,
      isCurved: true,
      color: color,
      barWidth: 3,
      isStrokeCapRound: true,
      dotData: const FlDotData(show: false),
      belowBarData: BarAreaData(
        show: true,
        color: color.withOpacity(0.3), // 선 아래 전체 영역 채우기
      ),
    ));


    return Padding(
      // 좌우 패딩만 유지하고 상하 패딩은 titlesData에서 조정하여 오버플로우 방지
      padding: const EdgeInsets.symmetric(horizontal: 12.0),
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            show: true,
            drawVerticalLine: true,
            horizontalInterval: (maxY - minY) / 5,
            verticalInterval: maxX / 6,
            getDrawingHorizontalLine: (value) => const FlLine(color: Colors.black12, strokeWidth: 1),
            getDrawingVerticalLine: (value) => const FlLine(color: Colors.black12, strokeWidth: 1),
          ),
          titlesData: FlTitlesData(
            show: true,
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 25, // 오버플로우 방지를 위해 25 유지
                interval: maxX / 6,
                getTitlesWidget: (value, meta) {
                  final duration = Duration(seconds: value.toInt());
                  // 1초 미만인 경우 (단일 데이터 포인트로 maxX=1.0인 경우) 오류 방지를 위해
                  if (maxX == 1.0 && value > 0.9) return const Text('시작', style: TextStyle(fontSize: 10, color: Colors.grey));

                  String formatted = DateFormat('HH:mm:ss').format(DateTime(0).add(duration));
                  return Padding(
                    padding: const EdgeInsets.only(top: 4.0), // 패딩 줄임
                    child: Text(formatted, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                  );
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 50, // 레이블 잘림 방지를 위해 50 유지
                interval: (maxY - minY) / 5,
                getTitlesWidget: (value, meta) {
                  // 범위 크기에 따라 소수점 결정: 20 이하면 소수점 1자리, 아니면 정수
                  int decimalPlaces = (maxY - minY) < 20 ? 1 : 0;
                  return Text(value.toStringAsFixed(decimalPlaces),
                      style: const TextStyle(fontSize: 10, color: Colors.grey));
                },
              ),
            ),
          ),
          borderData: FlBorderData(
            show: true,
            border: const Border(
              bottom: BorderSide(color: Colors.black26, width: 2),
              left: BorderSide(color: Colors.black26, width: 2),
              right: BorderSide.none,
              top: BorderSide.none,
            ),
          ),
          minX: 0,
          maxX: maxX,
          minY: minY,
          maxY: maxY,
          lineBarsData: bars, // 수정된 bars 리스트 사용
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    // 로딩 중일 때 기본 분석 결과 사용 (점수 0, 상태 '로딩 중')
    final analysis = _currentAnalysisResult ?? _analyzeDataPoints([]);

    return Scaffold(
      appBar: AppBar(
        title: const Text('수면 환경 분석'),
        centerTitle: true,
        backgroundColor: Colors.indigo, // LightControlPage와 통일
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading && _sessionSummaries.isEmpty
          ? const Center(child: CircularProgressIndicator(color: Colors.indigo))
          : SingleChildScrollView(
        // 하단 오버플로우를 확실히 해결하기 위해 하단 패딩을 50.0으로 조정
        padding: const EdgeInsets.only(bottom: 50.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. 수면 점수 및 상태 표시 (LightControlPage의 전원 버튼 스타일)
            _buildScoreDisplayCard(analysis),

            // 2. 최근 세션 목록 (가로 스크롤 가능한 카드)
            const Padding(
              padding: EdgeInsets.only(left: 24.0, right: 24.0, top: 10, bottom: 10),
              child: Text(
                '최근 수면 기록 (7개)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo),
              ),
            ),
            SizedBox(
              height: 150,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18.0),
                itemCount: _sessionSummaries.length,
                itemBuilder: (context, index) {
                  return _buildSessionCard(_sessionSummaries[index]);
                },
              ),
            ),
            const SizedBox(height: 30),

            // 3. 상세 그래프 및 탭 영역 (Card로 감싸서 UI 통일)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Card(
                elevation: 4,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                child: Column(
                  children: [
                    TabBar(
                      controller: _tabController,
                      isScrollable: true,
                      labelColor: Colors.indigo,
                      unselectedLabelColor: Colors.grey,
                      indicatorColor: Colors.indigo,
                      indicatorSize: TabBarIndicatorSize.label,
                      tabs: _sensorConfigs.keys.map((name) => Tab(text: name)).toList(),
                    ),
                    const Divider(height: 1, color: Colors.black12),
                    SizedBox(
                      height: 300,
                      child: TabBarView(
                        controller: _tabController,
                        children: _sensorConfigs.entries.map((entry) {
                          // 그래프에 좌우 패딩만 적용하여 오버플로우 방지
                          return _buildSensorLineChart(entry.key, entry.value);
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 30),

            // 4. 센서별 최적 비율 표시 (작은 카드)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Card(
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '센서별 최적 환경 유지 비율',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
                      ),
                      const Divider(height: 20, color: Colors.black12),
                      ...analysis.optimalPercentage.entries.map((entry) {
                        // Firebase 필드 이름에서 UI 표시 이름으로 다시 매핑
                        String uiKey;
                        switch (entry.key) {
                          case 'co2': uiKey = 'CO2 (PPM)'; break;
                          case 'temperature': uiKey = '온도 (°C)'; break;
                          case 'humidity': uiKey = '습도 (%)'; break;
                          case 'light': uiKey = '조도 (Lux)'; break;
                          case 'sound': uiKey = '소음 (dB)'; break;
                          default: uiKey = entry.key;
                        }

                        final percentage = entry.value;
                        final color = _sensorConfigs[uiKey] ?? Colors.grey;

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8.0),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                margin: const EdgeInsets.only(right: 10),
                              ),
                              Expanded(
                                child: Text(
                                  uiKey,
                                  style: const TextStyle(fontWeight: FontWeight.w500),
                                ),
                              ),
                              Text(
                                '${percentage.toStringAsFixed(1)}%',
                                style: TextStyle(fontWeight: FontWeight.bold, color: color),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      const SizedBox(height: 10),
                      Text(
                        '최적 범위: 온도(${_kThresholds['temperature']![0]}~${_kThresholds['temperature']![1]}°C), CO2(최대 1000PPM) 등',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      )
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}