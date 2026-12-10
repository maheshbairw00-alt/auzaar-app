import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../widgets/common.dart';
import 'policy_screen.dart';

/// मोबाइल नंबर + OTP से लॉगिन
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final phone = TextEditingController();
  final otp = TextEditingController();
  String? verificationId;
  int? resendToken;
  bool busy = false;

  Future<void> _sendOtp({bool resend = false}) async {
    final p = phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (p.length != 10) {
      toast(context, '10 अंकों का मोबाइल नंबर डालें');
      return;
    }
    setState(() => busy = true);
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: '+91$p',
      forceResendingToken: resend ? resendToken : null,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (cred) async {
        // कई फ़ोन में OTP अपने-आप पढ़ लिया जाता है
        try {
          await FirebaseAuth.instance.signInWithCredential(cred);
        } catch (_) {}
      },
      verificationFailed: (e) {
        if (!mounted) return;
        setState(() => busy = false);
        toast(context, e.code == 'too-many-requests'
            ? 'बहुत बार कोशिश हुई, थोड़ी देर बाद करें'
            : 'OTP नहीं भेज पाए: ${e.message ?? e.code}');
      },
      codeSent: (id, token) {
        if (!mounted) return;
        setState(() {
          verificationId = id;
          resendToken = token;
          busy = false;
        });
        toast(context, 'OTP भेज दिया गया');
      },
      codeAutoRetrievalTimeout: (id) => verificationId = id,
    );
  }

  Future<void> _verify() async {
    if (verificationId == null || otp.text.trim().length != 6) {
      toast(context, '6 अंकों का OTP डालें');
      return;
    }
    setState(() => busy = true);
    try {
      await FirebaseAuth.instance.signInWithCredential(
        PhoneAuthProvider.credential(verificationId: verificationId!, smsCode: otp.text.trim()),
      );
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        toast(context, e.code == 'invalid-verification-code' ? 'OTP गलत है' : 'लॉगिन नहीं हुआ: ${e.code}');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sent = verificationId != null;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          const SizedBox(height: 30),
          Center(
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(28)),
              alignment: Alignment.center,
              child: const Text('🔨', style: TextStyle(fontSize: 48)),
            ),
          ),
          const SizedBox(height: 14),
          const Center(
              child: Text('औज़ार', style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold, color: kDark))),
          const Center(child: Text('हर काम का औज़ार', style: TextStyle(fontSize: 16, color: Colors.black54))),
          const SizedBox(height: 36),
          Text(sent ? 'OTP डालें' : 'अपना मोबाइल नंबर डालें',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          if (!sent)
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              style: const TextStyle(fontSize: 20, letterSpacing: 1.5),
              decoration: const InputDecoration(prefixText: '+91  ', counterText: '', hintText: '98765 43210'),
            )
          else ...[
            Text('+91 ${phone.text} पर भेजा गया', style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 10),
            TextField(
              controller: otp,
              keyboardType: TextInputType.number,
              maxLength: 6,
              autofocus: true,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 26, letterSpacing: 10),
              decoration: const InputDecoration(counterText: '', hintText: '------'),
            ),
          ],
          const SizedBox(height: 18),
          FilledButton(
            onPressed: busy ? null : (sent ? _verify : _sendOtp),
            child: busy
                ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                : Text(sent ? 'लॉगिन करें' : 'OTP भेजें'),
          ),
          if (sent) ...[
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              TextButton(
                onPressed: busy ? null : () => setState(() {
                  verificationId = null;
                  otp.clear();
                }),
                child: const Text('नंबर बदलें'),
              ),
              TextButton(
                onPressed: busy ? null : () => _sendOtp(resend: true),
                child: const Text('OTP दोबारा भेजें'),
              ),
            ]),
          ],
          const SizedBox(height: 30),
          Center(
            child: TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PolicyScreen())),
              child: const Text('नियम और प्राइवेसी पॉलिसी', style: TextStyle(fontSize: 13)),
            ),
          ),
        ]),
      ),
    );
  }
}
