import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:video_player/video_player.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'academic_student_screens.dart' as student;
import 'main.dart' as app;
import 'academic_temp_file_cleanup.dart';
export 'academic_student_screens.dart';

const _academicPanel = Color(0xFFFFFFFF), _academicGreen = Color(0xFF046A38), _academicGold = Color(0xFFFFC72C), _academicMuted = Color(0xFF718078);
final _academicDb = Supabase.instance.client;

class AcademicHubScreen extends StatefulWidget {
 const AcademicHubScreen({super.key});
 @override State<AcademicHubScreen> createState()=>_AcademicHubScreenState();
}

class _AcademicHubScreenState extends State<AcademicHubScreen> {
 bool _lightTheme=true;

 @override void initState(){
  super.initState();
  _loadTheme();
 }
 Future<void> _loadTheme() async {
  try {
   final prefs=await SharedPreferences.getInstance();
   if(!mounted)return;
   setState(()=>_lightTheme=prefs.getBool('cv_academic_light_theme')??true);
  } catch (_) {
   if(mounted)setState(()=>_lightTheme=true);
  }
 }
 Future<void> _toggleTheme() async {
  final next=!_lightTheme;
  setState(()=>_lightTheme=next);
  try {
   final prefs=await SharedPreferences.getInstance();
   await prefs.setBool('cv_academic_light_theme',next);
  } catch (_) {}
 }

 void _open(BuildContext context, Widget screen) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
 }

 @override Widget build(BuildContext context) {
  final user=_academicDb.auth.currentUser;
  final metadata=user?.userMetadata??const <String,dynamic>{};
  final rawName=(metadata['full_name']??metadata['name']??'').toString().trim();
  final firstName=rawName.isEmpty?'there':rawName.split(RegExp(r'\s+')).first;
  // EduPortal light palette and the official CreatorVerse forest/emerald/gold dark palette.
  final bg=_lightTheme?const Color(0xFFF5F7F3):const Color(0xFF07140F);
  final surface=_lightTheme?Colors.white:const Color(0xFF10251B);
  final primary=_lightTheme?const Color(0xFF087443):const Color(0xFF194433);
  final accent=_lightTheme?const Color(0xFFF2C94C):const Color(0xFFD6B36A);
  final heading=_lightTheme?const Color(0xFF17251F):const Color(0xFFEAF2E9);
  final bodyText=_lightTheme?const Color(0xFF68776F):const Color(0xFFA9BBAE);
  final border=_lightTheme?const Color(0xFFE2EAE5):const Color(0xFF294838);
  final softTint=_lightTheme?const Color(0xFFE8F3EC):const Color(0xFF173629);
  final cardGold=_lightTheme?const Color(0xFFFFF4D2):const Color(0xFF2A2A1E);
  final theme=ThemeData(
   useMaterial3:true,
   brightness:_lightTheme?Brightness.light:Brightness.dark,
   scaffoldBackgroundColor:bg,
   colorScheme:_lightTheme
    ?ColorScheme.light(primary:primary,secondary:accent,surface:surface)
    :ColorScheme.dark(primary:primary,secondary:accent,surface:surface),
   appBarTheme:AppBarTheme(backgroundColor:bg,foregroundColor:heading,elevation:0),
   inputDecorationTheme:InputDecorationTheme(
    filled:true,fillColor:surface,
    hintStyle:TextStyle(color:bodyText,fontSize:12),
    prefixIconColor:bodyText,
    border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide(color:border)),
    enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide(color:border)),
    focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide(color:primary,width:1.4)),
   ),
  );
  return Theme(
   data:theme,
   child:Scaffold(
    backgroundColor:bg,
    body:SafeArea(
     child:CustomScrollView(slivers:[
      SliverPadding(
       padding:const EdgeInsets.fromLTRB(18,14,18,28),
       sliver:SliverList(delegate:SliverChildListDelegate([
        Row(children:[
         Container(width:42,height:42,decoration:BoxDecoration(color:primary,borderRadius:BorderRadius.circular(13)),child:Icon(Icons.school_outlined,color:accent,size:24)),
         const SizedBox(width:10),
         Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('EDUPORTAL',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17,color:primary,letterSpacing:.3)),
          Text('CREATORVERSE ACADEMIC',style:TextStyle(fontWeight:FontWeight.w800,fontSize:9,color:bodyText,letterSpacing:1.05)),
         ])),
         Material(
          color:_lightTheme?const Color(0xFFE8F3EC):const Color(0xFF173629),
          borderRadius:BorderRadius.circular(22),
          child:InkWell(
           borderRadius:BorderRadius.circular(22),
           onTap:_toggleTheme,
           child:Padding(
            padding:const EdgeInsets.symmetric(horizontal:10,vertical:8),
            child:Row(mainAxisSize:MainAxisSize.min,children:[
             Icon(_lightTheme?Icons.light_mode_outlined:Icons.dark_mode_outlined,color:primary,size:17),
             const SizedBox(width:5),
             Text(_lightTheme?'Light':'Dark',style:TextStyle(color:primary,fontSize:11,fontWeight:FontWeight.w800)),
            ]),
           ),
          ),
         ),
         IconButton(tooltip:'Notifications',onPressed:()=>_open(context,const student.AcademicOverviewScreen()),icon:Icon(Icons.notifications_none_outlined,color:primary,size:23)),
         CircleAvatar(radius:17,backgroundColor:_lightTheme?const Color(0xFFE5F1E8):const Color(0xFF173629),child:Text(firstName.isEmpty?'S':firstName[0].toUpperCase(),style:TextStyle(color:primary,fontWeight:FontWeight.w900))),
        ]),
        const SizedBox(height:20),
        Text('Hi, $firstName',style:TextStyle(fontSize:23,fontWeight:FontWeight.w900,color:heading,letterSpacing:-.5)),
        const SizedBox(height:4),
        Text('Your learning journey, all in one place.',style:TextStyle(fontSize:12,color:bodyText)),
        const SizedBox(height:16),
        TextField(
         textInputAction:TextInputAction.search,
         onSubmitted:(value)=>_open(context,const student.AcademicLibraryScreen()),
         decoration:InputDecoration(
          hintText:'Search courses, topics, mock tests…',
          prefixIcon:const Icon(Icons.search,size:20),
          suffixIcon:IconButton(tooltip:'Browse filters',onPressed:()=>_open(context,const student.AcademicLibraryScreen()),icon:Icon(Icons.tune,size:19,color:primary)),
          contentPadding:const EdgeInsets.symmetric(vertical:12),
         ),
        ),
        const SizedBox(height:17),
        Container(
         padding:const EdgeInsets.all(19),
         decoration:BoxDecoration(
          borderRadius:BorderRadius.circular(20),
          gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:_lightTheme?[const Color(0xFF075B38),const Color(0xFF0B8955)]:[const Color(0xFF194433),const Color(0xFF07140F)]),
          border:Border.all(color:_lightTheme?Colors.transparent:const Color(0xFF294838)),
          boxShadow:[BoxShadow(color:primary.withValues(alpha:.13),blurRadius:18,offset:const Offset(0,8))],
         ),
         child:Stack(children:[
          Positioned(right:-18,top:-28,child:Container(width:124,height:124,decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:accent.withValues(alpha:.22),width:17)))),
          Row(crossAxisAlignment:CrossAxisAlignment.center,children:[
           Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('LEARN  •  PRACTISE  •  SUCCEED',style:TextStyle(color:accent,fontWeight:FontWeight.w900,fontSize:9,letterSpacing:1.05)),
            const SizedBox(height:9),
            const Text('Excel in Your Exams!',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:22,height:1.12)),
            const SizedBox(height:6),
            const Text('Live preparation classes, practice tests and guided revision resources.',style:TextStyle(color:Color(0xFFE5F2E9),fontSize:11,height:1.45)),
            const SizedBox(height:13),
            FilledButton(onPressed:()=>_open(context,const PreVarsityPortalScreen()),style:FilledButton.styleFrom(backgroundColor:accent,foregroundColor:const Color(0xFF173B29),padding:const EdgeInsets.symmetric(horizontal:14,vertical:10)),child:const Text('Explore exam preparation',style:TextStyle(fontWeight:FontWeight.w900,fontSize:11))),
           ])),
           const SizedBox(width:8),
           Icon(Icons.menu_book_outlined,size:65,color:accent),
          ]),
         ]),
        ),
        const SizedBox(height:21),
        Row(children:[Expanded(child:Text('NAVIGATION CARDS',style:TextStyle(color:primary,fontSize:10,fontWeight:FontWeight.w900,letterSpacing:1))),TextButton(onPressed:()=>_open(context,const PreVarsityPortalScreen()),child:Text('See all',style:TextStyle(color:primary,fontSize:11,fontWeight:FontWeight.w800)))]),
        LayoutBuilder(builder:(context,c){
         final wide=c.maxWidth>520;
         return GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,mainAxisSpacing:11,crossAxisSpacing:11,childAspectRatio:wide?1.55:1.02,children:[
          _AcademicDashboardNavCard(icon:Icons.fact_check_outlined,title:'Pre-Varsity & Exam Prep',detail:'Practice tests, syllabi and revision guides',background:_lightTheme?primary:surface,foreground:Colors.white,onTap:()=>_open(context,const PreVarsityPortalScreen())),
          _AcademicDashboardNavCard(icon:Icons.account_balance_outlined,title:'University Portal',detail:'Course registry, lecture materials and CGPA tracker',background:_lightTheme?accent:surface,foreground:_lightTheme?const Color(0xFF183B2B):const Color(0xFFE6BC55),onTap:()=>_open(context,const UniversityStudentPortalScreen())),
         ]);
        }),
        const SizedBox(height:21),
        Row(children:[Expanded(child:Text('QUICK ACCESS',style:TextStyle(color:primary,fontSize:10,fontWeight:FontWeight.w900,letterSpacing:1))),TextButton(onPressed:()=>_open(context,const student.AcademicOverviewScreen()),child:Text('View overview',style:TextStyle(color:primary,fontSize:11,fontWeight:FontWeight.w800)))]),
        GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:4,mainAxisSpacing:8,crossAxisSpacing:8,childAspectRatio:.88,children:[
         _AcademicQuickAccess(icon:Icons.menu_book_outlined,title:'Courses',background:surface,foreground:primary,textColor:heading,border: border,onTap:()=>_open(context,const student.AcademicLibraryScreen())),
         _AcademicQuickAccess(icon:Icons.quiz_outlined,title:'Mock tests',background:surface,foreground:primary,textColor:heading,border:border,onTap:()=>_open(context,const AcademicAssessmentsScreen())),
         _AcademicQuickAccess(icon:Icons.calculate_outlined,title:'GPA',background:surface,foreground:primary,textColor:heading,border:border,onTap:()=>_open(context,const GpaCalculatorScreen())),
         _AcademicQuickAccess(icon:Icons.calendar_month_outlined,title:'Planner',background:surface,foreground:primary,textColor:heading,border:border,onTap:()=>_open(context,const StudyPlannerScreen())),
        ]),
        const SizedBox(height:21),
        Row(children:[Expanded(child:Text('UPCOMING LEARNING',style:TextStyle(color:primary,fontSize:10,fontWeight:FontWeight.w900,letterSpacing:1))),TextButton(onPressed:()=>_open(context,const student.AcademicOverviewScreen()),child:Text('See all',style:TextStyle(color:primary,fontSize:11,fontWeight:FontWeight.w800)))]),
        _AcademicFeatureCard(icon:Icons.event_available_outlined,number:'ACADEMIC SCHEDULE',title:'Classes, sessions and study plans',detail:'Open your academic overview to see published timetable events and upcoming learning activities.',tint:softTint,onTap:()=>_open(context,const student.AcademicOverviewScreen())),
        const SizedBox(height:10),
        _AcademicFeatureCard(icon:Icons.play_circle_outline,number:'LEARNING LIBRARY',title:'Video lessons & study materials',detail:'Browse published lessons, notes and learning resources by subject.',tint:softTint,onTap:()=>_open(context,const student.AcademicLibraryScreen())),
        const SizedBox(height:10),
        _AcademicFeatureCard(icon:Icons.groups_outlined,number:'STUDENT COMMUNITY',title:'Connect with other learners',detail:'Join academic discussions, ask questions and find study groups.',tint:cardGold,onTap:()=>_open(context,const AcademicAspirantCommunityScreen())),
        const SizedBox(height:12),
        Center(child:Text('CREATORVERSE  •  ACADEMIC',style:TextStyle(color:bodyText,fontSize:9,fontWeight:FontWeight.w800,letterSpacing:1))),
       ])),
      ),
     ]),
    ),
   ),
  );
 }
}

class _AcademicDashboardNavCard extends StatelessWidget {
 final IconData icon;final String title,detail;final Color background,foreground;final VoidCallback onTap;
 const _AcademicDashboardNavCard({required this.icon,required this.title,required this.detail,required this.background,required this.foreground,required this.onTap});
 @override Widget build(BuildContext context)=>Material(
  color:background,borderRadius:BorderRadius.circular(17),
  child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(17),child:Container(
   padding:const EdgeInsets.all(14),
   decoration:BoxDecoration(borderRadius:BorderRadius.circular(17),border:Border.all(color:foreground.withValues(alpha:.10))),
   child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
    Row(children:[Icon(icon,color:foreground,size:27),const Spacer(),Icon(Icons.arrow_forward,color:foreground,size:17)]),
    Text(title,style:TextStyle(color:foreground,fontSize:13,fontWeight:FontWeight.w900,height:1.2)),
    Text(detail,style:TextStyle(color:foreground.withValues(alpha:.82),fontSize:10,height:1.35),maxLines:3,overflow:TextOverflow.ellipsis),
   ]),
  )),
 );
}

class _AcademicQuickAccess extends StatelessWidget {
 final IconData icon;final String title;final Color background,foreground,textColor,border;final VoidCallback onTap;
 const _AcademicQuickAccess({required this.icon,required this.title,required this.background,required this.foreground,required this.textColor,required this.border,required this.onTap});
 @override Widget build(BuildContext context)=>Material(
  color:background,borderRadius:BorderRadius.circular(13),
  child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(13),child:Container(
   padding:const EdgeInsets.symmetric(vertical:11,horizontal:3),
   decoration:BoxDecoration(borderRadius:BorderRadius.circular(13),border:Border.all(color:border)),
   child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
    Icon(icon,color:foreground,size:21),const SizedBox(height:6),
    Text(title,textAlign:TextAlign.center,style:TextStyle(fontSize:9,fontWeight:FontWeight.w800,color:textColor)),
   ]),
  )),
 );
}

class PreVarsityPortalScreen extends StatefulWidget {
 const PreVarsityPortalScreen({super.key});
 @override State<PreVarsityPortalScreen> createState()=>_PreVarsityPortalScreenState();
}
class _PreVarsityPortalScreenState extends State<PreVarsityPortalScreen>{
 String previousBillboardPage='learning';
 @override void initState(){super.initState();previousBillboardPage=app.cvBillboardActivePage.value;app.cvBillboardActivePage.value='academic';}
 @override void dispose(){if(app.cvBillboardActivePage.value=='academic')app.cvBillboardActivePage.value=previousBillboardPage;super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(
  backgroundColor:const Color(0xFFF5F8F6),appBar:AppBar(title:const Text('Pre-varsity portal')),
  body:ListView(padding:const EdgeInsets.all(16),children:[
   Container(padding:const EdgeInsets.all(19),decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),gradient:const LinearGradient(colors:[Color(0xFF046A38),Color(0xFF0B8750)])),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('YOUR NEXT CHAPTER BEGINS NOW',style:TextStyle(color:Color(0xFFFFD95A),fontSize:9,fontWeight:FontWeight.w900,letterSpacing:1)),
    const SizedBox(height:9),const Text('Prepare with confidence.',style:TextStyle(color:Colors.white,fontSize:23,fontWeight:FontWeight.w900)),
    const SizedBox(height:6),const Text('Lessons, past questions, admission intelligence and a community of aspirants.',style:TextStyle(color:Color(0xFFE5F2E9),fontSize:12,height:1.5)),
    const SizedBox(height:14),app.CreatorVerseBillboard(placement:'academic'),
   ])),
   const SizedBox(height:19),const Text('EXPLORE EXAMINATION PATHWAYS',style:TextStyle(color:Color(0xFF046A38),fontSize:10,fontWeight:FontWeight.w900,letterSpacing:1.1)),
   const SizedBox(height:9),
   for(final e in [
    ['JAMB UTME','CBT practice, syllabus, past questions and tutorials',Icons.edit_note],
    ['WAEC','Classroom lessons, reading materials and practice',Icons.menu_book_outlined],
    ['NECO','Subject guides, revision and examination practice',Icons.school_outlined],
    ['GCE','General Certificate Examination preparation',Icons.assignment_outlined],
    ['JUPEB & Pre-degree','Alternative university-entry pathways',Icons.account_balance_outlined],
   ])Card(color:Colors.white,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15),side:const BorderSide(color:Color(0xFFE2EAE4))),child:ListTile(leading:Container(width:42,height:42,decoration:BoxDecoration(color:const Color(0xFFEAF4ED),borderRadius:BorderRadius.circular(12)),child:Icon(e[2] as IconData,color:const Color(0xFF046A38))),title:Text(e[0] as String,style:const TextStyle(color:Color(0xFF1D2B23),fontWeight:FontWeight.w900)),subtitle:Text(e[1] as String,style:const TextStyle(color:Color(0xFF718078),fontSize:11)),trailing:const Icon(Icons.chevron_right,color:Color(0xFF046A38)),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const UniversityEntranceExamHubScreen())))),
   const SizedBox(height:18),const Text('LEARN & CONNECT',style:TextStyle(color:Color(0xFF046A38),fontSize:10,fontWeight:FontWeight.w900,letterSpacing:1.1)),
   const SizedBox(height:9),
   _AcademicFeatureCard(icon:Icons.newspaper_outlined,number:'ADMISSION & EXAM NEWS',title:'Latest verified updates',detail:'JAMB, WAEC, NECO, scholarship and university admission notices from official sources.',tint:const Color(0xFFE8F3EC),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const AcademicNewsFeedScreen()))),
   const SizedBox(height:9),
   _AcademicFeatureCard(icon:Icons.play_circle_outline,number:'CLASSROOM',title:'Video lessons & reading materials',detail:'Browse published lessons, study notes and resources by examination body and subject.',tint:const Color(0xFFE8F3EC),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const student.AcademicLibraryScreen()))),
   const SizedBox(height:9),
   _AcademicFeatureCard(icon:Icons.groups_outlined,number:'ASPIRANT COMMUNITY',title:'Ask, discuss & find your people',detail:'Post questions, share admission experiences and reply to fellow aspirants.',tint:const Color(0xFFFFF4D2),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const AcademicAspirantCommunityScreen()))),
   const SizedBox(height:9),
   _AcademicFeatureCard(icon:Icons.forum_outlined,number:'WHATSAPP & STUDY GROUPS',title:'Find your school community',detail:'Request access to verified university-aspirant and examination study groups.',tint:const Color(0xFFE8F3EC),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const AcademicAspirantGroupsScreen()))),
   const SizedBox(height:9),
   _AcademicFeatureCard(icon:Icons.quiz_outlined,number:'PRACTICE CENTRE',title:'JAMB & entrance CBT practice',detail:'Timed practice, question navigation, saved attempts and performance history.',tint:const Color(0xFFE8F3EC),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const AcademicAssessmentsScreen()))),
  ]),
 );
}

class AcademicAspirantGroupsScreen extends StatefulWidget {
 const AcademicAspirantGroupsScreen({super.key});
 @override State<AcademicAspirantGroupsScreen> createState()=>_AcademicAspirantGroupsScreenState();
}
class _AcademicAspirantGroupsScreenState extends State<AcademicAspirantGroupsScreen>{
 final search=TextEditingController();String kind='all';late Future<List<Map<String,dynamic>>> groups;bool busy=false;
 @override void initState(){super.initState();groups=_load();}
 @override void dispose(){search.dispose();super.dispose();}
 Future<List<Map<String,dynamic>>> _load() async {
  final raw=await _academicDb.from('academic_aspirant_groups')
   .select('id,name,description,group_type,institution_id,exam_board_id,state_region,tags,is_official,request_required,academic_institutions(name),academic_exam_boards(name)')
   .eq('published',true).eq('verification_status','verified').order('name').limit(100);
  final rows=List<Map<String,dynamic>>.from(raw),user=_academicDb.auth.currentUser;
  if(user==null)return rows;
  final reqRaw=await _academicDb.from('academic_aspirant_group_requests').select('id,group_id,status,requested_at').eq('user_id',user.id).order('requested_at',ascending:false);
  final requests=<String,Map<String,dynamic>>{};
  for(final r in List<Map<String,dynamic>>.from(reqRaw)){requests.putIfAbsent(r['group_id'].toString(),()=>r);}
  final inviteIds=rows.where((g)=>g['request_required']!=true||requests[g['id'].toString()]?['status']=='approved').map((g)=>g['id'].toString()).toList();
  final invites=<String,String>{};
  if(inviteIds.isNotEmpty){
   final inv=await _academicDb.from('academic_aspirant_group_invites').select('group_id,invite_url').inFilter('group_id',inviteIds);
   for(final x in List<Map<String,dynamic>>.from(inv)){invites[x['group_id'].toString()]=x['invite_url'].toString();}
  }
  for(final g in rows){g['request']=requests[g['id'].toString()];g['invite_url']=invites[g['id'].toString()];}
  return rows;
 }
 Future<void> _refresh() async {if(!mounted)return;final next=_load();setState(()=>groups=next);await next;}
 String _type(String raw)=>({'whatsapp':'WhatsApp group','study_circle':'Study circle','exam_prep':'Exam preparation','school_aspirants':'School aspirants'}[raw]??'Aspirant group');
 Future<void> _request(Map<String,dynamic> group) async {
  final user=_academicDb.auth.currentUser;
  if(user==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in to request a group invite.')));return;}
  final req=group['request'] as Map?;
  if(req?['status']=='pending'){
   final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Cancel request?'),content:Text('Cancel your request to join ${group['name']}?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Keep request')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Cancel request'))]));
   if(yes!=true)return;
   try{await _academicDb.from('academic_aspirant_group_requests').update({'status':'cancelled'}).eq('id',req!['id']).eq('user_id',user.id);await _refresh();}
   catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not cancel request: $e')));}
   return;
  }
  if(group['request_required']!=true){
   final url=(group['invite_url']??'').toString();final uri=Uri.tryParse(url);
   if(uri!=null&&uri.scheme=='https'){await launchUrl(uri,mode:LaunchMode.externalApplication);return;}
   ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('The group invite is not available. Please contact support.')));return;
  }
  if(req?['status']=='approved'){final uri=Uri.tryParse((group['invite_url']??'').toString());if(uri!=null&&uri.scheme=='https')await launchUrl(uri,mode:LaunchMode.externalApplication);return;}
  setState(()=>busy=true);
  try{await _academicDb.from('academic_aspirant_group_requests').insert({'group_id':group['id'],'user_id':user.id,'message':''});await _refresh();if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Your request has been sent for admin review.')));}
  catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not send request: $e')));}
  if(mounted)setState(()=>busy=false);
 }
 @override Widget build(BuildContext context)=>Scaffold(
  backgroundColor:const Color(0xFFF5F8F6),appBar:AppBar(title:const Text('Aspirant WhatsApp groups')),
  body:FutureBuilder<List<Map<String,dynamic>>>(future:groups,builder:(context,s){
   if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
   if(s.hasError)return const _AcademicEmpty(title:'Group directory unavailable',detail:'Please check your connection and try again.');
   final all=s.data??[],term=search.text.trim().toLowerCase();
   final rows=all.where((g){
    final t=(g['group_type']??'').toString(),tags=(g['tags'] is List?(g['tags'] as List).join(' '):'');
    final school=(g['academic_institutions'] is Map?(g['academic_institutions'] as Map)['name']??'':'').toString();
    final exam=(g['academic_exam_boards'] is Map?(g['academic_exam_boards'] as Map)['name']??'':'').toString();
    return (kind=='all'||kind==t)&& (term.isEmpty||['name','description','state_region'].any((k)=>(g[k]??'').toString().toLowerCase().contains(term))||school.toLowerCase().contains(term)||exam.toLowerCase().contains(term)||tags.toLowerCase().contains(term));
   }).toList();
   Widget chip(String value,String label)=>Padding(padding:const EdgeInsets.only(right:7),child:ChoiceChip(label:Text(label),selected:kind==value,selectedColor:const Color(0xFFFFE9A5),backgroundColor:Colors.white,labelStyle:TextStyle(color:kind==value?const Color(0xFF16452D):const Color(0xFF5C6B62),fontSize:10,fontWeight:FontWeight.w800),side:const BorderSide(color:Color(0xFFE1EAE4)),onSelected:(_)=>setState(()=>kind=value)));
   return RefreshIndicator(color:_academicGreen,onRefresh:_refresh,child:ListView(padding:const EdgeInsets.fromLTRB(16,14,16,28),children:[
    Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),gradient:const LinearGradient(colors:[Color(0xFF046A38),Color(0xFF0B8750)])),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text('VERIFIED ASPIRANT GROUPS',style:TextStyle(color:Color(0xFFFFD95A),fontSize:9,fontWeight:FontWeight.w900,letterSpacing:1.1)),
     SizedBox(height:8),Text('Find your school community.',style:TextStyle(color:Colors.white,fontSize:21,fontWeight:FontWeight.w900)),
     SizedBox(height:6),Text('Discover exam-preparation circles and school-specific WhatsApp groups. Request access and track approval securely inside CreatorVerse.',style:TextStyle(color:Color(0xFFE5F2E9),fontSize:11,height:1.5)),
    ])),
    const SizedBox(height:13),TextField(controller:search,onChanged:(_)=>setState((){}),decoration:InputDecoration(prefixIcon:const Icon(Icons.search,color:_academicGreen),hintText:'Search school, examination or state…',filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(13),borderSide:const BorderSide(color:Color(0xFFE1EAE4))))),
    const SizedBox(height:10),SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[chip('all','All groups'),chip('whatsapp','WhatsApp'),chip('study_circle','Study circles'),chip('exam_prep','Exam prep'),chip('school_aspirants','School aspirants')])),
    const SizedBox(height:15),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('AVAILABLE GROUPS',style:TextStyle(color:_academicGreen,fontSize:10,fontWeight:FontWeight.w900,letterSpacing:1.1)),Text('${rows.length} groups',style:const TextStyle(color:_academicMuted,fontSize:10))]),
    const SizedBox(height:9),
    if(rows.isEmpty)_AcademicEmpty(title:all.isEmpty?'No verified groups published yet':'No matching groups',detail:all.isEmpty?'The admin team will publish verified school and examination groups here.':'Try another school, examination or group type.'),
    for(final g in rows)Container(margin:const EdgeInsets.only(bottom:10),padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(15),border:Border.all(color:const Color(0xFFE1EAE4))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Row(children:[Expanded(child:Text(g['name']??'Aspirant group',style:const TextStyle(color:Color(0xFF17251F),fontSize:14,fontWeight:FontWeight.w900))),if(g['is_official']==true)const Icon(Icons.verified,color:_academicGreen,size:16)]),
     const SizedBox(height:5),Wrap(spacing:6,runSpacing:6,children:[Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),decoration:BoxDecoration(color:const Color(0xFFEAF4ED),borderRadius:BorderRadius.circular(20)),child:Text(_type((g['group_type']??'').toString()),style:const TextStyle(color:_academicGreen,fontSize:9,fontWeight:FontWeight.w900))),if((g['state_region']??'').toString().isNotEmpty)Text(g['state_region'],style:const TextStyle(color:_academicMuted,fontSize:10))]),
     const SizedBox(height:7),if((g['academic_institutions'] is Map?(g['academic_institutions'] as Map)['name']??'':'').toString().isNotEmpty)Text((g['academic_institutions'] as Map)['name'].toString(),style:const TextStyle(color:Color(0xFF47584E),fontSize:11,fontWeight:FontWeight.w800)),
     if((g['academic_exam_boards'] is Map?(g['academic_exam_boards'] as Map)['name']??'':'').toString().isNotEmpty)Text((g['academic_exam_boards'] as Map)['name'].toString(),style:const TextStyle(color:Color(0xFF47584E),fontSize:11,fontWeight:FontWeight.w800)),
     if((g['description']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:6),child:Text(g['description'],style:const TextStyle(color:Color(0xFF68776F),fontSize:11,height:1.45))),
     const SizedBox(height:11),SizedBox(width:double.infinity,child:FilledButton(onPressed:busy?null:()=>_request(g),style:FilledButton.styleFrom(backgroundColor:g['request_required']==true&&((g['request'] as Map?)?['status']=='pending')?const Color(0xFFFFE9A5):_academicGreen,foregroundColor:g['request_required']==true&&((g['request'] as Map?)?['status']=='pending')?const Color(0xFF5D4711):Colors.white),child:Text(
      g['request_required']!=true?'Join group':((g['request'] as Map?)?['status']=='pending'?'Request pending · Cancel':((g['request'] as Map?)?['status']=='approved'?'Open approved invite':((g['request'] as Map?)?['status']=='declined'?'Request again':'Request to join'))),
      style:const TextStyle(fontWeight:FontWeight.w900,fontSize:11),
     ))),
    ])),
   ]));
  }),
 );
}

class AcademicAspirantCommunityScreen extends StatefulWidget {
 const AcademicAspirantCommunityScreen({super.key});
 @override State<AcademicAspirantCommunityScreen> createState()=>_AcademicAspirantCommunityScreenState();
}
class _AcademicAspirantCommunityScreenState extends State<AcademicAspirantCommunityScreen>{
 final search=TextEditingController(),postTitle=TextEditingController(),postBody=TextEditingController();
 String tag='JAMB';bool sending=false;late Future<List<Map<String,dynamic>>> posts;RealtimeChannel? channel;
 static const tags=['JAMB','UTME','WAEC','NECO','GCE','Post-UTME','Admissions','University'];
 @override void initState(){super.initState();posts=_load();channel=_academicDb.channel('academic-aspirant-community-feed').onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'community_posts',callback:(_)=>_refresh()).onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'community_comments',callback:(_)=>_refresh()).subscribe();}
 @override void dispose(){search.dispose();postTitle.dispose();postBody.dispose();final c=channel;if(c!=null)unawaited(c.unsubscribe());super.dispose();}
 Future<void> _refresh() async {if(!mounted)return;final next=_load();setState(()=>posts=next);await next;}
 Future<List<Map<String,dynamic>>> _load() async {
  final raw=await _academicDb.from('community_posts').select('id,user_id,title,description,category,tags,created_at').eq('category','Education').eq('status','published').order('created_at',ascending:false).limit(50);
  final rows=List<Map<String,dynamic>>.from(raw);if(rows.isEmpty)return rows;
  final ids=rows.map((r)=>r['id'].toString()).toList(),users=rows.map((r)=>r['user_id'].toString()).toSet().toList();
  final result=await Future.wait<dynamic>([
   _academicDb.from('public_profiles').select('id,full_name,username,avatar_url').inFilter('id',users),
   _academicDb.from('community_reactions').select('post_id,user_id,reaction_type').inFilter('post_id',ids).limit(2500),
   _academicDb.from('community_comments').select('post_id').inFilter('post_id',ids).limit(2500),
  ]);
  final profiles={for(final p in List<Map<String,dynamic>>.from(result[0]))p['id'].toString():p};
  final reactions=List<Map<String,dynamic>>.from(result[1]),comments=List<Map<String,dynamic>>.from(result[2]),me=_academicDb.auth.currentUser?.id;
  for(final row in rows){
   final id=row['id'].toString(),mine=reactions.where((r)=>r['post_id'].toString()==id).toList();
   row['author']=profiles[row['user_id'].toString()]??<String,dynamic>{};
   row['like_count']=mine.length;row['liked']=mine.any((r)=>r['user_id']==me);
   row['comment_count']=comments.where((c)=>c['post_id'].toString()==id).length;
  }
  return rows;
 }
 Future<void> _createPost() async {
  final user=_academicDb.auth.currentUser;
  if(user==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in to join the aspirant community.')));return;}
  final title=postTitle.text.trim(),body=postBody.text.trim();
  if(title.length<5||body.length<5){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Add a clear title and a little more detail.')));return;}
  setState(()=>sending=true);
  try{
   await _academicDb.from('community_posts').insert({'user_id':user.id,'title':title,'description':body,'category':'Education','tags':[tag],'status':'published','media_type':'none'});
   postTitle.clear();postBody.clear();await _refresh();
   if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Your post is now in the aspirant community.')));
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not publish your post: $e')));}
  if(mounted)setState(()=>sending=false);
 }
 Future<void> _toggleLike(Map<String,dynamic> post) async {
  final user=_academicDb.auth.currentUser;
  if(user==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in to react to a post.')));return;}
  try{
   if(post['liked']==true){await _academicDb.from('community_reactions').delete().eq('post_id',post['id']).eq('user_id',user.id);}
   else{await _academicDb.from('community_reactions').insert({'post_id':post['id'],'user_id':user.id,'reaction_type':'like'});}
   await _refresh();
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Reaction failed: $e')));}
 }
 String _when(dynamic raw){final d=DateTime.tryParse((raw??'').toString());if(d==null)return '';final diff=DateTime.now().difference(d.toLocal());if(diff.inMinutes<1)return 'Just now';if(diff.inHours<1)return '${diff.inMinutes}m ago';if(diff.inDays<1)return '${diff.inHours}h ago';return '${diff.inDays}d ago';}
 @override Widget build(BuildContext context)=>Scaffold(
  backgroundColor:const Color(0xFFF5F8F6),appBar:AppBar(title:const Text('Pre-varsity community')),
  body:FutureBuilder<List<Map<String,dynamic>>>(future:posts,builder:(context,s){
   if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
   if(s.hasError)return const _AcademicEmpty(title:'Community unavailable',detail:'Please check your connection and try again.');
   final all=s.data??[],term=search.text.trim().toLowerCase();
   final rows=all.where((r)=>term.isEmpty||['title','description'].any((k)=>(r[k]??'').toString().toLowerCase().contains(term))||((r['tags'] is List?(r['tags'] as List).join(' '):'').toLowerCase().contains(term))).toList();
   return RefreshIndicator(color:_academicGreen,onRefresh:_refresh,child:ListView(padding:const EdgeInsets.fromLTRB(16,14,16,28),children:[
    Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),gradient:const LinearGradient(colors:[Color(0xFF046A38),Color(0xFF0B8750)])),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text('ASPIRANTS · DISCUSS · CONNECT',style:TextStyle(color:Color(0xFFFFD95A),fontSize:9,fontWeight:FontWeight.w900,letterSpacing:1.1)),
     SizedBox(height:8),Text('Your next chapter starts with a conversation.',style:TextStyle(color:Colors.white,fontSize:21,fontWeight:FontWeight.w900,height:1.15)),
     SizedBox(height:6),Text('Ask about JAMB, share examination experiences, discuss admission updates and connect with people applying to the same institutions.',style:TextStyle(color:Color(0xFFE5F2E9),fontSize:11,height:1.5)),
    ])),
    const SizedBox(height:14),
    Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFE1EAE4))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     const Text('START A DISCUSSION',style:TextStyle(color:_academicGreen,fontSize:10,fontWeight:FontWeight.w900,letterSpacing:1)),
     const SizedBox(height:9),TextField(controller:postTitle,maxLength:100,decoration:const InputDecoration(labelText:'Discussion title',hintText:'e.g. Who has received their Post-UTME screening date?',border:OutlineInputBorder())),
     const SizedBox(height:9),TextField(controller:postBody,minLines:2,maxLines:4,maxLength:1200,decoration:const InputDecoration(labelText:'Your question or update',hintText:'Share the details so other aspirants can help…',border:OutlineInputBorder())),
     const SizedBox(height:8),Wrap(spacing:7,runSpacing:7,children:[for(final t in tags)ChoiceChip(label:Text(t),selected:tag==t,selectedColor:const Color(0xFFFFE9A5),backgroundColor:const Color(0xFFF5F8F6),labelStyle:TextStyle(color:tag==t?const Color(0xFF16452D):const Color(0xFF5C6B62),fontSize:10,fontWeight:FontWeight.w800),onSelected:(_)=>setState(()=>tag=t))]),
     const SizedBox(height:10),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:sending?null:_createPost,icon:sending?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.send_rounded),label:Text(sending?'Publishing…':'Publish discussion'),style:FilledButton.styleFrom(backgroundColor:_academicGreen,foregroundColor:Colors.white))),
    ])),
    const SizedBox(height:16),
    TextField(controller:search,onChanged:(_)=>setState((){}),decoration:InputDecoration(prefixIcon:const Icon(Icons.search,color:_academicGreen),hintText:'Search questions, JAMB, schools…',filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(13),borderSide:const BorderSide(color:Color(0xFFE1EAE4))))),
    const SizedBox(height:14),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('ASPIRANT DISCUSSIONS',style:TextStyle(color:_academicGreen,fontSize:10,fontWeight:FontWeight.w900,letterSpacing:1.1)),Text('${rows.length} posts',style:const TextStyle(color:_academicMuted,fontSize:10))]),
    const SizedBox(height:9),
    if(rows.isEmpty)_AcademicEmpty(title:all.isEmpty?'Be the first to start a discussion':'No matching discussions',detail:all.isEmpty?'Ask a question about an examination or university admission. Your post will be visible to other aspirants and moderated by CreatorVerse community rules.':'Try another search term.'),
    for(final post in rows)Container(margin:const EdgeInsets.only(bottom:10),padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(15),border:Border.all(color:const Color(0xFFE1EAE4))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Row(children:[CircleAvatar(radius:16,backgroundColor:const Color(0xFFEAF4ED),child:Text((((post['author'] as Map?)?['full_name']??'A').toString().trim().isNotEmpty?((post['author'] as Map?)?['full_name']??'A').toString().trim()[0]:'A').toUpperCase(),style:const TextStyle(color:_academicGreen,fontWeight:FontWeight.w900))),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text((post['author'] as Map?)?['full_name']??'CreatorVerse member',style:const TextStyle(fontSize:11,fontWeight:FontWeight.w900)),Text(_when(post['created_at']),style:const TextStyle(color:_academicMuted,fontSize:9))])),Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),decoration:BoxDecoration(color:const Color(0xFFFFF4D2),borderRadius:BorderRadius.circular(20)),child:Text(((post['tags'] is List&&(post['tags'] as List).isNotEmpty)?(post['tags'] as List).first:'Education').toString(),style:const TextStyle(color:Color(0xFF7A5A12),fontSize:8,fontWeight:FontWeight.w900)))]),
     const SizedBox(height:10),Text(post['title']??'',style:const TextStyle(color:Color(0xFF17251F),fontSize:14,fontWeight:FontWeight.w900)),const SizedBox(height:5),Text(post['description']??'',style:const TextStyle(color:Color(0xFF52645A),fontSize:12,height:1.5)),
     const SizedBox(height:11),Row(children:[
      TextButton.icon(onPressed:()=>_toggleLike(post),icon:Icon(post['liked']==true?Icons.thumb_up:Icons.thumb_up_outlined,size:16,color:post['liked']==true?_academicGreen:_academicMuted),label:Text('Helpful · ${post['like_count']??0}',style:const TextStyle(fontSize:10))),
      const Spacer(),TextButton.icon(onPressed:()=>showModalBottomSheet<void>(context:context,isScrollControlled:true,backgroundColor:Colors.transparent,builder:(_)=>AcademicAspirantCommentsSheet(postId:post['id'].toString(),postTitle:post['title'].toString())),icon:const Icon(Icons.chat_bubble_outline,size:16,color:_academicGreen),label:Text('Reply · ${post['comment_count']??0}',style:const TextStyle(fontSize:10,color:_academicGreen))),
     ]),
    ])),
   ]));
  }),
 );
}

class AcademicAspirantCommentsSheet extends StatefulWidget {
 final String postId,postTitle;
 const AcademicAspirantCommentsSheet({super.key,required this.postId,required this.postTitle});
 @override State<AcademicAspirantCommentsSheet> createState()=>_AcademicAspirantCommentsSheetState();
}
class _AcademicAspirantCommentsSheetState extends State<AcademicAspirantCommentsSheet>{
 final input=TextEditingController();String? replyingTo;String replyName='';bool sending=false;late Future<List<Map<String,dynamic>>> comments;
 @override void initState(){super.initState();comments=_load();}
 @override void dispose(){input.dispose();super.dispose();}
 Future<List<Map<String,dynamic>>> _load() async {
  final raw=await _academicDb.from('community_comments').select('id,user_id,body,created_at,parent_id').eq('post_id',widget.postId).order('created_at');
  final rows=List<Map<String,dynamic>>.from(raw);if(rows.isEmpty)return rows;
  final ids=rows.map((r)=>r['user_id'].toString()).toSet().toList();
  final prof=await _academicDb.from('public_profiles').select('id,full_name,username,avatar_url').inFilter('id',ids);
  final profiles={for(final p in List<Map<String,dynamic>>.from(prof))p['id'].toString():p};
  for(final r in rows){r['author']=profiles[r['user_id'].toString()]??<String,dynamic>{};}
  return rows;
 }
 Future<void> _send() async {
  final user=_academicDb.auth.currentUser,body=input.text.trim();if(user==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in to reply.')));return;}if(body.isEmpty||sending)return;
  setState(()=>sending=true);
  try{await _academicDb.from('community_comments').insert({'post_id':widget.postId,'user_id':user.id,'body':body,'parent_id':replyingTo});input.clear();replyingTo=null;replyName='';final next=_load();setState(()=>comments=next);await next;}
  catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Reply failed: $e')));}
  if(mounted)setState(()=>sending=false);
 }
 @override Widget build(BuildContext context)=>Container(
  height:MediaQuery.of(context).size.height*.82,decoration:const BoxDecoration(color:Colors.white,borderRadius:BorderRadius.vertical(top:Radius.circular(22))),
  child:SafeArea(child:Column(children:[
   Padding(padding:const EdgeInsets.fromLTRB(18,14,18,10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Center(child:Container(width:40,height:4,decoration:BoxDecoration(color:const Color(0xFFD8E2DB),borderRadius:BorderRadius.circular(9)))),
    const SizedBox(height:14),Text('Discussion replies',style:const TextStyle(fontSize:19,fontWeight:FontWeight.w900,color:Color(0xFF17251F))),
    const SizedBox(height:3),Text(widget.postTitle,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:_academicMuted,fontSize:11)),
   ])),
   Expanded(child:FutureBuilder<List<Map<String,dynamic>>>(future:comments,builder:(context,s){if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));if(s.hasError)return const _AcademicEmpty(title:'Replies unavailable',detail:'Please try again.');final rows=s.data??[];if(rows.isEmpty)return const _AcademicEmpty(title:'No replies yet',detail:'Be the first to help this aspirant.');return ListView(padding:const EdgeInsets.symmetric(horizontal:16),children:[for(final r in rows)Container(margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.all(11),decoration:BoxDecoration(color:const Color(0xFFF5F8F6),borderRadius:BorderRadius.circular(12)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text((r['author'] as Map?)?['full_name']??'Aspirant',style:const TextStyle(fontSize:10,fontWeight:FontWeight.w900)),const SizedBox(height:4),Text(r['body']??'',style:const TextStyle(fontSize:12,height:1.45)),Align(alignment:Alignment.centerRight,child:TextButton(onPressed:()=>setState((){replyingTo=r['id'].toString();replyName=((r['author'] as Map?)?['full_name']??'Aspirant').toString();}),child:const Text('Reply',style:TextStyle(fontSize:10,color:_academicGreen))))]))]);})),
   if(replyingTo!=null)Padding(padding:const EdgeInsets.fromLTRB(14,0,14,5),child:Row(children:[Expanded(child:Text('Replying to $replyName',style:const TextStyle(color:_academicGreen,fontSize:10,fontWeight:FontWeight.w800))),TextButton(onPressed:()=>setState((){replyingTo=null;replyName='';}),child:const Text('Cancel'))])),
   Padding(padding:const EdgeInsets.fromLTRB(12,6,12,12),child:Row(children:[Expanded(child:TextField(controller:input,minLines:1,maxLines:3,maxLength:1000,decoration:InputDecoration(hintText:'Write a reply…',filled:true,fillColor:const Color(0xFFF5F8F6),border:OutlineInputBorder(borderRadius:BorderRadius.circular(20),borderSide:BorderSide.none)))),const SizedBox(width:8),IconButton.filled(onPressed:sending?null:_send,style:IconButton.styleFrom(backgroundColor:_academicGreen),icon:sending?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Icon(Icons.send_rounded))])),
  ])),
 );
}
class AcademicNewsFeedScreen extends StatefulWidget {
 const AcademicNewsFeedScreen({super.key});
 @override State<AcademicNewsFeedScreen> createState()=>_AcademicNewsFeedScreenState();
}
class _AcademicNewsFeedScreenState extends State<AcademicNewsFeedScreen>{
 final search=TextEditingController();late Future<List<Map<String,dynamic>>> news;String category='all';RealtimeChannel? channel;
 @override void initState(){super.initState();news=_load();channel=_academicDb.channel('academic-news-feed').onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'academic_news',callback:(_){if(mounted)setState(()=>news=_load());}).subscribe();}
 @override void dispose(){search.dispose();final c=channel;if(c!=null)unawaited(c.unsubscribe());super.dispose();}
 Future<List<Map<String,dynamic>>> _load() async {
  var universityVerified=false;final user=_academicDb.auth.currentUser;if(user!=null){final p=await _academicDb.from('academic_student_profiles').select('verification_status,profile_completed,student_status').eq('user_id',user.id).maybeSingle();universityVerified=p!=null&&p['verification_status']=='verified'&&p['profile_completed']==true&&p['student_status']=='current';}
  final audienceFilter=universityVerified?'audience.eq.all,audience.eq.prevarsity,audience.eq.university':'audience.eq.all,audience.eq.prevarsity';
  final rows=await _academicDb.from('academic_news')
   .select('id,title,summary,body,news_type,audience,source_name,source_url,image_url,tags,published_at,is_pinned,academic_institutions(name),academic_exam_boards(name)')
   .eq('published',true).eq('verification_status','verified')
   .or(audienceFilter)
   .order('is_pinned',ascending:false).order('published_at',ascending:false).limit(40);
  return List<Map<String,dynamic>>.from(rows);
 }
 String _label(String value)=>({'admission':'ADMISSIONS','exam_update':'EXAM UPDATE','institution_news':'UNIVERSITY NEWS','scholarship':'SCHOLARSHIP','deadline':'DEADLINE','general':'ACADEMIC NEWS'}[value]??'ACADEMIC NEWS');
 String _date(dynamic value){final d=DateTime.tryParse((value??'').toString());if(d==null)return '';final x=d.toLocal();return '${x.day.toString().padLeft(2,'0')}/${x.month.toString().padLeft(2,'0')}/${x.year}';}
 Future<void> _open(Map<String,dynamic> item) async {
  await showModalBottomSheet<void>(context:context,isScrollControlled:true,backgroundColor:Colors.transparent,builder:(ctx)=>Container(
   constraints:BoxConstraints(maxHeight:MediaQuery.of(ctx).size.height*.88),
   decoration:const BoxDecoration(color:Colors.white,borderRadius:BorderRadius.vertical(top:Radius.circular(22))),
   child:SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(20,14,20,24),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Center(child:Container(width:42,height:4,decoration:BoxDecoration(color:const Color(0xFFD8E2DB),borderRadius:BorderRadius.circular(9)))),
    const SizedBox(height:18),Text(_label((item['news_type']??'general').toString()),style:const TextStyle(color:_academicGreen,fontSize:10,fontWeight:FontWeight.w900,letterSpacing:1)),
    const SizedBox(height:8),Text(item['title']??'Academic update',style:const TextStyle(fontSize:22,fontWeight:FontWeight.w900,color:Color(0xFF17251F))),
    const SizedBox(height:8),Text(item['summary']??'',style:const TextStyle(fontSize:13,color:Color(0xFF53645A),height:1.5)),
    if((item['body']??'').toString().trim().isNotEmpty)Padding(padding:const EdgeInsets.only(top:15),child:Text(item['body'].toString(),style:const TextStyle(fontSize:13,color:Color(0xFF26362D),height:1.65))),
    const SizedBox(height:14),Text('SOURCE: ${(item['source_name']??'Official source').toString()}',style:const TextStyle(color:Color(0xFF718078),fontSize:10,fontWeight:FontWeight.w800)),
    if((item['source_url']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:12),child:FilledButton.icon(
     onPressed:()async{final uri=Uri.tryParse(item['source_url'].toString());if(uri!=null&&(uri.scheme=='https'||uri.scheme=='http'))await launchUrl(uri,mode:LaunchMode.externalApplication);},
     icon:const Icon(Icons.open_in_new),label:const Text('Open official source'),style:FilledButton.styleFrom(backgroundColor:_academicGreen,foregroundColor:Colors.white),
    )),
   ]))),
  ));
 }
 @override Widget build(BuildContext context)=>Scaffold(
  backgroundColor:const Color(0xFFF5F8F6),appBar:AppBar(title:const Text('Academic news & updates')),
  body:FutureBuilder<List<Map<String,dynamic>>>(future:news,builder:(context,s){
   if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
   if(s.hasError)return const _AcademicEmpty(title:'News feed unavailable',detail:'CreatorVerse could not load verified academic updates. Please refresh and try again.');
   final all=s.data??[];final term=search.text.trim().toLowerCase();
   final rows=all.where((r){
    final kind=(r['news_type']??'general').toString();
    final tags=(r['tags'] is List?(r['tags'] as List).join(' '):'');
    final institution=(r['academic_institutions'] is Map?(r['academic_institutions'] as Map)['name']??'':'').toString();
    final board=(r['academic_exam_boards'] is Map?(r['academic_exam_boards'] as Map)['name']??'':'').toString();
    final matches=term.isEmpty||['title','summary','body','source_name','state_region'].any((k)=>(r[k]??'').toString().toLowerCase().contains(term))||tags.toLowerCase().contains(term)||institution.toLowerCase().contains(term)||board.toLowerCase().contains(term);
    return (category=='all'||kind==category)&&matches;
   }).toList();
   return RefreshIndicator(color:_academicGreen,onRefresh:()async{setState(()=>news=_load());await news;},child:ListView(padding:const EdgeInsets.fromLTRB(16,14,16,28),children:[
    Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),gradient:const LinearGradient(colors:[Color(0xFF046A38),Color(0xFF0B8750)])),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text('VERIFIED ACADEMIC INTELLIGENCE',style:TextStyle(color:Color(0xFFFFD95A),fontSize:9,fontWeight:FontWeight.w900,letterSpacing:1.1)),
     SizedBox(height:8),Text('Know what is happening.\nNever miss an important date.',style:TextStyle(color:Colors.white,fontSize:21,fontWeight:FontWeight.w900,height:1.15)),
     SizedBox(height:6),Text('Admission notices, examination updates, scholarships and official university announcements.',style:TextStyle(color:Color(0xFFE5F2E9),fontSize:11,height:1.5)),
    ])),
    const SizedBox(height:14),
    TextField(controller:search,onChanged:(_)=>setState((){}),decoration:InputDecoration(prefixIcon:const Icon(Icons.search,color:_academicGreen),hintText:'Search admission, JAMB, university…',filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(13),borderSide:const BorderSide(color:Color(0xFFE1EAE4))),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(13),borderSide:const BorderSide(color:Color(0xFFE1EAE4))))),
    const SizedBox(height:11),
    Wrap(spacing:7,runSpacing:7,children:[
     ['all','All'],['admission','Admissions'],['exam_update','Exams'],['institution_news','Universities'],['scholarship','Scholarships'],['deadline','Deadlines']
    ].map((f)=>ChoiceChip(label:Text(f[1]),selected:category==f[0],selectedColor:const Color(0xFFFFE9A5),backgroundColor:Colors.white,labelStyle:TextStyle(color:category==f[0]?const Color(0xFF16452D):const Color(0xFF5C6B62),fontWeight:FontWeight.w800,fontSize:10),side:const BorderSide(color:Color(0xFFE1EAE4)),onSelected:(_)=>setState(()=>category=f[0]))).toList()),
    const SizedBox(height:15),
    Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('LATEST UPDATES',style:TextStyle(color:_academicGreen,fontSize:10,fontWeight:FontWeight.w900,letterSpacing:1.1)),Text('${rows.length} updates',style:const TextStyle(color:_academicMuted,fontSize:10))]),
    const SizedBox(height:9),
    if(rows.isEmpty)_AcademicEmpty(title:all.isEmpty?'No verified updates published yet':'No matching updates',detail:all.isEmpty?'The academic news service is connected. Updates will appear here after an administrator verifies and publishes an official notice.':'Try another search or category.'),
    for(final item in rows)Container(margin:const EdgeInsets.only(bottom:10),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16),border:Border.all(color:const Color(0xFFE1EAE4))),child:InkWell(borderRadius:BorderRadius.circular(16),onTap:()=>_open(item),child:Padding(padding:const EdgeInsets.all(13),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     if((item['image_url']??'').toString().isNotEmpty)ClipRRect(borderRadius:BorderRadius.circular(11),child:Image.network(item['image_url'],height:142,width:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox.shrink())),
     if((item['image_url']??'').toString().isNotEmpty)const SizedBox(height:10),
     Row(children:[Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:5),decoration:BoxDecoration(color:const Color(0xFFEAF4ED),borderRadius:BorderRadius.circular(20)),child:Text(_label((item['news_type']??'general').toString()),style:const TextStyle(color:_academicGreen,fontSize:8,fontWeight:FontWeight.w900))),if(item['is_pinned']==true)...[const SizedBox(width:7),const Icon(Icons.push_pin,color:Color(0xFFCB9A13),size:13)],const Spacer(),Text(_date(item['published_at']),style:const TextStyle(color:_academicMuted,fontSize:9))]),
     const SizedBox(height:8),Text(item['title']??'Academic update',style:const TextStyle(color:Color(0xFF17251F),fontSize:15,fontWeight:FontWeight.w900)),
     const SizedBox(height:5),Text(item['summary']??'',maxLines:3,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Color(0xFF68776F),fontSize:11,height:1.5)),
     const SizedBox(height:8),Row(children:[Expanded(child:Text((item['source_name']??'Official source').toString(),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Color(0xFF718078),fontSize:9,fontWeight:FontWeight.w700))),const Text('READ UPDATE  →',style:TextStyle(color:_academicGreen,fontSize:9,fontWeight:FontWeight.w900))]),
    ])))),
   ]));
  }),
 );
}

class UniversityStudentPortalScreen extends StatefulWidget {
 const UniversityStudentPortalScreen({super.key});
 @override State<UniversityStudentPortalScreen> createState()=>_UniversityStudentPortalScreenState();
}
class _UniversityStudentPortalScreenState extends State<UniversityStudentPortalScreen>{
 String previousBillboardPage='learning';
 @override void initState(){super.initState();previousBillboardPage=app.cvBillboardActivePage.value;app.cvBillboardActivePage.value='academic';}
 @override void dispose(){if(app.cvBillboardActivePage.value=='academic')app.cvBillboardActivePage.value=previousBillboardPage;super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(
  backgroundColor:const Color(0xFFF5F8F6),appBar:AppBar(title:const Text('University portal')),
  body:ListView(padding:const EdgeInsets.all(16),children:[
   Container(padding:const EdgeInsets.all(19),decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),gradient:const LinearGradient(colors:[Color(0xFF046A38),Color(0xFF0B8750)])),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('YOUR UNIVERSITY, ONE SPACE',style:TextStyle(color:Color(0xFFFFD95A),fontSize:9,fontWeight:FontWeight.w900,letterSpacing:1)),
    SizedBox(height:9),Text('Stay in control of your academic life.',style:TextStyle(color:Colors.white,fontSize:22,fontWeight:FontWeight.w900,height:1.15)),
    SizedBox(height:7),Text('Set up your institution, faculty, department, programme and level to organise your courses and academic activity.',style:TextStyle(color:Color(0xFFE5F2E9),fontSize:12,height:1.5)),
   ])),
   const SizedBox(height:14),app.CreatorVerseBillboard(placement:'academic'),
   const SizedBox(height:16),
   _AcademicFeatureCard(icon:Icons.search,number:'INSTITUTION DIRECTORY',title:'Find your university',detail:'Browse verified universities, polytechnics and colleges by type and location.',tint:const Color(0xFFE8F3EC),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const TertiaryInstitutionHubScreen()))),
   const SizedBox(height:9),
   _AcademicFeatureCard(icon:Icons.badge_outlined,number:'STUDENT SETUP',title:'Set up your academic profile',detail:'Select institution → faculty → department → programme → level.',tint:const Color(0xFFFFF4D2),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const AcademicStudentProfileScreen()))),
   const SizedBox(height:9),
   _AcademicFeatureCard(icon:Icons.dashboard_outlined,number:'STUDENT DASHBOARD',title:'My university dashboard',detail:'Academic activity, course progress, study tasks and assessment history.',tint:const Color(0xFFE8F3EC),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const student.AcademicOverviewScreen()))),
   const SizedBox(height:9),
   _AcademicFeatureCard(icon:Icons.fact_check_outlined,number:'COURSE REGISTRATION',title:'Register your courses',detail:'Select published courses for your verified programme and academic term.',tint:const Color(0xFFFFF4D2),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const AcademicCourseRegistrationScreen()))),
   const SizedBox(height:9),
   _AcademicFeatureCard(icon:Icons.calendar_month_outlined,number:'LECTURE TIMETABLE',title:'My timetable',detail:'See upcoming lectures, tutorials, laboratory sessions and examination dates.',tint:const Color(0xFFE8F3EC),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const AcademicTimetableScreen()))),
   const SizedBox(height:9),
   _AcademicFeatureCard(icon:Icons.quiz_outlined,number:'ASSESSMENT CENTRE',title:'University CBT & assessments',detail:'Secure timed assessments with answer navigation and saved results.',tint:const Color(0xFFE8F3EC),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const AcademicAssessmentsScreen()))),
   const SizedBox(height:9),
   _AcademicFeatureCard(icon:Icons.calculate_outlined,number:'ACADEMIC RECORDS',title:'GPA, CGPA & study planner',detail:'Manage semester records, calculate GPA and track deadlines.',tint:const Color(0xFFFFF4D2),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const AcademicProgressScreen()))),
  ]),
 );
}

class _AcademicFeatureCard extends StatelessWidget {
 final IconData icon;final String number,title,detail;final Color tint;final VoidCallback onTap;
 const _AcademicFeatureCard({required this.icon,required this.number,required this.title,required this.detail,required this.tint,required this.onTap});
 @override Widget build(BuildContext context){
  final colors=Theme.of(context).colorScheme;
  final dark=Theme.of(context).brightness==Brightness.dark;
  final text=dark?const Color(0xFFF2F7F5):const Color(0xFF17251F);
  final mutedText=dark?const Color(0xFF9BAEAA):const Color(0xFF68776F);
  final border=dark?const Color(0xFF20383D):const Color(0xFFE0E9E3);
  return Material(color:colors.surface,borderRadius:BorderRadius.circular(18),child:InkWell(borderRadius:BorderRadius.circular(18),onTap:onTap,child:Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),border:Border.all(color:border)),child:Row(children:[
   Container(width:52,height:58,decoration:BoxDecoration(color:tint,borderRadius:BorderRadius.circular(15)),child:Icon(icon,color:colors.primary,size:26)),
   const SizedBox(width:13),
   Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(number,style:TextStyle(color:colors.secondary,fontSize:9,fontWeight:FontWeight.w900,letterSpacing:1)),
    const SizedBox(height:4),Text(title,style:TextStyle(fontWeight:FontWeight.w900,fontSize:15,color:text)),
    const SizedBox(height:5),Text(detail,style:TextStyle(color:mutedText,fontSize:11,height:1.45)),
    const SizedBox(height:8),Text('EXPLORE  →',style:TextStyle(color:colors.primary,fontSize:10,fontWeight:FontWeight.w900,letterSpacing:.5)),
   ])),
  ]))));
 }
}
class AcademicPathwaysScreen extends StatelessWidget {
 const AcademicPathwaysScreen({super.key});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Learning pathways')),body:ListView(padding:const EdgeInsets.all(18),children:[
  Card(color:_academicPanel,child:ListTile(leading:const Icon(Icons.fact_check_outlined,color:_academicGreen),title:const Text('University Entrance & Examinations',style:TextStyle(fontWeight:FontWeight.w800)),subtitle:const Text('JAMB/UTME, WAEC, NECO, GCE and Post-UTME preparation',style:TextStyle(color:_academicMuted)),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const UniversityEntranceExamHubScreen())))),
  Card(color:_academicPanel,child:ListTile(leading:const Icon(Icons.account_balance_outlined,color:_academicGreen),title:const Text('Tertiary & University',style:TextStyle(fontWeight:FontWeight.w800)),subtitle:const Text('Institution, faculty, department, programme and courses',style:TextStyle(color:_academicMuted)),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const TertiaryInstitutionHubScreen())))),
 ]));
}
class AcademicProgressScreen extends StatelessWidget {
 const AcademicProgressScreen({super.key});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('My academic progress')),body:ListView(padding:const EdgeInsets.all(18),children:[
  Card(color:_academicPanel,child:ListTile(leading:const Icon(Icons.receipt_long_outlined,color:_academicGreen),title:const Text('Academic records',style:TextStyle(fontWeight:FontWeight.w800)),subtitle:const Text('Semester results, GPA and cumulative CGPA',style:TextStyle(color:_academicMuted)),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const student.AcademicRecordsScreen())))),
  Card(color:_academicPanel,child:ListTile(leading:const Icon(Icons.event_note_outlined,color:_academicGreen),title:const Text('Study planner',style:TextStyle(fontWeight:FontWeight.w800)),subtitle:const Text('Revision tasks and deadlines',style:TextStyle(color:_academicMuted)),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const StudyPlannerScreen())))),
 ]));
}
class AcademicAdminHubScreen extends StatelessWidget {
 const AcademicAdminHubScreen({super.key});
 Future<String> _role() async {
  final db=Supabase.instance.client;
  final user=db.auth.currentUser;
  if(user==null) return '';
  final row=await db.from('profiles').select('role').eq('id',user.id).maybeSingle();
  return (row?['role']??'').toString();
 }
 Widget _entry(BuildContext context,String title,String detail,IconData icon,String table,String label,String kind)=>Card(
  color:_academicPanel,child:ListTile(
   leading:CircleAvatar(backgroundColor:_academicGreen.withValues(alpha:.14),child:Icon(icon,color:_academicGreen)),
   title:Text(title,style:const TextStyle(fontWeight:FontWeight.w800)),
   subtitle:Text(detail,style:const TextStyle(color:_academicMuted)),
   trailing:const Icon(Icons.chevron_right),
   onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>AcademicAdminTableScreen(title:title,table:table,labelColumn:label,kind:kind))),
  ));
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('Academic control centre')),
  body:FutureBuilder<String>(future:_role(),builder:(context,s){
   if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
   if(!['admin','super_admin'].contains(s.data))return const _AcademicEmpty(title:'Access restricted',detail:'Only authorised administrators can manage CreatorVerse Academic.');
   return ListView(padding:const EdgeInsets.all(18),children:[
    const Text('Manage Academic',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900)),
    const SizedBox(height:6),
    const Text('Control publication and moderation across the Academic app. Full content creation and editing is available in the central web admin workspace.',style:TextStyle(color:_academicMuted,height:1.5)),
    const SizedBox(height:16),
    const Text('Catalogue & publishing',style:TextStyle(fontSize:16,fontWeight:FontWeight.w800)),
    _entry(context,'Institutions','Verify and publish institution listings',Icons.account_balance_outlined,'academic_institutions','name','publish'),

    _entry(context,'Tertiary courses','Control course availability',Icons.menu_book_outlined,'academic_courses','course_code','publish'),
    _entry(context,'Examination boards','Publish WAEC, NECO, JAMB and GCE pathways',Icons.school_outlined,'academic_exam_boards','name','publish'),
    _entry(context,'Examination subjects','Control published subjects',Icons.subject_outlined,'academic_exam_subjects','name','publish'),
    _entry(context,'Learning resources','Publish or unpublish academic materials',Icons.folder_open_outlined,'academic_course_resources','title','publish'),
    _entry(context,'Examination resources','Manage secondary exam learning materials',Icons.library_books_outlined,'academic_exam_resources','title','publish'),
    _entry(context,'Assessments & CBT','Control availability of practice and mock exams',Icons.quiz_outlined,'academic_assessments','title','publish'),
    const SizedBox(height:14),
    const Text('Community moderation',style:TextStyle(fontSize:16,fontWeight:FontWeight.w800)),
    _entry(context,'Study groups','Activate or archive academic communities',Icons.groups_outlined,'academic_class_groups','name','groups'),
    _entry(context,'Membership requests','Approve or decline group memberships',Icons.person_add_alt_outlined,'academic_class_group_members','user_id','members'),
    _entry(context,'Group discussions','Review and remove inappropriate posts',Icons.forum_outlined,'academic_class_group_posts','body','posts'),
   ]);
  }),
 );
}

class AcademicAdminTableScreen extends StatefulWidget {
 final String title,table,labelColumn,kind;
 const AcademicAdminTableScreen({super.key,required this.title,required this.table,required this.labelColumn,required this.kind});
 @override State<AcademicAdminTableScreen> createState()=>_AcademicAdminTableScreenState();
}
class _AcademicAdminTableScreenState extends State<AcademicAdminTableScreen>{
 final db=Supabase.instance.client;
 late Future<List<Map<String,dynamic>>> rows;
 @override void initState(){super.initState();rows=_load();}
 Future<List<Map<String,dynamic>>> _load() async {
  final order=widget.table=='academic_class_group_members'?'requested_at':'created_at';
  final result=await db.from(widget.table).select('*').order(order,ascending:false).limit(80);
  return List<Map<String,dynamic>>.from(result);
 }
 Future<void> _refresh() async {final next=_load();setState(()=>rows=next);await next;}
 String _label(Map<String,dynamic> row){
  final value=row[widget.labelColumn]??row['title']??row['name']??row['id'];
  return value.toString();
 }
 Future<void> _change(Map<String,dynamic> row,String action) async {
  try{
   if(widget.kind=='posts'){
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Remove discussion?'),content:const Text('This post will be permanently removed.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Remove'))]));
    if(ok!=true)return;
    await db.from(widget.table).delete().eq('id',row['id']);
   }else if(widget.kind=='groups'){
    final next=row['status']=='active'?'archived':'active';
    await db.from(widget.table).update({'status':next}).eq('id',row['id']);
   }else if(widget.kind=='members'){
    final next=row['membership_status']=='active'?'declined':'active';
    await db.from(widget.table).update({'membership_status':next,'joined_at':next=='active'?DateTime.now().toIso8601String():null}).eq('id',row['id']);
   }else{
    final next=!(row['published']==true);
    if(widget.table=='academic_institutions'&&next&&row['verification_status']!='verified')throw StateError('Verify this institution before publishing it.');
    if(widget.table=='academic_courses'&&next){
     await db.from(widget.table).update({'published':true,'status':'published'}).eq('id',row['id']);
     await _refresh();return;
    }
    if(widget.table=='academic_assessments'&&next){
     final questions=await db.from('academic_assessment_questions').select('id').eq('assessment_id',row['id']).eq('published',true);
     if(questions.isEmpty)throw StateError('Publish at least one reviewed question before publishing this assessment.');
     final ids=questions.map((q)=>q['id']).toList();
     final keys=await db.from('academic_assessment_answer_keys').select('question_id').inFilter('question_id',ids);
     if(keys.length!=ids.length)throw StateError('Every published question needs an answer key before publishing.');
    }
    await db.from(widget.table).update({'published':next}).eq('id',row['id']);
   }
   if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Academic item updated.')));
   await _refresh();
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not update item: $e')));}
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:Text(widget.title)),
  body:FutureBuilder<List<Map<String,dynamic>>>(future:rows,builder:(context,s){
   if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
   if(s.hasError)return _AcademicEmpty(title:'Could not load ${widget.title.toLowerCase()}',detail:'Check administrator access and try again.');
   final items=s.data??[];
   if(items.isEmpty)return _AcademicEmpty(title:'No ${widget.title.toLowerCase()} yet',detail:'New catalogue entries will appear here after they are created in the admin workspace.');
   return RefreshIndicator(onRefresh:_refresh,child:ListView(padding:const EdgeInsets.all(16),children:[
    for(final row in items)Card(color:_academicPanel,child:ListTile(
     title:Text(_label(row),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w800)),
     subtitle:Text(widget.kind=='publish'?'Status: ${row['published']==true?'Published':'Unpublished'}${row['status']!=null?' · ${row['status']}':''}${row['verification_status']!=null?' · ${row['verification_status']}':''}':widget.kind=='groups'?'Status: ${row['status']} · ${row['visibility']}':widget.kind=='members'?'Membership: ${row['membership_status']} · Role: ${row['member_role']}':'Group post · ${row['post_type']}',style:const TextStyle(color:_academicMuted,fontSize:12)),
     trailing:widget.kind=='publish'?TextButton(onPressed:()=>_change(row,'toggle'),child:Text(row['published']==true?'Unpublish':'Publish')):widget.kind=='groups'?TextButton(onPressed:()=>_change(row,'toggle'),child:Text(row['status']=='active'?'Archive':'Activate')):widget.kind=='members'?TextButton(onPressed:()=>_change(row,'toggle'),child:Text(row['membership_status']=='active'?'Decline':'Approve')):IconButton(onPressed:()=>_change(row,'delete'),icon:const Icon(Icons.delete_outline,color:Colors.redAccent)),
    )),
   ]));
  }),
 );
}

class UniversityEntranceExamHubScreen extends StatefulWidget {
 const UniversityEntranceExamHubScreen({super.key});
 @override State<UniversityEntranceExamHubScreen> createState()=>_UniversityEntranceExamHubScreenState();
}
class _UniversityEntranceExamHubScreenState extends State<UniversityEntranceExamHubScreen>{
 final search=TextEditingController();late Future<List<Map<String,dynamic>>> boards;
 @override void initState(){super.initState();boards=_boards();}
 @override void dispose(){search.dispose();super.dispose();}
 Future<List<Map<String,dynamic>>> _boards() async {
  final rows=await _academicDb.from('academic_exam_boards').select('id,slug,name,description,official_website,official_portal_url,logo_url').eq('published',true).order('sort_order');
  return List<Map<String,dynamic>>.from(rows);
 }
 @override Widget build(BuildContext context)=>Scaffold(
  backgroundColor:const Color(0xFFF5F8F6),appBar:AppBar(title:const Text('Pre-varsity exam centre')),
  body:FutureBuilder<List<Map<String,dynamic>>>(future:boards,builder:(context,s){
   if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
   if(s.hasError)return const _AcademicEmpty(title:'Examination directory unavailable',detail:'Please check your connection and try again.');
   final all=s.data??[];final term=search.text.trim().toLowerCase();
   final rows=all.where((r)=>term.isEmpty||['name','description','slug'].any((k)=>(r[k]??'').toString().toLowerCase().contains(term))).toList();
   return ListView(padding:const EdgeInsets.fromLTRB(16,14,16,28),children:[
    Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(borderRadius:BorderRadius.circular(19),gradient:const LinearGradient(colors:[Color(0xFF046A38),Color(0xFF0B8750)])),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text('PREPARE FOR YOUR NEXT STEP',style:TextStyle(color:Color(0xFFFFD95A),fontSize:9,fontWeight:FontWeight.w900,letterSpacing:1.1)),
     SizedBox(height:8),Text('One place for every\nuniversity-entry exam.',style:TextStyle(color:Colors.white,fontSize:23,fontWeight:FontWeight.w900,height:1.12)),
     SizedBox(height:7),Text('Explore verified exam pathways, syllabus topics, tutorials and practice resources.',style:TextStyle(color:Color(0xFFE5F2E9),fontSize:12,height:1.45)),
    ])),
    const SizedBox(height:16),
    TextField(controller:search,onChanged:(_)=>setState((){}),decoration:InputDecoration(prefixIcon:const Icon(Icons.search,color:Color(0xFF046A38)),hintText:'Search JAMB, WAEC, NECO, JUPEB…',filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:const BorderSide(color:Color(0xFFE0E9E3))),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:const BorderSide(color:Color(0xFFE0E9E3))))),
    const SizedBox(height:17),
    Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('EXAMINATION PATHWAYS',style:TextStyle(color:Color(0xFF046A38),fontSize:10,fontWeight:FontWeight.w900,letterSpacing:1.1)),Text('${all.length} available',style:const TextStyle(color:Color(0xFF718078),fontSize:10))]),
    const SizedBox(height:9),
    if(rows.isEmpty)const _AcademicEmpty(title:'No matching examination',detail:'Try another examination name or search term.'),
    for(final e in rows)Container(margin:const EdgeInsets.only(bottom:9),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(15),border:Border.all(color:const Color(0xFFE2EAE4))),child:ListTile(
     contentPadding:const EdgeInsets.symmetric(horizontal:13,vertical:7),
     leading:e['logo_url']!=null&&e['logo_url'].toString().isNotEmpty?Container(width:44,height:44,padding:const EdgeInsets.all(5),decoration:BoxDecoration(color:const Color(0xFFF5F8F6),borderRadius:BorderRadius.circular(12)),child:Image.network(e['logo_url'],fit:BoxFit.contain,errorBuilder:(_,__,___)=>const Icon(Icons.assignment_outlined,color:Color(0xFF046A38)))):Container(width:44,height:44,decoration:BoxDecoration(color:const Color(0xFFEAF4ED),borderRadius:BorderRadius.circular(12)),child:Center(child:Text(e['name'].toString().isNotEmpty?e['name'].toString().substring(0,1):'E',style:const TextStyle(color:Color(0xFF046A38),fontWeight:FontWeight.w900,fontSize:17)))),
     title:Text(e['name']??'Examination body',style:const TextStyle(color:Color(0xFF1D2B23),fontWeight:FontWeight.w900)),
     subtitle:Text(e['description']??'Syllabus, lessons and practice resources',maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Color(0xFF718078),fontSize:11)),
     trailing:const Icon(Icons.chevron_right,color:Color(0xFF046A38)),
     onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>SecondaryExamPathwayScreen(code:e['slug'],name:e['name'],officialUrl:(e['official_portal_url']??e['official_website'])?.toString(),logoUrl:e['logo_url']?.toString()))),
    )),
   ]);
  }),
 );
}

class SecondaryExamPathwayScreen extends StatelessWidget {
 final String code,name;final String? officialUrl,logoUrl;
 const SecondaryExamPathwayScreen({super.key,required this.code,required this.name,this.officialUrl,this.logoUrl});
 Future<List<Map<String,dynamic>>> _subjects() async {final board=await _academicDb.from('academic_exam_boards').select('id').eq('slug',code).eq('published',true).maybeSingle();if(board==null)return [];final rows=await _academicDb.from('academic_exam_subjects').select('id,name,subject_code,description').eq('exam_board_id',board['id']).eq('published',true).order('sort_order');return List<Map<String,dynamic>>.from(rows);}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(name)),body:FutureBuilder<List<Map<String,dynamic>>>(future:_subjects(),builder:(context,s){
  if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
  if(s.hasError)return const _AcademicEmpty(title:'Catalogue unavailable',detail:'Please check your connection and try again.');
  final rows=s.data??[];
  return ListView(padding:const EdgeInsets.all(18),children:[
   if(logoUrl!=null&&logoUrl!.isNotEmpty)Center(child:Image.network(logoUrl!,height:72,fit:BoxFit.contain,errorBuilder:(_,__,___)=>const Icon(Icons.assignment_outlined,color:_academicGreen,size:48))),
   Text(name,style:const TextStyle(fontSize:23,fontWeight:FontWeight.w900)),
   if(officialUrl!=null&&Uri.tryParse(officialUrl!)?.hasScheme==true)Padding(padding:const EdgeInsets.symmetric(vertical:12),child:FilledButton.icon(onPressed:()=>launchUrl(Uri.parse(officialUrl!),mode:LaunchMode.externalApplication),icon:const Icon(Icons.open_in_new),label:const Text('Visit official examination portal'))),
   const Text('Verified syllabus and preparation',style:TextStyle(color:_academicMuted)),
   const SizedBox(height:12),
   if(rows.isEmpty)const _AcademicEmpty(title:'Subjects not published yet',detail:'This examination is registered, but its verified subject catalogue has not been published.'),
   for(final r in rows)Card(color:_academicPanel,child:ListTile(title:Text(r['name']??'Subject',style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text((r['subject_code']??'').toString(),style:const TextStyle(color:_academicMuted)),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ExamTopicBrowserScreen(subjectId:r['id'],title:r['name']))))),
  ]);
 }));
}
class ExamTopicBrowserScreen extends StatelessWidget {
 final String subjectId,title;
 final String? parentTopicId;
 const ExamTopicBrowserScreen({super.key,required this.subjectId,required this.title,this.parentTopicId});
 Future<List<Map<String,dynamic>>> _load() async {
  final raw=await _academicDb.from('academic_exam_topics').select('id,title,learning_objectives,syllabus_reference,parent_topic_id').eq('subject_id',subjectId).eq('published',true).order('sort_order');
  return List<Map<String,dynamic>>.from(raw).where((r)=>r['parent_topic_id']?.toString()==parentTopicId).toList();
 }
 Future<void> _open(BuildContext context,Map<String,dynamic> row) async {
  try {
   final raw=await _academicDb.from('academic_exam_topics').select('id,parent_topic_id').eq('subject_id',subjectId).eq('published',true);
   final hasChildren=List<Map<String,dynamic>>.from(raw).any((r)=>r['parent_topic_id']?.toString()==row['id'].toString());
   if(!context.mounted)return;
   Navigator.push(context,MaterialPageRoute(builder:(_)=>hasChildren
    ?ExamTopicBrowserScreen(subjectId:subjectId,parentTopicId:row['id'].toString(),title:row['title'].toString())
    :_ExamResourcesScreen(topicId:row['id'].toString(),title:row['title'].toString())));
  } catch(e) {
   if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not open syllabus topic: $e')));
  }
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(title)),body:FutureBuilder<List<Map<String,dynamic>>>(future:_load(),builder:(context,s){
  if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
  if(s.hasError)return const _AcademicEmpty(title:'Could not load syllabus',detail:'Please try again.');
  final rows=s.data??[];
  if(rows.isEmpty)return const _AcademicEmpty(title:'Syllabus topics coming soon',detail:'No verified topic outline or subtopics have been published for this section.');
  return ListView(padding:const EdgeInsets.all(18),children:[for(final r in rows)Card(color:_academicPanel,child:ListTile(title:Text(r['title']??'Topic',style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text(r['learning_objectives']??'Explore this syllabus topic',style:const TextStyle(color:_academicMuted)),trailing:const Icon(Icons.chevron_right),onTap:()=>_open(context,r)))]);
 }));
}
bool _isDirectVideoUrl(String raw){
 final uri=Uri.tryParse(raw);if(uri==null)return false;
 final host=uri.host.toLowerCase();if(host.contains('youtube.com')||host=='youtu.be'||host.contains('vimeo.com'))return false;
 final path=uri.path.toLowerCase();return path.endsWith('.mp4')||path.endsWith('.m4v')||path.endsWith('.mov')||path.endsWith('.webm')||path.endsWith('.m3u8');
}
class AcademicVideoPlayerScreen extends StatefulWidget {
 final String url,title;final VoidCallback? onStarted,onCompleted;
 const AcademicVideoPlayerScreen({super.key,required this.url,required this.title,this.onStarted,this.onCompleted});
 @override State<AcademicVideoPlayerScreen> createState()=>_AcademicVideoPlayerScreenState();
}
class _AcademicVideoPlayerScreenState extends State<AcademicVideoPlayerScreen>{
 late final VideoPlayerController controller;String? error;bool completed=false;
 @override void initState(){super.initState();controller=VideoPlayerController.networkUrl(Uri.parse(widget.url));controller.addListener(_changed);controller.initialize().then((_){if(!mounted)return;setState((){});controller.play();widget.onStarted?.call();}).catchError((e){if(mounted)setState(()=>error=e.toString());});}
 void _changed(){if(!mounted||!controller.value.isInitialized)return;final v=controller.value;if(!completed&&v.duration>Duration.zero&&v.position>=v.duration){completed=true;widget.onCompleted?.call();}setState((){});}
 @override void dispose(){controller.removeListener(_changed);unawaited(controller.dispose());super.dispose();}
 String _time(Duration d){final m=d.inMinutes.toString().padLeft(2,'0'),s=(d.inSeconds%60).toString().padLeft(2,'0');return '$m:$s';}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.title)),backgroundColor:const Color(0xFF07151A),body:Center(child:Padding(padding:const EdgeInsets.all(16),child:error!=null?Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.error_outline,color:Colors.white,size:42),const SizedBox(height:10),Text('Video could not be played',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900)),const SizedBox(height:6),Text(error!,style:const TextStyle(color:Colors.white70,fontSize:11),textAlign:TextAlign.center),const SizedBox(height:14),FilledButton(onPressed:()=>launchUrl(Uri.parse(widget.url),mode:LaunchMode.externalApplication),child:const Text('Open externally'))]):!controller.value.isInitialized?const CircularProgressIndicator(color:_academicGold):Column(mainAxisSize:MainAxisSize.min,children:[AspectRatio(aspectRatio:controller.value.aspectRatio>0?controller.value.aspectRatio:16/9,child:ClipRRect(borderRadius:BorderRadius.circular(14),child:VideoPlayer(controller))),const SizedBox(height:12),Row(children:[IconButton(onPressed:()=>setState(()=>controller.value.isPlaying?controller.pause():controller.play()),icon:Icon(controller.value.isPlaying?Icons.pause_circle_filled:Icons.play_circle_fill,color:_academicGold,size:34)),Expanded(child:VideoProgressIndicator(controller,allowScrubbing:true,padding:const EdgeInsets.symmetric(vertical:8),colors:const VideoProgressColors(playedColor:_academicGold,bufferedColor:Colors.white24,backgroundColor:Colors.white10))),const SizedBox(width:8),Text('${_time(controller.value.position)} / ${_time(controller.value.duration)}',style:const TextStyle(color:Colors.white70,fontSize:10))]),const SizedBox(height:8),const Text('Learning video · progress is saved to your account',style:TextStyle(color:Colors.white54,fontSize:10))]))));
}
class _ExamResourcesScreen extends StatelessWidget {
 final String topicId,title;const _ExamResourcesScreen({required this.topicId,required this.title});
 Future<List<Map<String,dynamic>>> _load() async {final r=await _academicDb.from('academic_exam_resources').select('id,title,description,resource_type,external_url,storage_path').eq('topic_id',topicId).eq('published',true).order('sort_order');return List<Map<String,dynamic>>.from(r);}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(title)),body:FutureBuilder<List<Map<String,dynamic>>>(future:_load(),builder:(context,s){if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));if(s.hasError)return const _AcademicEmpty(title:'Could not load materials',detail:'Please try again.');final rows=s.data??[];if(rows.isEmpty)return const _AcademicEmpty(title:'Learning materials coming soon',detail:'This topic has no published lesson or resource yet.');return ListView(padding:const EdgeInsets.all(18),children:[for(final r in rows)Card(color:_academicPanel,child:ListTile(leading:Icon(r['resource_type']=='video'?Icons.play_circle_outline:Icons.menu_book,color:_academicGreen),title:Text(r['title']??'Learning resource'),subtitle:Text(r['description']??r['resource_type']??'',style:const TextStyle(color:_academicMuted)),trailing:const Icon(Icons.open_in_new),onTap:()=>_openResource(context,r)))]);}));
 Future<void> _openResource(BuildContext context,Map<String,dynamic> row) async {try{var url=row['external_url']?.toString();final path=row['storage_path']?.toString();if((url==null||url.isEmpty)&&path!=null&&path.isNotEmpty){url=await _academicDb.storage.from('academic-resources').createSignedUrl(path,3600);if(!context.mounted)return;}if(url==null||url.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('This resource is not currently available.')));return;}if(row['resource_type']=='video'&&_isDirectVideoUrl(url)){await Navigator.push(context,MaterialPageRoute(builder:(_)=>AcademicVideoPlayerScreen(url:url!,title:row['title']??'Video lesson')));return;}final uri=Uri.tryParse(url);if(uri==null||!await launchUrl(uri,mode:LaunchMode.externalApplication)){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not open this resource.')));}}catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not access this resource: $e')));}}
}
class AcademicCourseRegistrationScreen extends StatefulWidget {
 const AcademicCourseRegistrationScreen({super.key});
 @override State<AcademicCourseRegistrationScreen> createState()=>_AcademicCourseRegistrationScreenState();
}
class _AcademicCourseRegistrationScreenState extends State<AcademicCourseRegistrationScreen>{
 Map<String,dynamic>? profile;List<Map<String,dynamic>> courses=[],enrolments=[];Set<String> selected={};bool loading=true,saving=false;String? error,notice;
 @override void initState(){super.initState();_load();}
 Future<void> _load() async {
  try{
   final user=_academicDb.auth.currentUser;if(user==null)throw StateError('Sign in to register courses.');
   final p=await _academicDb.from('academic_student_profiles').select('institution_id,faculty_id,department_id,programme_id,programme_level_id,academic_term_id,academic_year,semester,verification_status,profile_completed,student_status').eq('user_id',user.id).maybeSingle();
   if(p==null){if(mounted)setState((){profile=null;courses=[];enrolments=[];selected={};loading=false;});return;}
   profile=Map<String,dynamic>.from(p);
   if(p['verification_status']!='verified'||p['profile_completed']!=true){if(mounted)setState((){courses=[];enrolments=[];selected={};loading=false;});return;}
   final term=p['academic_term_id'];
   final courseRows=await _academicDb.from('academic_courses').select('id,course_code,title,description,credit_units,department_id,programme_id,programme_level_id,term_id').eq('institution_id',p['institution_id']).eq('term_id',term).eq('published',true).eq('status','published').order('course_code');
   final valid=List<Map<String,dynamic>>.from(courseRows).where((c)=>(c['department_id']==null||c['department_id']==p['department_id'])&&(c['programme_id']==null||c['programme_id']==p['programme_id'])&&(c['programme_level_id']==null||c['programme_level_id']==p['programme_level_id'])).toList();
   final enrolRows=await _academicDb.from('academic_course_enrolments').select('id,course_id,status').eq('user_id',user.id).eq('term_id',term);
   courses=valid;enrolments=List<Map<String,dynamic>>.from(enrolRows);selected=enrolments.where((e)=>e['status']=='registered').map((e)=>e['course_id'].toString()).toSet();
  }catch(e){error=e.toString();}
  if(mounted)setState(()=>loading=false);
 }
 Future<void> _save() async {
  final user=_academicDb.auth.currentUser;if(user==null||profile==null)return;
  setState(()=>saving=true);error=null;notice=null;
  try{
   final term=profile!['academic_term_id'];
   for(final c in courses){
    final id=c['id'].toString(),existing=enrolments.where((e)=>e['course_id'].toString()==id).toList();
    final registered=existing.isNotEmpty&&existing.first['status']=='registered';
    final completed=existing.isNotEmpty&&existing.first['status']=='completed';
    if(completed)continue;
    if(selected.contains(id)&&!registered){
     if(existing.isNotEmpty){await _academicDb.from('academic_course_enrolments').update({'status':'registered'}).eq('id',existing.first['id']);}
     else{await _academicDb.from('academic_course_enrolments').insert({'user_id':user.id,'course_id':c['id'],'term_id':term,'status':'registered'});}
    }else if(!selected.contains(id)&&registered){
     await _academicDb.from('academic_course_enrolments').update({'status':'dropped'}).eq('id',existing.first['id']);
    }
   }
   notice='Your course registration has been saved.';
   await _load();
  }catch(e){error='Could not save course registration: $e';}
  if(mounted)setState(()=>saving=false);
 }
 @override Widget build(BuildContext context)=>Scaffold(
  backgroundColor:const Color(0xFFF5F8F6),appBar:AppBar(title:const Text('Course registration')),
  body:loading?const Center(child:CircularProgressIndicator(color:_academicGreen)):profile==null
   ?const _AcademicEmpty(title:'Academic profile required',detail:'Set up your university academic profile before registering courses.')
   :profile!['verification_status']!='verified'||profile!['profile_completed']!=true
    ?const _AcademicEmpty(title:'Verification required',detail:'Complete your academic profile and wait for an administrator to verify your institution, programme, level and academic term before registering official courses.')
    :courses.isEmpty
     ?const _AcademicEmpty(title:'No courses published for this term',detail:'Your university administrator has not published course offerings for your programme and academic term yet.')
     :ListView(padding:const EdgeInsets.fromLTRB(16,14,16,28),children:[
      Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(borderRadius:BorderRadius.circular(16),gradient:const LinearGradient(colors:[Color(0xFF046A38),Color(0xFF0B8750)])),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       const Text('OFFICIAL COURSE REGISTRATION',style:TextStyle(color:Color(0xFFFFD95A),fontSize:9,fontWeight:FontWeight.w900,letterSpacing:1)),
       const SizedBox(height:7),Text('${profile!['academic_year']??''} · ${profile!['semester']??''}',style:const TextStyle(color:Colors.white,fontSize:17,fontWeight:FontWeight.w900)),
       const SizedBox(height:4),Text('${selected.length} selected · ${courses.where((c)=>selected.contains(c['id'].toString())).fold<num>(0,(sum,c)=>sum+((c['credit_units'] as num?)??0))} credit units',style:const TextStyle(color:Color(0xFFE5F2E9),fontSize:11)),
      ])),
      if(error!=null)Padding(padding:const EdgeInsets.only(top:10),child:Text(error!,style:const TextStyle(color:Colors.red))),
      if(notice!=null)Padding(padding:const EdgeInsets.only(top:10),child:Text(notice!,style:const TextStyle(color:_academicGreen,fontWeight:FontWeight.w800))),
      const SizedBox(height:12),
      for(final c in courses)Container(margin:const EdgeInsets.only(bottom:8),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(14),border:Border.all(color:const Color(0xFFE1EAE4))),child:CheckboxListTile(value:selected.contains(c['id'].toString()),activeColor:_academicGreen,controlAffinity:ListTileControlAffinity.leading,enabled:!enrolments.any((e)=>e['course_id'].toString()==c['id'].toString()&&e['status']=='completed'),onChanged:(v){setState((){if(v==true){selected.add(c['id'].toString());}else{selected.remove(c['id'].toString());}});},title:Text('${c['course_code']} · ${c['title']}',style:const TextStyle(fontWeight:FontWeight.w900,fontSize:12,color:Color(0xFF17251F))),subtitle:Text('${enrolments.any((e)=>e['course_id'].toString()==c['id'].toString()&&e['status']=='completed')?'Completed · ':''}${c['credit_units']??'—'} credit units · ${c['description']??''}',maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:_academicMuted,fontSize:10)))),
      const SizedBox(height:8),FilledButton.icon(onPressed:saving?null:_save,icon:saving?const SizedBox(width:17,height:17,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Icon(Icons.save_outlined),label:Text(saving?'Saving registration…':'Save course registration'),style:FilledButton.styleFrom(backgroundColor:_academicGreen,foregroundColor:Colors.white,padding:const EdgeInsets.symmetric(vertical:14))),
     ]),
 );

}

class AcademicTimetableScreen extends StatefulWidget {
 const AcademicTimetableScreen({super.key});
 @override State<AcademicTimetableScreen> createState()=>_AcademicTimetableScreenState();
}
class _AcademicTimetableScreenState extends State<AcademicTimetableScreen>{
 late Future<List<Map<String,dynamic>>> events;RealtimeChannel? channel;
 @override void initState(){super.initState();events=_load();final user=_academicDb.auth.currentUser;if(user!=null)channel=_academicDb.channel('academic-timetable-${user.id}').onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'academic_timetable_events',callback:(_){if(mounted)setState(()=>events=_load());}).subscribe();}
 @override void dispose(){final c=channel;if(c!=null)unawaited(c.unsubscribe());super.dispose();}
 Future<List<Map<String,dynamic>>> _load() async {
  final user=_academicDb.auth.currentUser;if(user==null)throw StateError('Sign in to view your timetable.');
  final p=await _academicDb.from('academic_student_profiles').select('verification_status,profile_completed,student_status').eq('user_id',user.id).maybeSingle();
  if(p==null)throw StateError('Set up your university academic profile first.');
  if(p['verification_status']!='verified'||p['profile_completed']!=true)throw StateError('Your academic profile is awaiting administrator verification.');
  if(p['student_status']!='current')throw StateError('The university timetable is available to verified currently enrolled students.');
  final rows=await _academicDb.from('academic_timetable_events').select('id,title,description,event_type,starts_at,ends_at,venue,room,lecturer_name,meeting_url,academic_courses(course_code,title)').eq('published',true).gte('ends_at',DateTime.now().toUtc().toIso8601String()).order('starts_at').limit(100);
  return List<Map<String,dynamic>>.from(rows);
 }
 String _date(dynamic value){final d=DateTime.tryParse((value??'').toString());if(d==null)return 'Date to be confirmed';final x=d.toLocal();return '${x.weekday==1?'Mon':x.weekday==2?'Tue':x.weekday==3?'Wed':x.weekday==4?'Thu':x.weekday==5?'Fri':x.weekday==6?'Sat':'Sun'} · ${x.day.toString().padLeft(2,'0')}/${x.month.toString().padLeft(2,'0')}/${x.year}';}
 String _time(dynamic value){final d=DateTime.tryParse((value??'').toString());if(d==null)return '';return TimeOfDay.fromDateTime(d.toLocal()).format(context);}
 Future<void> _openMeeting(String? value) async {if(value==null||value.isEmpty)return;final u=Uri.tryParse(value);if(u!=null&&(u.scheme=='https'||u.scheme=='http'))await launchUrl(u,mode:LaunchMode.externalApplication);}
 @override Widget build(BuildContext context)=>Scaffold(
  backgroundColor:const Color(0xFFF5F8F6),appBar:AppBar(title:const Text('My timetable')),
  body:FutureBuilder<List<Map<String,dynamic>>>(future:events,builder:(context,s){
   if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
   if(s.hasError)return _AcademicEmpty(title:'Timetable unavailable',detail:s.error.toString());
   final rows=s.data??[];
   return RefreshIndicator(color:_academicGreen,onRefresh:()async{setState(()=>events=_load());await events;},child:ListView(padding:const EdgeInsets.fromLTRB(16,14,16,28),children:[
    Container(padding:const EdgeInsets.all(17),decoration:BoxDecoration(borderRadius:BorderRadius.circular(17),gradient:const LinearGradient(colors:[Color(0xFF046A38),Color(0xFF0B8750)])),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text('YOUR UNIVERSITY SCHEDULE',style:TextStyle(color:Color(0xFFFFD95A),fontSize:9,fontWeight:FontWeight.w900,letterSpacing:1)),
     SizedBox(height:7),Text('Every lecture, in one timeline.',style:TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w900)),
     SizedBox(height:5),Text('Published lectures, tutorials, laboratory sessions, examinations and deadlines for your verified academic profile.',style:TextStyle(color:Color(0xFFE5F2E9),fontSize:11,height:1.45)),
    ])),
    const SizedBox(height:14),
    if(rows.isEmpty)const _AcademicEmpty(title:'No upcoming events',detail:'Your timetable is connected. Upcoming events will appear when your university administrator publishes your schedule.'),
    for(final e in rows)Container(margin:const EdgeInsets.only(bottom:9),padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(15),border:Border.all(color:const Color(0xFFE1EAE4))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Row(children:[Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:5),decoration:BoxDecoration(color:const Color(0xFFEAF4ED),borderRadius:BorderRadius.circular(20)),child:Text((e['event_type']??'lecture').toString().toUpperCase(),style:const TextStyle(color:_academicGreen,fontSize:8,fontWeight:FontWeight.w900))),const Spacer(),Text(_date(e['starts_at']),style:const TextStyle(color:_academicMuted,fontSize:9))]),
     const SizedBox(height:8),Text(e['title']??'Academic event',style:const TextStyle(color:Color(0xFF17251F),fontWeight:FontWeight.w900,fontSize:14)),
     if(e['academic_courses'] is Map)Padding(padding:const EdgeInsets.only(top:3),child:Text('${(e['academic_courses'] as Map)['course_code']??''} · ${(e['academic_courses'] as Map)['title']??''}',style:const TextStyle(color:_academicGreen,fontSize:10,fontWeight:FontWeight.w800))),
     const SizedBox(height:6),Text('${_time(e['starts_at'])} – ${_time(e['ends_at'])} · ${[e['venue'],e['room']].where((x)=>x!=null&&x.toString().isNotEmpty).join(' · ')}',style:const TextStyle(color:_academicMuted,fontSize:10)),
     if((e['lecturer_name']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:4),child:Text('Lecturer: ${e['lecturer_name']}',style:const TextStyle(color:_academicMuted,fontSize:10))),
     if((e['description']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:6),child:Text(e['description'],style:const TextStyle(color:Color(0xFF52645A),fontSize:11,height:1.4))),
     if((e['meeting_url']??'').toString().isNotEmpty)Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:()=>_openMeeting(e['meeting_url']?.toString()),icon:const Icon(Icons.video_call_outlined,size:16),label:const Text('Join online session'))),
    ])),
   ]));
  }),
 );
}

class AcademicStudentProfileScreen extends StatefulWidget {
 const AcademicStudentProfileScreen({super.key});
 @override State<AcademicStudentProfileScreen> createState()=>_AcademicStudentProfileScreenState();
}
class _AcademicStudentProfileScreenState extends State<AcademicStudentProfileScreen> {
 final db=_academicDb;
 final matric=TextEditingController(), admission=TextEditingController(), year=TextEditingController(), semester=TextEditingController();
 List<Map<String,dynamic>> institutions=[],faculties=[],departments=[],programmes=[],levels=[],terms=[];
 String? institutionId,facultyId,departmentId,programmeId,levelId,termId,status='prospective',mode='full_time';
 String verificationStatus='pending';
 bool loading=true,saving=false;
 String? error,notice;
 @override void initState(){super.initState();_load();}
 @override void dispose(){matric.dispose();admission.dispose();year.dispose();semester.dispose();super.dispose();}
 Future<List<Map<String,dynamic>>> _rows(String table,{String? field,String? id}) async {
  var q=db.from(table).select('*').eq('published',true);
  if(field!=null&&id!=null) q=q.eq(field,id);
  final r=table=='academic_institutions'?await q.order('name'):table=='academic_terms'?await q.order('academic_year').order('term_index'):await q.order('sort_order');
  return List<Map<String,dynamic>>.from(r);
 }
 Future<void> _load() async {
  try {
   final user=db.auth.currentUser;
   if(user==null) throw StateError('Sign in to create your university academic profile.');
   institutions=await _rows('academic_institutions');
   final p=await db.from('academic_student_profiles').select().eq('user_id',user.id).maybeSingle();
   if(p!=null){
    institutionId=p['institution_id']?.toString();facultyId=p['faculty_id']?.toString();departmentId=p['department_id']?.toString();programmeId=p['programme_id']?.toString();levelId=p['programme_level_id']?.toString();termId=p['academic_term_id']?.toString();verificationStatus=(p['verification_status']??'pending').toString();
    matric.text=p['matric_number']??'';admission.text=p['admission_number']??'';year.text=p['academic_year']??'';semester.text=p['semester']??'';
    status=p['student_status']??'current';mode=p['study_mode']??'full_time';
    if(institutionId!=null){faculties=await _rows('academic_faculties',field:'institution_id',id:institutionId);terms=await _rows('academic_terms',field:'institution_id',id:institutionId);}
    if(facultyId!=null){departments=await _rows('academic_departments',field:'faculty_id',id:facultyId);}
    if(departmentId!=null){programmes=await _rows('academic_programmes',field:'department_id',id:departmentId);}
    if(programmeId!=null){levels=await _rows('academic_programme_levels',field:'programme_id',id:programmeId);}
   }
  } catch(e){error=e.toString();}
  if(mounted)setState(()=>loading=false);
 }
 String _label(Map<String,dynamic> r)=> (r['name']??r['label']??'').toString();
 Widget _select(String label,List<Map<String,dynamic>> rows,String? value,ValueChanged<String?> changed,{bool required=false}) {
  return Padding(padding:const EdgeInsets.only(bottom:13),child:DropdownButtonFormField<String>(
   initialValue:rows.any((r)=>r['id'].toString()==value)?value:null,
   isExpanded:true,decoration:InputDecoration(labelText:label,border:const OutlineInputBorder()),
   items:[for(final r in rows)DropdownMenuItem(value:r['id'].toString(),child:Text(_label(r),overflow:TextOverflow.ellipsis))],
   onChanged:rows.isEmpty?null:changed,
   validator:required?(v)=>v==null?'Choose $label':null:null,
  ));
 }
 Future<void> _chooseInstitution(String? v) async {setState((){institutionId=v;facultyId=null;departmentId=null;programmeId=null;levelId=null;termId=null;faculties=[];departments=[];programmes=[];levels=[];terms=[];year.clear();semester.clear();});if(v!=null){final results=await Future.wait([_rows('academic_faculties',field:'institution_id',id:v),_rows('academic_terms',field:'institution_id',id:v)]);if(mounted)setState((){faculties=results[0];terms=results[1];});}}
 Future<void> _chooseFaculty(String? v) async {setState((){facultyId=v;departmentId=null;programmeId=null;levelId=null;departments=[];programmes=[];levels=[];});if(v!=null){final r=await _rows('academic_departments',field:'faculty_id',id:v);if(mounted)setState(()=>departments=r);}}
 Future<void> _chooseDepartment(String? v) async {setState((){departmentId=v;programmeId=null;levelId=null;programmes=[];levels=[];});if(v!=null){final r=await _rows('academic_programmes',field:'department_id',id:v);if(mounted)setState(()=>programmes=r);}}
 Future<void> _chooseProgramme(String? v) async {setState((){programmeId=v;levelId=null;levels=[];});if(v!=null){final r=await _rows('academic_programme_levels',field:'programme_id',id:v);if(mounted)setState(()=>levels=r);}}
 Future<void> _chooseTerm(String? v) async {setState((){termId=v;final selected=terms.where((t)=>t['id'].toString()==v).toList();if(selected.isNotEmpty){year.text=(selected.first['academic_year']??'').toString();semester.text=(selected.first['name']??'').toString();}else{year.clear();semester.clear();}});}
 Future<void> _save() async {
  final user=db.auth.currentUser;
  if(user==null){setState(()=>error='Sign in to save your academic profile.');return;}
  if(institutionId==null||facultyId==null||departmentId==null||programmeId==null||levelId==null||termId==null){setState(()=>error='Complete your institution, faculty, department, programme, level and academic-term selections before saving.');return;}
  setState((){saving=true;error=null;notice=null;});
  try {
   await db.from('academic_student_profiles').upsert({
    'user_id':user.id,'institution_id':institutionId,'faculty_id':facultyId,'department_id':departmentId,
    'programme_id':programmeId,'programme_level_id':levelId,'academic_term_id':termId,'matric_number':matric.text.trim().isEmpty?null:matric.text.trim(),
    'admission_number':admission.text.trim().isEmpty?null:admission.text.trim(),
    'academic_year':year.text.trim().isEmpty?null:year.text.trim(),'semester':semester.text.trim().isEmpty?null:semester.text.trim(),
    'student_status':status,'study_mode':mode,
    'profile_completed':institutionId!=null&&facultyId!=null&&departmentId!=null&&programmeId!=null&&levelId!=null&&termId!=null
   },onConflict:'user_id');
   final refreshed=await db.from('academic_student_profiles').select('verification_status').eq('user_id',user.id).single();verificationStatus=(refreshed['verification_status']??'pending').toString();
   notice='Your academic profile has been saved. Your details are now awaiting administrator verification.';
  }catch(e){error='Could not save profile: $e';}
  if(mounted)setState(()=>saving=false);
 }
 @override Widget build(BuildContext context){
  if(loading)return Scaffold(appBar:AppBar(title:const Text('University academic profile')),body:const Center(child:CircularProgressIndicator(color:_academicGreen)));
  Map<String,dynamic>? selectedInstitution; for(final item in institutions){if(item['id'].toString()==institutionId){selectedInstitution=item;break;}}
  return Scaffold(appBar:AppBar(title:const Text('University academic profile')),body:ListView(padding:const EdgeInsets.all(18),children:[
   const Text('Set up your academic identity',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900)),
   const SizedBox(height:6),const Text('Choose the verified institution and academic structure that match your enrolment. Your profile stays private; an administrator verifies it before official course registration and timetable access.',style:TextStyle(color:_academicMuted,height:1.5)),
   const SizedBox(height:18),
   if(error!=null)Container(padding:const EdgeInsets.all(12),margin:const EdgeInsets.only(bottom:12),decoration:BoxDecoration(color:Colors.red.withValues(alpha:.12),borderRadius:BorderRadius.circular(10)),child:Text(error!,style:const TextStyle(color:Colors.redAccent))),
   if(notice!=null)Container(padding:const EdgeInsets.all(12),margin:const EdgeInsets.only(bottom:12),decoration:BoxDecoration(color:_academicGreen.withValues(alpha:.12),borderRadius:BorderRadius.circular(10)),child:Text(notice!,style:const TextStyle(color:_academicGreen))),
   Container(padding:const EdgeInsets.all(12),margin:const EdgeInsets.only(bottom:12),decoration:BoxDecoration(color:verificationStatus=='verified'?const Color(0xFFEAF4ED):const Color(0xFFFFF4D2),borderRadius:BorderRadius.circular(10)),child:Text(verificationStatus=='verified'?'VERIFIED · Your university course registration and timetable are unlocked.':verificationStatus=='rejected'?'REVIEW REQUIRED · Check the administrator notes and update your academic details.':'PENDING VERIFICATION · You can prepare your profile, but official course registration and timetable access unlock after an administrator verifies your details.',style:TextStyle(color:verificationStatus=='verified'?_academicGreen:const Color(0xFF765A14),fontSize:11,fontWeight:FontWeight.w800))),
   if(institutions.isEmpty)const _AcademicEmpty(title:'No verified institutions available',detail:'The directory needs published institution records before a profile can be completed.'),
   if(selectedInstitution!=null)Padding(padding:const EdgeInsets.only(bottom:14),child:Row(children:[if((selectedInstitution['logo_url']??'').toString().isNotEmpty)ClipRRect(borderRadius:BorderRadius.circular(10),child:SizedBox(width:54,height:54,child:Image.network(selectedInstitution['logo_url'],fit:BoxFit.contain,errorBuilder:(_,__,___)=>const Icon(Icons.account_balance,color:_academicGreen,size:34))))else const CircleAvatar(backgroundColor:Color(0x2220B889),child:Icon(Icons.account_balance,color:_academicGreen)),const SizedBox(width:12),Expanded(child:Text(selectedInstitution['name']??'Selected institution',style:const TextStyle(fontWeight:FontWeight.w800)))])),
   _select('University / Institution',institutions,institutionId,_chooseInstitution,required:true),
   _select('Faculty / School',faculties,facultyId,_chooseFaculty),
   _select('Department',departments,departmentId,_chooseDepartment),
   _select('Programme / Course of study',programmes,programmeId,_chooseProgramme),
   _select('Level / Stage',levels,levelId,(v)=>setState(()=>levelId=v)),
   _select('Academic term / semester',terms,termId,_chooseTerm,required:true),
   if(institutionId!=null&&terms.isEmpty)const Padding(padding:EdgeInsets.only(bottom:12),child:Text('No academic terms have been published for this institution yet. Please contact your academic administrator.',style:TextStyle(color:Color(0xFF9A6B12),fontSize:11))),
   TextField(controller:matric,decoration:const InputDecoration(labelText:'Matriculation number (if assigned)',border:OutlineInputBorder())),
   const SizedBox(height:13),
   TextField(controller:admission,decoration:const InputDecoration(labelText:'Admission number / application ID',border:OutlineInputBorder())),
   const SizedBox(height:13),
   TextField(controller:year,readOnly:true,decoration:const InputDecoration(labelText:'Academic session',border:OutlineInputBorder())),
   const SizedBox(height:13),
   TextField(controller:semester,readOnly:true,decoration:const InputDecoration(labelText:'Current semester',border:OutlineInputBorder())),
   const SizedBox(height:13),
   DropdownButtonFormField<String>(initialValue:status,decoration:const InputDecoration(labelText:'Student status',border:OutlineInputBorder()),items:const [DropdownMenuItem(value:'prospective',child:Text('Prospective student')),DropdownMenuItem(value:'current',child:Text('Currently enrolled')),DropdownMenuItem(value:'deferred',child:Text('Deferred')),DropdownMenuItem(value:'graduated',child:Text('Graduated'))],onChanged:(v)=>setState(()=>status=v)),
   const SizedBox(height:13),
   DropdownButtonFormField<String>(initialValue:mode,decoration:const InputDecoration(labelText:'Study mode',border:OutlineInputBorder()),items:const [DropdownMenuItem(value:'full_time',child:Text('Full-time')),DropdownMenuItem(value:'part_time',child:Text('Part-time')),DropdownMenuItem(value:'distance',child:Text('Distance learning')),DropdownMenuItem(value:'online',child:Text('Online'))],onChanged:(v)=>setState(()=>mode=v)),
   const SizedBox(height:20),
   FilledButton.icon(onPressed:saving||institutions.isEmpty?null:_save,icon:saving?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.save_outlined),label:Text(saving?'Saving…':'Save academic profile'),style:FilledButton.styleFrom(backgroundColor:_academicGreen,foregroundColor:Colors.white,padding:const EdgeInsets.symmetric(vertical:15))),
  ]));
 }
}

class TertiaryInstitutionHubScreen extends StatefulWidget {
 const TertiaryInstitutionHubScreen({super.key});
 @override State<TertiaryInstitutionHubScreen> createState()=>_TertiaryInstitutionHubScreenState();
}
class _TertiaryInstitutionHubScreenState extends State<TertiaryInstitutionHubScreen>{
 final search=TextEditingController();
 void _setType(String value)=>setState((){filter=value;ownership='all';});
 String filter='all',ownership='all',stateFilter='all';
 late Future<List<Map<String,dynamic>>> institutions;
 @override void initState(){super.initState();institutions=_load();}
 Future<List<Map<String,dynamic>>> _load() async {
  final r=await _academicDb.from('academic_institutions')
   .select('id,name,institution_type,ownership_type,year_established,city,state_region,logo_url,official_website,official_admissions_url')
   .eq('published',true).eq('verification_status','verified').order('name').limit(500);
  return List<Map<String,dynamic>>.from(r);
 }
 @override void dispose(){search.dispose();super.dispose();}
 String _ownershipLabel(String value)=>({'federal':'Federal','state':'State','private':'Private','other':'Other'}[value]??'Ownership pending');
 String _typeLabel(String value)=>({'university':'University','polytechnic':'Polytechnic','college':'College','other':'Institution'}[value]??'Institution');
 Future<void> _openOfficial(String? value) async {
  if(value==null||value.isEmpty)return;
  final uri=Uri.tryParse(value);
  if(uri==null||(uri.scheme!='https'&&uri.scheme!='http'))return;
  await launchUrl(uri,mode:LaunchMode.externalApplication);
 }
 @override Widget build(BuildContext context)=>Scaffold(
  backgroundColor:const Color(0xFFF5F8F6),
  appBar:AppBar(title:const Text('University directory')),
  body:FutureBuilder<List<Map<String,dynamic>>>(future:institutions,builder:(context,s){
   if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
   if(s.hasError)return const _AcademicEmpty(title:'Directory unavailable',detail:'Please check your connection and try again.');
   final all=s.data??[];
   final states=all.map((r)=>(r['state_region']??'').toString()).where((x)=>x.isNotEmpty).toSet().toList()..sort();
   final term=search.text.trim().toLowerCase();
   final rows=all.where((r){
    final type=(r['institution_type']??'other').toString();
    final own=(r['ownership_type']??'other').toString();
    final state=(r['state_region']??'').toString();
    final text=['name','city','state_region'].map((k)=>(r[k]??'').toString().toLowerCase()).join(' ');
    return (filter=='all'||type==filter)
     &&(filter!='university'||ownership=='all'||own==ownership)
     &&(stateFilter=='all'||state==stateFilter)
     &&(term.isEmpty||text.contains(term));
   }).toList();
   Widget chip(String value,String label,String selected,ValueChanged<String> change)=>Padding(
    padding:const EdgeInsets.only(right:7),
    child:ChoiceChip(label:Text(label),selected:selected==value,selectedColor:const Color(0xFFFFE9A5),backgroundColor:Colors.white,labelStyle:TextStyle(color:selected==value?const Color(0xFF16452D):const Color(0xFF5C6B62),fontSize:10,fontWeight:FontWeight.w800),side:const BorderSide(color:Color(0xFFE1EAE4)),onSelected:(_)=>change(value)),
   );
   return Column(children:[
    Padding(padding:const EdgeInsets.fromLTRB(16,14,16,10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Container(width:double.infinity,padding:const EdgeInsets.all(17),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),gradient:const LinearGradient(colors:[Color(0xFF046A38),Color(0xFF0B8750)])),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('NIGERIAN INSTITUTION DIRECTORY',style:TextStyle(color:Color(0xFFFFD95A),fontSize:9,fontWeight:FontWeight.w900,letterSpacing:1)),
      SizedBox(height:7),Text('Find the right institution.',style:TextStyle(color:Colors.white,fontSize:21,fontWeight:FontWeight.w900)),
      SizedBox(height:5),Text('Explore verified universities, polytechnics and colleges by ownership and state.',style:TextStyle(color:Color(0xFFE5F2E9),fontSize:11,height:1.45)),
     ])),
     const SizedBox(height:12),
     TextField(controller:search,onChanged:(_)=>setState((){}),decoration:InputDecoration(prefixIcon:const Icon(Icons.search,color:_academicGreen),hintText:'Search institution, city or state',filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(13),borderSide:const BorderSide(color:Color(0xFFE1EAE4))))),
     const SizedBox(height:10),
     SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
      chip('all','All institutions',filter,_setType),
      chip('university','Universities',filter,_setType),
      chip('polytechnic','Polytechnics',filter,_setType),
      chip('college','Colleges',filter,_setType),
     ])),
     if(filter=='university')Padding(padding:const EdgeInsets.only(top:6),child:SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
      chip('all','All ownership',ownership,(v)=>setState(()=>ownership=v)),
      chip('federal','Federal',ownership,(v)=>setState(()=>ownership=v)),
      chip('state','State',ownership,(v)=>setState(()=>ownership=v)),
      chip('private','Private',ownership,(v)=>setState(()=>ownership=v)),
     ]))),
     const SizedBox(height:8),
     DropdownButtonFormField<String>(initialValue:stateFilter,decoration:const InputDecoration(labelText:'Filter by state',border:OutlineInputBorder(),isDense:true),items:[const DropdownMenuItem(value:'all',child:Text('All states')),for(final state in states)DropdownMenuItem(value:state,child:Text(state))],onChanged:(v)=>setState(()=>stateFilter=v??'all')),
     const SizedBox(height:8),
     Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
      Text('${rows.length} verified institutions',style:const TextStyle(color:_academicGreen,fontWeight:FontWeight.w900,fontSize:11)),
      Text('Nigeria',style:const TextStyle(color:_academicMuted,fontSize:10)),
     ]),
    ])),
    Expanded(child:rows.isEmpty
     ?const _AcademicEmpty(title:'No verified institutions match',detail:'Try a different institution type, ownership, state or search term.')
     :ListView.separated(padding:const EdgeInsets.fromLTRB(16,2,16,22),itemCount:rows.length,separatorBuilder:(_,__)=>const SizedBox(height:8),itemBuilder:(context,i){
      final r=rows[i];final website=(r['official_website']??'').toString(),admissions=(r['official_admissions_url']??'').toString();
      return Container(decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(15),border:Border.all(color:const Color(0xFFE1EAE4))),child:InkWell(borderRadius:BorderRadius.circular(15),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>_AcademicHierarchyScreen(institutionId:r['id'].toString(),parentId:r['id'].toString(),level:0,title:r['name'].toString()))),child:Padding(padding:const EdgeInsets.all(13),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Container(width:46,height:46,decoration:BoxDecoration(color:const Color(0xFFEAF4ED),borderRadius:BorderRadius.circular(12)),child:(r['logo_url']??'').toString().isNotEmpty?Image.network(r['logo_url'],fit:BoxFit.contain,errorBuilder:(_,__,___)=>const Icon(Icons.account_balance,color:_academicGreen)):const Icon(Icons.account_balance,color:_academicGreen)),
       const SizedBox(width:11),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(r['name']??'Institution',style:const TextStyle(fontWeight:FontWeight.w900,fontSize:13,color:Color(0xFF17251F))),
        const SizedBox(height:4),Text('${_typeLabel((r['institution_type']??'other').toString())} · ${_ownershipLabel((r['ownership_type']??'other').toString())}',style:const TextStyle(color:_academicGreen,fontSize:10,fontWeight:FontWeight.w800)),
        const SizedBox(height:3),Text([r['city'],r['state_region'],r['year_established']!=null?'Est. ${r['year_established']}':null].where((x)=>x!=null&&x.toString().isNotEmpty).join(' · '),style:const TextStyle(color:_academicMuted,fontSize:10)),
        if(website.isNotEmpty||admissions.isNotEmpty)Wrap(spacing:4,children:[
         if(website.isNotEmpty)TextButton(onPressed:()=>_openOfficial(website),child:const Text('Official website',style:TextStyle(fontSize:10))),
         if(admissions.isNotEmpty)TextButton(onPressed:()=>_openOfficial(admissions),child:const Text('Admissions',style:TextStyle(fontSize:10))),
        ]),
       ])),
       const Icon(Icons.chevron_right,color:_academicGreen),
      ]))));
     }),
    ),
   ]);
  }),
 );
}
class _AcademicHierarchyScreen extends StatelessWidget {
 final String institutionId,parentId,title;final int level;
 const _AcademicHierarchyScreen({required this.institutionId,required this.parentId,required this.level,required this.title});
 static const tables=['academic_faculties','academic_departments','academic_programmes','academic_programme_levels'];
 static const fields=['institution_id','faculty_id','department_id','programme_id'];
 static const names=['Faculties / Schools','Departments','Programmes','Levels / Stages'];
 Future<List<Map<String,dynamic>>> _load() async {
  final rows=await _academicDb.from(tables[level]).select('*').eq(fields[level],parentId).eq('published',true).order('sort_order');
  return List<Map<String,dynamic>>.from(rows);
 }
 String _title(Map<String,dynamic> r)=>(r['name']??r['label']??r['title']??'Academic item').toString();
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(title,maxLines:1,overflow:TextOverflow.ellipsis)),body:FutureBuilder<List<Map<String,dynamic>>>(future:_load(),builder:(context,s){
  if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
  if(s.hasError)return const _AcademicEmpty(title:'Academic structure unavailable',detail:'Please refresh and try again.');
  final rows=s.data??[];
  if(rows.isEmpty)return _AcademicEmpty(title:'${names[level]} not published',detail:'No verified ${names[level].toLowerCase()} are available under $title yet.');
  return ListView(padding:const EdgeInsets.all(18),children:[Text(names[level],style:const TextStyle(fontSize:22,fontWeight:FontWeight.w900)),const SizedBox(height:12),for(final r in rows)Card(color:_academicPanel,child:ListTile(
   leading:Icon(level==3?Icons.stairs_outlined:Icons.account_tree_outlined,color:_academicGreen),
   title:Text(_title(r),style:const TextStyle(fontWeight:FontWeight.w800)),
   subtitle:Text((r['description']??r['qualification']??r['programme_code']??r['level_code']??'').toString(),style:const TextStyle(color:_academicMuted)),
   trailing:const Icon(Icons.chevron_right),
   onTap:()=>level<3?Navigator.push(context,MaterialPageRoute(builder:(_)=>_AcademicHierarchyScreen(institutionId:institutionId,parentId:r['id'],level:level+1,title:_title(r)))):Navigator.push(context,MaterialPageRoute(builder:(_)=>_AcademicTermScreen(institutionId:institutionId,programmeLevelId:r['id'],title:_title(r))))
  ))]);
 }));
}
class _AcademicTermScreen extends StatelessWidget {
 final String institutionId,programmeLevelId,title;
 const _AcademicTermScreen({required this.institutionId,required this.programmeLevelId,required this.title});
 Future<List<Map<String,dynamic>>> _load() async {
  final rows=await _academicDb.from('academic_terms').select('id,name,academic_year,term_index,starts_on,ends_on').eq('institution_id',institutionId).eq('published',true).order('academic_year',ascending:false).order('term_index');
  return List<Map<String,dynamic>>.from(rows);
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(title)),body:FutureBuilder<List<Map<String,dynamic>>>(future:_load(),builder:(context,s){
  if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
  if(s.hasError)return const _AcademicEmpty(title:'Semester catalogue unavailable',detail:'Please refresh and try again.');
  final rows=s.data??[];
  if(rows.isEmpty)return const _AcademicEmpty(title:'Semesters not published yet',detail:'Your institution’s academic team must publish the academic session and semester structure first.');
  return ListView(padding:const EdgeInsets.all(18),children:[const Text('Choose academic session / semester',style:TextStyle(fontSize:21,fontWeight:FontWeight.w900)),const SizedBox(height:8),for(final r in rows)Card(color:_academicPanel,child:ListTile(
   leading:const Icon(Icons.calendar_month_outlined,color:_academicGreen),
   title:Text(r['name']??'Academic term',style:const TextStyle(fontWeight:FontWeight.w800)),
   subtitle:Text('${r['academic_year']} · Term ${r['term_index']}',style:const TextStyle(color:_academicMuted)),
   trailing:const Icon(Icons.chevron_right),
   onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>_AcademicCourseListScreen(programmeLevelId:programmeLevelId,termId:r['id'],title:'${r['name']} · $title')))
  ))]);
 }));
}
class _AcademicCourseListScreen extends StatelessWidget {
 final String programmeLevelId,termId,title;
 const _AcademicCourseListScreen({required this.programmeLevelId,required this.termId,required this.title});
 Future<List<Map<String,dynamic>>> _load() async {
  final rows=await _academicDb.from('academic_courses').select('id,course_code,title,description,credit_units').eq('programme_level_id',programmeLevelId).eq('term_id',termId).eq('published',true).eq('status','published').order('course_code');
  return List<Map<String,dynamic>>.from(rows);
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(title,maxLines:1,overflow:TextOverflow.ellipsis)),body:FutureBuilder<List<Map<String,dynamic>>>(future:_load(),builder:(context,s){
  if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
  if(s.hasError)return const _AcademicEmpty(title:'Course catalogue unavailable',detail:'Please refresh and try again.');
  final rows=s.data??[];
  if(rows.isEmpty)return const _AcademicEmpty(title:'No courses published for this semester',detail:'Courses appear here after the academic administrator publishes the official course list.');
  return ListView(padding:const EdgeInsets.all(18),children:[Text('${rows.length} published courses',style:const TextStyle(color:_academicMuted)),const SizedBox(height:10),for(final r in rows)Card(color:_academicPanel,child:ListTile(
   leading:const CircleAvatar(backgroundColor:Color(0x2220B889),child:Icon(Icons.menu_book_outlined,color:_academicGreen)),
   title:Text('${r['course_code']} · ${r['title']}',style:const TextStyle(fontWeight:FontWeight.w800)),
   subtitle:Text('${r['credit_units']??'—'} credit units',style:const TextStyle(color:_academicMuted)),
   trailing:const Icon(Icons.chevron_right),
   onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>_AcademicCourseResourcesScreen(courseId:r['id'],title:'${r['course_code']}')))
  ))]);
 }));
}
class _AcademicCourseResourcesScreen extends StatefulWidget {
 final String courseId,title;
 const _AcademicCourseResourcesScreen({required this.courseId,required this.title});
 @override State<_AcademicCourseResourcesScreen> createState()=>_AcademicCourseResourcesScreenState();
}
class _AcademicCourseResourcesScreenState extends State<_AcademicCourseResourcesScreen> {
 late Future<List<Map<String,dynamic>>> resources;
 Map<String,Map<String,dynamic>> progress={};
 bool loadingProgress=true;
 @override void initState(){super.initState();resources=_load();}
 Future<List<Map<String,dynamic>>> _load() async {
  final raw=await _academicDb.from('academic_course_resources').select('id,title,description,resource_type,external_url,storage_path,file_name').eq('course_id',widget.courseId).eq('published',true).order('sort_order');
  final rows=List<Map<String,dynamic>>.from(raw);
  final user=_academicDb.auth.currentUser;
  if(user!=null&&rows.isNotEmpty){
   final ids=rows.map((x)=>x['id'].toString()).toList();
   final p=await _academicDb.from('academic_learning_progress').select('resource_id,completed_at,last_opened_at').eq('user_id',user.id).inFilter('resource_id',ids);
   progress={for(final x in p) x['resource_id'].toString():Map<String,dynamic>.from(x)};
  }
  if(mounted)setState(()=>loadingProgress=false);
  return rows;
 }
 Future<void> _setProgress(Map<String,dynamic> resource,bool completed) async {
  final user=_academicDb.auth.currentUser;
  if(user==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in to save your learning progress across devices.')));return;}
  final id=resource['id'].toString(),now=DateTime.now().toUtc().toIso8601String();
  try{
   final existing=progress[id];
   final payload={'user_id':user.id,'resource_id':id,'completed_at':completed?now:null,'last_opened_at':now};
   if(existing==null){await _academicDb.from('academic_learning_progress').insert(payload);}
   else{await _academicDb.from('academic_learning_progress').update(payload).eq('user_id',user.id).eq('resource_id',id);}
   setState(()=>progress[id]=payload);
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not save progress: $e')));}
 }
 Future<void> _touchProgress(Map<String,dynamic> resource) async {
  final user=_academicDb.auth.currentUser;if(user==null)return;
  final id=resource['id'].toString(),now=DateTime.now().toUtc().toIso8601String();
  try{
   if(progress[id]==null){await _academicDb.from('academic_learning_progress').insert({'user_id':user.id,'resource_id':id,'last_opened_at':now});progress[id]={'resource_id':id,'completed_at':null,'last_opened_at':now};}
   else{await _academicDb.from('academic_learning_progress').update({'last_opened_at':now}).eq('user_id',user.id).eq('resource_id',id);progress[id]!['last_opened_at']=now;}
   if(mounted)setState((){});
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not sync resource activity: $e')));}
 }
 Future<void> _open(Map<String,dynamic> row) async {
  try{
   var url=row['external_url']?.toString();final path=row['storage_path']?.toString();
   if((url==null||url.isEmpty)&&path!=null&&path.isNotEmpty){final signed=await _academicDb.storage.from('academic-resources').createSignedUrl(path,3600);url=signed;}
   if(url==null||url.isEmpty)throw Exception('This resource is not currently available.');
   if(row['resource_type']=='video'&&_isDirectVideoUrl(url)){
    if(!mounted)return;
    await Navigator.push(context,MaterialPageRoute(builder:(_)=>AcademicVideoPlayerScreen(url:url!,title:row['title']??'Video lesson',onStarted:()=>_touchProgress(row),onCompleted:()=>_setProgress(row,true))));return;
   }
   final uri=Uri.tryParse(url);if(uri==null||!await launchUrl(uri,mode:LaunchMode.externalApplication))throw Exception('Could not open this resource.');
   await _touchProgress(row);
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not open resource: $e')));}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.title)),body:FutureBuilder<List<Map<String,dynamic>>>(future:resources,builder:(context,s){
  if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
  if(s.hasError)return const _AcademicEmpty(title:'Learning resources unavailable',detail:'Please refresh and try again.');
  final rows=s.data??[];final done=progress.values.where((x)=>x['completed_at']!=null).length;
  if(rows.isEmpty)return const _AcademicEmpty(title:'Course materials coming soon',detail:'The course is published, but lecture notes and learning resources have not been added yet.');
  return ListView(padding:const EdgeInsets.all(18),children:[
   Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:_academicPanel,borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('YOUR COURSE PROGRESS',style:TextStyle(color:_academicGold,fontSize:10,fontWeight:FontWeight.w800,letterSpacing:1)),
    const SizedBox(height:8),Text('$done of ${rows.length} resources completed',style:const TextStyle(fontWeight:FontWeight.w800)),
    const SizedBox(height:8),LinearProgressIndicator(value:rows.isEmpty?0:done/rows.length,color:_academicGreen,backgroundColor:Colors.white12)
   ])),
   const SizedBox(height:12),
   for(final r in rows)Card(color:_academicPanel,child:Padding(padding:const EdgeInsets.symmetric(vertical:6),child:Column(children:[
    ListTile(leading:Icon(r['resource_type']=='video'?Icons.play_circle_outline:Icons.menu_book_outlined,color:_academicGreen),title:Text(r['title']??'Learning resource',style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text(r['description']??r['resource_type']??'',style:const TextStyle(color:_academicMuted)),trailing:IconButton(onPressed:()=>_open(r),icon:const Icon(Icons.open_in_new))),
    CheckboxListTile(dense:true,controlAffinity:ListTileControlAffinity.leading,value:progress[r['id']]?['completed_at']!=null,onChanged:(v)=>_setProgress(r,v??false),title:const Text('Mark as completed'),subtitle:const Text('Progress syncs to your CreatorVerse account'))
   ])))
  ]);
 }));
}
class _GpaCourseEntry {
 final code=TextEditingController(); final units=TextEditingController(text:'3'); String grade='A';
 void dispose(){code.dispose();units.dispose();}
}
class GpaCalculatorScreen extends StatefulWidget {
 const GpaCalculatorScreen({super.key});
 @override State<GpaCalculatorScreen> createState()=>_GpaCalculatorScreenState();
}
class _GpaCalculatorScreenState extends State<GpaCalculatorScreen>{
 int scale=5;final rows=<_GpaCourseEntry>[];double? result;double totalUnits=0;
 List<String> get grades=>scale==5?['A','B','C','D','F']:['A','B','C','D','F'];
 int points(String grade){final values=scale==5?{'A':5,'B':4,'C':3,'D':2,'F':0}:{'A':4,'B':3,'C':2,'D':1,'F':0};return values[grade]??0;}
 @override void initState(){super.initState();rows.add(_GpaCourseEntry());rows.add(_GpaCourseEntry());}
 @override void dispose(){for(final r in rows){r.dispose();}super.dispose();}
 void add(){setState(()=>rows.add(_GpaCourseEntry()));}
 void remove(_GpaCourseEntry row){setState((){rows.remove(row);row.dispose();});}
 void calculate(){double units=0,weighted=0;for(final r in rows){final u=double.tryParse(r.units.text.trim());if(u==null||u<=0)continue;units+=u;weighted+=u*points(r.grade);}setState((){totalUnits=units;result=units>0?weighted/units:null;});}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('GPA Calculator')),body:ListView(padding:const EdgeInsets.all(18),children:[
  const Text('Calculate your semester GPA',style:TextStyle(fontSize:23,fontWeight:FontWeight.w900)),
  const SizedBox(height:7),const Text('Enter each course credit unit and grade. Your calculation stays on this device.',style:TextStyle(color:_academicMuted,height:1.5)),
  const SizedBox(height:16),DropdownButtonFormField<int>(initialValue:scale,decoration:const InputDecoration(labelText:'Grading scale'),items:const [DropdownMenuItem(value:5,child:Text('5-point scale')),DropdownMenuItem(value:4,child:Text('4-point scale'))],onChanged:(v){if(v==null)return;setState((){scale=v;for(final r in rows){if(!grades.contains(r.grade))r.grade='A';}result=null;});}),
  const SizedBox(height:14),for(final row in rows)Card(color:_academicPanel,child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[
   TextField(controller:row.code,decoration:const InputDecoration(labelText:'Course code (optional)',hintText:'e.g. MTS 201')),
   const SizedBox(height:8),Row(children:[
    Expanded(child:TextField(controller:row.units,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Credit units'))),
    const SizedBox(width:10),Expanded(child:DropdownButtonFormField<String>(initialValue:grades.contains(row.grade)?row.grade:'A',decoration:const InputDecoration(labelText:'Grade'),items:[for(final g in grades)DropdownMenuItem(value:g,child:Text(g))],onChanged:(v){if(v!=null)setState(()=>row.grade=v);})),
    IconButton(onPressed:rows.length>1?()=>remove(row):null,icon:const Icon(Icons.delete_outline,color:Colors.redAccent))
   ])
  ]))),
  const SizedBox(height:10),OutlinedButton.icon(onPressed:add,icon:const Icon(Icons.add),label:const Text('Add course')),
  const SizedBox(height:10),FilledButton.icon(onPressed:calculate,icon:const Icon(Icons.calculate_outlined),label:const Text('Calculate GPA'),style:FilledButton.styleFrom(backgroundColor:_academicGreen)),
  const SizedBox(height:18),Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:const Color(0xFF103128),border:Border.all(color:_academicGreen.withValues(alpha:.5)),borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   const Text('SEMESTER GPA',style:TextStyle(color:_academicMuted,fontSize:10,letterSpacing:1.1,fontWeight:FontWeight.w800)),
   const SizedBox(height:6),Text(result==null?'—':result!.toStringAsFixed(2),style:const TextStyle(color:Color(0xFFA5F0D6),fontSize:38,fontWeight:FontWeight.w900)),
   if(result!=null)Text('Across ${totalUnits.toStringAsFixed(totalUnits.truncateToDouble()==totalUnits?0:1)} credit units · $scale-point scale',style:const TextStyle(color:Colors.white70,fontSize:12))
  ])),
  const SizedBox(height:12),const Text('This is an estimate, not an official result. Confirm your institution’s grade-point mapping and rounding rules before relying on it.',style:TextStyle(color:_academicMuted,fontSize:11,height:1.6))
 ]));
}

class StudyPlannerScreen extends StatefulWidget {const StudyPlannerScreen({super.key});@override State<StudyPlannerScreen> createState()=>_StudyPlannerScreenState();}
class _StudyPlannerScreenState extends State<StudyPlannerScreen>{
 late Future<List<Map<String,dynamic>>> tasks;
 @override void initState(){super.initState();tasks=_load();}
 Future<List<Map<String,dynamic>>> _load() async {final rows=await _academicDb.from('academic_study_tasks').select('id,title,description,due_at,priority,completed_at,course_id,academic_courses(course_code,title)').order('completed_at',ascending:true).order('due_at',ascending:true);return List<Map<String,dynamic>>.from(rows);}
 Future<void> _refresh(){setState(()=>tasks=_load());return tasks.then((_){});}
 Future<void> _add() async {if(_academicDb.auth.currentUser==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in to save private study tasks.')));return;}final title=TextEditingController(),description=TextEditingController();List<Map<String,dynamic>> availableCourses=[];try{final raw=await _academicDb.from('academic_courses').select('id,course_code,title').eq('published',true).eq('status','published').order('course_code');availableCourses=List<Map<String,dynamic>>.from(raw);}catch(_){}if(!mounted)return;String? courseId;String priority='normal';final result=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Add study task'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:title,autofocus:true,decoration:const InputDecoration(labelText:'Task title')),TextField(controller:description,decoration:const InputDecoration(labelText:'Description (optional)')),const SizedBox(height:10),DropdownButtonFormField<String?>(initialValue:courseId,decoration:const InputDecoration(labelText:'Course (optional)'),items:[const DropdownMenuItem<String?>(value:null,child:Text('General study task')),...availableCourses.map((c)=>DropdownMenuItem<String?>(value:c['id'].toString(),child:Text("${c['course_code']} · ${c['title']}",overflow:TextOverflow.ellipsis)))],onChanged:(v){courseId=v;}),const SizedBox(height:10),DropdownButtonFormField<String>(initialValue:priority,decoration:const InputDecoration(labelText:'Priority'),items:const [DropdownMenuItem(value:'low',child:Text('Low')),DropdownMenuItem(value:'normal',child:Text('Normal')),DropdownMenuItem(value:'high',child:Text('High'))],onChanged:(v){if(v!=null)priority=v;})])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save task'))]));if(result==true&&title.text.trim().isNotEmpty){try{await _academicDb.from('academic_study_tasks').insert({'user_id':_academicDb.auth.currentUser!.id,'title':title.text.trim(),'description':description.text.trim().isEmpty?null:description.text.trim(),'priority':priority,'course_id':courseId});await _refresh();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not save task: $e')));}}title.dispose();description.dispose();}
 Future<void> _toggle(Map<String,dynamic> row,bool done) async {try{await _academicDb.from('academic_study_tasks').update({'completed_at':done?DateTime.now().toUtc().toIso8601String():null,'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',row['id']);await _refresh();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not update task: $e')));}}
 Future<void> _delete(Map<String,dynamic> row) async {try{await _academicDb.from('academic_study_tasks').delete().eq('id',row['id']);await _refresh();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not delete task: $e')));}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Study Planner'),actions:[IconButton(onPressed:_add,icon:const Icon(Icons.add))]),body:FutureBuilder<List<Map<String,dynamic>>>(future:tasks,builder:(context,s){if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));if(s.hasError)return const _AcademicEmpty(title:'Planner unavailable',detail:'Sign in and try again.');final rows=s.data??[];if(rows.isEmpty)return Center(child:Padding(padding:const EdgeInsets.all(26),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.event_note_outlined,color:_academicGreen,size:48),const SizedBox(height:12),const Text('Your study plan starts here',style:TextStyle(fontSize:19,fontWeight:FontWeight.w900)),const SizedBox(height:8),const Text('Add revision tasks and deadlines. They stay private to your account and sync across CreatorVerse.',textAlign:TextAlign.center,style:TextStyle(color:_academicMuted,height:1.5)),const SizedBox(height:14),FilledButton.icon(onPressed:_add,icon:const Icon(Icons.add),label:const Text('Add first task'))])));return RefreshIndicator(onRefresh:_refresh,child:ListView(padding:const EdgeInsets.all(14),children:[for(final r in rows)Card(color:_academicPanel,child:CheckboxListTile(value:r['completed_at']!=null,onChanged:(v)=>_toggle(r,v??false),title:Text(r['title']??'Study task',style:TextStyle(fontWeight:FontWeight.w800,decoration:r['completed_at']!=null?TextDecoration.lineThrough:null)),subtitle:Text([if(r['academic_courses'] is Map) "${(r['academic_courses'] as Map)['course_code']} · ${(r['academic_courses'] as Map)['title']}",if((r['description']??'').toString().isNotEmpty)r['description'], 'Priority: ${r['priority']??'normal'}',if(r['due_at']!=null)DateTime.parse(r['due_at']).toLocal().toString()].join(' · '),style:const TextStyle(color:_academicMuted,fontSize:11)),secondary:IconButton(onPressed:()=>_delete(r),icon:const Icon(Icons.delete_outline,color:Colors.redAccent))))])) ;}));
}

class AcademicAssessmentsScreen extends StatefulWidget {const AcademicAssessmentsScreen({super.key});@override State<AcademicAssessmentsScreen> createState()=>_AcademicAssessmentsScreenState();}
class _AcademicAssessmentsScreenState extends State<AcademicAssessmentsScreen>{
 late Future<List<Map<String,dynamic>>> assessments,attempts;bool canAccessUniversity=false;
 @override void initState(){super.initState();assessments=_load();attempts=_history();}
 Future<List<Map<String,dynamic>>> _load() async {
  final user=_academicDb.auth.currentUser;
  if(user!=null){final p=await _academicDb.from('academic_student_profiles').select('verification_status,profile_completed,student_status').eq('user_id',user.id).maybeSingle();canAccessUniversity=p!=null&&p['verification_status']=='verified'&&p['profile_completed']==true&&p['student_status']=='current';}
  final rows=await _academicDb.from('academic_assessments').select('id,title,description,assessment_type,duration_minutes,attempts_allowed,audience,proctoring_mode,require_camera,require_fullscreen').eq('published',true).order('created_at',ascending:false);
  return List<Map<String,dynamic>>.from(rows);
 }
 Future<List<Map<String,dynamic>>> _history() async {if(_academicDb.auth.currentUser==null)return [];final rows=await _academicDb.rpc('get_my_academic_assessment_history');return List<Map<String,dynamic>>.from(rows as List);}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Practice & CBT')),body:FutureBuilder<List<Map<String,dynamic>>>(future:assessments,builder:(context,s){
  if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_academicGreen));
  if(s.hasError)return const _AcademicEmpty(title:'Assessment centre unavailable',detail:'Please sign in and try again.');
  final rows=s.data??[];
  if(rows.isEmpty)return const _AcademicEmpty(title:'No assessments published yet',detail:'Practice sets and mock examinations will appear here after the academic team has prepared and reviewed the questions.');
  return ListView(padding:const EdgeInsets.all(16),children:[
   if(!canAccessUniversity)Container(margin:const EdgeInsets.only(bottom:14),padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:const Color(0xFFFFF4D2),borderRadius:BorderRadius.circular(12)),child:const Text('University examinations are locked until your university profile is complete and verified by an administrator. Pre-varsity practice remains available.',style:TextStyle(color:Color(0xFF765A14),fontSize:11,height:1.45))),
   const Text('Available assessments',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900)),const SizedBox(height:8),
   for(final r in rows)Card(color:_academicPanel,child:ListTile(
    leading:CircleAvatar(backgroundColor:(r['audience']=='university'&&!canAccessUniversity)?const Color(0xFFFFF4D2):const Color(0x2220B889),child:Icon((r['audience']=='university'&&!canAccessUniversity)?Icons.lock_outline:Icons.quiz_outlined,color:(r['audience']=='university'&&!canAccessUniversity)?const Color(0xFF9A6B12):_academicGreen)),
    title:Text(r['title']??'Assessment',style:const TextStyle(fontWeight:FontWeight.w800)),
    subtitle:Text('${(r['audience']??'prevarsity').toString().toUpperCase()} · ${(r['assessment_type']??'practice').toString().toUpperCase()} · ${r['duration_minutes']??30} min · ${r['attempts_allowed']??1} attempt(s)${r['proctoring_mode']!='none'?' · PROCTORED':''}',style:const TextStyle(color:_academicMuted,fontSize:10)),
    trailing:const Icon(Icons.chevron_right),
    onTap:(r['audience']=='university'&&!canAccessUniversity)?null:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>AssessmentRunnerScreen(assessmentId:r['id']))).then((_) {if(mounted){setState(()=>attempts=_history());setState(()=>assessments=_load());}}),
   )),
   const SizedBox(height:22),const Text('My recent attempts',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900)),const SizedBox(height:8),
   FutureBuilder<List<Map<String,dynamic>>>(future:attempts,builder:(context,h){
    if(h.connectionState!=ConnectionState.done)return const Padding(padding:EdgeInsets.all(16),child:Center(child:CircularProgressIndicator(color:_academicGreen)));
    if(h.hasError)return const Text('Could not load your assessment history.',style:TextStyle(color:_academicMuted));
    final history=h.data??[];if(history.isEmpty)return const _AcademicEmpty(title:'No assessment attempts yet',detail:'Your submitted and expired attempts will appear here.');
    return Column(children:[for(final a in history)Card(color:_academicPanel,child:ListTile(leading:const Icon(Icons.history,color:_academicGreen),title:Text((a['title']??'Assessment').toString(),style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text('${(a['status']??'attempt').toString().toUpperCase()} · ${a['grading_status']=='pending_review'?'Awaiting examiner review':'${a['score']??'—'} / ${a['max_score']??'—'} points'} · ${(a['proctoring_status']??'').toString().toUpperCase()} · ${a['proctoring_violation_count']??0} flags',style:const TextStyle(color:_academicMuted,fontSize:10))))]);
   }),
  ]);
 }));
}
class AssessmentRunnerScreen extends StatefulWidget {
 final String assessmentId;
 const AssessmentRunnerScreen({super.key,required this.assessmentId});
 @override State<AssessmentRunnerScreen> createState()=>_AssessmentRunnerScreenState();
}
class _AssessmentRunnerScreenState extends State<AssessmentRunnerScreen> with WidgetsBindingObserver {
 bool loading=true,submitting=false,fullscreenActive=false,_takingPicture=false,_isInBackground=false;
 String? error,saveStatus;String faceStatus='Waiting for first face check';
 Map<String,dynamic>? attempt,assessment,result;
 List<Map<String,dynamic>> questions=[];
 final Map<String,dynamic> answers={};
 final Map<String,TextEditingController> textControllers={};
 final Map<String,Timer> saveTimers={};
 final Set<String> markedForReview={};
 Timer? timer,faceTimer;
 CameraController? cameraController;
 FaceDetector? faceDetector;
 int secondsLeft=0,currentQuestion=0,missingFaceChecks=0;
 int? lastFaceCount;int multipleFaceChecks=0;DateTime? lastLookAwayEvent,cameraReadyAt,lastHeartbeatAt;Timer? monitorRetryTimer;bool monitorDisconnected=false;double? baselineYaw,baselinePitch,baselineRoll;

 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);_start();}
 @override void dispose(){
  WidgetsBinding.instance.removeObserver(this);timer?.cancel();faceTimer?.cancel();
  for(final t in saveTimers.values){t.cancel();}
  for(final c in textControllers.values){c.dispose();}
  final cam=cameraController;if(cam!=null)unawaited(cam.dispose());
  final detector=faceDetector;if(detector!=null)unawaited(detector.close());
  if(fullscreenActive)unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  super.dispose();
 }
 @override void didChangeAppLifecycleState(AppLifecycleState state){
  if(attempt==null||result!=null||assessment==null||(assessment!['proctoring_mode']??'none')=='none')return;
  if(state==AppLifecycleState.inactive||state==AppLifecycleState.paused||state==AppLifecycleState.detached){
   if(!_isInBackground){_isInBackground=true;unawaited(_record('focus_lost',{'lifecycle_state':state.name}));}
  }else if(state==AppLifecycleState.resumed&&_isInBackground){_isInBackground=false;unawaited(_record('focus_returned',{'lifecycle_state':state.name}));}
 }
 Future<bool> _consent() async {
  final mode=(assessment?['proctoring_mode']??'none').toString();
  if(mode=='none')return true;
  final cameraRequired=assessment?['require_camera']==true;
  final fullscreen=assessment?['require_fullscreen']==true;
  final message=[
   if(cameraRequired)'This exam uses the front camera for on-device face-presence and head-direction checks. Temporary frames are processed locally and deleted after each check; images are not uploaded.',
   'The app records monitoring events such as a missing face, multiple faces or leaving the exam screen. These event records may be reviewed by an administrator.',
   if(fullscreen)'The exam uses immersive full-screen mode. This is not device-owner kiosk lockdown; leaving the app can still be possible and may be recorded.',
   'The monitor checks face presence and significant head turns. It does not identify you or perform biometric identity matching.'
  ].join('\n\n');
  return await showDialog<bool>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(
   title:const Text('Examination monitoring & consent'),
   content:SingleChildScrollView(child:Text(message,style:const TextStyle(height:1.45,fontSize:13))),
   actions:[
    TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Decline')),
    FilledButton(onPressed:()=>Navigator.pop(ctx,true),style:FilledButton.styleFrom(backgroundColor:_academicGreen),child:const Text('I agree & continue')),
   ],
  ))??false;
 }
 Future<void> _initCamera() async {
  final cameras=await availableCameras();
  if(cameras.isEmpty)throw StateError('No camera is available on this device.');
  final front=cameras.where((c)=>c.lensDirection==CameraLensDirection.front).toList();
  cameraController=CameraController(front.isNotEmpty?front.first:cameras.first,ResolutionPreset.medium,enableAudio:false);
  try{
   await cameraController!.initialize();
   faceDetector=FaceDetector(options:FaceDetectorOptions(performanceMode:FaceDetectorMode.fast,enableContours:false,enableLandmarks:false,enableClassification:false,minFaceSize:.12));
  }catch(e){final cam=cameraController;cameraController=null;if(cam!=null)await cam.dispose();rethrow;}
 }
 Future<void> _start() async {
  try{
   if(_academicDb.auth.currentUser==null)throw StateError('Sign in to take this assessment.');
   final meta=await _academicDb.from('academic_assessments')
    .select('title,description,audience,proctoring_mode,require_camera,require_fullscreen,max_focus_losses,max_proctoring_violations,auto_submit_on_violation')
    .eq('id',widget.assessmentId).single();
   assessment=Map<String,dynamic>.from(meta);
   if(assessment!['audience']=='university'){
    final user=_academicDb.auth.currentUser!;
    final profile=await _academicDb.from('academic_student_profiles').select('verification_status,profile_completed,student_status').eq('user_id',user.id).maybeSingle();
    if(profile==null||profile['verification_status']!='verified'||profile['profile_completed']!=true||profile['student_status']!='current')throw StateError('A verified current university student profile is required for this examination.');
   }
   if(!await _consent())throw StateError('You must agree to the examination monitoring requirements before starting.');
   if(assessment!['require_camera']==true)await _initCamera();
   if(assessment!['require_fullscreen']==true){await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);fullscreenActive=true;}
   final started=await _academicDb.rpc('start_academic_assessment',params:{'p_assessment_id':widget.assessmentId});
   attempt=Map<String,dynamic>.from(started);if(attempt!['status']=='flagged'){if(mounted)setState(()=>result={'status':'flagged','message':attempt!['message']??'A previous strict-proctoring session was interrupted. This attempt is locked for administrator review.'});await _releaseCamera();if(mounted)setState(()=>loading=false);return;}
   final q=await _academicDb.rpc('get_academic_assessment_questions',params:{'p_attempt_id':attempt!['attempt_id']});
   questions=List<Map<String,dynamic>>.from(q as List);
   if(questions.isEmpty)throw StateError('No reviewed questions are available for this attempt.');
   final saved=attempt!['answers'];if(saved is Map){answers.addAll(Map<String,dynamic>.from(saved));}
   for(final question in questions){final type=question['question_type'];final payload=question['question_payload'] is Map?question['question_payload'] as Map:{};if(['short_text','fill_blank','numerical','mathematical','essay','code','image_based','audio_based','video_based'].contains(type)||(type=='passage'&&((question['options'] as List?)??[]).isEmpty)){final id=question['id'].toString();textControllers[id]=TextEditingController(text:answers[id]?.toString()??(type=='code'?(payload['starter_code']??'').toString():''));}}
   final end=DateTime.parse(attempt!['expires_at']).toLocal();
   secondsLeft=end.difference(DateTime.now()).inSeconds.clamp(0,1<<30).toInt();
   if(cameraController!=null){await _record('camera_started',{'camera':'front','face_detection':'on_device'});faceTimer=Timer.periodic(const Duration(seconds:3),(_)=>_checkFace());}
   else if((assessment!['proctoring_mode']??'none')!='none'){await _record('focus_returned',{'source':'assessment_start'});}
   if(assessment!['require_fullscreen']==true)await _record('fullscreen_restored',{'mode':'immersive_sticky'});
   _startTimers();
   if(mounted)setState(()=>loading=false);
  }catch(e){
   final cam=cameraController;cameraController=null;if(cam!=null)unawaited(cam.dispose());
   if(fullscreenActive){fullscreenActive=false;unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));}
   if(mounted)setState((){error=e.toString().replaceFirst('Bad state: ','').replaceFirst('Exception: ','');loading=false;});
  }
 }
 Future<void> _releaseCamera() async {
  faceTimer?.cancel();monitorRetryTimer?.cancel();monitorRetryTimer=null;
  final cam=cameraController;cameraController=null;
  if(cam!=null){try{await cam.dispose();}catch(_){}}
  final detector=faceDetector;faceDetector=null;
  if(detector!=null){try{await detector.close();}catch(_){}}
  if(fullscreenActive){fullscreenActive=false;try{await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);}catch(_){}}
 }
 Future<void> _record(String event,Map<String,dynamic> details) async {
  if(attempt==null||result!=null||monitorDisconnected)return;
  try{
   final raw=await _academicDb.rpc('record_academic_assessment_proctoring_event',params:{'p_attempt_id':attempt!['attempt_id'],'p_event_type':event,'p_details':details});
   final data=Map<String,dynamic>.from(raw);
   if(data['status']=='flagged'&&mounted){timer?.cancel();faceTimer?.cancel();setState(()=>result={'status':'flagged','message':'The configured proctoring threshold was reached. Your examination was automatically submitted, locked and sent for administrator review.'});unawaited(_releaseCamera());}
   if(data['status']=='expired'&&mounted){timer?.cancel();faceTimer?.cancel();setState(()=>result={'status':'expired','message':'The assessment time expired.'});unawaited(_releaseCamera());}
   if(data['proctoring_status']!=null&&mounted)setState(()=>saveStatus='Monitoring: ${data['proctoring_status']} · ${data['violation_count']??0} flags');
  }catch(e){if(assessment?['proctoring_mode']=='strict'){monitorDisconnected=true;timer?.cancel();faceTimer?.cancel();monitorRetryTimer??=Timer.periodic(const Duration(seconds:5),(_)=>_retryMonitoring());if(mounted)setState(()=>saveStatus='Strict monitoring disconnected · exam paused · reconnecting');}else if(mounted){setState(()=>saveStatus='Monitoring event could not be recorded');}}
 }
 Future<void> _retryMonitoring() async {
  if(!monitorDisconnected||attempt==null||result!=null)return;
  try{
   final raw=await _academicDb.rpc('record_academic_assessment_proctoring_event',params:{'p_attempt_id':attempt!['attempt_id'],'p_event_type':'camera_error','p_details':{'reason':'strict_monitoring_connection_restored_after_disconnect'}});
   final data=Map<String,dynamic>.from(raw);
   monitorDisconnected=false;monitorRetryTimer?.cancel();monitorRetryTimer=null;
   if(data['status']=='flagged'||data['status']=='in_progress'){if(mounted)setState(()=>result={'status':'flagged','message':'Strict monitoring was interrupted. Your examination was locked for administrator review.'});await _releaseCamera();}
   else if(data['status']=='expired'){if(mounted)setState(()=>result={'status':'expired','message':'The assessment time expired while secure monitoring was unavailable.'});await _releaseCamera();}
  }catch(_){if(mounted)setState(()=>saveStatus='Strict monitoring still unavailable · exam remains paused');}
 }
 Future<void> _checkFace() async {
  final cam=cameraController,detector=faceDetector;
  if(cam==null||detector==null||!cam.value.isInitialized||_takingPicture||result!=null||monitorDisconnected)return;
  _takingPicture=true;XFile? shot;
  try{
   shot=await cam.takePicture();
   final faces=await detector.processImage(InputImage.fromFilePath(shot.path));
   if(faces.isEmpty){
    multipleFaceChecks=0;missingFaceChecks++;
    if(cameraReadyAt!=null&&DateTime.now().difference(cameraReadyAt!)>=const Duration(seconds:8)&&(lastFaceCount==1||missingFaceChecks%3==0))await _record('face_missing',{'face_count':0,'check':missingFaceChecks});
    faceStatus='No face detected';
   }else if(faces.length>1){
    missingFaceChecks=0;multipleFaceChecks++;
    if(lastFaceCount!=faces.length||multipleFaceChecks%3==1)await _record('multiple_faces',{'face_count':faces.length,'check':multipleFaceChecks});
    faceStatus='${faces.length} faces detected';
   }else{
    missingFaceChecks=0;multipleFaceChecks=0;
    if(lastFaceCount!=1)await _record('face_present',{'face_count':1});
    final yaw=faces.first.headEulerAngleY,pitch=faces.first.headEulerAngleX,roll=faces.first.headEulerAngleZ;
    if(baselineYaw==null){baselineYaw=yaw??0;baselinePitch=pitch??0;baselineRoll=roll??0;faceStatus='Face position calibrated';}
    else if((((yaw??baselineYaw!)-baselineYaw!).abs()>25||((pitch??baselinePitch!)-baselinePitch!).abs()>25||((roll??baselineRoll!)-baselineRoll!).abs()>35)&&(lastLookAwayEvent==null||DateTime.now().difference(lastLookAwayEvent!)>const Duration(seconds:8))){lastLookAwayEvent=DateTime.now();await _record('face_looking_away',{'head_yaw_degrees':yaw,'head_pitch_degrees':pitch,'head_roll_degrees':roll,'baseline_calibrated':true});}
    faceStatus='One face detected';if(lastHeartbeatAt==null||DateTime.now().difference(lastHeartbeatAt!)>const Duration(seconds:12)){lastHeartbeatAt=DateTime.now();unawaited(_record('face_present',{'heartbeat':true,'local_processing':true}));}
   }
   lastFaceCount=faces.length;
  }catch(e){faceStatus='Camera check unavailable';await _record('camera_error',{'message':e.toString()});}
  finally{if(shot!=null){try{await deleteAcademicTempFile(shot.path);}catch(_){}}_takingPicture=false;if(mounted)setState((){});}
 }
 void _queueSave(String id,dynamic answer){
  saveTimers[id]?.cancel();saveStatus='Saving answer…';
  saveTimers[id]=Timer(const Duration(milliseconds:450),()=>_persistAnswer(id,answer));
  if(mounted)setState((){});
 }
 void _startTimers(){
  timer?.cancel();timer=Timer.periodic(const Duration(seconds:1),(_){if(!mounted||result!=null)return;setState(()=>secondsLeft=(secondsLeft-1).clamp(0,1<<30).toInt());if(secondsLeft<=0){timer?.cancel();_submit(automatic:true);}});
  if(cameraController!=null){faceTimer?.cancel();faceTimer=Timer.periodic(const Duration(seconds:3),(_)=>_checkFace());}
 }
 Future<void> _persistAnswer(String id,dynamic answer) async {
  if(attempt==null||result!=null)return;
  try{
   final value=answer is String&&answer.trim().isEmpty?null:answer;
   final r=await _academicDb.rpc('save_academic_assessment_answer',params:{'p_attempt_id':attempt!['attempt_id'],'p_question_id':id,'p_answer':value});
   final data=Map<String,dynamic>.from(r);
   if(mounted)setState(()=>saveStatus=data['status']=='saved'?'All answers saved securely':data['status']=='expired'?'Time expired':'Answer save pending');
  }catch(e){if(mounted)setState(()=>saveStatus='Answer not synced · check your connection');}
 }
 String get _clock=>' ${(secondsLeft~/60).toString().padLeft(2,"0")}:${(secondsLeft%60).toString().padLeft(2,"0")}';
 bool _answered(Map<String,dynamic> q){
  final id=q['id'].toString(),type=(q['question_type']??'').toString();
  if(['short_text','fill_blank','numerical','mathematical','essay','code','image_based','audio_based','video_based'].contains(type)||(type=='passage'&&((q['options'] as List?)??[]).isEmpty)){
   return (textControllers[id]?.text??answers[id]?.toString()??'').trim().isNotEmpty;
  }
  if(type=='multiple_choice')return (answers[id] as List? ?? []).isNotEmpty;
  if(type=='matching')return answers[id] is Map&&(answers[id] as Map).isNotEmpty&&(answers[id] as Map).values.every((v)=>v!=null&&v.toString().isNotEmpty);
  if(type=='ordering')return answers[id] is List&&(answers[id] as List).isNotEmpty&&(answers[id] as List).every((v)=>v!=null&&v.toString().isNotEmpty);
  if(type=='hotspot')return answers[id] is Map;
  return answers[id]!=null;
 }
 Widget _questionCard(Map<String,dynamic> q,int index){
  final id=q['id'].toString(),type=(q['question_type']??'single_choice').toString();
  final payload=q['question_payload'] is Map?Map<String,dynamic>.from(q['question_payload'] as Map):<String,dynamic>{};
  final options=(q['options'] as List?)?.map((x)=>Map<String,dynamic>.from(x as Map)).toList()??[];
  final children=<Widget>[
   Row(children:[Text('QUESTION ${index+1} OF ${questions.length}',style:const TextStyle(color:_academicGreen,fontSize:9,fontWeight:FontWeight.w900,letterSpacing:.8)),const Spacer(),Text('${q['points']??1} point(s)',style:const TextStyle(color:_academicMuted,fontSize:9))]),
   const SizedBox(height:10),Text(q['prompt']??'',style:const TextStyle(fontWeight:FontWeight.w800,height:1.5,fontSize:14,color:Color(0xFF17251F))),const SizedBox(height:10),
  ];
  if((payload['passage']??'').toString().isNotEmpty)children.add(Container(width:double.infinity,padding:const EdgeInsets.all(12),margin:const EdgeInsets.only(bottom:10),decoration:BoxDecoration(color:const Color(0xFFEAF4ED),borderRadius:BorderRadius.circular(10)),child:Text(payload['passage'].toString(),style:const TextStyle(height:1.5,color:Color(0xFF234534)))));
  if((payload['mathematical_expression']??'').toString().isNotEmpty)children.add(SelectableText(payload['mathematical_expression'].toString(),style:const TextStyle(fontFamily:'monospace',fontSize:15,fontWeight:FontWeight.w700)));
  void save(dynamic value){setState(()=>answers[id]=value);_queueSave(id,value);}
  Widget textEntry({bool multiline=false,String hint='Type your answer',bool numeric=false,bool code=false}){
   final controller=textControllers.putIfAbsent(id,()=>TextEditingController(text:answers[id]?.toString()??(code?(payload['starter_code']??'').toString():'')));
   return TextField(controller:controller,minLines:multiline?4:1,maxLines:multiline?12:1,
    keyboardType:numeric?const TextInputType.numberWithOptions(decimal:true,signed:true):TextInputType.multiline,
    style:code?const TextStyle(fontFamily:'monospace',fontSize:12):null,
    onChanged:(v){answers[id]=v;_queueSave(id,v);},
    decoration:InputDecoration(hintText:hint,border:const OutlineInputBorder(),filled:true,fillColor:Colors.white));
  }
  if(type=='multiple_choice'){
   for(final o in options){children.add(CheckboxListTile(contentPadding:EdgeInsets.zero,dense:true,value:(answers[id] as List? ?? []).map((x)=>x.toString()).contains(o['id'].toString()),title:Text(o['text']?.toString()??o['id'].toString()),onChanged:(v){final picked=List<String>.from((answers[id] as List? ?? []).map((x)=>x.toString()));if(v==true&&!picked.contains(o['id'].toString()))picked.add(o['id'].toString());if(v==false)picked.remove(o['id'].toString());save(picked);}));}
  }else if(type=='single_choice'||type=='true_false'||(type=='passage'&&options.isNotEmpty)){
   children.add(RadioGroup<String>(groupValue:answers[id]?.toString(),onChanged:(v){if(v!=null)save(v);},child:Column(mainAxisSize:MainAxisSize.min,children:[for(final o in options)RadioListTile<String>(contentPadding:EdgeInsets.zero,dense:true,value:o['id'].toString(),title:Text(o['text']?.toString()??o['id'].toString()))])));
  }else if(type=='matching'){
   final pairs=(payload['match_pairs'] as List? ?? []).map((x)=>Map<String,dynamic>.from(x as Map)).toList();
   final matchOptions=(payload['match_options'] as List? ?? []).map((x)=>Map<String,dynamic>.from(x as Map)).toList();
   final current=answers[id] is Map?Map<String,dynamic>.from(answers[id] as Map):<String,dynamic>{};
   for(final pair in pairs){final key=(pair['id']??pair['left']??pairs.indexOf(pair)).toString();children.add(Padding(padding:const EdgeInsets.only(bottom:8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text((pair['prompt']??pair['left']??'Match item').toString(),style:const TextStyle(fontWeight:FontWeight.w700)),
    DropdownButtonFormField<String>(initialValue:current[key]?.toString(),decoration:const InputDecoration(labelText:'Choose matching item',border:OutlineInputBorder()),
     items:[for(final option in matchOptions)DropdownMenuItem(value:option['id'].toString(),child:Text((option['text']??option['id']).toString()))],
     onChanged:(v){if(v!=null){final next=Map<String,dynamic>.from(current)..[key]=v;save(next);}}),
   ])));}
  }else if(type=='ordering'){
   final items=(payload['order_items'] as List? ?? []).map((x)=>Map<String,dynamic>.from(x as Map)).toList();
   final current=(answers[id] as List? ?? []).map((x)=>x?.toString()??'').toList();
   while(current.length<items.length){current.add('');}
   for(var i=0;i<items.length;i++){final n=i;children.add(Padding(padding:const EdgeInsets.only(bottom:8),child:Row(children:[
    Expanded(child:Text((items[i]['text']??items[i]['id']??'Item ${i+1}').toString(),style:const TextStyle(fontWeight:FontWeight.w700))),
    SizedBox(width:115,child:DropdownButtonFormField<String>(initialValue:current[n].isEmpty?null:current[n],decoration:const InputDecoration(labelText:'Position',border:OutlineInputBorder(),contentPadding:EdgeInsets.symmetric(horizontal:8,vertical:6)),
     items:[for(var p=1;p<=items.length;p++)DropdownMenuItem(value:p.toString(),child:Text(p.toString()))],
     onChanged:(v){if(v!=null){current[n]=v;save(List<String>.from(current));}})),
   ])));}
  }else if(type=='hotspot'){
   final imageUrl=(payload['hotspot_image_url']??payload['image_url']??payload['media_url']??'').toString();
   if(imageUrl.startsWith('https://')||imageUrl.startsWith('http://')){children.add(Padding(padding:const EdgeInsets.only(bottom:10),child:Builder(builder:(imageContext)=>GestureDetector(
    onTapUp:(details){final box=imageContext.findRenderObject() as RenderBox;final local=box.globalToLocal(details.globalPosition);final size=box.size;save({'x':(local.dx/size.width*1000).round()/10,'y':(local.dy/size.height*1000).round()/10});},
    child:Image.network(imageUrl,width:double.infinity,height:220,fit:BoxFit.contain,errorBuilder:(_,__,___)=>const Text('Question image could not be loaded.')),
   ))));}
   children.add(Text(answers[id] is Map?'Selected target: ${answers[id]['x']}%, ${answers[id]['y']}%':'Tap the correct location on the image.',style:const TextStyle(color:_academicMuted,fontSize:11)));
  }else if(type=='image_based'){
   final imageUrl=(payload['image_url']??payload['media_url']??'').toString();
   if(imageUrl.startsWith('https://')||imageUrl.startsWith('http://'))children.add(Padding(padding:const EdgeInsets.only(bottom:10),child:Image.network(imageUrl,width:double.infinity,height:220,fit:BoxFit.contain,errorBuilder:(_,__,___)=>const Text('Question image could not be loaded.'))));
   children.add(textEntry(multiline:true,hint:'Describe or analyse the image'));
  }else if(type=='audio_based'||type=='video_based'){
   final media=(payload[type=='audio_based'?'audio_url':'video_url']??payload['media_url']??'').toString(),uri=Uri.tryParse(media);
   if(uri!=null&&(uri.scheme=='https'||uri.scheme=='http'))children.add(OutlinedButton.icon(onPressed:()=>launchUrl(uri,mode:LaunchMode.externalApplication),icon:Icon(type=='audio_based'?Icons.headphones:Icons.play_circle_outline),label:Text(type=='audio_based'?'Open audio question':'Open video question')));
   children.add(textEntry(multiline:true,hint:'Enter your response'));
  }else if(type=='essay'||type=='code'||type=='passage'){
   children.add(textEntry(multiline:true,hint:type=='code'?'Write your code':type=='essay'?'Write your essay':'Write your passage response',code:type=='code'));
  }else if(type=='short_text'||type=='fill_blank'||type=='numerical'||type=='mathematical'){
   children.add(textEntry(hint:type=='numerical'?'Enter a number':type=='fill_blank'?'Fill in the blank':'Type your answer',numeric:type=='numerical'||type=='mathematical'));
  }else{
   children.add(textEntry(multiline:true));
  }
  return Card(color:_academicPanel,child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:children)));
 }
 Future<void> _submit({bool automatic=false}) async {
  if(submitting||result!=null||attempt==null)return;
  if(!automatic){
   final unanswered=questions.where((q)=>!_answered(q)).length;
   final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
    title:const Text('Submit examination?'),
    content:Text(unanswered==0?'You have answered all questions. Submit your attempt now?':'You still have $unanswered unanswered question(s). You can return to them before submitting. Submit anyway?'),
    actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Continue exam')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),style:FilledButton.styleFrom(backgroundColor:_academicGreen),child:const Text('Submit exam'))],
   ));
   if(confirmed!=true)return;
  }
  if(result!=null||submitting)return;
  timer?.cancel();faceTimer?.cancel();for(final t in saveTimers.values){t.cancel();}saveTimers.clear();
  for(final q in questions){final id=q['id'].toString();if(textControllers.containsKey(id)){final v=textControllers[id]?.text.trim()??'';answers[id]=v.isNotEmpty?v:null;}else{answers.putIfAbsent(id,()=>null);}}
  setState(()=>submitting=true);
  try{
   final r=await _academicDb.rpc('submit_academic_assessment',params:{'p_attempt_id':attempt!['attempt_id'],'p_answers':answers});
   result=Map<String,dynamic>.from(r);
   await _releaseCamera();
   if(mounted)setState(()=>submitting=false);
  }catch(e){if(mounted){setState(()=>submitting=false);if(secondsLeft>0)_startTimers();ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not submit assessment: $e')));}}
 }
 Widget _cameraPanel(){
  if((assessment?['proctoring_mode']??'none')=='none')return const SizedBox.shrink();
  final cam=cameraController;
  return Container(margin:const EdgeInsets.fromLTRB(12,8,12,4),padding:const EdgeInsets.all(9),decoration:BoxDecoration(color:const Color(0xFFEAF4ED),borderRadius:BorderRadius.circular(13)),child:Row(children:[
   Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('EXAM MONITORING',style:TextStyle(color:_academicGreen,fontSize:9,fontWeight:FontWeight.w900,letterSpacing:.8)),
    const SizedBox(height:4),Text(cam!=null?faceStatus:'App focus monitoring active',style:const TextStyle(color:Color(0xFF24513A),fontSize:11,fontWeight:FontWeight.w800)),
    const SizedBox(height:3),Text(saveStatus??'Answers sync automatically',style:const TextStyle(color:_academicMuted,fontSize:9)),
    const SizedBox(height:3),const Text('Face presence + head direction · on-device only',style:TextStyle(color:_academicMuted,fontSize:8)),
   ])),
   if(cam!=null&&cam.value.isInitialized)ClipRRect(borderRadius:BorderRadius.circular(9),child:SizedBox(width:86,height:92,child:CameraPreview(cam)))
  ]));
 }
 @override Widget build(BuildContext context){
  if(loading)return Scaffold(appBar:AppBar(title:const Text('Assessment')),body:error!=null?_AcademicEmpty(title:'Cannot start assessment',detail:error!):const Center(child:CircularProgressIndicator(color:_academicGreen)));
  if(error!=null)return Scaffold(appBar:AppBar(title:const Text('Assessment')),body:_AcademicEmpty(title:'Cannot start assessment',detail:error!));
  if(monitorDisconnected){return Scaffold(appBar:AppBar(title:const Text('Secure examination paused')),body:Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.cloud_off_outlined,color:Colors.orange,size:48),const SizedBox(height:12),const Text('Secure monitoring connection lost',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900),textAlign:TextAlign.center),const SizedBox(height:8),const Text('Your examination is paused. Keep this screen open while CreatorVerse reconnects. The server will lock the attempt if the monitoring heartbeat is interrupted.',textAlign:TextAlign.center,style:TextStyle(color:_academicMuted,height:1.5)),const SizedBox(height:14),Text(saveStatus??'Monitoring connection interrupted',style:const TextStyle(color:_academicMuted))]))));}if(result!=null){final flagged=result!['status']=='flagged',manual=result!['grading_status']=='pending_review';return Scaffold(appBar:AppBar(title:const Text('Assessment result')),body:Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
    Icon(flagged?Icons.flag_circle_outlined:manual?Icons.pending_actions:Icons.verified_outlined,color:flagged?Colors.orange:_academicGreen,size:52),const SizedBox(height:12),
    Text(flagged?'Automatically submitted · flagged':manual?'Awaiting examiner grading':result!['status']=='expired'?'Time expired':'${result!['percentage']??0}%',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w900,color:_academicGreen),textAlign:TextAlign.center),
    if(!flagged&&!manual)Text('${result!['score']??0} / ${result!['max_score']??0} points',style:const TextStyle(color:_academicMuted)),
    const SizedBox(height:12),Text(result!['message']??(flagged?'Your attempt was automatically submitted and locked for administrator review.':manual?'Your responses are saved and awaiting examiner grading.':result!['status']=='expired'?'Your saved answers were scored when time expired.':'Your result has been scored and saved securely.'),textAlign:TextAlign.center,style:const TextStyle(color:_academicMuted,height:1.45)),
   ]))));}
   if(questions.isEmpty)return Scaffold(appBar:AppBar(title:const Text('Assessment')),body:const _AcademicEmpty(title:'No questions loaded',detail:'The assessment could not load its reviewed questions.'));
  final q=questions[currentQuestion];
  return PopScope(canPop:false,onPopInvokedWithResult:(didPop,popResult){if(!didPop&&mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Submit the assessment before leaving this screen.')));},
   child:Scaffold(appBar:AppBar(title:Text(assessment?['title']??'Assessment')),body:Column(children:[
    Container(width:double.infinity,padding:const EdgeInsets.symmetric(horizontal:14,vertical:12),color:const Color(0xFF103128),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
     Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('TIME REMAINING',style:TextStyle(color:_academicMuted,fontSize:9,fontWeight:FontWeight.w800)),Text(_clock.trim(),style:TextStyle(color:secondsLeft<60?Colors.redAccent:const Color(0xFFFFD95A),fontSize:22,fontWeight:FontWeight.w900))]),
     Column(crossAxisAlignment:CrossAxisAlignment.end,children:[Text('${questions.where(_answered).length} / ${questions.length} answered',style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w800)),Text((assessment?['proctoring_mode']??'none').toString().toUpperCase(),style:const TextStyle(color:Color(0xFFA5F0D6),fontSize:8,fontWeight:FontWeight.w900))])
    ])),
    _cameraPanel(),
    Expanded(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(13,8,13,12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     _questionCard(q,currentQuestion),
     const SizedBox(height:8),Row(children:[TextButton.icon(onPressed:()=>setState((){if(markedForReview.contains(q['id'].toString())){markedForReview.remove(q['id'].toString());}else{markedForReview.add(q['id'].toString());}}),icon:Icon(markedForReview.contains(q['id'].toString())?Icons.bookmark:Icons.bookmark_border,size:16),label:Text(markedForReview.contains(q['id'].toString())?'Marked for review':'Mark for review',style:const TextStyle(fontSize:10)) ),const Spacer(),Text(saveStatus??'Autosave enabled',style:const TextStyle(color:_academicMuted,fontSize:9))]),
     const SizedBox(height:8),const Text('QUESTION NAVIGATOR',style:TextStyle(color:_academicGreen,fontSize:9,fontWeight:FontWeight.w900,letterSpacing:.8)),const SizedBox(height:8),
     Wrap(spacing:7,runSpacing:7,children:[for(var i=0;i<questions.length;i++)InkWell(onTap:()=>setState(()=>currentQuestion=i),borderRadius:BorderRadius.circular(7),child:Container(width:34,height:34,alignment:Alignment.center,decoration:BoxDecoration(color:i==currentQuestion?_academicGreen:markedForReview.contains(questions[i]['id'].toString())?const Color(0xFFFFE9A5):_answered(questions[i])?const Color(0xFFD8F0E1):const Color(0xFFE7ECE8),borderRadius:BorderRadius.circular(7),border:Border.all(color:i==currentQuestion?_academicGreen:const Color(0xFFD6E0D9))),child:Text('${i+1}',style:TextStyle(color:i==currentQuestion?Colors.white:const Color(0xFF254336),fontWeight:FontWeight.w900,fontSize:10))))]),
     const SizedBox(height:8),Wrap(spacing:12,runSpacing:5,children:[_legend(const Color(0xFFD8F0E1),'Answered'),_legend(const Color(0xFFFFE9A5),'Review'),_legend(const Color(0xFFE7ECE8),'Unanswered')]),
    ]))),
    Padding(padding:const EdgeInsets.fromLTRB(12,8,12,12),child:Row(children:[
     Expanded(child:OutlinedButton(onPressed:currentQuestion>0?()=>setState(()=>currentQuestion--):null,child:const Text('Previous'))),
     const SizedBox(width:7),
     Expanded(child:FilledButton(onPressed:currentQuestion<questions.length-1?()=>setState(()=>currentQuestion++):null,style:FilledButton.styleFrom(backgroundColor:_academicGreen),child:const Text('Next question'))),
     const SizedBox(width:7),
     Expanded(child:FilledButton(onPressed:submitting?null:()=>_submit(),style:FilledButton.styleFrom(backgroundColor:_academicGold,foregroundColor:const Color(0xFF173B28)),child:Text(submitting?'Submitting…':'Submit exam'))),
    ])),
   ])));
 }
 Widget _legend(Color color,String label)=>Row(mainAxisSize:MainAxisSize.min,children:[Container(width:9,height:9,decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(2))),const SizedBox(width:4),Text(label,style:const TextStyle(color:_academicMuted,fontSize:8))]);
}

class _AcademicEmpty extends StatelessWidget {final String title,detail;const _AcademicEmpty({required this.title,required this.detail});@override Widget build(BuildContext context)=>Center(child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.menu_book_outlined,size:48,color:_academicGreen),const SizedBox(height:14),Text(title,textAlign:TextAlign.center,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w900)),const SizedBox(height:8),Text(detail,textAlign:TextAlign.center,style:const TextStyle(color:_academicMuted,height:1.5))])));}
