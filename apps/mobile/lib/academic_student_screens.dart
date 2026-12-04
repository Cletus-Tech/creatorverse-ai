import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

final _studentDb = Supabase.instance.client;
Uri? _safeAcademicUri(String value){final uri=Uri.tryParse(value);if(uri==null||!(uri.scheme=='http'||uri.scheme=='https'))return null;return uri;}
const _studentPanel = Color(0xFF102329), _studentGreen = Color(0xFF18A878), _studentGold = Color(0xFFE6BC55), _studentMuted = Color(0xFF9BAEAA);

class _StudentEmpty extends StatelessWidget {
 final String title,detail;
 const _StudentEmpty({required this.title,required this.detail});
 @override Widget build(BuildContext context)=>Center(child:Padding(padding:const EdgeInsets.all(26),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.school_outlined,color:_studentGreen,size:44),const SizedBox(height:12),Text(title,textAlign:TextAlign.center,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w900)),const SizedBox(height:8),Text(detail,textAlign:TextAlign.center,style:const TextStyle(color:_studentMuted,height:1.5))])));
}

class AcademicOverviewScreen extends StatefulWidget {const AcademicOverviewScreen({super.key});@override State<AcademicOverviewScreen> createState()=>_AcademicOverviewScreenState();}
class _AcademicOverviewScreenState extends State<AcademicOverviewScreen>{
 late Future<Map<String,dynamic>> data;
 @override void initState(){super.initState();data=_load();}
 Future<Map<String,dynamic>> _load()async{
  final user=_studentDb.auth.currentUser;if(user==null)throw Exception('Sign in to view your academic overview.');
  final a=await Future.wait([
   _studentDb.from('academic_study_tasks').select('id,title,due_at,priority').eq('user_id',user.id).isFilter('completed_at',null).order('due_at').limit(6),
   _studentDb.from('academic_assessment_attempts').select('id,score,max_score,status,started_at,academic_assessments(title)').eq('user_id',user.id).order('started_at',ascending:false).limit(5),
   _studentDb.from('academic_semester_records').select('id').eq('user_id',user.id),
   _studentDb.from('academic_class_group_members').select('id').eq('user_id',user.id).eq('membership_status','active')
  ]);
  return {'tasks':List<Map<String,dynamic>>.from(a[0]),'attempts':List<Map<String,dynamic>>.from(a[1]),'records':(a[2] as List).length,'groups':(a[3] as List).length};
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('My academic overview')),body:FutureBuilder<Map<String,dynamic>>(future:data,builder:(context,s){
  if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_studentGreen));
  if(s.hasError)return _StudentEmpty(title:'Overview unavailable',detail:s.error.toString());
  final d=s.data!,tasks=d['tasks'] as List<Map<String,dynamic>>,attempts=d['attempts'] as List<Map<String,dynamic>>;
  Widget stat(String n,String label)=>Expanded(child:Card(color:_studentPanel,child:Padding(padding:const EdgeInsets.all(13),child:Column(children:[Text(n,style:const TextStyle(color:_studentGreen,fontSize:23,fontWeight:FontWeight.w900)),Text(label,textAlign:TextAlign.center,style:const TextStyle(color:_studentMuted,fontSize:10))]))));
  return RefreshIndicator(onRefresh:()async=>setState(()=>data=_load()),child:ListView(padding:const EdgeInsets.all(15),children:[
   Row(children:[stat(tasks.length.toString(),'Upcoming tasks'),stat(attempts.length.toString(),'Recent attempts')]),
   Row(children:[stat(d['records'].toString(),'Semester records'),stat(d['groups'].toString(),'Active groups')]),
   const SizedBox(height:16),const Text('Upcoming study tasks',style:TextStyle(fontSize:19,fontWeight:FontWeight.w900)),
   if(tasks.isEmpty)const _StudentEmpty(title:'No pending tasks',detail:'Your study planner is clear.') else for(final t in tasks)Card(color:_studentPanel,child:ListTile(leading:const Icon(Icons.event_note,color:_studentGreen),title:Text(t['title']??'Study task'),subtitle:Text((t['priority']??'normal').toString()+' · '+(t['due_at']??'No due date').toString(),style:const TextStyle(color:_studentMuted,fontSize:11)))),
   const SizedBox(height:16),const Text('Recent assessments',style:TextStyle(fontSize:19,fontWeight:FontWeight.w900)),
   if(attempts.isEmpty)const _StudentEmpty(title:'No assessment attempts',detail:'Your results will appear here after you complete an assessment.') else for(final a in attempts)Card(color:_studentPanel,child:ListTile(leading:const Icon(Icons.quiz_outlined,color:_studentGreen),title:Text(a['academic_assessments'] is Map?(a['academic_assessments'] as Map)['title']?.toString()??'Assessment':'Assessment'),subtitle:Text((a['status']??'attempt').toString()+' · '+(a['score']??'—').toString()+' / '+(a['max_score']??'—').toString(),style:const TextStyle(color:_studentMuted,fontSize:11)))),
  ]));
 }));
 }
}

class AcademicRecordsScreen extends StatefulWidget {const AcademicRecordsScreen({super.key});@override State<AcademicRecordsScreen> createState()=>_AcademicRecordsScreenState();}
class _AcademicRecordsScreenState extends State<AcademicRecordsScreen>{
 late Future<List<Map<String,dynamic>>> records;
 @override void initState(){super.initState();records=_load();}
 Future<List<Map<String,dynamic>>> _load()async{
  final user=_studentDb.auth.currentUser;if(user==null)throw Exception('Sign in to view private records.');
  final r=await _studentDb.from('academic_semester_records').select('id,title,gpa,total_units,grading_scale,verification_status,created_at,academic_semester_record_courses(id,course_code,course_title,credit_units,grade,grade_point)').eq('user_id',user.id).order('created_at',ascending:false);
  return List<Map<String,dynamic>>.from(r);
 }
 Future<void> _refresh()async{setState(()=>records=_load());await records;}
 Future<void> _newRecord()async{
  final user=_studentDb.auth.currentUser;if(user==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in to save academic records.')));return;}
  final title=TextEditingController();String scale='5';
  final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('New semester record'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:title,decoration:const InputDecoration(labelText:'Semester title',hintText:'200 Level · First Semester')),DropdownButtonFormField<String>(initialValue:scale,decoration:const InputDecoration(labelText:'Grading scale'),items:const [DropdownMenuItem(value:'5',child:Text('5-point scale')),DropdownMenuItem(value:'4',child:Text('4-point scale'))],onChanged:(v){if(v!=null)scale=v;})]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Create'))]));
  if(ok==true&&title.text.trim().length>=2){try{await _studentDb.from('academic_semester_records').insert({'user_id':user.id,'title':title.text.trim(),'grading_scale':int.parse(scale),'gpa':0,'total_units':0,'record_origin':'self_reported','verification_status':'unverified'});await _refresh();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not create record: '+e.toString())));}}
  title.dispose();
 }
 double _points(String grade,int scale){final map=scale==4?{'A':4.0,'B':3.0,'C':2.0,'D':1.0,'E':0.0,'F':0.0}:{'A':5.0,'B':4.0,'C':3.0,'D':2.0,'E':1.0,'F':0.0};return map[grade]??0;}
 Future<void> _recalculate(String recordId)async{
  final r=await _studentDb.from('academic_semester_record_courses').select('credit_units,grade_point').eq('record_id',recordId);
  double total=0,units=0;for(final x in r){final u=(x['credit_units'] as num).toDouble();total+=u*(x['grade_point'] as num).toDouble();units+=u;}
  await _studentDb.from('academic_semester_records').update({'total_units':units,'gpa':units==0?0:total/units,'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',recordId);
 }
 Future<void> _addCourse(Map<String,dynamic> record)async{
  final code=TextEditingController(),title=TextEditingController(),units=TextEditingController(text:'3');final scale=(record['grading_scale'] as num).toInt();String grade='A';
  final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Add course result'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:code,decoration:const InputDecoration(labelText:'Course code')),TextField(controller:title,decoration:const InputDecoration(labelText:'Course title')),TextField(controller:units,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Credit units')),DropdownButtonFormField<String>(initialValue:grade,decoration:const InputDecoration(labelText:'Grade'),items:['A','B','C','D','E','F'].where((g)=>scale==5||g!='E').map((g)=>DropdownMenuItem(value:g,child:Text(g))).toList(),onChanged:(v){if(v!=null)grade=v;})])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Add course'))]));
  if(ok==true&&code.text.trim().isNotEmpty&&title.text.trim().isNotEmpty){final u=double.tryParse(units.text);if(u==null||u<=0){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Enter valid credit units.')));}else{try{await _studentDb.from('academic_semester_record_courses').insert({'record_id':record['id'],'course_code':code.text.trim().toUpperCase(),'course_title':title.text.trim(),'credit_units':u,'grade':grade,'grade_point':_points(grade,scale)});await _recalculate(record['id'].toString());await _refresh();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not add course: '+e.toString())));}}}
  code.dispose();title.dispose();units.dispose();
 }
 Future<void> _deleteRecord(String id)async{try{await _studentDb.from('academic_semester_records').delete().eq('id',id);await _refresh();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not delete record: '+e.toString())));}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Academic records'),actions:[IconButton(onPressed:_newRecord,icon:const Icon(Icons.add))]),body:FutureBuilder<List<Map<String,dynamic>>>(future:records,builder:(context,s){
  if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_studentGreen));
  if(s.hasError)return _StudentEmpty(title:'Records unavailable',detail:s.error.toString());
  final rows=s.data??[];double weighted=0,credits=0;for(final r in rows){final u=(r['total_units'] as num).toDouble();weighted+=(r['gpa'] as num).toDouble()/(r['grading_scale'] as num).toDouble()*5*u;credits+=u;}
  return RefreshIndicator(onRefresh:_refresh,child:ListView(padding:const EdgeInsets.all(15),children:[
   Card(color:_studentPanel,child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('OVERALL CGPA · NORMALISED TO 5-POINT SCALE',style:TextStyle(color:_studentMuted,fontSize:10)),Text(credits==0?'—':(weighted/credits).toStringAsFixed(2),style:const TextStyle(color:_studentGreen,fontSize:32,fontWeight:FontWeight.w900))]))),
   if(rows.isEmpty)const _StudentEmpty(title:'No semester records yet',detail:'Create a semester record, then add your courses and grades.') else for(final r in rows)Card(color:_studentPanel,child:ExpansionTile(title:Text(r['title']??'Semester',style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text((r['gpa'] as num).toStringAsFixed(2)+' / '+r['grading_scale'].toString()+' GPA · '+r['total_units'].toString()+' units · '+r['verification_status'].toString(),style:const TextStyle(color:_studentMuted,fontSize:11)),children:[
    for(final c in (r['academic_semester_record_courses'] as List? ?? []))ListTile(dense:true,title:Text(c['course_code'].toString()+' · '+c['course_title'].toString()),subtitle:Text(c['credit_units'].toString()+' units · Grade '+c['grade'].toString()),trailing:IconButton(onPressed:()async{await _studentDb.from('academic_semester_record_courses').delete().eq('id',c['id']);await _recalculate(r['id'].toString());await _refresh();},icon:const Icon(Icons.delete_outline,color:Colors.redAccent))),
    Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:()=>_addCourse(r),icon:const Icon(Icons.add),label:const Text('Add course'))),
    TextButton(onPressed:()=>_deleteRecord(r['id'].toString()),child:const Text('Delete semester record',style:TextStyle(color:Colors.redAccent)))
   ]))
  ]));
 }));
 }
}

class AcademicLibraryScreen extends StatefulWidget {const AcademicLibraryScreen({super.key});@override State<AcademicLibraryScreen> createState()=>_AcademicLibraryScreenState();}
class _AcademicLibraryScreenState extends State<AcademicLibraryScreen>{
 late Future<List<Map<String,dynamic>>> resources;
 @override void initState(){super.initState();resources=_load();}
 Future<List<Map<String,dynamic>>> _load()async{
  final a=await _studentDb.from('academic_course_resources').select('id,title,description,resource_type,external_url,storage_path,course_id').eq('published',true).limit(100);
  final b=await _studentDb.from('academic_exam_resources').select('id,title,description,resource_type,external_url,storage_path,topic_id').eq('published',true).limit(100);
  return [...List<Map<String,dynamic>>.from(a).map((x)=>{...x,'source':'Course resource'}),...List<Map<String,dynamic>>.from(b).map((x)=>{...x,'source':'Examination resource'})];
 }
 Future<void> _open(Map<String,dynamic> r)async{
  var url=(r['external_url']??'').toString();if(url.isEmpty&&(r['storage_path']??'').toString().isNotEmpty){final s=await _studentDb.storage.from('academic-resources').createSignedUrl(r['storage_path'],3600);url=s.signedUrl;}
  final uri=_safeAcademicUri(url);if(uri!=null&&await canLaunchUrl(uri))await launchUrl(uri,mode:LaunchMode.externalApplication);
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Academic library')),body:FutureBuilder<List<Map<String,dynamic>>>(future:resources,builder:(context,s){
  if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_studentGreen));
  if(s.hasError)return const _StudentEmpty(title:'Library unavailable',detail:'Please try again later.');
  final rows=s.data??[];if(rows.isEmpty)return const _StudentEmpty(title:'No materials published yet',detail:'Verified lecture notes, videos and past questions will appear here after approval.');
  return RefreshIndicator(onRefresh:()async=>setState(()=>resources=_load()),child:ListView(padding:const EdgeInsets.all(14),children:[for(final r in rows)Card(color:_studentPanel,child:ListTile(leading:const Icon(Icons.menu_book_outlined,color:_studentGreen),title:Text(r['title']??'Learning material',style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text(r['source']+' · '+(r['resource_type']??'resource').toString().replaceAll('_',' '),style:const TextStyle(color:_studentMuted,fontSize:11)),trailing:Checkbox(value:progress[r['id'].toString()]?['completed_at']!=null,onChanged:(v)async{final user=_studentDb.auth.currentUser;if(user==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in to save course progress.')));return;}final now=DateTime.now().toUtc().toIso8601String();try{await _studentDb.from('academic_learning_progress').upsert({'user_id':user.id,'resource_id':r['id'],'completed_at':v==true?now:null,'last_opened_at':now},{onConflict:'user_id,resource_id'});progress[r['id'].toString()]={'resource_id':r['id'],'completed_at':v==true?now:null,'last_opened_at':now};if(mounted)setState((){});}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not save progress: '+e.toString())));}}),onTap:()=>_open(r)))]));
 }));
 }
}

class AcademicGroupsScreen extends StatefulWidget {const AcademicGroupsScreen({super.key});@override State<AcademicGroupsScreen> createState()=>_AcademicGroupsScreenState();}
class _AcademicGroupsScreenState extends State<AcademicGroupsScreen>{
 late Future<List<Map<String,dynamic>>> groups;
 List<Map<String,dynamic>> courses=[];
 @override void initState(){super.initState();groups=_load();_loadCourses();}
 Future<void> _loadCourses()async{try{final r=await _studentDb.from('academic_courses').select('id,course_code,title').eq('published',true).eq('status','published').order('course_code');courses=List<Map<String,dynamic>>.from(r);if(mounted)setState((){});}catch(_){}}
 Future<List<Map<String,dynamic>>> _load()async{final r=await _studentDb.from('academic_class_groups').select('id,name,description,creator_id,academic_courses(course_code,title)').eq('visibility','public').eq('status','active').order('created_at',ascending:false).limit(80);return List<Map<String,dynamic>>.from(r);}
 Future<void> _refresh()async{setState(()=>groups=_load());await groups;}
 Future<void> _create()async{
  final user=_studentDb.auth.currentUser;if(user==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in to create a group.')));return;}
  if(courses.isEmpty)await _loadCourses();
  final name=TextEditingController(),desc=TextEditingController();String? courseId;
  final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Create class group'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
   TextField(controller:name,decoration:const InputDecoration(labelText:'Group name')),
   TextField(controller:desc,decoration:const InputDecoration(labelText:'Description')),
   const SizedBox(height:10),
   DropdownButtonFormField<String?>(initialValue:courseId,decoration:const InputDecoration(labelText:'Related course (optional)'),items:[const DropdownMenuItem<String?>(value:null,child:Text('General academic group')),...courses.map((x)=>DropdownMenuItem<String?>(value:x['id'].toString(),child:Text((x['course_code']??'')+' · '+(x['title']??''),overflow:TextOverflow.ellipsis)))],onChanged:(v){courseId=v;})
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Create'))]));
  if(ok==true&&name.text.trim().length>=3){try{final g=await _studentDb.from('academic_class_groups').insert({'creator_id':user.id,'name':name.text.trim(),'description':desc.text.trim().isEmpty?null:desc.text.trim(),'course_id':courseId,'visibility':'public'}).select('id').single();await _studentDb.from('academic_class_group_members').insert({'group_id':g['id'],'user_id':user.id,'member_role':'owner','membership_status':'active','joined_at':DateTime.now().toUtc().toIso8601String()});await _refresh();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not create group: '+e.toString())));}}
  name.dispose();desc.dispose();
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Class groups'),actions:[IconButton(onPressed:_create,icon:const Icon(Icons.add))]),body:FutureBuilder<List<Map<String,dynamic>>>(future:groups,builder:(context,s){
  if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_studentGreen));
  if(s.hasError)return _StudentEmpty(title:'Groups unavailable',detail:s.error.toString());
  final rows=s.data??[];if(rows.isEmpty)return const _StudentEmpty(title:'No public study groups yet',detail:'Create a study group and invite classmates to request membership.');
  return RefreshIndicator(onRefresh:_refresh,child:ListView(padding:const EdgeInsets.all(14),children:[for(final g in rows)Card(color:_studentPanel,child:ListTile(leading:const CircleAvatar(backgroundColor:Color(0x2220B889),child:Icon(Icons.groups,color:_studentGreen)),title:Text(g['name']??'Study group',style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text(((g['academic_courses'] is Map) ? ((g['academic_courses'] as Map)['course_code'].toString()+' · '+(g['academic_courses'] as Map)['title'].toString()+' · ') : '')+(g['description']??'Academic study group'),style:const TextStyle(color:_studentMuted)),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>AcademicGroupScreen(groupId:g['id'].toString()))).then((_)=>_refresh()))]));
 }));
}

class AcademicGroupScreen extends StatefulWidget {final String groupId;const AcademicGroupScreen({super.key,required this.groupId});@override State<AcademicGroupScreen> createState()=>_AcademicGroupScreenState();}
class _AcademicGroupScreenState extends State<AcademicGroupScreen>{
 Map<String,dynamic>? group,membership;List<Map<String,dynamic>> posts=[],requests=[];bool loading=true,sending=false;final input=TextEditingController();String postType='discussion';
 @override void initState(){super.initState();_load();}
 @override void dispose(){input.dispose();super.dispose();}
 Future<void> _load()async{
  try{final user=_studentDb.auth.currentUser;if(user==null)throw Exception('Sign in to open a class group.');
   final g=await _studentDb.from('academic_class_groups').select('id,name,description,creator_id').eq('id',widget.groupId).maybeSingle();if(g==null)throw Exception('This group is unavailable.');group=Map<String,dynamic>.from(g);
   final m=await _studentDb.from('academic_class_group_members').select('id,member_role,membership_status').eq('group_id',widget.groupId).eq('user_id',user.id).maybeSingle();membership=m==null?null:Map<String,dynamic>.from(m);
   if(membership?['membership_status']=='active'){final p=await _studentDb.from('academic_class_group_posts').select('id,author_id,post_type,body,created_at').eq('group_id',widget.groupId).order('created_at',ascending:false).limit(80);posts=List<Map<String,dynamic>>.from(p);if(group!['creator_id']==user.id){final r=await _studentDb.from('academic_class_group_members').select('id,user_id,requested_at').eq('group_id',widget.groupId).eq('membership_status','pending');requests=List<Map<String,dynamic>>.from(r);}}
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
  if(mounted)setState(()=>loading=false);
 }
 Future<void> _join()async{final user=_studentDb.auth.currentUser;if(user==null)return;try{await _studentDb.from('academic_class_group_members').insert({'group_id':widget.groupId,'user_id':user.id,'member_role':'member','membership_status':'pending'});await _load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not request access: '+e.toString())));}}
 Future<void> _post()async{final user=_studentDb.auth.currentUser;if(user==null||input.text.trim().isEmpty)return;setState(()=>sending=true);try{await _studentDb.from('academic_class_group_posts').insert({'group_id':widget.groupId,'author_id':user.id,'post_type':postType,'body':input.text.trim()});input.clear();await _load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not post: '+e.toString())));}if(mounted)setState(()=>sending=false);}
 Future<void> _approve(String id,bool yes)async{try{await _studentDb.from('academic_class_group_members').update({'membership_status':yes?'active':'declined','joined_at':yes?DateTime.now().toUtc().toIso8601String():null}).eq('id',id);await _load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not update membership: '+e.toString())));}}
 @override Widget build(BuildContext context){
  if(loading)return Scaffold(appBar:AppBar(title:const Text('Class group')),body:const Center(child:CircularProgressIndicator(color:_studentGreen)));
  if(group==null)return Scaffold(appBar:AppBar(title:const Text('Class group')),body:const _StudentEmpty(title:'Group unavailable',detail:'This group could not be opened.'));
  final user=_studentDb.auth.currentUser,owner=user!=null&&group!['creator_id']==user.id,active=membership?['membership_status']=='active';
  if(!active)return Scaffold(appBar:AppBar(title:Text(group!['name']??'Class group')),body:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.lock_outline,color:_studentGreen,size:44),const SizedBox(height:12),Text(membership?['membership_status']=='pending'?'Your request is awaiting approval':'Join this group to view discussions'),if(membership?['membership_status']!='pending')FilledButton(onPressed:_join,child:const Text('Request to join'))])));
  return Scaffold(appBar:AppBar(title:Text(group!['name']??'Class group')),body:ListView(padding:const EdgeInsets.all(14),children:[
   if((group!['description']??'').toString().isNotEmpty)Text(group!['description'],style:const TextStyle(color:_studentMuted)),
   if(owner&&requests.isNotEmpty)Card(color:_studentPanel,child:ExpansionTile(title:Text('Membership requests ('+requests.length.toString()+')'),children:[for(final r in requests)ListTile(title:Text('Student '+r['user_id'].toString().substring(0,8)),trailing:Wrap(children:[IconButton(onPressed:()=>_approve(r['id'].toString(),true),icon:const Icon(Icons.check,color:_studentGreen)),IconButton(onPressed:()=>_approve(r['id'].toString(),false),icon:const Icon(Icons.close,color:Colors.redAccent))]))])),
   Card(color:_studentPanel,child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[TextField(controller:input,maxLines:3,decoration:const InputDecoration(hintText:'Share a class question or update')),DropdownButtonFormField<String>(initialValue:postType,items:const [DropdownMenuItem(value:'discussion',child:Text('Discussion')),DropdownMenuItem(value:'announcement',child:Text('Announcement'))],onChanged:(v){if(v!=null)postType=v;}),const SizedBox(height:8),FilledButton(onPressed:sending?null:_post,child:Text(sending?'Posting…':'Post to group'))]))),
   if(posts.isEmpty)const _StudentEmpty(title:'No discussions yet',detail:'Start the first useful conversation.'),
   for(final p in posts)Card(color:_studentPanel,child:ListTile(leading:Icon(p['post_type']=='announcement'?Icons.campaign_outlined:Icons.forum_outlined,color:_studentGreen),title:Text(p['body']??'',style:const TextStyle(height:1.4)),subtitle:Text((p['post_type']??'discussion').toString()+' · '+p['created_at'].toString(),style:const TextStyle(color:_studentMuted,fontSize:10))))
  ]));
 }
}

class AcademicCourseWorkspaceScreen extends StatefulWidget {final String courseId;const AcademicCourseWorkspaceScreen({super.key,required this.courseId});@override State<AcademicCourseWorkspaceScreen> createState()=>_AcademicCourseWorkspaceScreenState();}
class _AcademicCourseWorkspaceScreenState extends State<AcademicCourseWorkspaceScreen>{
 late Future<Map<String,dynamic>> data;Map<String,Map<String,dynamic>> progress={};
 @override void initState(){super.initState();data=_load();}
 Future<Map<String,dynamic>> _load()async{final c=await _studentDb.from('academic_courses').select('id,course_code,title,description,credit_units').eq('id',widget.courseId).eq('published',true).maybeSingle();if(c==null)throw Exception('This course is not published.');final r=await _studentDb.from('academic_course_resources').select('id,title,description,resource_type,external_url,storage_path').eq('course_id',widget.courseId).eq('published',true).order('sort_order');final rows=List<Map<String,dynamic>>.from(r);final user=_studentDb.auth.currentUser;progress={};if(user!=null&&rows.isNotEmpty){final p=await _studentDb.from('academic_learning_progress').select('resource_id,completed_at,last_opened_at').eq('user_id',user.id).inFilter('resource_id',rows.map((x)=>x['id'].toString()).toList());for(final x in p){progress[x['resource_id'].toString()]=Map<String,dynamic>.from(x);}}return {'course':Map<String,dynamic>.from(c),'resources':rows};}
 Future<void> _open(Map<String,dynamic> r)async{var url=(r['external_url']??'').toString();if(url.isEmpty&&(r['storage_path']??'').toString().isNotEmpty){final s=await _studentDb.storage.from('academic-resources').createSignedUrl(r['storage_path'],3600);url=s.signedUrl;}final uri=_safeAcademicUri(url);if(uri!=null&&await canLaunchUrl(uri)){await launchUrl(uri,mode:LaunchMode.externalApplication);final user=_studentDb.auth.currentUser;if(user!=null){final now=DateTime.now().toUtc().toIso8601String();await _studentDb.from('academic_learning_progress').upsert({'user_id':user.id,'resource_id':r['id'],'last_opened_at':now},{onConflict:'user_id,resource_id'});progress[r['id'].toString()]={'resource_id':r['id'],'completed_at':progress[r['id'].toString()]?['completed_at'],'last_opened_at':now};if(mounted)setState((){});}}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Course workspace')),body:FutureBuilder<Map<String,dynamic>>(future:data,builder:(context,s){if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_studentGreen));if(s.hasError)return _StudentEmpty(title:'Course unavailable',detail:s.error.toString());final c=s.data!['course'] as Map<String,dynamic>,rows=s.data!['resources'] as List<Map<String,dynamic>>;return ListView(padding:const EdgeInsets.all(16),children:[Text(c['course_code']??'',style:const TextStyle(color:_studentGold,fontWeight:FontWeight.w800)),Text(c['title']??'Course',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w900)),Text((c['credit_units']??'—').toString()+' credit units',style:const TextStyle(color:_studentMuted)),if((c['description']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Text(c['description'],style:const TextStyle(color:_studentMuted))),const SizedBox(height:14),const Text('Published learning resources',style:TextStyle(fontSize:19,fontWeight:FontWeight.w900)),if(rows.isEmpty)const _StudentEmpty(title:'No materials published yet',detail:'Verified course materials will appear here after approval.') else for(final r in rows)Card(color:_studentPanel,child:ListTile(leading:const Icon(Icons.menu_book_outlined,color:_studentGreen),title:Text(r['title']??'Resource'),subtitle:Text(r['resource_type']??'Learning material',style:const TextStyle(color:_studentMuted)),trailing:const Icon(Icons.open_in_new),onTap:()=>_open(r)))]);}));}
}
