import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:home_widget/home_widget.dart'; // 위젯 연동 필수
import 'dart:ui' as ui;
import 'dart:io';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:typed_data';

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
  final GlobalKey _calendarKey = GlobalKey();
  bool _isSharing = false;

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
        if (item['date'] == null) continue;
        DateTime startDate = DateTime.parse(item['date']);
        DateTime endDate = item['end_date'] != null
            ? DateTime.parse(item['end_date'])
            : startDate;

        DateTime startDay = DateTime(startDate.year, startDate.month, startDate.day);
        DateTime endDay = DateTime(endDate.year, endDate.month, endDate.day);

        DateTime d = startDay;
        while (d.isBefore(endDay) || d.isAtSameMomentAs(endDay)) {
          DateTime dateKey = DateTime(d.year, d.month, d.day);
          if (newEvents[dateKey] == null) newEvents[dateKey] = [];
          newEvents[dateKey]!.add(item);
          d = DateTime(d.year, d.month, d.day + 1);
        }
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
  Future<bool> addSchedule({
    required DateTime startDate,
    required DateTime endDate,
    required String title,
    required String content,
  }) async {
    try {
      await supabase.from('schedules').insert({
        'title': title,
        'context': content,
        'date': DateFormat('yyyy-MM-dd').format(startDate),
        'end_date': DateFormat('yyyy-MM-dd').format(endDate),
      });

      // 성공 시 데이터 다시 불러오기 (위젯 업데이트 포함됨)
      await fetchSchedulesFromSupabase();
      return true;
    } catch (e) {
      debugPrint("추가 에러: $e");
      return false;
    }
  }

  // 3-1. 일정 수정
  Future<bool> updateSchedule({
    required int id,
    required DateTime startDate,
    required DateTime endDate,
    required String title,
    required String content,
  }) async {
    try {
      await supabase.from('schedules').update({
        'title': title,
        'context': content,
        'date': DateFormat('yyyy-MM-dd').format(startDate),
        'end_date': DateFormat('yyyy-MM-dd').format(endDate),
      }).eq('id', id);

      // 성공 시 데이터 다시 불러오기 (위젯 업데이트 포함됨)
      await fetchSchedulesFromSupabase();
      return true;
    } catch (e) {
      debugPrint("수정 에러: $e");
      return false;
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

  // 달력 이미지를 캡처하여 시스템 공유 시트를 띄웁니다.
  Future<void> _shareCalendarImage() async {
    if (_isSharing) return;

    setState(() {
      _isSharing = true;
    });

    // 오늘 날짜 및 선택된 날짜 강조가 꺼진 상태로 렌더 트리가 완전히 페인트되도록 300ms 대기 (디버그 모드 대응)
    await Future.delayed(const Duration(milliseconds: 300));

    try {
      // 1. RepaintBoundary를 통해 렌더 객체 획득
      final boundary = _calendarKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception("달력 영역을 찾을 수 없습니다.");
      }

      // 2. 고화질로 이미지 캡처 (pixelRatio: 3.0)
      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);

      // 3. PNG 바이트 획득
      final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception("이미지 변환에 실패했습니다.");
      }
      final Uint8List pngBytes = byteData.buffer.asUint8List();

      // 4. 임시 디렉토리에 파일 저장
      final tempDir = await getTemporaryDirectory();
      final String formattedMonth = DateFormat('yyyy-MM').format(_focusedDay);
      final file = await File('${tempDir.path}/calendar_${formattedMonth}_${DateTime.now().millisecondsSinceEpoch}.png').create();
      await file.writeAsBytes(pngBytes);

      // 5. share_plus를 통해 공유 실행
      if (mounted) {
        await Share.shareXFiles(
          [XFile(file.path)],
          text: '$formattedMonth 일정 달력 공유',
        );
      }

      // 6. 저장된 임시 파일 삭제 (기기 클린업)
      if (await file.exists()) {
        await file.delete();
      }

    } catch (e) {
      debugPrint("공유 에러: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("공유 실패: ${e.toString()}")),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSharing = false;
        });
      }
    }
  }

  List<Map<String, dynamic>> _getEventsForDay(DateTime day) {
    DateTime dateKey = DateTime(day.year, day.month, day.day);
    return _events[dateKey] ?? [];
  }

  void _showAddDialog() {
    if (_selectedDay == null) return;
    
    DateTime dialogStartDate = _selectedDay!;
    DateTime dialogEndDate = _selectedDay!;
    bool isSaving = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text("일정 추가", style: TextStyle(fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: "제목 (필수)",
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 15),
                  TextField(
                    controller: _contentController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: "상세 내용",
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text("기간 설정", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isSaving ? null : () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: dialogStartDate,
                              firstDate: DateTime(2020),
                              lastDate: dialogEndDate,
                            );
                            if (picked != null) {
                              setDialogState(() {
                                dialogStartDate = picked;
                              });
                            }
                          },
                          child: Text(
                            "시작일\n${DateFormat('yyyy-MM-dd').format(dialogStartDate)}",
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4),
                        child: Text("~"),
                      ),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isSaving ? null : () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: dialogEndDate,
                              firstDate: dialogStartDate,
                              lastDate: DateTime(2030),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                dialogEndDate = picked;
                              });
                            }
                          },
                          child: Text(
                            "종료일\n${DateFormat('yyyy-MM-dd').format(dialogEndDate)}",
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSaving ? null : () => Navigator.pop(dialogContext),
                child: const Text("취소"),
              ),
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        if (_titleController.text.trim().isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("제목을 입력해 주세요.")),
                          );
                          return;
                        }
                        
                        setDialogState(() {
                          isSaving = true;
                        });

                        final success = await addSchedule(
                          startDate: dialogStartDate,
                          endDate: dialogEndDate,
                          title: _titleController.text.trim(),
                          content: _contentController.text.trim(),
                        );

                        if (!context.mounted) return;

                        if (success) {
                          _titleController.clear();
                          _contentController.clear();
                          Navigator.pop(dialogContext);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("일정이 성공적으로 추가되었습니다.")),
                          );
                        } else {
                          setDialogState(() {
                            isSaving = false;
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("일정 추가 실패. 다시 시도해 주세요.")),
                          );
                        }
                      },
                child: isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text("저장"),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showEditDialog(Map<String, dynamic> event) {
    final int? eventId = event['id'];
    if (eventId == null) return;

    _titleController.text = event['title'] ?? '';
    _contentController.text = event['context'] ?? '';

    DateTime dialogStartDate = event['date'] != null
        ? DateTime.parse(event['date'])
        : DateTime.now();
    DateTime dialogEndDate = event['end_date'] != null
        ? DateTime.parse(event['end_date'])
        : dialogStartDate;

    bool isSaving = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text("일정 수정", style: TextStyle(fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: "제목 (필수)",
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 15),
                  TextField(
                    controller: _contentController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: "상세 내용",
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text("기간 설정", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isSaving ? null : () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: dialogStartDate,
                              firstDate: DateTime(2020),
                              lastDate: dialogEndDate,
                            );
                            if (picked != null) {
                              setDialogState(() {
                                dialogStartDate = picked;
                              });
                            }
                          },
                          child: Text(
                            "시작일\n${DateFormat('yyyy-MM-dd').format(dialogStartDate)}",
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4),
                        child: Text("~"),
                      ),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isSaving ? null : () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: dialogEndDate,
                              firstDate: dialogStartDate,
                              lastDate: DateTime(2030),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                dialogEndDate = picked;
                              });
                            }
                          },
                          child: Text(
                            "종료일\n${DateFormat('yyyy-MM-dd').format(dialogEndDate)}",
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSaving ? null : () {
                  _titleController.clear();
                  _contentController.clear();
                  Navigator.pop(dialogContext);
                },
                child: const Text("취소"),
              ),
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        if (_titleController.text.trim().isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("제목을 입력해 주세요.")),
                          );
                          return;
                        }
                        
                        setDialogState(() {
                          isSaving = true;
                        });

                        final success = await updateSchedule(
                          id: eventId,
                          startDate: dialogStartDate,
                          endDate: dialogEndDate,
                          title: _titleController.text.trim(),
                          content: _contentController.text.trim(),
                        );

                        if (!context.mounted) return;

                        if (success) {
                          _titleController.clear();
                          _contentController.clear();
                          Navigator.pop(dialogContext);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("일정이 성공적으로 수정되었습니다.")),
                          );
                        } else {
                          setDialogState(() {
                            isSaving = false;
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("일정 수정 실패. 다시 시도해 주세요.")),
                          );
                        }
                      },
                child: isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text("수정 완료"),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("일정 관리"),
        actions: [
          IconButton(
            icon: _isSharing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.share),
            onPressed: _shareCalendarImage,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
          onPressed: _showAddDialog,
          child: const Icon(Icons.add)
      ),
      body: Column(
        children: [
          RepaintBoundary(
            key: _calendarKey,
            child: Container(
              color: Colors.white, // 캡처 시 흰색 배경 유지 (다크 모드 등 가독성 보장)
              child: TableCalendar(
                locale: 'ko_KR',
                firstDay: DateTime(2020),
                lastDay: DateTime(2030),
                focusedDay: _focusedDay,
                calendarFormat: _calendarFormat,
                eventLoader: _getEventsForDay,
                selectedDayPredicate: (day) => _isSharing ? false : isSameDay(_selectedDay, day),
                onDaySelected: (selectedDay, focusedDay) {
                  setState(() {
                    _selectedDay = selectedDay;
                    _focusedDay = focusedDay;
                    _selectedEvents = _getEventsForDay(selectedDay);
                  });
                },
                onFormatChanged: (format) => setState(() => _calendarFormat = format),
                calendarBuilders: CalendarBuilders(
                  todayBuilder: (context, day, focusedDay) {
                    if (_isSharing) {
                      Color textColor = Colors.black87;
                      if (day.weekday == DateTime.sunday) {
                        textColor = Colors.red;
                      } else if (day.weekday == DateTime.saturday) {
                        textColor = Colors.blue;
                      }
                      return Center(
                        child: Text(
                          '${day.day}',
                          style: TextStyle(color: textColor, fontSize: 16),
                        ),
                      );
                    }
                    return Container(
                      margin: const EdgeInsets.all(4.0),
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Colors.indigo,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${day.day}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    );
                  },
                  markerBuilder: (context, day, events) {
                    if (events.isEmpty) return const SizedBox.shrink();

                    List<Widget> bars = [];
                    for (var event in events) {
                      if (event is! Map<String, dynamic>) continue;

                      final title = event['title'] ?? '';
                      final startDateStr = event['date'];
                      final endDateStr = event['end_date'] ?? startDateStr;

                      if (startDateStr == null) continue;

                      final startDate = DateTime.parse(startDateStr);
                      final endDate = DateTime.parse(endDateStr);

                      final current = DateTime(day.year, day.month, day.day);
                      final start = DateTime(startDate.year, startDate.month, startDate.day);
                      final end = DateTime(endDate.year, endDate.month, endDate.day);

                      final isStart = current.isAtSameMomentAs(start);
                      final isEnd = current.isAtSameMomentAs(end);

                      BorderRadius borderRadius;
                      if (isStart && isEnd) {
                        borderRadius = BorderRadius.circular(4);
                      } else if (isStart) {
                        borderRadius = const BorderRadius.only(
                          topLeft: Radius.circular(4),
                          bottomLeft: Radius.circular(4),
                        );
                      } else if (isEnd) {
                        borderRadius = const BorderRadius.only(
                          topRight: Radius.circular(4),
                          bottomRight: Radius.circular(4),
                        );
                      } else {
                        borderRadius = BorderRadius.zero;
                      }

                      double leftMargin = isStart ? 2.0 : 0.0;
                      double rightMargin = isEnd ? 2.0 : 0.0;

                      final int colorHash = title.hashCode;
                      final Color barColor = HSLColor.fromAHSL(
                        0.85,
                        (colorHash.abs() % 360).toDouble(),
                        0.65,
                        0.45,
                      ).toColor();

                      bars.add(
                        Container(
                          margin: EdgeInsets.only(
                            top: 1.5,
                            left: leftMargin,
                            right: rightMargin,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          width: double.infinity,
                          height: 13,
                          decoration: BoxDecoration(
                            color: barColor,
                            borderRadius: borderRadius,
                          ),
                          alignment: Alignment.centerLeft,
                          child: Text(
                            isStart ? title : '',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      );
                    }

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: bars.take(2).toList(), // 셀 공간 제약상 최대 2개로 제한
                      ),
                    );
                  },
                ),
              ),
            ),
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
                  onTap: () => _showEditDialog(event),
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