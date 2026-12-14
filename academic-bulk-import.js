(function(){
'use strict';
var root=document.getElementById('bulkImportRoot'),db=null,user=null,selected=null;
function el(t,c,x){var n=document.createElement(t);if(c)n.className=c;if(x!==undefined)n.textContent=x;return n;}
var C=[
{label:'Institutions',table:'academic_institutions',fields:{name:'text!',slug:'text!',institution_type:'enum:university|polytechnic|college|other!',ownership_type:'enum:federal|state|private|other!',year_established:'number',country_code:'text!',state_region:'text',city:'text',official_website:'url!',official_admissions_url:'url',logo_url:'url',verified_source_url:'url!'},key:['slug'],defaults:{verification_status:'pending',published:false},audit:'created_by'},
{label:'Faculties / schools',table:'academic_faculties',fields:{institution_id:'uuid!',name:'text!',slug:'text!',description:'text'},key:['institution_id','slug'],defaults:{published:false}},
{label:'Departments',table:'academic_departments',fields:{institution_id:'uuid!',faculty_id:'uuid',name:'text!',slug:'text!',description:'text'},key:['institution_id','slug'],defaults:{published:false}},
{label:'Programmes',table:'academic_programmes',fields:{institution_id:'uuid!',department_id:'uuid!',name:'text!',slug:'text!',qualification:'text',programme_code:'text',duration_years:'number'},key:['department_id','slug'],defaults:{published:false}},
{label:'Programme levels / stages',table:'academic_programme_levels',fields:{programme_id:'uuid!',label:'text!',level_code:'text'},key:['programme_id','label'],defaults:{published:false}},
{label:'Academic terms / semesters',table:'academic_terms',fields:{institution_id:'uuid!',name:'text!',academic_year:'text!',term_index:'number!',starts_on:'date',ends_on:'date'},key:['institution_id','academic_year','term_index'],defaults:{published:false}},
{label:'University courses',table:'academic_courses',fields:{institution_id:'uuid!',department_id:'uuid',programme_id:'uuid',programme_level_id:'uuid',term_id:'uuid',course_code:'text!',title:'text!',credit_units:'number',description:'text'},key:['institution_id','course_code'],defaults:{status:'draft',published:false}},
{label:'Examination boards',table:'academic_exam_boards',fields:{name:'text!',slug:'text!',description:'text',country_code:'text!',official_website:'url!',official_portal_url:'url',logo_url:'url'},key:['slug'],defaults:{published:false}},
{label:'Examination subjects',table:'academic_exam_subjects',fields:{exam_board_id:'uuid!',name:'text!',subject_code:'text',syllabus_year:'text',description:'text'},key:['exam_board_id','name'],defaults:{published:false}},
{label:'Syllabus topics',table:'academic_exam_topics',fields:{subject_id:'uuid!',parent_topic_id:'uuid',title:'text!',learning_objectives:'text',syllabus_reference:'text'},key:['subject_id','title'],defaults:{published:false}},
{label:'Student profiles (existing accounts only)',table:'academic_student_profiles',fields:{user_id:'uuid!',institution_id:'uuid!',faculty_id:'uuid',department_id:'uuid',programme_id:'uuid',programme_level_id:'uuid',academic_term_id:'uuid',matric_number:'text',admission_number:'text',academic_year:'text',semester:'text',study_mode:'enum:full_time|part_time|distance|online!',student_status:'enum:prospective|current|deferred|graduated!'},key:['user_id'],defaults:{verification_status:'pending',profile_completed:false},audit:'updated_by'},
{label:'Course registrations',table:'academic_course_enrolments',fields:{user_id:'uuid!',course_id:'uuid!',term_id:'uuid!',status:'enum:registered|dropped|completed!'},key:['user_id','course_id','term_id'],defaults:{status:'registered'}},
{label:'Timetable events',table:'academic_timetable_events',fields:{institution_id:'uuid!',faculty_id:'uuid',department_id:'uuid',programme_id:'uuid',programme_level_id:'uuid',term_id:'uuid',course_id:'uuid',title:'text!',description:'text',event_type:'enum:lecture|tutorial|lab|exam|deadline|other!',starts_at:'datetime!',ends_at:'datetime!',venue:'text',room:'text',lecturer_name:'text',meeting_url:'url'},key:['institution_id','title','starts_at'],defaults:{published:false},audit:'created_by'},
{label:'Attendance records',table:'academic_attendance_records',fields:{event_id:'uuid!',user_id:'uuid!',status:'enum:present|late|absent|excused!',notes:'text'},key:['event_id','user_id'],audit:'recorded_by'},
{label:'Course learning resources (links only)',table:'academic_course_resources',fields:{course_id:'uuid!',title:'text!',description:'text',resource_type:'enum:lecture_note|pdf|video|link|slides|past_question|other!',external_url:'url'},key:['course_id','title','resource_type'],defaults:{published:false},audit:'uploaded_by'},
{label:'Examination learning resources (links only)',table:'academic_exam_resources',fields:{topic_id:'uuid!',title:'text!',description:'text',resource_type:'enum:lesson|pdf|video|link|past_question|other!',external_url:'url'},key:['topic_id','title','resource_type'],defaults:{published:false}},
{label:'Assessment / CBT definitions',table:'academic_assessments',fields:{title:'text!',description:'text',assessment_type:'enum:practice|mock|cbt!',exam_board_id:'uuid',subject_id:'uuid',topic_id:'uuid',course_id:'uuid',duration_minutes:'number!',attempts_allowed:'number!',audience:'enum:prevarsity|university|all!',question_limit:'number',randomize_questions:'boolean',randomize_options:'boolean',proctoring_mode:'enum:none|focus_only|face_presence|strict!',require_camera:'boolean',require_fullscreen:'boolean',max_focus_losses:'number',max_proctoring_violations:'number',opens_at:'datetime',closes_at:'datetime'},key:['title','assessment_type','subject_id','course_id'],defaults:{duration_minutes:30,attempts_allowed:1,audience:'all',randomize_questions:false,randomize_options:false,proctoring_mode:'none',require_camera:false,require_fullscreen:false,max_focus_losses:3,max_proctoring_violations:5,auto_submit_on_violation:false,published:false},audit:'created_by'},
{label:'Academic news / admission updates',table:'academic_news',fields:{title:'text!',slug:'text',summary:'text!',body:'text',news_type:'enum:admission|exam_update|institution_news|scholarship|deadline|general!',audience:'enum:all|prevarsity|tertiary!',institution_id:'uuid',exam_board_id:'uuid',state_region:'text',source_name:'text',source_url:'url',image_url:'url',tags:'list',expires_at:'datetime'},key:['title','news_type','source_name'],defaults:{verification_status:'pending',published:false,is_pinned:false},audit:'created_by'},
{label:'Aspirant / study groups',table:'academic_aspirant_groups',fields:{name:'text!',description:'text',group_type:'enum:whatsapp|study_circle|exam_prep|school_aspirants!',institution_id:'uuid',exam_board_id:'uuid',state_region:'text',tags:'list',verification_source_url:'url'},key:['name','group_type','state_region'],defaults:{is_official:false,request_required:true,verification_status:'pending',published:false},audit:'created_by'},
{label:'Class groups',table:'academic_class_groups',fields:{name:'text!',description:'text',institution_id:'uuid',course_id:'uuid',visibility:'enum:public|private!'},key:['name','course_id'],defaults:{visibility:'private',status:'active'},audit:'creator_id'},
{label:'Class group members',table:'academic_class_group_members',fields:{group_id:'uuid!',user_id:'uuid!',member_role:'enum:member|moderator!',membership_status:'enum:pending|active|declined!'},key:['group_id','user_id'],defaults:{member_role:'member',membership_status:'pending'}},
{label:'Class group discussions',table:'academic_class_group_posts',fields:{group_id:'uuid!',post_type:'enum:discussion|announcement!',body:'text!'},key:['group_id','body'],audit:'author_id'}
];
function parseCSV(text){
 text=String(text||'');if(text.charCodeAt(0)===0xFEFF)text=text.slice(1);var rows=[],row=[],cell='',quoted=false;
 for(var i=0;i<text.length;i++){var ch=text[i],next=text[i+1];if(quoted){if(ch==='"'&&next==='"'){cell+='"';i++;}else if(ch==='"')quoted=false;else cell+=ch;}else if(ch==='"')quoted=true;else if(ch===','){row.push(cell);cell='';}else if(ch==='\n'){row.push(cell);rows.push(row);row=[];cell='';}else if(ch!=='\r')cell+=ch;}
 if(quoted)throw Error('The CSV contains an unclosed quoted cell.');if(cell.length||row.length){row.push(cell);rows.push(row);}if(rows.length<2)throw Error('The CSV needs a header and at least one data row.');
 var headers=rows.shift().map(x=>x.trim().replace(/[\s-]+/g,'_').toLowerCase());if(new Set(headers).size!==headers.length)throw Error('The CSV contains duplicate column names.');
 return rows.filter(r=>r.some(x=>String(x||'').trim())).map((values,i)=>{var o={_row:i+2};headers.forEach((h,j)=>o[h]=values[j]===undefined?'':values[j].trim());return o;});
}
function convert(value,type,name){
 var v=String(value??'').trim();if(!v)return null;
 if(type.startsWith('enum:')){var choices=type.slice(5).split('|');if(!choices.includes(v))throw Error(name+' must be one of: '+choices.join(', '));return v;}
 if(type==='uuid'){if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(v))throw Error(name+' must be a valid UUID');return v;}
 if(type==='number'){var n=Number(v);if(!Number.isFinite(n))throw Error(name+' must be numeric');return n;}
 if(type==='boolean'){if(['true','yes','1'].includes(v.toLowerCase()))return true;if(['false','no','0'].includes(v.toLowerCase()))return false;throw Error(name+' must be true or false');}
 if(type==='date'){var d=new Date(v);if(isNaN(d.getTime()))throw Error(name+' must be a valid date');return d.toISOString().slice(0,10);}
 if(type==='datetime'){var dt=new Date(v);if(isNaN(dt.getTime()))throw Error(name+' must be a valid date/time');return dt.toISOString();}
 if(type==='url'&&!/^https?:\/\//i.test(v))throw Error(name+' must start with http:// or https://');
 if(type==='list')return v.split(/[|;,]/).map(x=>x.trim()).filter(Boolean);
 return v;
}
function keyOf(row,keys){return keys.map(k=>String(row[k]??'').trim().toLowerCase()).join('|');}
function configByTable(table){return C.find(x=>x.table===table);}
function template(config){
 var headers=Object.keys(config.fields);
 var sample=headers.map(function(k){var spec=config.fields[k],required=spec.endsWith('!'),type=required?spec.slice(0,-1):spec;if(!required)return '';if(type==='uuid')return '00000000-0000-4000-8000-000000000001';if(type==='number')return '1';if(type==='boolean')return 'false';if(type==='date')return '2026-12-31';if(type==='datetime')return '2026-12-31T10:00:00Z';if(type==='url')return 'https://example.org';if(type.startsWith('enum:'))return type.slice(5).split('|')[0];return 'Sample '+k;});
 var csv=[headers.join(','),sample.map(v=>'"'+String(v).replace(/"/g,'""')+'"').join(',')].join('\\r\\n');
 var url=URL.createObjectURL(new Blob([csv],{type:'text/csv;charset=utf-8'})),a=el('a');a.href=url;a.download=config.table+'-template.csv';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);
}
function render(){
 root.textContent='';var card=el('section','aqb-panel');
 card.appendChild(el('h2','','Choose what to import'));
 var select=el('select','aqb-select');C.forEach(c=>{var o=el('option','',c.label);o.value=c.table;select.appendChild(o);});card.appendChild(select);
 var info=el('p','aqb-muted','CSV headers must use the database field names shown in the downloadable template. Use UUIDs for linked records. Upload parent records first (institutions, then faculties, departments, programmes, levels and courses). All imported records remain unpublished or pending verification.');
 card.appendChild(info);
 var actions=el('div','aqb-actions'),templateBtn=el('button','aqb-button alt','Download CSV template');templateBtn.type='button';templateBtn.addEventListener('click',()=>template(configByTable(select.value)));actions.appendChild(templateBtn);card.appendChild(actions);
 var fileLabel=el('label','aqb-field');fileLabel.appendChild(el('span','','CSV file (maximum 20 MB)'));var input=el('input');input.type='file';input.accept='.csv,text/csv';fileLabel.appendChild(input);card.appendChild(fileLabel);
 var progress=el('div','aqb-progress');var bar=el('div');bar.style.width='0%';progress.appendChild(bar);card.appendChild(progress);
 var status=el('p','aqb-feedback','No file selected.');card.appendChild(status);
 var button=el('button','aqb-button','Validate and import CSV');button.type='button';card.appendChild(button);
 var errors=el('div');card.appendChild(errors);root.appendChild(card);
 select.addEventListener('change',()=>{status.textContent='Selected dataset: '+configByTable(select.value).label;});
 button.addEventListener('click',async function(){
  if(!input.files||!input.files[0]){status.textContent='Choose a CSV file first.';status.className='aqb-feedback error';return;}
  if(input.files[0].size>20971520){status.textContent='CSV files must be 20 MB or smaller.';status.className='aqb-feedback error';return;}
  button.disabled=true;errors.textContent='';bar.style.width='0%';var cfg=configByTable(select.value);
  try{
   var rows=parseCSV(await input.files[0].text());if(rows.length>10000)throw Error('A single upload is limited to 10,000 records.');
   var allowed=Object.keys(cfg.fields),headers=Object.keys(rows[0]).filter(k=>k!=='_row'),unknown=headers.filter(h=>!allowed.includes(h));
   if(unknown.length)throw Error('Unsupported CSV columns: '+unknown.join(', ')+'. Download the template for this dataset.');
   var prepared=[],rowErrors=[];
   rows.forEach(function(row){try{
    var payload={};Object.keys(cfg.fields).forEach(function(k){var spec=cfg.fields[k],required=spec.endsWith('!'),type=required?spec.slice(0,-1):spec,val=convert(row[k],type,k);if(required&&(val===null||val===''))throw Error(k+' is required');if(val!==null)payload[k]=val;});
    Object.assign(payload,cfg.defaults||{});
    if(cfg.table==='academic_assessments'&&payload.proctoring_mode==='strict'){payload.require_camera=true;payload.require_fullscreen=true;payload.auto_submit_on_violation=true;payload.max_focus_losses=1;payload.max_proctoring_violations=1;}
    if(cfg.table==='academic_institutions'){payload.verification_status='pending';payload.published=false;}
    if(cfg.table==='academic_student_profiles'){payload.verification_status='pending';payload.profile_completed=false;payload.verified_by=null;payload.verified_at=null;}
    if(cfg.table==='academic_news'){payload.verification_status='pending';payload.published=false;payload.is_pinned=false;}
    if(cfg.table==='academic_aspirant_groups'){payload.verification_status='pending';payload.published=false;payload.is_official=false;payload.request_required=true;}
    if(cfg.audit)payload[cfg.audit]=user.id;if(cfg.table==='academic_class_group_members'&&payload.membership_status==='active')payload.joined_at=new Date().toISOString();if(['academic_course_resources','academic_exam_resources'].includes(cfg.table)&&!payload.external_url)throw Error('This bulk-import template supports external resource links only. Add an https:// or http:// URL.');
    if(cfg.table==='academic_attendance_records'){payload.recorded_at=new Date().toISOString();}
    prepared.push({row:row._row,payload});
   }catch(e){rowErrors.push('Row '+row._row+': '+e.message);}});
   if(!prepared.length)throw Error('No valid records to import. '+rowErrors.slice(0,5).join(' · '));
   status.textContent='Checking existing records and importing '+prepared.length+' valid row(s)…';
   var keyFields=cfg.key,existing=await db.from(cfg.table).select(keyFields.join(',')).limit(10000);if(existing.error)throw existing.error;
   var seen=new Set((existing.data||[]).map(r=>keyOf(r,keyFields))),inserted=0,duplicates=0;
   for(var i=0;i<prepared.length;i+=100){
    var batch=prepared.slice(i,i+100),fresh=[];
    batch.forEach(item=>{var k=keyOf(item.payload,keyFields);if(seen.has(k)){duplicates++;}else{seen.add(k);fresh.push(item);}});
    if(fresh.length){
     var result=await db.from(cfg.table).insert(fresh.map(x=>x.payload));
     if(result.error){
      for(var j=0;j<fresh.length;j++){var single=await db.from(cfg.table).insert(fresh[j].payload);if(single.error)rowErrors.push('Row '+fresh[j].row+': '+single.error.message);else inserted++;}
     }else inserted+=fresh.length;
    }
    bar.style.width=Math.round(Math.min(i+batch.length,prepared.length)/prepared.length*100)+'%';
    status.textContent='Processed '+Math.min(i+batch.length,prepared.length)+' of '+prepared.length+' valid rows…';
   }
   status.textContent='Import finished: '+inserted+' inserted · '+duplicates+' duplicates skipped · '+rowErrors.length+' row error(s). Records remain unpublished/pending review.';
   status.className=rowErrors.length?'aqb-feedback error':'aqb-feedback';
   if(rowErrors.length){var list=el('ul','aqb-errors');rowErrors.slice(0,50).forEach(x=>list.appendChild(el('li','',x)));errors.appendChild(list);}
  }catch(e){status.textContent=e.message||'Import failed.';status.className='aqb-feedback error';}
  finally{button.disabled=false;}
 });
}
async function ready(){
 if(db)return;db=window.CV_SB;if(!db)return;
 try{var a=await db.auth.getUser();user=a.data&&a.data.user;if(!user){root.textContent='Sign in as an administrator.';return;}
  var p=await db.from('profiles').select('role').eq('id',user.id).maybeSingle();if(p.error)throw p.error;
  if(!['admin','super_admin'].includes(p.data&&p.data.role)){root.textContent='Access restricted to authorised administrators.';return;}render();
 }catch(e){root.textContent='Bulk import could not be opened: '+(e.message||'Unknown error');}
}
document.addEventListener('cv-ready',ready);if(window.CV_SB)ready();
})();