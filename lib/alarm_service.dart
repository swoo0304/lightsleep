import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/services.dart';

class AlarmService {
  static final _notifications = FlutterLocalNotificationsPlugin();

  // 알람 ID 상수
  static const int bedtimeAlarmId = 0; // 취침 알람 ID
  static const int wakeupAlarmId = 1;  // 기상 알람 ID

  // 1. 초기화 함수
  static Future<void> initialize() async {
    tz.initializeTimeZones();

    if (tz.timeZoneDatabase.locations.isNotEmpty) {
      // 로컬 시간대 설정
      tz.setLocalLocation(tz.getLocation(tz.local.name));
    }

    const AndroidInitializationSettings androidSettings =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings iosSettings =
    DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initializationSettings =
    InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(
      initializationSettings,
    );
  }

  // 2. 정확한 알람 권한 요청
  static Future<bool> requestExactAlarmPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        // Android 12 (API 31) 이상에서는 SCHEDULE_EXACT_ALARM 권한이 필요합니다.
        final status = await Permission.scheduleExactAlarm.status;

        if (status.isDenied) {
          final requestedStatus = await Permission.scheduleExactAlarm.request();
          return requestedStatus.isGranted;
        }
        return status.isGranted;
      } on PlatformException catch (e) {
        if (kDebugMode) {
          print("Permission check failed (PlatformException): $e");
        }
        // 권한 체크가 실패해도 기본적으로는 true를 반환하여 알람 스케줄링을 시도합니다.
        return true;
      }
    }
    // iOS나 다른 플랫폼은 해당 권한이 필요 없습니다.
    return true;
  }

  // 3. 알람 예약 함수 (TimeOfDay 대신 이미 계산된 DateTime을 받도록 시그니처 수정)
  static Future<void> scheduleAlarm({
    required int id,
    required DateTime dateTime, // 💡 DateTime 인자로 변경
  }) async {
    final bool hasPermission = await requestExactAlarmPermission();

    if (!hasPermission) {
      if (kDebugMode) {
        print('Error: Exact Alarm permission denied. Cannot schedule alarm.');
      }
      return;
    }

    // 💡 전달받은 DateTime을 TZDateTime으로 변환하여 사용
    final scheduledDate = tz.TZDateTime.from(dateTime, tz.local);


    // ID에 따라 제목과 내용을 명확히 분리하여 오류 방지
    String title;
    String body;
    if (id == bedtimeAlarmId) {
      title = '곧 취침 시간입니다!';
      body = '설정하신 취침 시간이 되었습니다. 좋은 밤 되세요.';
    } else if (id == wakeupAlarmId) {
      title = '일어날 시간입니다!';
      body = '설정하신 기상 시간이 되었습니다. 활기찬 하루를 시작하세요.';
    } else {
      if (kDebugMode) {
        print('Invalid alarm ID: $id');
      }
      return;
    }


    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'alarm_channel_id',
      '수면 알람',
      channelDescription: '취침 및 기상 알람 채널',
      importance: Importance.max,
      priority: Priority.high,

      // 🚀 핵심: 전체 화면 알람 활성화
      fullScreenIntent: true,
      enableVibration: true,
      playSound: true,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    try {
      await _notifications.zonedSchedule(
        id,
        title,
        body,
        scheduledDate, // 계산된 다음 알람 시각 사용
        notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle, // 정확한 시간 예약 설정
        uiLocalNotificationDateInterpretation:
        UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time, // 매일 반복 예약
      );

      if (kDebugMode) {
        print('Alarm scheduled successfully for $title (ID $id) at $scheduledDate');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Alarm scheduling failed: $e');
      }
    }
  }

  // 4. 알람 취소 함수
  static Future<void> cancelAlarm(int id) async {
    await _notifications.cancel(id);
    if (kDebugMode) {
      print('Alarm cancelled: ID $id');
    }
  }

  // 5. 모든 알람 취소 (추가된 함수)
  static Future<void> cancelAllAlarms() async {
    await _notifications.cancelAll();
    if (kDebugMode) {
      print('✅ All alarms cancelled.');
    }
  }

  // 6. 알람 활성화 여부 확인
  static Future<bool> isAlarmScheduled(int id) async {
    final pendingNotifications = await _notifications.pendingNotificationRequests();
    return pendingNotifications.any((request) => request.id == id);
  }
}