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

  // Supabase에 로그인 요청을 보내는 함수
  Future<void> _signIn() async {
    setState(() => _isLoading = true);
    
    try {
      // 입력한 이메일과 비밀번호로 로그인 시도
      await Supabase.instance.client.auth.signInWithPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );
      // 로그인이 성공하면 아래 2단계의 '문지기'가 알아서 달력 화면으로 넘겨줍니다.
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
            
            // 로그인 버튼 (회원가입 버튼은 의도적으로 뺐습니다!)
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