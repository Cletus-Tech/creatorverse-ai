(function(){
'use strict';
var db=null,user=null,profile=null,courses=[],enrolments=[],selected=new Set(),host=document.getElementById('courseList'),status=document.getElementById('regStatus'),summary=document.getElementById('regSummary'),total=document.getElementById('creditTotal'),save=document.getElementById('saveRegistration');
function empty(title,detail){host.textContent='';var d=document.createElement('div');d.className='reg-empty';var b=document.createElement('strong');b.textContent=title;var p=document.createElement('p');p.textContent=detail;d.append(b,p);host.appendChild(d);summary.hidden=true}
function updateTotal(){var units=courses.filter(function(c){return selected.has(c.id)}).reduce(function(a,c){return a+Number(c.credit_units||0)},0);total.textContent=selected.size+' courses · '+units+' credit units'}
function render(){
 host.textContent='';if(!courses.length){empty('No published courses for this term','Your academic administrator has not published course offerings for your verified programme and term yet.');return}
 courses.forEach(function(c){var old=enrolments.find(function(e){return e.course_id===c.id}),done=old&&old.status==='completed',label=document.createElement('label');label.className='reg-card';var input=document.createElement('input');input.type='checkbox';input.checked=selected.has(c.id);input.disabled=!!done;input.addEventListener('change',function(){if(input.checked)selected.add(c.id);else selected.delete(c.id);updateTotal()});var body=document.createElement('span'),title=document.createElement('strong'),meta=document.createElement('small');title.textContent=c.course_code+' · '+c.title;meta.textContent=(done?'Completed · ':'')+(c.credit_units||'—')+' credit units'+(c.description?' · '+c.description:'');body.append(title,meta);label.append(input,body);host.appendChild(label)});
 summary.hidden=false;updateTotal();
}
async function load(){
 db=window.CV_SB;if(!db){status.textContent='Academic service is not connected.';empty('Service unavailable','Refresh the page after Supabase has loaded.');return}
 try{
  var s=await db.auth.getSession();user=s.data&&s.data.session&&s.data.session.user;if(!user){location.href='login.html?next='+encodeURIComponent('academic-course-registration.html');return}
  var p=await db.from('academic_student_profiles').select('institution_id,faculty_id,department_id,programme_id,programme_level_id,academic_term_id,academic_year,semester,verification_status,profile_completed,student_status').eq('user_id',user.id).maybeSingle();if(p.error)throw p.error;profile=p.data;
  if(!profile){status.textContent='Create your university profile first.';empty('Academic profile required','Complete your student profile before course registration.');return}
  if(profile.verification_status!=='verified'||!profile.profile_completed||profile.student_status!=='current'){status.textContent='Your profile must be verified as a currently enrolled student.';empty('Verification required','Complete your profile and ask an administrator to verify your current enrolment. Official course registration remains locked until then.');return}
  var [c,e]=await Promise.all([
   db.from('academic_courses').select('id,course_code,title,description,credit_units,department_id,programme_id,programme_level_id').eq('institution_id',profile.institution_id).eq('term_id',profile.academic_term_id).eq('published',true).eq('status','published').order('course_code'),
   db.from('academic_course_enrolments').select('id,course_id,status').eq('user_id',user.id).eq('term_id',profile.academic_term_id)
  ]);
  if(c.error)throw c.error;if(e.error)throw e.error;
  courses=(c.data||[]).filter(function(x){return(!x.department_id||x.department_id===profile.department_id)&&(!x.programme_id||x.programme_id===profile.programme_id)&&(!x.programme_level_id||x.programme_level_id===profile.programme_level_id)});
  enrolments=e.data||[];selected=new Set(enrolments.filter(function(x){return x.status==='registered'}).map(function(x){return x.course_id}));
  status.textContent=(profile.academic_year||'')+' · '+(profile.semester||'')+' · '+courses.length+' published course offerings';render();
 }catch(e){console.error(e);status.textContent='Could not load course registration.';empty('Registration unavailable',e.message)}
}
save.addEventListener('click',async function(){
 if(!user||!profile||save.disabled)return;save.disabled=true;save.textContent='Saving…';
 try{
  for(var c of courses){var old=enrolments.find(function(e){return e.course_id===c.id}),active=old&&old.status==='registered',done=old&&old.status==='completed';
   if(done)continue;
   if(selected.has(c.id)&&!active){if(old){var u=await db.from('academic_course_enrolments').update({status:'registered'}).eq('id',old.id);if(u.error)throw u.error}else{var n=await db.from('academic_course_enrolments').insert({user_id:user.id,course_id:c.id,term_id:profile.academic_term_id,status:'registered'});if(n.error)throw n.error}}
   if(!selected.has(c.id)&&active){var d=await db.from('academic_course_enrolments').update({status:'dropped'}).eq('id',old.id);if(d.error)throw d.error}
  }
  status.textContent='Course registration saved successfully.';await load();
 }catch(e){status.textContent='Could not save registration: '+e.message}
 save.disabled=false;save.textContent='Save registration';
});
document.addEventListener('cv-ready',load);document.addEventListener('cv-sdk-error',function(){status.textContent='Supabase connection unavailable.'});if(window.CV_SB)load();
})();