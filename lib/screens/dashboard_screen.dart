import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../constants.dart';
import 'calendar_screen.dart';
import 'map_screen.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:home_widget/home_widget.dart';

class MainDashboard extends StatefulWidget {
  const MainDashboard({super.key});

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard> {
  String weatherTemp = "--";
  String weatherIcon = "☀️";
  List<Map<String, dynamic>> todaySchedules = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchWeather();
    fetchTodaySchedule(); // 화면 UI용 오늘 일정 불러오기
    updateWidgetWithAllSchedules(); // ★ 위젯용 전체 일정 5개 불러오기
  }

  // lib/screens/dashboard_screen.dart 내부

  Future<void> updateWidgetWithAllSchedules() async {
    try {
      final String today = DateFormat('yyyy-MM-dd').format(DateTime.now());

      final response = await Supabase.instance.client
          .from('schedules')
          .select()
          .gte('date', today) // 지난 일정 제외
          .order('date', ascending: true)
          .limit(5);

      final List<Map<String, dynamic>> allSchedules = List<Map<String, dynamic>>.from(response);
      StringBuffer sb = StringBuffer();

      for (var item in allSchedules) {
        String title = item['title'] ?? '제목 없음';

        // 1. 날짜 데이터 가져오기 (예: 2026-01-29)
        String rawDate = (item['date'] ?? "0000-00-00").toString();

        // 2. 월/일만 추출 (01-29 형식)
        String formattedDate = rawDate.length >= 10
            ? rawDate.substring(5).replaceAll('-', '/')
            : "00/00";

        // 3. ★ 출력 형식을 바꿉니다: "01/29 | 제목"
        sb.writeln("$formattedDate | $title");
      }

      String finalContent = sb.toString().trim();
      if (finalContent.isEmpty) finalContent = "등록된 일정이 없습니다.";

      await HomeWidget.saveWidgetData<String>('app_title', "전체 일정(최신)");
      await HomeWidget.saveWidgetData<String>('app_content', finalContent);

      await HomeWidget.updateWidget(
        name: 'MyWidgetProvider',
        androidName: 'MyWidgetProvider',
      );
    } catch (e) {
      print("위젯 업데이트 에러: $e");
    }
  }

  // 날씨 가져오기 (기존 동일)
  Future<void> fetchWeather() async {
    if (weatherApiKey == "여기에_API_키를_넣으세요") return;
    double lat = 37.5665;
    double lon = 126.9780;
    var url = Uri.parse("https://api.openweathermap.org/data/2.5/weather?lat=$lat&lon=$lon&appid=$weatherApiKey&units=metric");
    try {
      var response = await http.get(url);
      if (response.statusCode == 200) {
        var data = jsonDecode(response.body);
        setState(() {
          weatherTemp = data['main']['temp'].round().toString();
          String main = data['weather'][0]['main'];
          if (main == 'Clouds') weatherIcon = "☁️";
          else if (main == 'Rain') weatherIcon = "☔";
          else if (main == 'Snow') weatherIcon = "☃️";
          else weatherIcon = "☀️";
        });
      }
    } catch (e) {
      print("날씨 에러: $e");
    }
  }

  // 오늘 일정 가져오기 (화면 표시용)
  Future<void> fetchTodaySchedule() async {
    if (!mounted) return;
    setState(() => isLoading = true);

    try {
      final String todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final List<dynamic> response = await Supabase.instance.client
          .from('schedules')
          .select()
          .eq('date', todayStr);

      if (mounted) {
        setState(() {
          todaySchedules = List<Map<String, dynamic>>.from(response);
        });
      }
    } catch (e) {
      print("오늘 일정 불러오기 에러: $e");
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _goToCalendar() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CalendarScreen()),
    ).then((_) {
      // 달력에서 돌아올 때 화면과 위젯을 모두 최신화합니다.
      fetchTodaySchedule();
      updateWidgetWithAllSchedules();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 날씨 카드
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF6C63FF), Color(0xFF8A84FF)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [BoxShadow(color: const Color(0xFF6C63FF).withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 10))]
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("오늘의 날씨", style: TextStyle(color: Colors.white70, fontSize: 16)),
                        const SizedBox(height: 5),
                        Text("$weatherTemp°", style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    Text(weatherIcon, style: const TextStyle(fontSize: 50)),
                  ],
                ),
              ),
              const SizedBox(height: 25),
              Center(
                child: Column(
                  children: const [
                    Text("My Story", style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Color(0xFF6C63FF))),
                    Text("Make Your Story", style: TextStyle(color: Colors.grey)),
                  ],
                ),
              ),
              const SizedBox(height: 25),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 180,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20)]),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("오늘의 일정", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 10),
                          Expanded(
                            child: isLoading
                                ? const Center(child: CircularProgressIndicator())
                                : todaySchedules.isEmpty
                                ? const Text("일정이 없습니다.", style: TextStyle(color: Colors.grey))
                                : ListView.builder(
                              itemCount: todaySchedules.length,
                              itemBuilder: (ctx, idx) {
                                final plan = todaySchedules[idx];
                                return Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text("• ${plan['title']}", maxLines: 1, overflow: TextOverflow.ellipsis)
                                );
                              },
                            ),
                          )
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: GestureDetector(
                      onTap: _goToCalendar,
                      child: Container(
                        height: 180,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20)]),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.calendar_month, size: 40, color: Color(0xFF6C63FF)),
                            SizedBox(height: 10),
                            Text("전체 일정", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            Text("관리하기", style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // 나의 주식 및 개발중 섹션 (생략 가능)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(25),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFFF6584), Color(0xFFFF8FA3)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [BoxShadow(color: const Color(0xFFFF6584).withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 5))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text("📈 나의 주식", style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                    SizedBox(height: 5),
                    Text("관심 종목 확인하러 가기", style: TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // 나의 지도 섹션
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const MapScreen()),
                  );
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(25),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF00B4DB), Color(0xFF0083B0)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [BoxShadow(color: const Color(0xFF0083B0).withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 5))],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text("🗺️ 나의 지도", style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                      SizedBox(height: 5),
                      Text("나만의 장소 확인하러 가기", style: TextStyle(color: Colors.white70)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}