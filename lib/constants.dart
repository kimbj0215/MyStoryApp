import 'package:flutter_dotenv/flutter_dotenv.dart';

// 내 컴퓨터 IP 주소
const String myIpAddress = "192.168.123.133";

// 날씨 API 키 (진짜 문자열을 지우고 env에서 읽어오기)
final String weatherApiKey = dotenv.env['WEATHER_API_KEY'] ?? "";

// 구글맵 API 키
final String googleMapsApiKey = dotenv.env['GOOGLE_MAPS_API_KEY'] ?? "";