import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:home_widget/home_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'screens/dashboard_screen.dart';
import 'screens/calendar_screen.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'login_screen.dart';
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env"); // 추가
  await initializeDateFormatting('ko_KR', null);
  await Supabase.initialize(
    url: 'https://envbhjjjqbwidntkyigl.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImVudmJoampqcWJ3aWRudGt5aWdsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjY2ODcyOTIsImV4cCI6MjA4MjI2MzI5Mn0.blk8mSolIBrpYHwD1cMA9CtW04zEXAy370SoqdrBBTw',
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.indigo),
      // ★ 시작 화면을 무조건 MainDashboard로 고정하지 않고, 로그인 상태에 따라 분기합니다.
      home: StreamBuilder<AuthState>(
        stream: Supabase.instance.client.auth.onAuthStateChange,
        builder: (context, snapshot) {
          // 출입증(Session)을 확인
          final session = snapshot.data?.session;
          
          if (session != null) {
            // 출입증이 있으면(로그인 상태) 유저님의 원래 화면인 MainDashboard()로 바로 이동!
            return MainDashboard();
          } else {
            // 출입증이 없으면(로그아웃 상태) 외부인을 막기 위한 LoginScreen() 띄움!
            return LoginScreen();
          }
        },
      ),
    );
  }
}

class SchedulePage extends StatefulWidget {
  const SchedulePage({super.key});

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  final supabase = Supabase.instance.client;
  List<Map<String, dynamic>> scheduleList = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchAllSchedules();
  }

  // 1. 목록 가져오기
  Future<void> fetchAllSchedules() async {
    try {
      // 오늘 날짜 문자열 생성 (YYYY-MM-DD)
      final String today = DateFormat('yyyy-MM-dd').format(DateTime.now());

      // .gte('date', today) 를 추가하여 지난 일정 제외
      final response = await supabase
          .from('schedules')
          .select()
          .gte('date', today)
          .order('date', ascending: true);

      setState(() {
        scheduleList = List<Map<String, dynamic>>.from(response);
        isLoading = false;
      });

      updateWidget();
    } catch (e) {
      print("❌ 에러 발생: $e");
    }
  }

  // 2. 추가/삭제 기능
  Future<void> addSchedule(String title, String content, DateTime date) async {
    await Supabase.instance.client.from('schedules').insert({
      'title': title,
      'context': content,
      'date': DateFormat('yyyy-MM-dd').format(date),
    });
    fetchAllSchedules();
  }

  Future<void> deleteSchedule(int id) async {
    await Supabase.instance.client.from('schedules').delete().eq('id', id);
    fetchAllSchedules();
  }

  // 3. 위젯 갱신
  Future<void> updateWidget() async {
    StringBuffer sb = StringBuffer();

    print("보낼 일정 개수: ${scheduleList.length}");

    for (var item in scheduleList.take(5)) {
      String title = item['title'] ?? '제목 없음';

      // 1. 날짜 데이터 가져오기 (YYYY-MM-DD)
      String rawDate = (item['date'] ?? "0000-00-00").toString();

      // 2. 월/일만 추출하여 포맷팅 (예: 01/29)
      String formattedDate = rawDate.length >= 10
          ? rawDate.substring(5).replaceAll('-', '/')
          : "00/00";

      // 3. ★ 대시보드와 동일하게 "날짜 | 제목" 형식으로 저장합니다.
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
  }

  // 4. 입력 창 (패키지 없이 작동)
  void showAddDialog() {
    final tCon = TextEditingController();
    final cCon = TextEditingController();
    DateTime sDate = DateTime.now();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setST) => AlertDialog(
          title: const Text("새 일정 추가"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: tCon, decoration: const InputDecoration(labelText: "제목")),
              TextField(controller: cCon, decoration: const InputDecoration(labelText: "내용")),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () async {
                  final p = await showDatePicker(
                    context: context,
                    initialDate: sDate,
                    firstDate: DateTime(2024),
                    lastDate: DateTime(2030),
                  );
                  if (p != null) setST(() => sDate = p);
                },
                child: Text("날짜 선택: ${DateFormat('yyyy-MM-dd').format(sDate)}"),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("취소")),
            ElevatedButton(
              onPressed: () {
                if (tCon.text.isNotEmpty) {
                  addSchedule(tCon.text, cCon.text, sDate);
                  Navigator.pop(context);
                }
              },
              child: const Text("저장"),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("내 일정 관리")),
      floatingActionButton: FloatingActionButton(
        onPressed: showAddDialog,
        child: const Icon(Icons.add),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
        itemCount: scheduleList.length,
        itemBuilder: (context, i) {
          final item = scheduleList[i];
          return ListTile(
            title: Text(item['title'] ?? ""),
            subtitle: Text("${item['date']} - ${item['context']}"),
            trailing: IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () => deleteSchedule(item['id']),
            ),
          );
        },
      ),
    );
  }
}