(function(){
'use strict';
var db=window.CV_SB,form=document.getElementById('academicProfileForm'),message=document.getElementById('profileMessage'),save=document.getElementById('saveProfile');
var fields={institution:document.getElementById('institution'),faculty:document.getElementById('faculty'),department:document.getElementById('department'),programme:document.getElementById('programme'),level:document.getElementById('level')};
function say(text,error){message.textContent=text;message.className='profile-message'+(error?' error':'');}
function fill(select,rows,placeholder,selected){select.textContent='';var first=document.createElement('option');first.value='';first.textContent=placeholder;select.appendChild(first);rows.forEach(function(r){var o=document.createElement('option');o.value=r.id;o.textContent=r.name||r.label||r.title;select.appendChild(o);});select.disabled=!rows.length;if(selected&&rows.some(function(r){return r.id===selected;}))select.value=selected;}
async function getRows(table,field,id){var q=db.from(table).select('*').eq('published',true);if(field&&id)q=q.eq(field,id);q=q.order(table==='academic_institutions'?'name':'sort_order');var r=await q;if(r.error)throw r.error;return r.data||[];}
async function loadChildren(key,table,field,id,placeholder){var rows=id?await getRows(table,field,id):[];fill(fields[key],rows,placeholder);return rows;}
async function loadProfile(){
 if(!db){say('The academic database connection is unavailable. Refresh and try again.',true);return;}
 var auth=await db.auth.getUser(),user=auth.data&&auth.data.user;if(!user){say('Please sign in to set up your academic profile.',true);return;}
 try{
  var result=await Promise.all([getRows('academic_institutions'),db.from('academic_student_profiles').select('*').eq('user_id',user.id).maybeSingle()]);
  var p=result[1].data;if(result[1].error)throw result[1].error;
  fill(fields.institution,result[0],'Choose your verified institution',p&&p.institution_id);
  if(p&&p.institution_id){await loadChildren('faculty','academic_faculties','institution_id',p.institution_id,'Choose faculty');fields.faculty.value=p.faculty_id||'';}
  if(p&&p.faculty_id){await loadChildren('department','academic_departments','faculty_id',p.faculty_id,'Choose department');fields.department.value=p.department_id||'';}
  if(p&&p.department_id){await loadChildren('programme','academic_programmes','department_id',p.department_id,'Choose programme');fields.programme.value=p.programme_id||'';}
  if(p&&p.programme_id){await loadChildren('level','academic_programme_levels','programme_id',p.programme_id,'Choose level');fields.level.value=p.programme_level_id||'';}
  ['matric','admission','year','semester','status','mode'].forEach(function(k){var el=document.getElementById(k),col={matric:'matric_number',admission:'admission_number',year:'academic_year',semester:'semester',status:'student_status',mode:'study_mode'}[k];if(p&&p[col]!=null)el.value=p[col];});
  if(!result[0].length)say('No verified institutions are published yet. The directory needs institution records before you can complete this profile.',true);
 }catch(e){console.error(e);say('Could not load your academic profile: '+(e.message||e),true);}
}
fields.institution.addEventListener('change',async function(){try{await loadChildren('faculty','academic_faculties','institution_id',this.value,'Choose faculty');['department','programme','level'].forEach(function(k){fill(fields[k],[],'Choose the previous stage first');});}catch(e){say(e.message,true);}});
fields.faculty.addEventListener('change',async function(){try{await loadChildren('department','academic_departments','faculty_id',this.value,'Choose department');['programme','level'].forEach(function(k){fill(fields[k],[],'Choose the previous stage first');});}catch(e){say(e.message,true);}});
fields.department.addEventListener('change',async function(){try{await loadChildren('programme','academic_programmes','department_id',this.value,'Choose programme');fill(fields.level,[],'Choose programme first');}catch(e){say(e.message,true);}});
fields.programme.addEventListener('change',async function(){try{await loadChildren('level','academic_programme_levels','programme_id',this.value,'Choose level');}catch(e){say(e.message,true);}});
form.addEventListener('submit',async function(e){e.preventDefault();try{var auth=await db.auth.getUser(),user=auth.data&&auth.data.user;if(!user)throw new Error('Sign in before saving your profile.');if(!fields.institution.value)throw new Error('Choose your institution first.');save.disabled=true;save.textContent='Saving…';var payload={user_id:user.id,institution_id:fields.institution.value,faculty_id:fields.faculty.value||null,department_id:fields.department.value||null,programme_id:fields.programme.value||null,programme_level_id:fields.level.value||null,matric_number:document.getElementById('matric').value.trim()||null,admission_number:document.getElementById('admission').value.trim()||null,academic_year:document.getElementById('year').value.trim()||null,semester:document.getElementById('semester').value.trim()||null,student_status:document.getElementById('status').value,study_mode:document.getElementById('mode').value,profile_completed:!!(fields.faculty.value&&fields.department.value&&fields.programme.value&&fields.level.value)};var r=await db.from('academic_student_profiles').upsert(payload,{onConflict:'user_id'});if(r.error)throw r.error;say('Your academic profile has been saved.');}catch(err){say(err.message||'Could not save profile.',true);}finally{save.disabled=false;save.textContent='Save academic profile';}});
document.addEventListener('cv-ready',loadProfile);document.addEventListener('cv-sdk-error',function(){say('Could not connect to the academic database.',true);});if(db)loadProfile();
})();