import 'dart:async';
// ignore_for_file: prefer_interpolation_to_compose_strings
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

final _studentDb = Supabase.instance.client;
const _studentPanel = Color(0xFFFFFFFF);
const _studentGreen = Color(0xFF046A38);
const _studentGold = Color(0xFFFFC72C);
const _studentMuted = Color(0xFF718078);

Uri? _safeAcademicUri(String value) {
  final uri = Uri.tryParse(value);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return null;
  return uri;
}

class _StudentEmpty extends StatelessWidget {
  final String title;
  final String detail;
  const _StudentEmpty({required this.title, required this.detail});
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(26),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.school_outlined, color: _studentGreen, size: 44),
        const SizedBox(height: 12),
        Text(title, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        Text(detail, textAlign: TextAlign.center,
          style: const TextStyle(color: _studentMuted, height: 1.5)),
      ]),
    ),
  );
}

class AcademicOverviewScreen extends StatefulWidget {
 const AcademicOverviewScreen({super.key});
 @override State<AcademicOverviewScreen> createState()=>_AcademicOverviewScreenState();
}
class _AcademicOverviewScreenState extends State<AcademicOverviewScreen>{
 late Future<Map<String,dynamic>> data;RealtimeChannel? channel;final TextEditingController searchController=TextEditingController();String searchTerm='';
 @override void initState(){super.initState();data=_load();final user=_studentDb.auth.currentUser;if(user!=null)channel=_studentDb.channel('academic-dashboard-${user.id}')
  .onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'academic_timetable_events',callback:(_)=>_refreshFromRealtime())
  .onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'academic_attendance_records',callback:(_)=>_refreshFromRealtime())
  .onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'academic_news',callback:(_)=>_refreshFromRealtime())
  .onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'academic_assessment_attempts',callback:(_)=>_refreshFromRealtime())
  .subscribe();
 }
 void _refreshFromRealtime(){if(mounted)setState(()=>data=_load());}
 @override void dispose(){final c=channel;if(c!=null)unawaited(c.unsubscribe());searchController.dispose();super.dispose();}
 Future<Map<String,dynamic>> _load() async {
  final user=_studentDb.auth.currentUser;if(user==null)throw Exception('Sign in to view your academic overview.');
  final profile=await _studentDb.from('academic_student_profiles')
   .select('matric_number,admission_number,academic_year,semester,academic_term_id,student_status,verification_status,profile_completed,academic_institutions(name),academic_departments(name),academic_programme_levels(name)')
   .eq('user_id',user.id).maybeSingle();
  final account=await _studentDb.from('profiles').select('full_name,avatar_url').eq('id',user.id).maybeSingle();
  final profileName=(account?['full_name']??'Student').toString();
  final taskRows=await _studentDb.from('academic_study_tasks').select('id,title,due_at,priority,completed_at').eq('user_id',user.id).order('due_at').limit(20);
  final attemptRows=await _studentDb.from('academic_assessment_attempts').select('id,score,max_score,status,started_at,proctoring_status,proctoring_violation_count,academic_assessments(title)').eq('user_id',user.id).order('started_at',ascending:false).limit(5);
  final recordRows=await _studentDb.from('academic_semester_records').select('gpa,total_units,grading_scale,verification_status,created_at').eq('user_id',user.id).eq('verification_status','verified').order('created_at',ascending:false).limit(1);
  final groupRows=await _studentDb.from('academic_class_group_members').select('id').eq('user_id',user.id).eq('membership_status','active');
  final attendanceRows=await _studentDb.from('academic_attendance_records').select('status').eq('user_id',user.id);
  final eligibleAttendance=List<Map<String,dynamic>>.from(attendanceRows).where((r)=>r['status']!='excused').toList();
  final presentCount=eligibleAttendance.where((r)=>r['status']=='present'||r['status']=='late').length;
  final attendancePercent=eligibleAttendance.isEmpty?null:(presentCount*100/eligibleAttendance.length).round();
  var enrolQuery=_studentDb.from('academic_course_enrolments').select('id,academic_courses(credit_units)').eq('user_id',user.id).eq('status','registered');
  if(profile?['academic_term_id']!=null)enrolQuery=enrolQuery.eq('term_id',profile!['academic_term_id']);
  final enrolRows=await enrolQuery;
  final credits=enrolRows.fold<double>(0,(sum,row){final course=row['academic_courses'];final units=course is Map?num.tryParse((course['credit_units']??0).toString())??0:0;return sum+units.toDouble();});
  final now=DateTime.now();final weekEnd=now.add(const Duration(days:7));
  final lectureRows=await _studentDb.from('academic_timetable_events').select('id,title,event_type,starts_at,ends_at,venue,room,academic_courses(course_code,title)').eq('published',true).gte('starts_at',now.toUtc().toIso8601String()).lte('starts_at',weekEnd.toUtc().toIso8601String()).order('starts_at').limit(20);
  final universityVerified=profile!=null&&profile['verification_status']=='verified'&&profile['profile_completed']==true&&profile['student_status']=='current';
  final audienceFilter=universityVerified?'audience.eq.all,audience.eq.prevarsity,audience.eq.university':'audience.eq.all,audience.eq.prevarsity';
  final newsRows=await _studentDb.from('academic_news').select('id,title,summary,image_url,source_name,published_at,news_type').eq('published',true).eq('verification_status','verified').or(audienceFilter).order('is_pinned',ascending:false).order('published_at',ascending:false).limit(4);
  return {
   'profile':profile,'name':profileName,'avatar':account?['avatar_url'],
   'tasks':List<Map<String,dynamic>>.from(taskRows).where((r)=>r['completed_at']==null).take(5).toList(),
   'attempts':List<Map<String,dynamic>>.from(attemptRows),
   'gpa':recordRows.isEmpty?null:recordRows.first,
   'groups':groupRows.length,'attendance':attendancePercent,'attendanceCount':eligibleAttendance.length,
   'credits':credits,'courseCount':enrolRows.length,
   'lectures':List<Map<String,dynamic>>.from(lectureRows),
   'news':List<Map<String,dynamic>>.from(newsRows),
  };
 }
 String _greeting(){final h=DateTime.now().hour;return h<12?'Good morning':h<17?'Good afternoon':'Good evening';}
 String _time(String? raw){final d=DateTime.tryParse(raw??'')?.toLocal();if(d==null)return 'Time pending';return '${d.hour.toString().padLeft(2,"0")}:${d.minute.toString().padLeft(2,"0")}';}
 String _dayLabel(DateTime d){const days=['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];return days[d.weekday-1];}
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:const Color(0xFFF5F8F6),appBar:AppBar(title:const Text('My academic dashboard'),backgroundColor:_studentGreen,foregroundColor:Colors.white),
  body:FutureBuilder<Map<String,dynamic>>(future:data,builder:(context,snapshot){
   if(snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator(color:_studentGreen));
   if(snapshot.hasError)return _StudentEmpty(title:'Dashboard unavailable',detail:snapshot.error.toString());
   final r=snapshot.data!,profile=r['profile'] as Map<String,dynamic>?,name=(r['name']??'Student').toString(),firstName=name.split(' ').first;
   final institution=profile?['academic_institutions'] is Map?(profile!['academic_institutions'] as Map)['name']?.toString()??'University portal':'University portal';
   final department=profile?['academic_departments'] is Map?(profile!['academic_departments'] as Map)['name']?.toString()??'':'';
   final level=profile?['academic_programme_levels'] is Map?(profile!['academic_programme_levels'] as Map)['name']?.toString()??'':'';
   final studentId=(profile?['matric_number']??profile?['admission_number']??'').toString();
   final lectures=r['lectures'] as List<Map<String,dynamic>>,news=r['news'] as List<Map<String,dynamic>>,tasks=r['tasks'] as List<Map<String,dynamic>>,attempts=r['attempts'] as List<Map<String,dynamic>>;
   final term=searchTerm.trim().toLowerCase();
   final visibleLectures=lectures.where((x)=>term.isEmpty||['title','venue','room','event_type'].any((k)=>(x[k]??'').toString().toLowerCase().contains(term))).toList();
   final visibleNews=news.where((x)=>term.isEmpty||['title','summary','source_name','news_type'].any((k)=>(x[k]??'').toString().toLowerCase().contains(term))).toList();
   final visibleTasks=tasks.where((x)=>term.isEmpty||['title','priority'].any((k)=>(x[k]??'').toString().toLowerCase().contains(term))).toList();
   final gpa=r['gpa'] as Map<String,dynamic>?;
   final gpaValue=gpa==null?'—':'${num.tryParse(gpa['gpa'].toString())?.toStringAsFixed(2)??gpa['gpa']}';
   final attendance=r['attendance']==null?'—':'${r['attendance']}%';
   final creditValue=(r['credits'] as num).toStringAsFixed((r['credits'] as num)%1==0?0:1);
   Widget stat(String value,String label,IconData icon)=>Container(padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(15),border:Border.all(color:const Color(0xFFE1EAE4))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,color:_studentGreen,size:18),const SizedBox(height:8),Text(value,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w900,color:Color(0xFF17251F))),Text(label,style:const TextStyle(fontSize:10,color:_studentMuted))]));
   Widget section(String title,String subtitle,Widget child)=>Container(margin:const EdgeInsets.only(top:16),padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(17),border:Border.all(color:const Color(0xFFE1EAE4))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontSize:15,fontWeight:FontWeight.w900,color:Color(0xFF17251F))),const SizedBox(height:3),Text(subtitle,style:const TextStyle(fontSize:10,color:_studentMuted)),const SizedBox(height:10),child]));
   return RefreshIndicator(color:_studentGreen,onRefresh:()async{setState(()=>data=_load());await data;},child:ListView(padding:const EdgeInsets.fromLTRB(15,13,15,30),children:[
    Container(padding:const EdgeInsets.all(17),decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),gradient:const LinearGradient(colors:[Color(0xFF046A38),Color(0xFF0B8750)])),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Row(children:[if(r['avatar']!=null&&r['avatar'].toString().startsWith('http'))CircleAvatar(radius:22,backgroundImage:NetworkImage(r['avatar']))else CircleAvatar(radius:22,backgroundColor:Colors.white24,child:Text(firstName.isNotEmpty?firstName[0].toUpperCase():'S',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900))),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${_greeting()}, ${firstName}',style:const TextStyle(color:Colors.white,fontSize:17,fontWeight:FontWeight.w900)),Text('$institution${department.isEmpty?'':' · '+department}${level.isEmpty?'':' · '+level}',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Color(0xFFE4F2E9),fontSize:10)),if(studentId.isNotEmpty)Text('Student ID: $studentId',style:const TextStyle(color:Color(0xFFFFE28A),fontSize:9))]))]),
     const SizedBox(height:14),TextField(controller:searchController,onChanged:(v)=>setState(()=>searchTerm=v),style:const TextStyle(color:Colors.white,fontSize:11),decoration:InputDecoration(prefixIcon:const Icon(Icons.search,color:Colors.white70,size:17),hintText:'Search your lectures, news and tasks',hintStyle:const TextStyle(color:Colors.white70,fontSize:11),filled:true,fillColor:Colors.white.withValues(alpha:.14),contentPadding:const EdgeInsets.symmetric(vertical:10),border:OutlineInputBorder(borderRadius:BorderRadius.circular(11),borderSide:BorderSide.none),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(11),borderSide:BorderSide.none))),
    ])),
    if(profile==null||profile['verification_status']!='verified'||profile['profile_completed']!=true)Container(margin:const EdgeInsets.only(top:12),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:const Color(0xFFFFF4D2),borderRadius:BorderRadius.circular(12)),child:const Text('Complete your university profile and wait for administrator verification to unlock your official timetable, course registration and university assessments.',style:TextStyle(color:Color(0xFF765A14),fontSize:11,height:1.4))),
    const SizedBox(height:14),
    GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,mainAxisSpacing:9,crossAxisSpacing:9,childAspectRatio:1.8,children:[
     stat(gpaValue,'Verified GPA',Icons.star_rounded),
     stat(attendance,'Attendance',Icons.fact_check_outlined),
     stat(creditValue,'Registered credits',Icons.menu_book_outlined),
     stat((r['groups']??0).toString(),'Active groups',Icons.groups_2_outlined),
    ]),
    section('Upcoming lectures','Your published timetable for the next seven days',visibleLectures.isEmpty?const Text('No matching upcoming lectures were found.',style:TextStyle(color:_studentMuted,fontSize:11)):Column(children:visibleLectures.take(3).map((event){final d=DateTime.tryParse((event['starts_at']??'').toString())?.toLocal();final course=event['academic_courses'] is Map?(event['academic_courses'] as Map)['course_code']?.toString()??'':'';return Container(margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.all(11),decoration:BoxDecoration(color:const Color(0xFFF7FAF8),borderRadius:BorderRadius.circular(12),border:Border.all(color:const Color(0xFFE5ECE7))),child:Row(children:[Container(width:48,height:48,decoration:BoxDecoration(color:const Color(0xFFEAF5ED),borderRadius:BorderRadius.circular(11)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text(d==null?'--':_dayLabel(d),style:const TextStyle(color:_studentGreen,fontSize:9,fontWeight:FontWeight.w900)),Text(d==null?'--':d.day.toString(),style:const TextStyle(color:_studentGreen,fontSize:17,fontWeight:FontWeight.w900))])),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(event['title']??'Academic lecture',style:const TextStyle(fontSize:12,fontWeight:FontWeight.w900,color:Color(0xFF17251F))),const SizedBox(height:3),Text('${course.isEmpty?'':'$course · '}${_time(event['starts_at']?.toString())} · ${event['venue']??event['room']??'Venue pending'}',style:const TextStyle(color:_studentMuted,fontSize:9))])),const Icon(Icons.chevron_right,color:_studentGreen)]));}).toList())),
    section(
      'Weekly schedule',
      'Your next five days at a glance',
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(5, (i) {
            final day = DateTime.now().add(Duration(days: i));
            final count = visibleLectures.where((event) {
              final eventDay = DateTime.tryParse((event['starts_at'] ?? '').toString())?.toLocal();
              return eventDay != null && eventDay.year == day.year &&
                  eventDay.month == day.month && eventDay.day == day.day;
            }).length;
            return Container(
              width: 67,
              margin: const EdgeInsets.only(right: 7),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: i == 0 ? _studentGreen : const Color(0xFFF3F7F4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE3EBE5)),
              ),
              child: Column(
                children: [
                  Text(_dayLabel(day), style: TextStyle(
                    color: i == 0 ? Colors.white : _studentMuted,
                    fontSize: 9, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  Text(day.day.toString(), style: TextStyle(
                    color: i == 0 ? Colors.white : const Color(0xFF17251F),
                    fontSize: 17, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text('$count class${count == 1 ? '' : 'es'}', style: TextStyle(
                    color: i == 0 ? Colors.white70 : _studentMuted, fontSize: 8)),
                ],
              ),
            );
          }),
        ),
      ),
    ),
    section('Campus news & updates','Verified admission, examination and university notices',visibleNews.isEmpty?const Text('No matching verified news was found.',style:TextStyle(color:_studentMuted,fontSize:11)):Column(children:visibleNews.map((item)=>Container(margin:const EdgeInsets.only(bottom:9),child:Row(children:[if(item['image_url']!=null&&item['image_url'].toString().isNotEmpty)ClipRRect(borderRadius:BorderRadius.circular(9),child:SizedBox(width:70,height:58,child:Image.network(item['image_url'],fit:BoxFit.cover,errorBuilder:(_,__,___)=>Container(width:70,height:58,color:const Color(0xFFEAF5ED),child:const Icon(Icons.newspaper,color:_studentGreen)))))else Container(width:70,height:58,decoration:BoxDecoration(color:const Color(0xFFEAF5ED),borderRadius:BorderRadius.circular(9)),child:const Icon(Icons.newspaper,color:_studentGreen)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(item['title']??'Academic update',maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,fontWeight:FontWeight.w900,color:Color(0xFF17251F))),const SizedBox(height:3),Text('${item['source_name']??item['news_type']??'Academic notice'} · ${item['published_at']??''}',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:8,color:_studentMuted))]))]))).toList())),
    section('Upcoming study tasks','Your next revision sessions and deadlines',visibleTasks.isEmpty?const Text('No matching pending tasks were found.',style:TextStyle(color:_studentMuted,fontSize:11)):Column(children:visibleTasks.map((task)=>ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.menu_book_outlined,color:_studentGreen),title:Text(task['title']??'Study task',style:const TextStyle(fontSize:11,fontWeight:FontWeight.w800)),subtitle:Text('${task['priority']??'normal'} · ${task['due_at']??'No due date'}',style:const TextStyle(fontSize:9,color:_studentMuted)))).toList())),
    section('Recent assessments','Your latest practice and examination activity',attempts.isEmpty?const Text('Your assessment results will appear here after an attempt.',style:TextStyle(color:_studentMuted,fontSize:11)):Column(children:attempts.map((a)=>ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.assignment_turned_in_outlined,color:_studentGreen),title:Text(a['academic_assessments'] is Map?(a['academic_assessments'] as Map)['title']?.toString()??'Assessment':'Assessment',style:const TextStyle(fontSize:11,fontWeight:FontWeight.w800)),subtitle:Text('${a['status']} · ${a['score']??'—'} / ${a['max_score']??'—'} · ${a['proctoring_status']??''}',style:const TextStyle(fontSize:9,color:_studentMuted)))).toList())),
   ]));
  }),
 );
}
class AcademicRecordsScreen extends StatefulWidget {
  const AcademicRecordsScreen({super.key});
  @override
  State<AcademicRecordsScreen> createState() => _AcademicRecordsScreenState();
}
class _AcademicRecordsScreenState extends State<AcademicRecordsScreen> {
  late Future<List<Map<String, dynamic>>> records;
  @override
  void initState() { super.initState(); records = _load(); }
  Future<List<Map<String, dynamic>>> _load() async {
    final user = _studentDb.auth.currentUser;
    if (user == null) throw Exception('Sign in to view private records.');
    final result = await _studentDb.from('academic_semester_records')
      .select('id,title,gpa,total_units,grading_scale,verification_status,created_at,academic_semester_record_courses(id,course_code,course_title,credit_units,grade,grade_point)')
      .eq('user_id', user.id).order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(result);
  }
  Future<void> _refresh() async { setState(() { records = _load(); }); await records; }
  Future<void> _newRecord() async {
    final user = _studentDb.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in to save academic records.')));
      return;
    }
    final title = TextEditingController();
    String scale = '5';
    final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('New semester record'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, decoration: const InputDecoration(labelText: 'Semester title', hintText: '200 Level · First Semester')),
        DropdownButtonFormField<String>(
          initialValue: scale,
          decoration: const InputDecoration(labelText: 'Grading scale'),
          items: const [
            DropdownMenuItem(value: '5', child: Text('5-point scale')),
            DropdownMenuItem(value: '4', child: Text('4-point scale')),
          ],
          onChanged: (value) { if (value != null) scale = value; },
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Create')),
      ],
    ));
    if (confirmed == true && title.text.trim().length >= 2) {
      try {
        await _studentDb.from('academic_semester_records').insert({
          'user_id': user.id, 'title': title.text.trim(), 'grading_scale': int.parse(scale),
          'gpa': 0, 'total_units': 0, 'record_origin': 'self_reported',
          'verification_status': 'unverified',
        });
        await _refresh();
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not create record: ' + error.toString())));
      }
    }
    title.dispose();
  }
  double _gradePoint(String grade, int scale) {
    final points = scale == 4
      ? {'A': 4.0, 'B': 3.0, 'C': 2.0, 'D': 1.0, 'E': 0.0, 'F': 0.0}
      : {'A': 5.0, 'B': 4.0, 'C': 3.0, 'D': 2.0, 'E': 1.0, 'F': 0.0};
    return points[grade] ?? 0;
  }
  Future<void> _recalculate(String recordId) async {
    final rows = await _studentDb.from('academic_semester_record_courses')
      .select('credit_units,grade_point').eq('record_id', recordId);
    double weighted = 0, units = 0;
    for (final row in rows) {
      final credit = (row['credit_units'] as num).toDouble();
      weighted += credit * (row['grade_point'] as num).toDouble();
      units += credit;
    }
    await _studentDb.from('academic_semester_records').update({
      'total_units': units, 'gpa': units == 0 ? 0 : weighted / units,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', recordId);
  }
  Future<void> _addCourse(Map<String, dynamic> record) async {
    final code = TextEditingController(), title = TextEditingController(), units = TextEditingController(text: '3');
    final scale = (record['grading_scale'] as num).toInt();
    String grade = 'A';
    final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Add course result'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: code, decoration: const InputDecoration(labelText: 'Course code')),
        TextField(controller: title, decoration: const InputDecoration(labelText: 'Course title')),
        TextField(controller: units, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Credit units')),
        DropdownButtonFormField<String>(
          initialValue: grade,
          decoration: const InputDecoration(labelText: 'Grade'),
          items: ['A', 'B', 'C', 'D', 'E', 'F'].where((value) => scale == 5 || value != 'E')
            .map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
          onChanged: (value) { if (value != null) grade = value; },
        ),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Add course')),
      ],
    ));
    if (confirmed == true && code.text.trim().isNotEmpty && title.text.trim().isNotEmpty) {
      final credit = double.tryParse(units.text);
      if (credit == null || credit <= 0) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter valid credit units.')));
      } else {
        try {
          await _studentDb.from('academic_semester_record_courses').insert({
            'record_id': record['id'], 'course_code': code.text.trim().toUpperCase(),
            'course_title': title.text.trim(), 'credit_units': credit,
            'grade': grade, 'grade_point': _gradePoint(grade, scale),
          });
          await _recalculate(record['id'].toString());
          await _refresh();
        } catch (error) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not add course: ' + error.toString())));
        }
      }
    }
    code.dispose(); title.dispose(); units.dispose();
  }
  Future<void> _deleteRecord(String id) async {
    try {
      await _studentDb.from('academic_semester_records').delete().eq('id', id);
      await _refresh();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not delete record: ' + error.toString())));
    }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Academic records'), actions: [
      IconButton(onPressed: _newRecord, icon: const Icon(Icons.add)),
    ]),
    body: FutureBuilder<List<Map<String, dynamic>>>(future: records, builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator(color: _studentGreen));
      if (snapshot.hasError) return _StudentEmpty(title: 'Records unavailable', detail: snapshot.error.toString());
      final rows = snapshot.data ?? [];
      double weighted = 0, credits = 0;
      for (final row in rows) {
        final units = (row['total_units'] as num).toDouble();
        weighted += (row['gpa'] as num).toDouble() / (row['grading_scale'] as num).toDouble() * 5 * units;
        credits += units;
      }
      return RefreshIndicator(onRefresh: _refresh, child: ListView(padding: const EdgeInsets.all(15), children: [
        Card(color: _studentPanel, child: Padding(padding: const EdgeInsets.all(16), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('OVERALL CGPA · NORMALISED TO 5-POINT SCALE', style: TextStyle(color: _studentMuted, fontSize: 10)),
            Text(credits == 0 ? '—' : (weighted / credits).toStringAsFixed(2),
              style: const TextStyle(color: _studentGreen, fontSize: 32, fontWeight: FontWeight.w900)),
          ],
        ))),
        if (rows.isEmpty)
          const _StudentEmpty(title: 'No semester records yet', detail: 'Create a semester record, then add your courses and grades.')
        else
          for (final record in rows)
            Card(color: _studentPanel, child: ExpansionTile(
              title: Text(record['title'] ?? 'Semester', style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text((record['gpa'] as num).toStringAsFixed(2) + ' / ' +
                record['grading_scale'].toString() + ' GPA · ' + record['total_units'].toString() +
                ' units · ' + record['verification_status'].toString(),
                style: const TextStyle(color: _studentMuted, fontSize: 11)),
              children: [
                for (final course in (record['academic_semester_record_courses'] as List? ?? []))
                  ListTile(dense: true,
                    title: Text(course['course_code'].toString() + ' · ' + course['course_title'].toString()),
                    subtitle: Text(course['credit_units'].toString() + ' units · Grade ' + course['grade'].toString()),
                    trailing: IconButton(
                      onPressed: () async {
                        await _studentDb.from('academic_semester_record_courses').delete().eq('id', course['id']);
                        await _recalculate(record['id'].toString());
                        await _refresh();
                      },
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                    ),
                  ),
                Align(alignment: Alignment.centerLeft, child: TextButton.icon(
                  onPressed: () => _addCourse(record), icon: const Icon(Icons.add), label: const Text('Add course'))),
                TextButton(onPressed: () => _deleteRecord(record['id'].toString()),
                  child: const Text('Delete semester record', style: TextStyle(color: Colors.redAccent))),
              ],
            )),
      ]));
    }),
  );
}

class AcademicLibraryScreen extends StatefulWidget {
  const AcademicLibraryScreen({super.key});
  @override
  State<AcademicLibraryScreen> createState() => _AcademicLibraryScreenState();
}
class _AcademicLibraryScreenState extends State<AcademicLibraryScreen> {
  late Future<List<Map<String, dynamic>>> resources;
  @override
  void initState() { super.initState(); resources = _load(); }
  Future<List<Map<String, dynamic>>> _load() async {
    final courseRows = await _studentDb.from('academic_course_resources')
      .select('id,title,description,resource_type,external_url,storage_path').eq('published', true).limit(100);
    final examRows = await _studentDb.from('academic_exam_resources')
      .select('id,title,description,resource_type,external_url,storage_path').eq('published', true).limit(100);
    return [
      ...List<Map<String, dynamic>>.from(courseRows).map((row) => {...row, 'source': 'Course resource'}),
      ...List<Map<String, dynamic>>.from(examRows).map((row) => {...row, 'source': 'Examination resource'}),
    ];
  }
  Future<void> _open(Map<String, dynamic> resource) async {
    var url = (resource['external_url'] ?? '').toString();
    if (url.isEmpty && (resource['storage_path'] ?? '').toString().isNotEmpty) {
      url = await _studentDb.storage.from('academic-resources').createSignedUrl(resource['storage_path'], 3600);
    }
    final uri = _safeAcademicUri(url);
    if (uri != null && await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Academic library')),
    body: FutureBuilder<List<Map<String, dynamic>>>(future: resources, builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator(color: _studentGreen));
      if (snapshot.hasError) return const _StudentEmpty(title: 'Library unavailable', detail: 'Please try again later.');
      final rows = snapshot.data ?? [];
      if (rows.isEmpty) {
        return const _StudentEmpty(title: 'No materials published yet',
          detail: 'Verified notes, videos and past questions will appear here after approval.');
      }
      return RefreshIndicator(onRefresh: () async { setState(() { resources = _load(); }); await resources; },
        child: ListView(padding: const EdgeInsets.all(14), children: [
          for (final resource in rows)
            Card(color: _studentPanel, child: ListTile(
              leading: const Icon(Icons.menu_book_outlined, color: _studentGreen),
              title: Text(resource['title'] ?? 'Learning material', style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(resource['source'].toString() + ' · ' +
                (resource['resource_type'] ?? 'resource').toString().replaceAll('_', ' '),
                style: const TextStyle(color: _studentMuted, fontSize: 11)),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => _open(resource),
            )),
        ]));
    }),
  );
}

class AcademicGroupsScreen extends StatefulWidget {
  const AcademicGroupsScreen({super.key});
  @override
  State<AcademicGroupsScreen> createState() => _AcademicGroupsScreenState();
}
class _AcademicGroupsScreenState extends State<AcademicGroupsScreen> {
  late Future<List<Map<String, dynamic>>> groups;
  List<Map<String, dynamic>> courses = [];
  @override
  void initState() { super.initState(); groups = _load(); _loadCourses(); }
  Future<void> _loadCourses() async {
    try {
      final result = await _studentDb.from('academic_courses').select('id,course_code,title')
        .eq('published', true).eq('status', 'published').order('course_code');
      courses = List<Map<String, dynamic>>.from(result);
      if (mounted) setState(() {});
    } catch (_) {}
  }
  Future<List<Map<String, dynamic>>> _load() async {
    final result = await _studentDb.from('academic_class_groups')
      .select('id,name,description,creator_id,academic_courses(course_code,title)')
      .eq('visibility', 'public').eq('status', 'active')
      .order('created_at', ascending: false).limit(80);
    return List<Map<String, dynamic>>.from(result);
  }
  Future<void> _refresh() async { setState(() { groups = _load(); }); await groups; }
  Future<void> _create() async {
    final user = _studentDb.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in to create a group.')));
      return;
    }
    if (courses.isEmpty) { await _loadCourses(); }
    if (!mounted) return;
    final name = TextEditingController(), description = TextEditingController();
    String? courseId;
    final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Create class group'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Group name')),
        TextField(controller: description, decoration: const InputDecoration(labelText: 'Description')),
        const SizedBox(height: 10),
        DropdownButtonFormField<String?>(
          initialValue: courseId,
          decoration: const InputDecoration(labelText: 'Related course (optional)'),
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('General academic group')),
            ...courses.map((course) => DropdownMenuItem<String?>(
              value: course['id'].toString(),
              child: Text(course['course_code'].toString() + ' · ' + course['title'].toString(),
                overflow: TextOverflow.ellipsis),
            )),
          ],
          onChanged: (value) { courseId = value; },
        ),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Create')),
      ],
    ));
    if (confirmed == true && name.text.trim().length >= 3) {
      try {
        final group = await _studentDb.from('academic_class_groups').insert({
          'creator_id': user.id, 'name': name.text.trim(),
          'description': description.text.trim().isEmpty ? null : description.text.trim(),
          'course_id': courseId, 'visibility': 'public',
        }).select('id').single();
        try {
          await _studentDb.from('academic_class_group_members').insert({
            'group_id': group['id'], 'user_id': user.id, 'member_role': 'owner',
            'membership_status': 'active', 'joined_at': DateTime.now().toUtc().toIso8601String(),
          });
        } catch (error) {
          await _studentDb.from('academic_class_groups').delete().eq('id', group['id']);
          rethrow;
        }
        await _refresh();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not create group: ' + error.toString())));
        }
      }
    }
    name.dispose(); description.dispose();
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Class groups'), actions: [
      IconButton(onPressed: _create, icon: const Icon(Icons.add)),
    ]),
    body: FutureBuilder<List<Map<String, dynamic>>>(future: groups, builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator(color: _studentGreen));
      if (snapshot.hasError) return _StudentEmpty(title: 'Groups unavailable', detail: snapshot.error.toString());
      final rows = snapshot.data ?? [];
      if (rows.isEmpty) {
        return const _StudentEmpty(title: 'No public study groups yet',
          detail: 'Create a study group and invite classmates to request membership.');
      }
      return RefreshIndicator(onRefresh: _refresh, child: ListView(padding: const EdgeInsets.all(14), children: [
        for (final group in rows)
          Card(color: _studentPanel, child: ListTile(
            leading: const CircleAvatar(backgroundColor: Color(0x2220B889),
              child: Icon(Icons.groups, color: _studentGreen)),
            title: Text(group['name'] ?? 'Study group', style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(
              ((group['academic_courses'] is Map)
                ? (group['academic_courses'] as Map)['course_code'].toString() + ' · '
                : '') + (group['description'] ?? 'Academic study group'),
              style: const TextStyle(color: _studentMuted)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => AcademicGroupScreen(groupId: group['id'].toString()),
            )).then((_) => _refresh()),
          )),
      ]));
    }),
  );
}

class AcademicGroupScreen extends StatefulWidget {
  final String groupId;
  const AcademicGroupScreen({super.key, required this.groupId});
  @override
  State<AcademicGroupScreen> createState() => _AcademicGroupScreenState();
}
class _AcademicGroupScreenState extends State<AcademicGroupScreen> {
  Map<String, dynamic>? group, membership;
  List<Map<String, dynamic>> posts = [], requests = [];
  bool loading = true, sending = false;
  final input = TextEditingController();
  String postType = 'discussion';
  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { input.dispose(); super.dispose(); }
  Future<void> _load() async {
    try {
      final user = _studentDb.auth.currentUser;
      if (user == null) throw Exception('Sign in to open a class group.');
      final groupRow = await _studentDb.from('academic_class_groups')
        .select('id,name,description,creator_id').eq('id', widget.groupId).maybeSingle();
      if (groupRow == null) throw Exception('This group is unavailable.');
      group = Map<String, dynamic>.from(groupRow);
      final memberRow = await _studentDb.from('academic_class_group_members')
        .select('id,member_role,membership_status').eq('group_id', widget.groupId)
        .eq('user_id', user.id).maybeSingle();
      membership = memberRow == null ? null : Map<String, dynamic>.from(memberRow);
      if (membership?['membership_status'] == 'active') {
        final postRows = await _studentDb.from('academic_class_group_posts')
          .select('id,author_id,post_type,body,created_at').eq('group_id', widget.groupId)
          .order('created_at', ascending: false).limit(80);
        posts = List<Map<String, dynamic>>.from(postRows);
        if (group!['creator_id'] == user.id) {
          final requestRows = await _studentDb.from('academic_class_group_members')
            .select('id,user_id,requested_at').eq('group_id', widget.groupId)
            .eq('membership_status', 'pending');
          requests = List<Map<String, dynamic>>.from(requestRows);
        }
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
    if (mounted) setState(() { loading = false; });
  }
  Future<void> _join() async {
    final user = _studentDb.auth.currentUser;
    if (user == null) return;
    try {
      await _studentDb.from('academic_class_group_members').insert({
        'group_id': widget.groupId, 'user_id': user.id,
        'member_role': 'member', 'membership_status': 'pending',
      });
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not request access: ' + error.toString())));
      }
    }
  }
  Future<void> _post() async {
    final user = _studentDb.auth.currentUser;
    if (user == null || input.text.trim().isEmpty) return;
    setState(() { sending = true; });
    try {
      await _studentDb.from('academic_class_group_posts').insert({
        'group_id': widget.groupId, 'author_id': user.id,
        'post_type': postType, 'body': input.text.trim(),
      });
      input.clear();
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not post: ' + error.toString())));
      }
    }
    if (mounted) setState(() { sending = false; });
  }
  Future<void> _approve(String id, bool approve) async {
    try {
      await _studentDb.from('academic_class_group_members').update({
        'membership_status': approve ? 'active' : 'declined',
        'joined_at': approve ? DateTime.now().toUtc().toIso8601String() : null,
      }).eq('id', id);
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update membership: ' + error.toString())));
      }
    }
  }
  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(appBar: AppBar(title: const Text('Class group')),
        body: const Center(child: CircularProgressIndicator(color: _studentGreen)));
    }
    if (group == null) {
      return Scaffold(appBar: AppBar(title: const Text('Class group')),
        body: const _StudentEmpty(title: 'Group unavailable', detail: 'This group could not be opened.'));
    }
    final user = _studentDb.auth.currentUser;
    final owner = user != null && group!['creator_id'] == user.id;
    final active = membership?['membership_status'] == 'active';
    if (!active) {
      final pending = membership?['membership_status'] == 'pending';
      return Scaffold(
        appBar: AppBar(title: Text(group!['name'] ?? 'Class group')),
        body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.lock_outline, color: _studentGreen, size: 44),
          const SizedBox(height: 12),
          Text(pending ? 'Your request is awaiting approval' : 'Join this group to view discussions'),
          if (!pending) FilledButton(onPressed: _join, child: const Text('Request to join')),
        ])),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(group!['name'] ?? 'Class group'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
      body: RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(14), children: [
        if ((group!['description'] ?? '').toString().isNotEmpty)
          Text(group!['description'], style: const TextStyle(color: _studentMuted)),
        if (owner && requests.isNotEmpty)
          Card(color: _studentPanel, child: ExpansionTile(
            title: Text('Membership requests (' + requests.length.toString() + ')'),
            children: [
              for (final request in requests)
                ListTile(
                  title: Text('Student ' + request['user_id'].toString().substring(0, 8)),
                  trailing: Wrap(children: [
                    IconButton(onPressed: () => _approve(request['id'].toString(), true),
                      icon: const Icon(Icons.check, color: _studentGreen)),
                    IconButton(onPressed: () => _approve(request['id'].toString(), false),
                      icon: const Icon(Icons.close, color: Colors.redAccent)),
                  ]),
                ),
            ],
          )),
        Card(color: _studentPanel, child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
          TextField(controller: input, maxLines: 3,
            decoration: const InputDecoration(hintText: 'Share a class question or update')),
          DropdownButtonFormField<String>(
            initialValue: postType,
            items: const [
              DropdownMenuItem(value: 'discussion', child: Text('Discussion')),
              DropdownMenuItem(value: 'announcement', child: Text('Announcement')),
            ],
            onChanged: (value) { if (value != null) postType = value; },
          ),
          const SizedBox(height: 8),
          FilledButton(onPressed: sending ? null : _post,
            child: Text(sending ? 'Posting…' : 'Post to group')),
        ]))),
        if (posts.isEmpty)
          const _StudentEmpty(title: 'No discussions yet', detail: 'Start the first useful conversation.'),
        for (final post in posts)
          Card(color: _studentPanel, child: ListTile(
            leading: Icon(post['post_type'] == 'announcement' ? Icons.campaign_outlined : Icons.forum_outlined,
              color: _studentGreen),
            title: Text(post['body'] ?? '', style: const TextStyle(height: 1.4)),
            subtitle: Text(post['post_type'].toString() + ' · ' + post['created_at'].toString(),
              style: const TextStyle(color: _studentMuted, fontSize: 10)),
          )),
      ])),
    );
  }
}

class AcademicCourseWorkspaceScreen extends StatefulWidget {
  final String courseId;
  const AcademicCourseWorkspaceScreen({super.key, required this.courseId});
  @override
  State<AcademicCourseWorkspaceScreen> createState() => _AcademicCourseWorkspaceScreenState();
}
class _AcademicCourseWorkspaceScreenState extends State<AcademicCourseWorkspaceScreen> {
  late Future<Map<String, dynamic>> data;
  @override
  void initState() { super.initState(); data = _load(); }
  Future<Map<String, dynamic>> _load() async {
    final course = await _studentDb.from('academic_courses')
      .select('id,course_code,title,description,credit_units')
      .eq('id', widget.courseId).eq('published', true).maybeSingle();
    if (course == null) throw Exception('This course is not published.');
    final resources = await _studentDb.from('academic_course_resources')
      .select('id,title,description,resource_type,external_url,storage_path')
      .eq('course_id', widget.courseId).eq('published', true).order('sort_order');
    return {
      'course': Map<String, dynamic>.from(course),
      'resources': List<Map<String, dynamic>>.from(resources),
    };
  }
  Future<void> _open(Map<String, dynamic> resource) async {
    var url = (resource['external_url'] ?? '').toString();
    if (url.isEmpty && (resource['storage_path'] ?? '').toString().isNotEmpty) {
      url = await _studentDb.storage.from('academic-resources')
        .createSignedUrl(resource['storage_path'], 3600);
    }
    final uri = _safeAcademicUri(url);
    if (uri != null && await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Course workspace')),
    body: FutureBuilder<Map<String, dynamic>>(future: data, builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator(color: _studentGreen));
      if (snapshot.hasError) return _StudentEmpty(title: 'Course unavailable', detail: snapshot.error.toString());
      final course = snapshot.data!['course'] as Map<String, dynamic>;
      final rows = snapshot.data!['resources'] as List<Map<String, dynamic>>;
      return ListView(padding: const EdgeInsets.all(16), children: [
        Text(course['course_code'] ?? '', style: const TextStyle(color: _studentGold, fontWeight: FontWeight.w800)),
        Text(course['title'] ?? 'Course', style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
        Text((course['credit_units'] ?? '—').toString() + ' credit units', style: const TextStyle(color: _studentMuted)),
        if ((course['description'] ?? '').toString().isNotEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(course['description'], style: const TextStyle(color: _studentMuted))),
        const SizedBox(height: 14),
        const Text('Published learning resources', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
        if (rows.isEmpty)
          const _StudentEmpty(title: 'No materials published yet', detail: 'Verified course materials will appear here after approval.')
        else
          for (final resource in rows)
            Card(color: _studentPanel, child: ListTile(
              leading: const Icon(Icons.menu_book_outlined, color: _studentGreen),
              title: Text(resource['title'] ?? 'Resource'),
              subtitle: Text(resource['resource_type'] ?? 'Learning material', style: const TextStyle(color: _studentMuted)),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => _open(resource),
            )),
      ]);
    }),
  );
}
