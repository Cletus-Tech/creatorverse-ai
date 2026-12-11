(function(){
'use strict';
var db=null,user=null,host=document.getElementById('timeList'),status=document.getElementById('timeStatus');
function empty(title,detail){host.textContent='';var d=document.createElement('div');d.className='time-empty';var b=document.createElement('strong');b.textContent=title;var p=document.createElement('p');p.textContent=detail;d.append(b,p);host.appendChild(d)}
function date(value){var d=new Date(value);return Number.isNaN(d.getTime())?'Date pending':d.toLocaleDateString('en-NG',{weekday:'short',day:'2-digit',month:'short',year:'numeric'})}
function time(value){var d=new Date(value);return Number.isNaN(d.getTime())?'':d.toLocaleTimeString('en-NG',{hour:'2-digit',minute:'2-digit'})}
async function load(){
 db=window.CV_SB;if(!db){status.textContent='Academic service unavailable.';empty('Could not connect','Refresh the page after the account service has loaded.');return}
 try{
  var s=await db.auth.getSession();user=s.data&&s.data.session&&s.data.session.user;if(!user){location.href='login.html?next='+encodeURIComponent('academic-timetable.html');return}
  var p=await db.from('academic_student_profiles').select('verification_status,profile_completed,student_status').eq('user_id',user.id).maybeSingle();if(p.error)throw p.error;
  if(!p.data||p.data.verification_status!=='verified'||!p.data.profile_completed||p.data.student_status!=='current'){status.textContent='Profile verification required.';empty('Timetable access is locked','Complete your academic profile and ask an administrator to verify your current student status.');return}
  var r=await db.from('academic_timetable_events').select('id,title,description,event_type,starts_at,ends_at,venue,room,lecturer_name,meeting_url,academic_courses(course_code,title)').eq('published',true).gte('ends_at',new Date().toISOString()).order('starts_at').limit(100);if(r.error)throw r.error;
  var rows=r.data||[];status.textContent=rows.length+' upcoming published event'+(rows.length===1?'':'s');
  host.textContent='';if(!rows.length){empty('No upcoming events','Your schedule is connected. Events will appear when the university administrator publishes your timetable.');return}
  rows.forEach(function(e){
   var card=document.createElement('article');card.className='time-card';var meta=document.createElement('div');meta.className='time-meta';var pill=document.createElement('span');pill.className='time-pill';pill.textContent=String(e.event_type||'lecture').toUpperCase();var dateText=document.createElement('span');dateText.textContent=date(e.starts_at);meta.append(pill,dateText);
   var h=document.createElement('h2');h.textContent=e.title;var p=document.createElement('p');var course=e.academic_courses&&e.academic_courses.course_code?e.academic_courses.course_code+' · ':'';p.textContent=course+time(e.starts_at)+' – '+time(e.ends_at)+' · '+[e.venue,e.room].filter(Boolean).join(' · ')+(e.lecturer_name?' · '+e.lecturer_name:'')+(e.description?'\n'+e.description:'');card.append(meta,h,p);
   if(e.meeting_url){try{var u=new URL(e.meeting_url);if(['https:','http:'].includes(u.protocol)){var a=document.createElement('a');a.className='time-link';a.href=u.href;a.target='_blank';a.rel='noopener noreferrer';a.textContent='Join online session ↗';card.appendChild(a)}}catch(_){}}
   host.appendChild(card);
  });
 }catch(e){console.error(e);status.textContent='Could not load timetable.';empty('Timetable unavailable',e.message)}
}
document.addEventListener('cv-ready',load);document.addEventListener('cv-sdk-error',function(){status.textContent='Supabase connection unavailable.'});if(window.CV_SB)load();
})();