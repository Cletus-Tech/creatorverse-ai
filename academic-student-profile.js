(function(){
'use strict';
var db=null,user=null,form=document.getElementById('profileForm'),statusBox=document.getElementById('profileStatus'),save=document.getElementById('saveProfile');
var ids=['institution','faculty','department','programme','level','term'],el={};ids.forEach(function(id){el[id]=document.getElementById(id)});
function status(message,kind){statusBox.textContent=message;statusBox.className='profile-status'+(kind?' '+kind:'')}
function options(select,rows,placeholder,current){select.textContent='';var first=document.createElement('option');first.value='';first.textContent=placeholder;select.appendChild(first);(rows||[]).forEach(function(r){var o=document.createElement('option');o.value=r.id;o.textContent=r.name||r.label||r.title||r.academic_year;select.appendChild(o)});select.value=current||''}
async function rows(table,filters,order){var q=db.from(table).select('*').eq('published',true);Object.keys(filters||{}).forEach(function(k){q=q.eq(k,filters[k])});if(order==='name')q=q.order('name');else if(order==='terms')q=q.order('academic_year').order('term_index');else q=q.order('sort_order');var r=await q;if(r.error)throw r.error;return r.data||[]}
async function loadFaculties(selected){var data=await rows('academic_faculties',{institution_id:el.institution.value},'sort');options(el.faculty,data,'Select faculty or school',selected)}
async function loadDepartments(selected){var data=await rows('academic_departments',{faculty_id:el.faculty.value},'sort');options(el.department,data,'Select department',selected)}
async function loadProgrammes(selected){var data=await rows('academic_programmes',{department_id:el.department.value},'sort');options(el.programme,data,'Select programme',selected)}
async function loadLevels(selected){var data=await rows('academic_programme_levels',{programme_id:el.programme.value},'sort');options(el.level,data,'Select level',selected)}
async function loadTerms(selected){var data=await rows('academic_terms',{institution_id:el.institution.value},'terms');window.__academicTerms=data;options(el.term,data,'Select current term',selected);syncTerm()}
function syncTerm(){var t=(window.__academicTerms||[]).find(function(x){return x.id===el.term.value});document.getElementById('academicYear').value=t&&t.academic_year||'';document.getElementById('semester').value=t&&t.name||''}
async function init(){
 db=window.CV_SB;if(!db){status('Academic service is not connected. Refresh the page and try again.');return}
 try{
  var session=await db.auth.getSession();user=session.data&&session.data.session&&session.data.session.user;
  if(!user){location.href='login.html?next='+encodeURIComponent('academic-student-profile.html');return}
  var [institutions,profile]=await Promise.all([
   rows('academic_institutions',{},'name'),
   db.from('academic_student_profiles').select('*').eq('user_id',user.id).maybeSingle()
  ]);
  if(profile.error)throw profile.error;
  options(el.institution,institutions,'Select institution',profile.data&&profile.data.institution_id);
  if(profile.data){
   var p=profile.data;
   if(p.institution_id){await loadFaculties(p.faculty_id);await loadTerms(p.academic_term_id)}
   if(p.faculty_id)await loadDepartments(p.department_id);
   if(p.department_id)await loadProgrammes(p.programme_id);
   if(p.programme_id)await loadLevels(p.programme_level_id);
   document.getElementById('matric').value=p.matric_number||'';
   document.getElementById('admission').value=p.admission_number||'';
   document.getElementById('studentStatus').value=p.student_status||'prospective';
   document.getElementById('studyMode').value=p.study_mode||'full_time';
   status('Verification: '+String(p.verification_status||'pending').toUpperCase()+(p.verification_notes?' · Admin note: '+p.verification_notes:''),p.verification_status==='verified'?'verified':p.verification_status==='rejected'?'rejected':'');
  }else status('Profile not submitted. Complete the fields below; an administrator will verify your details.');
  form.hidden=false;
 }catch(e){console.error(e);status('Could not load your academic profile: '+e.message)}
}
el.institution.addEventListener('change',async function(){try{await loadFaculties();options(el.department,[],'Select department');options(el.programme,[],'Select programme');options(el.level,[],'Select level');await loadTerms()}catch(e){status('Could not load institution structure: '+e.message)}});
el.faculty.addEventListener('change',async function(){try{await loadDepartments();options(el.programme,[],'Select programme');options(el.level,[],'Select level')}catch(e){status(e.message)}});
el.department.addEventListener('change',async function(){try{await loadProgrammes();options(el.level,[],'Select level')}catch(e){status(e.message)}});
el.programme.addEventListener('change',async function(){try{await loadLevels()}catch(e){status(e.message)}});
el.term.addEventListener('change',syncTerm);
form.addEventListener('submit',async function(e){
 e.preventDefault();if(!user)return;
 var missing=ids.some(function(id){return !el[id].value});if(missing){status('Complete every institution and academic-term selection before saving.');return}
 var term=(window.__academicTerms||[]).find(function(x){return x.id===el.term.value});if(!term){status('Choose a valid published academic term.');return}
 save.disabled=true;save.textContent='Saving…';
 try{
  var payload={user_id:user.id,institution_id:el.institution.value,faculty_id:el.faculty.value,department_id:el.department.value,programme_id:el.programme.value,programme_level_id:el.level.value,academic_term_id:el.term.value,academic_year:term.academic_year,semester:term.name,matric_number:document.getElementById('matric').value.trim()||null,admission_number:document.getElementById('admission').value.trim()||null,student_status:document.getElementById('studentStatus').value,study_mode:document.getElementById('studyMode').value};
  var r=await db.from('academic_student_profiles').upsert(payload,{onConflict:'user_id'}).select('verification_status,profile_completed').single();if(r.error)throw r.error;
  status('Profile saved · '+String(r.data.verification_status||'pending').toUpperCase()+'. An administrator must verify your current student details before official course registration and timetable access.',r.data.verification_status==='verified'?'verified':'');
 }catch(e){status('Could not save profile: '+e.message)}
 save.disabled=false;save.textContent='Save academic profile';
});
document.addEventListener('cv-ready',init);document.addEventListener('cv-sdk-error',function(){status('Supabase connection is unavailable.')});if(window.CV_SB)init();
})();