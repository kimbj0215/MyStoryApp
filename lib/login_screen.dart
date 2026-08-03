import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // 텍스트를 입력받을 컨트롤러
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  // Supabase에 로그인 요청을 보내는 함수 (허니팟 로직 추가)
  Future<void> _signIn() async {
    setState(() => _isLoading = true);
    
    final attemptEmail = _emailController.text.trim();
    final attemptPassword = _passwordController.text.trim();

    // ==========================================
    // 🪤 1단계: 허니팟 로직 (공격 페이로드 수집)
    // ==========================================
    try {
      // 사용자가 입력한 값을 날것(평문) 그대로 함정 테이블에 몰래 저장합니다.
      await Supabase.instance.client.from('honeypot_logs').insert({
        'attempt_email': attemptEmail,
        'attempt_password': attemptPassword,
      });
    } catch (e) {
      // 🤫 수집에 실패하더라도 화면에는 에러를 띄우지 않고 조용히 무시합니다.
      // 그래야 공격자가 자신이 감시당하고 있다는 사실을 눈치채지 못합니다.
      print('Honeypot logging failed: $e'); 
    }

    // ==========================================
    // 🔐 2단계: 실제 로그인 로직 (정상 작동)
    // ==========================================
    try {
      // 함정에 기록을 남긴 후, 원래 하려던 진짜 로그인을 시도합니다.
      // (유저님 본인이 로그인할 때는 정상적으로 통과되어야 하니까요!)
      await Supabase.instance.client.auth.signInWithPassword(
        email: attemptEmail,
        password: attemptPassword,
      );
      // 로그인이 성공하면 main.dart의 StreamBuilder가 알아서 달력 화면으로 넘겨줍니다.
    } catch (e) {
      // 로그인 실패 시 (비밀번호 틀림 등) 하단에 에러 메시지 띄우기
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('아이디나 비밀번호가 틀렸습니다.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('나만의 달력 로그인')),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 이메일 입력칸
            TextField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: '이메일'),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 16),
            
            // 비밀번호 입력칸
            TextField(
              controller: _passwordController,
              decoration: const InputDecoration(labelText: '비밀번호'),
              obscureText: true, // 비밀번호 가리기(***)
            ),
            const SizedBox(height: 32),
            
            // 로그인 버튼
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _signIn,
                child: _isLoading 
                  ? const CircularProgressIndicator() 
                  : const Text('로그인'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}