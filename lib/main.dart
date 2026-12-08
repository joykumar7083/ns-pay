import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const apiBase = 'https://getway.nstopup.com';
void main() => runApp(const NsPayApp());

class NsPayApp extends StatelessWidget {
  const NsPayApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'NS-PAY', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB), surface: const Color(0xFFF7F9FE)),
      scaffoldBackgroundColor: const Color(0xFFF7F9FE), fontFamily: 'Roboto'),
    home: const Gate(),
  );
}

class Gate extends StatefulWidget { const Gate({super.key}); @override State<Gate> createState()=>_GateState(); }
class _GateState extends State<Gate> {
  String? email, name; bool busy=false;
  Future<void> login(String e,String key) async {
    setState(()=>busy=true);
    try {
      final r=await http.post(Uri.parse('$apiBase/api/device-connect'),
        headers:{'Content-Type':'application/x-www-form-urlencoded'},
        body:{'user_email':e.trim(),'device_key':key.trim(),'device_ip':'flutter-device'});
      final j=jsonDecode(r.body);
      if (r.statusCode==200 && j['status']==1) {
        setState(() { email=e.trim(); name=(j['user_name']??'NS-PAY User').toString(); });
      } else { throw Exception((j['message']??'Verification failed').toString()); }
    } catch(err) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Login failed: $err')));
    } finally { if(mounted)setState(()=>busy=false); }
  }
  void logout()=>setState(()=>email=null);
  @override Widget build(BuildContext context)=>email==null
    ? LoginScreen(busy:busy,onLogin:login)
    : HomeScreen(email:email!,name:name??'NS-PAY User',onLogout:logout);
}

class LoginScreen extends StatefulWidget {
 const LoginScreen({super.key,required this.busy,required this.onLogin});
 final bool busy; final Future<void> Function(String,String) onLogin;
 @override State<LoginScreen> createState()=>_LoginScreenState();
}
class _LoginScreenState extends State<LoginScreen>{
 final email=TextEditingController(), key=TextEditingController(); bool obscure=true;
 @override void dispose(){email.dispose();key.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(body:SafeArea(child:Center(child:SingleChildScrollView(
 padding:const EdgeInsets.all(24),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:440),child:Column(
 crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 Container(height:76,width:76,alignment:Alignment.center,decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF2563EB),Color(0xFF60A5FA)]),borderRadius:BorderRadius.circular(24),boxShadow:[BoxShadow(color:const Color(0xFF2563EB).withOpacity(.22),blurRadius:24,offset:const Offset(0,10))]),child:const Icon(Icons.account_balance_wallet_rounded,color:Colors.white,size:38)),
 const SizedBox(height:30),const Text('Welcome to NS-PAY',style:TextStyle(fontSize:29,fontWeight:FontWeight.w800,letterSpacing:-.8)),
 const SizedBox(height:8),Text('Securely connect your payment SMS device.',style:TextStyle(color:Colors.blueGrey.shade600,fontSize:15)),
 const SizedBox(height:34),_field('Email address',email,Icons.mail_outline),
 const SizedBox(height:16),TextField(controller:key,obscureText:obscure,decoration:InputDecoration(labelText:'Device key',prefixIcon:const Icon(Icons.key_rounded),suffixIcon:IconButton(onPressed:()=>setState(()=>obscure=!obscure),icon:Icon(obscure?Icons.visibility_outlined:Icons.visibility_off_outlined)),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(18),borderSide:BorderSide.none))),
 const SizedBox(height:24),SizedBox(height:56,child:FilledButton(onPressed:widget.busy?null:()=>widget.onLogin(email.text,key.text),style:FilledButton.styleFrom(shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18))),child:widget.busy?const SizedBox(height:22,width:22,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Text('Connect device',style:TextStyle(fontWeight:FontWeight.w700,fontSize:16)))),
 const SizedBox(height:22),Center(child:Text('NS-PAY  •  Secure device connection',style:TextStyle(color:Colors.blueGrey.shade400,fontSize:12)))
 ]))))));
}
Widget _field(String label,TextEditingController c,IconData icon)=>TextField(controller:c,keyboardType:TextInputType.emailAddress,decoration:InputDecoration(labelText:label,prefixIcon:Icon(icon),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(18),borderSide:BorderSide.none)));

class HomeScreen extends StatelessWidget{
 const HomeScreen({super.key,required this.email,required this.name,required this.onLogout});
 final String email,name; final VoidCallback onLogout;
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('NS-PAY',style:TextStyle(fontWeight:FontWeight.w800)),actions:[IconButton(onPressed:onLogout,tooltip:'Logout',icon:const Icon(Icons.logout_rounded))]),body:ListView(padding:const EdgeInsets.all(20),children:[
 Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF1D4ED8),Color(0xFF60A5FA)],begin:Alignment.topLeft,end:Alignment.bottomRight),borderRadius:BorderRadius.circular(26)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.verified_user_rounded,color:Colors.white,size:28),const SizedBox(height:18),Text('Hello, $name',style:const TextStyle(color:Colors.white,fontSize:23,fontWeight:FontWeight.w800)),const SizedBox(height:6),Text(email,style:TextStyle(color:Colors.white.withOpacity(.85))),const SizedBox(height:18),const Row(children:[Icon(Icons.circle,size:9,color:Color(0xFF86EFAC)),SizedBox(width:8),Text('Device connected',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w600))])]),
 const SizedBox(height:22),const Text('Overview',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800)),const SizedBox(height:12),
 const _InfoTile(icon:Icons.sms_rounded,title:'Payment SMS monitoring',subtitle:'Native SMS monitoring integration is the next migration phase.'),
 const SizedBox(height:12),const _InfoTile(icon:Icons.cloud_sync_rounded,title:'API endpoint',subtitle:'getway.nstopup.com'),
 const SizedBox(height:12),const _InfoTile(icon:Icons.security_rounded,title:'Connection security',subtitle:'Device credentials are sent over HTTPS.')
 ]));
}
class _InfoTile extends StatelessWidget{const _InfoTile({required this.icon,required this.title,required this.subtitle});final IconData icon;final String title,subtitle;@override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(20),border:Border.all(color:const Color(0xFFE8EDF5))),child:Row(children:[Container(height:46,width:46,decoration:BoxDecoration(color:const Color(0xFFEFF6FF),borderRadius:BorderRadius.circular(14)),child:Icon(icon,color:const Color(0xFF2563EB))),const SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontWeight:FontWeight.w700)),const SizedBox(height:4),Text(subtitle,style:TextStyle(color:Colors.blueGrey.shade600,fontSize:13))]))]));}
