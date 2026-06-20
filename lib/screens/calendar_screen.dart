import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:home_widget/home_widget.dart'; // 위젯 연동 필수

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  Map<DateTime, List<Map<String, dynamic>>> _events = {};
  List<Map<String, dynamic>> _selectedEvents = [];

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();

  final supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    fetchSchedulesFromSupabase();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  // 1. 위젯 업데이트 전용 함수 (전체 일정 중 최신 5개)
  Future<void> _updateWidgetData(List<dynamic> allData) async {
    StringBuffer sb = StringBuffer();
    final String todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

    // 전체 데이터 중 오늘 날짜와 같거나 큰 데이터만 필터링
    final futureSchedules = allData.where((item) {
      return (item['date'] as String).compareTo(todayStr) >= 0;
    }).toList();

    // 필터링된 데이터 중 상위 5개만 추출
    for (var item in futureSchedules.take(5)) {
      String title = item['title'] ?? '제목 없음';
      String rawDate = (item['date'] ?? "0000-00-00").toString();
      String formattedDate = rawDate.length >= 10
          ? rawDate.substring(5).replaceAll('-', '/')
          : "00/00";

      sb.writeln("$formattedDate | $title");
    }

    String finalContent = sb.toString().trim();
    if (finalContent.isEmpty) finalContent = "등록된 일정이 없습니다.";

    // 데이터 저장 키값은 동일하게 유지
    await HomeWidget.saveWidgetData<String>('app_title', "전체 일정(최신)");
    await HomeWidget.saveWidgetData<String>('app_content', finalContent);

    await HomeWidget.updateWidget(
      name: 'MyWidgetProvider',
      androidName: 'MyWidgetProvider',
    );
  }

  // 2. Supabase에서 데이터 가져오기
  Future<void> fetchSchedulesFromSupabase() async {
    try {
      final List<dynamic> data = await supabase
          .from('schedules')
          .select()
          .order('date', ascending: true);

      Map<DateTime, List<Map<String, dynamic>>> newEvents = {};

      for (var item in data) {
        DateTime date = DateTime.parse(item['date']);
        DateTime dateKey = DateTime(date.year, date.month, date.day);

        if (newEvents[dateKey] == null) newEvents[dateKey] = [];
        newEvents[dateKey]!.add(item);
      }

      setState(() {
        _events = newEvents;
        if (_selectedDay != null) {
          _selectedEvents = _getEventsForDay(_selectedDay!);
        }
      });

      // ★ 데이터를 가져온 후 홈 화면 위젯도 같이 갱신합니다.
      await _updateWidgetData(data);

    } catch (e) {
      debugPrint("데이터 로드 에러: $e");
    }
  }

  // 3. 일정 추가
  Future<void> addSchedule(DateTime date, String title, String content) async {
    try {
      await supabase.from('schedules').insert({
        'title': title,
        'context': content,
        'date': DateFormat('yyyy-MM-dd').format(date),
      });

      // 성공 시 데이터 다시 불러오기 (위젯 업데이트 포함됨)
      await fetchSchedulesFromSupabase();

      if (mounted) Navigator.pop(context);
      _titleController.clear();
      _contentController.clear();
    } catch (e) {
      debugPrint("추가 에러: $e");
    }
  }

  // 4. 일정 삭제
  Future<void> deleteSchedule(int id) async {
    try {
      await supabase.from('schedules').delete().eq('id', id);
      // 삭제 후 즉시 갱신
      await fetchSchedulesFromSupabase();
    } catch (e) {
      debugPrint("삭제 에러: $e");
    }
  }

  List<Map<String, dynamic>> _getEventsForDay(DateTime day) {
    DateTime dateKey = DateTime(day.year, day.month, day.day);
    return _events[dateKey] ?? [];
  }

  void _showAddDialog() {
    if (_selectedDay == null) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("${_selectedDay!.month}월 ${_selectedDay!.day}일 일정 추가"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: _titleController, decoration: const InputDecoration(labelText: "제목 (필수)")),
            const SizedBox(height: 10),
            TextField(controller: _contentController, decoration: const InputDecoration(labelText: "상세 내용")),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("취소")),
          ElevatedButton(
            onPressed: () {
              if (_titleController.text.isNotEmpty) {
                addSchedule(_selectedDay!, _titleController.text, _contentController.text);
              }
            },
            child: const Text("저장"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("일정 관리")),
      floatingActionButton: FloatingActionButton(
          onPressed: _showAddDialog,
          child: const Icon(Icons.add)
      ),
      body: Column(
        children: [
          TableCalendar(
            locale: 'ko_KR',
            firstDay: DateTime(2020),
            lastDay: DateTime(2030),
            focusedDay: _focusedDay,
            calendarFormat: _calendarFormat,
            eventLoader: _getEventsForDay,
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            onDaySelected: (selectedDay, focusedDay) {
              setState(() {
                _selectedDay = selectedDay;
                _focusedDay = focusedDay;
                _selectedEvents = _getEventsForDay(selectedDay);
              });
            },
            onFormatChanged: (format) => setState(() => _calendarFormat = format),
          ),
          const Divider(),
          Expanded(
            child: ListView.builder(
              itemCount: _selectedEvents.length,
              itemBuilder: (context, index) {
                final event = _selectedEvents[index];
                return ListTile(
                  title: Text(event['title'] ?? ''),
                  subtitle: Text(event['context'] ?? ''),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete),
                    onPressed: () => deleteSchedule(event['id']),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}