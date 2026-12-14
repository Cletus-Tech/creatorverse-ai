(function(){
'use strict';
var root=document.getElementById('aqbRoot'),db=null,user=null,items=[],assessments=[],selected=new Set(),subjects=[],courses=[];
function el(tag,cls,text){var n=document.createElement(tag);if(cls)n.className=cls;if(text!==undefined)n.textContent=text;return n;}
function feedback(message,error){var old=root.querySelector('.aqb-feedback');if(old)old.remove();var n=el('p','aqb-feedback'+(error?' error':''),message);root.prepend(n);}
function esc(v){return String(v==null?'':v).trim();}
function parseCSV(text){
 var rows=[],row=[],cell='',quoted=false;
 for(var i=0;i<text.length;i++){var ch=text[i],next=text[i+1];if(quoted){if(ch==='"'&&next==='"'){cell+='"';i++;}else if(ch==='"')quoted=false;else cell+=ch;}else if(ch==='"')quoted=true;else if(ch===','){row.push(cell);cell='';}else if(ch==='\n'){row.push(cell);if(row.some(function(x){return esc(x)!=='';}))rows.push(row);row=[];cell='';}else if(ch!=='\r')cell+=ch;}
 row.push(cell);if(row.some(function(x){return esc(x)!=='';}))rows.push(row);
 if(quoted)throw Error('The CSV contains an unclosed quoted cell.');if(rows.length<2)throw Error('The CSV needs a header row and at least one question.');
 var headers=rows.shift().map(function(h){return esc(h).toLowerCase().replace(/[\s-]+/g,'_');});
 return rows.map(function(values,index){var o={_row:index+2};headers.forEach(function(h,i){o[h]=values[i]===undefined?'':values[i];});return o;});
}
function parseAnswer(value,type){var v=esc(value);if(!v&&['essay','code','hotspot','image_based','audio_based','video_based'].includes(type))return 'manual_review';if(!v)throw Error('Missing correct_answer / grading_key');if(type==='multiple_choice')return v.split(/[|;]/).map(esc).filter(Boolean);if(type==='true_false')return (v.toLowerCase()==='true'||v.toLowerCase()==='yes')?'true':'false';if(type==='numerical')return v;if(type==='matching'){var pairs=v.split(/[|;]/).map(esc).filter(Boolean),map={};pairs.forEach(function(pair){var at=pair.indexOf(':');if(at>0)map[pair.slice(0,at).trim()]=pair.slice(at+1).trim();});return Object.keys(map).length?map:v;}if(type==='ordering'){return v.split(/[|;]/).map(esc).filter(Boolean);}return v;}
function toItem(r,defaults){
 var type=esc(r.question_type)||'single_choice',prompt=esc(r.prompt);
 if(!prompt)throw Error('Question prompt is empty');if((['essay','code','image_based','audio_based','video_based'].includes(type)||(type==='hotspot'&&!esc(r.hotspot_target))||(type==='passage'&&!['a','b','c','d','e','f','g','h'].some(function(k){return esc(r['option_'+k]);})))&&!esc(r.rubric))throw Error('Subjective/media questions require a marking rubric.');
 var options=[];['a','b','c','d','e','f','g','h'].forEach(function(letter){var text=esc(r['option_'+letter]);if(text)options.push({id:letter.toUpperCase(),text:text});});
 if(type==='single_choice'||type==='multiple_choice'||type==='true_false'||(type==='passage'&&options.length)){
  if(type==='true_false'&&!options.length)options=[{id:'true',text:'True'},{id:'false',text:'False'}];
  if(options.length<2)throw Error('Choice questions need at least two option_a/option_b values');
 }
 var payload={};
 ['passage','media_url','image_url','audio_url','video_url','unit','code_language','starter_code','hotspot_image_url','mathematical_expression'].forEach(function(k){if(esc(r[k]))payload[k]=esc(r[k]);});
 var accepted=esc(r.accepted_answers);var acceptedAnswers=accepted?accepted.split('|').map(esc):[];var answerTolerance=esc(r.tolerance)?Number(esc(r.tolerance)):(type==='hotspot'&&esc(r.hotspot_target)?5:0);if(!Number.isFinite(answerTolerance)||answerTolerance<0)throw Error('Tolerance must be zero or a positive number.');
 var matchPairs=esc(r.matching_pairs);if(matchPairs)payload.match_pairs=matchPairs.split(';').map(function(pair){var at=pair.indexOf(':');return at>0?{id:pair.slice(0,at).trim(),prompt:pair.slice(at+1).trim()}:null;}).filter(Boolean);
 var matchOptions=esc(r.matching_options);if(matchOptions)payload.match_options=matchOptions.split(';').map(function(pair){var at=pair.indexOf(':');return at>0?{id:pair.slice(0,at).trim(),text:pair.slice(at+1).trim()}:null;}).filter(Boolean);
 var orderItems=esc(r.order_items);if(orderItems)payload.order_items=orderItems.split('|').map(function(text,index){return {id:String(index+1),text:esc(text)};});
 var correctAnswer=type==='passage'&&options.length===0?'manual_review':type==='hotspot'&&esc(r.hotspot_target)?(function(){var raw=esc(r.hotspot_target);try{var target=JSON.parse(raw);if(!target||!Number.isFinite(Number(target.x))||!Number.isFinite(Number(target.y))||Number(target.x)<0||Number(target.x)>100||Number(target.y)<0||Number(target.y)>100)throw Error('Hotspot target x/y must be between 0 and 100.');return {x:Number(target.x),y:Number(target.y)};}catch(error){if(error.message&&error.message.includes('Hotspot target'))throw error;var xy=raw.split(/[;,|]/).map(Number);if(xy.length!==2||xy.some(function(n){return !Number.isFinite(n)||n<0||n>100;}))throw Error('Hotspot target must be JSON with x/y or two coordinates between 0 and 100.');return {x:xy[0],y:xy[1]};}})():parseAnswer(r.correct_answer||r.grading_key,type);
  return {prompt:prompt,question_type:type,options:options,correct_answer:correctAnswer,
  explanation:esc(r.explanation),points:Number(r.points||1),difficulty:esc(r.difficulty)||'medium',audience:esc(r.audience)||defaults.audience||'all',
  exam_board_id:esc(r.exam_board_id)||defaults.exam_board_id||null,subject_id:esc(r.subject_id)||defaults.subject_id||null,
  topic_id:esc(r.topic_id)||defaults.topic_id||null,course_id:esc(r.course_id)||defaults.course_id||null,
  source_name:esc(r.source_name)||null,source_year:esc(r.source_year)||null,external_reference:esc(r.external_reference)||null,
  tags:esc(r.tags)?esc(r.tags).split(/[|;]/).map(esc):[],question_payload:payload,accepted_answers:acceptedAnswers,answer_tolerance:answerTolerance,marking_rubric:esc(r.rubric)?{criteria:esc(r.rubric)}:{}};
}
function downloadTemplate(){
 var headers=['prompt','question_type','option_a','option_b','option_c','option_d','option_e','option_f','option_g','option_h','correct_answer','explanation','points','difficulty','audience','source_name','source_year','tags','passage','image_url','audio_url','video_url','media_url','accepted_answers','tolerance','unit','code_language','starter_code','rubric','matching_pairs','matching_options','order_items','exam_board_id','subject_id','topic_id','course_id'];
 var sampleMap={prompt:'Which data structure uses FIFO order?',question_type:'single_choice',option_a:'Queue',option_b:'Stack',option_c:'Tree',option_d:'Graph',correct_answer:'A',explanation:'The queue follows first-in, first-out order.',points:'1',difficulty:'easy',audience:'all',source_name:'Sample source',source_year:'2026',tags:'data structures|computer science'};var sample=headers.map(function(h){return sampleMap[h]||'';});
 var csv=[headers,sample].map(function(row){return row.map(function(v){return '"'+String(v).replace(/"/g,'""')+'"';}).join(',');}).join('\r\n');
 var blob=new Blob([csv],{type:'text/csv;charset=utf-8'}),url=URL.createObjectURL(blob),a=el('a');a.href=url;a.download='creatorverse-question-bank-template.csv';document.body.appendChild(a);a.click();a.remove();URL.revokeObjectURL(url);
}
function makeUI(){
 root.textContent='';
 var grid=el('div','aqb-grid'),upload=el('section','aqb-panel'),attach=el('section','aqb-panel');
 upload.append(el('h2','','Bulk question upload'),el('p','aqb-muted','Upload a CSV exported from Excel, Google Sheets or another spreadsheet. This import does not require JSON. Every row becomes a separate question-bank record; no exam needs to exist yet.'));
 var help=el('div','aqb-help','Use one row per question. For choices, fill option_a, option_b and so on. Use A or B|D in correct_answer. For multiple-choice, separate correct option IDs with |. For true/false, use true or false. For essays, place the marking guidance in rubric.');upload.appendChild(help);
 var template=el('button','aqb-button alt','Download CSV template');template.type='button';template.addEventListener('click',downloadTemplate);upload.appendChild(template);
 var form=el('div','aqb-form'),file=el('input');file.type='file';file.accept='.csv,text/csv';file.id='aqbFile';
 var fileWrap=el('label','aqb-field aqb-wide');fileWrap.append(el('span','','Question file (.csv)'),file);form.appendChild(fileWrap);
 var audience=selectField('Default audience',[['all','All learners'],['prevarsity','Pre-varsity'],['university','University']],'all');
 var subject=selectField('Default subject',[],'');var course=selectField('Default university course',[],'');
 form.append(audience.wrap,subject.wrap,course.wrap);upload.appendChild(form);
 var importBtn=el('button','aqb-button','Validate and import questions');importBtn.type='button';upload.appendChild(importBtn);
 var progress=el('div','aqb-import-progress');var bar=el('i');progress.appendChild(bar);upload.appendChild(progress);
 var status=el('p','aqb-feedback','No file selected.');upload.appendChild(status);
 importBtn.addEventListener('click',async function(){
  if(!file.files||!file.files[0]){status.textContent='Choose a CSV file first.';status.className='aqb-feedback error';return;}if(file.files[0].size>20971520){status.textContent='CSV files must be 20 MB or smaller.';status.className='aqb-feedback error';return;}
  importBtn.disabled=true;status.textContent='Reading and validating file…';status.className='aqb-feedback';bar.style.width='0%';
  try{
   var rows=parseCSV(await file.files[0].text());if(rows.length>2500)throw Error('Maximum upload is 2,500 rows. Larger files should be split into separate imports.');
   var mapped=[],errors=[];rows.forEach(function(row){try{mapped.push(toItem(row,{audience:audience.input.value,subject_id:subject.input.value,course_id:course.input.value}));}catch(e){errors.push('Row '+row._row+': '+e.message);}});
   if(errors.length)throw Error(errors.slice(0,8).join(' · ')+(errors.length>8?' · '+(errors.length-8)+' more invalid rows':''));
   if(!mapped.length)throw Error('No valid questions were found.');
   var inserted=0,duplicates=0;
   for(var i=0;i<mapped.length;i+=100){var batch=mapped.slice(i,i+100);var res=await db.rpc('admin_import_academic_question_bank',{p_items:batch});if(res.error)throw res.error;inserted+=Number(res.data.inserted||0);duplicates+=Number(res.data.duplicates_skipped||0);bar.style.width=Math.round(Math.min(i+batch.length,mapped.length)/mapped.length*100)+'%';status.textContent='Imported '+Math.min(i+batch.length,mapped.length)+' of '+mapped.length+' rows…';}
   status.textContent='Import complete: '+inserted+' new questions; '+duplicates+' duplicates skipped. New questions are saved as drafts for administrator review.';await loadItems();
  }catch(e){status.textContent=e.message||'Import failed.';status.className='aqb-feedback error';}finally{importBtn.disabled=false;}
 });
 attach.append(el('h2','','Attach approved questions to an examination'),el('p','aqb-muted','Choose a draft examination and attach the selected approved questions. This creates unpublished exam copies; the answer keys remain server-side.'));
 var attachForm=el('div','aqb-form');var exam=selectField('Draft examination',assessments.map(x=>[x.id,x.title+' · '+x.assessment_type]),'');attachForm.appendChild(exam.wrap);attach.appendChild(attachForm);
 var attachBtn=el('button','aqb-button','Attach selected questions');attachBtn.type='button';attach.appendChild(attachBtn);
 var attachNote=el('p','aqb-feedback','Select approved questions from the bank below.');attach.appendChild(attachNote);
 attachBtn.addEventListener('click',async function(){var ids=Array.from(selected);if(!exam.input.value){attachNote.textContent='Choose a draft examination.';attachNote.className='aqb-feedback error';return;}if(!ids.length){attachNote.textContent='Select at least one approved question.';attachNote.className='aqb-feedback error';return;}attachBtn.disabled=true;try{var result=await db.rpc('admin_attach_question_bank_items',{p_assessment_id:exam.input.value,p_question_ids:ids});if(result.error)throw result.error;attachNote.textContent=(result.data.attached||0)+' question(s) attached. Open Assessments / CBT to review and publish the assessment.';attachNote.className='aqb-feedback';selected.clear();await loadItems();}catch(e){attachNote.textContent=e.message;attachNote.className='aqb-feedback error';}finally{attachBtn.disabled=false;}});
 grid.append(upload,attach);root.appendChild(grid);
 var list=el('section','aqb-panel aqb-list'),head=el('div','aqb-list-head'),title=el('h2','','Question library');
 var search=el('input');search.placeholder='Search questions…';search.type='search';
 var filter=el('select');[['all','All statuses'],['draft','Draft'],['approved','Approved'],['archived','Archived']].forEach(function(x){var o=el('option','',x[1]);o.value=x[0];filter.appendChild(o);});
 head.append(title,search,filter);list.appendChild(head);var rows=el('div');rows.id='aqbRows';list.appendChild(rows);root.appendChild(list);
 search.addEventListener('input',renderItems);filter.addEventListener('change',renderItems);
 root._search=search;root._filter=filter;
 function selectField(label,opts,value){var wrap=el('label','aqb-field'),span=el('span','',label),input=el('select');var blank=el('option','','— Not specified —');blank.value='';input.appendChild(blank);opts.forEach(function(o){var op=el('option','',o[1]);op.value=o[0];input.appendChild(op);});input.value=value||'';wrap.append(span,input);return {wrap:wrap,input:input};}
}
function renderItems(){
 var target=root.querySelector('#aqbRows');if(!target)return;target.textContent='';var search=(root._search&&root._search.value||'').toLowerCase(),status=root._filter&&root._filter.value||'all';
 var shown=items.filter(function(x){return(status==='all'||x.status===status)&&(!search||x.prompt.toLowerCase().includes(search)||String(x.source_name||'').toLowerCase().includes(search));});
 if(!shown.length){target.appendChild(el('div','aqb-empty','No questions match this filter yet.'));return;}
 shown.forEach(function(q){var row=el('div','aqb-question'),check=el('input');check.type='checkbox';check.checked=selected.has(q.id);check.disabled=q.status!=='approved';check.addEventListener('change',function(){if(check.checked)selected.add(q.id);else selected.delete(q.id);});
  var info=el('div');info.appendChild(el('p','',q.prompt));var meta=[q.question_type.replace(/_/g,' '),'Question ID: '+q.id,q.status,q.difficulty,(q.points||1)+' point(s)',q.source_name||'Manual/import'].join(' · ');info.appendChild(el('small','',meta));
  var actions=el('div','aqb-actions');var statusTag=el('span','aqb-tag',q.status);actions.appendChild(statusTag);
  if(q.status==='draft'){var approve=el('button','aqb-button alt','Approve');approve.type='button';approve.addEventListener('click',async function(){approve.disabled=true;try{var r=await db.from('academic_question_bank_items').update({status:'approved',updated_by:user.id,updated_at:new Date().toISOString()}).eq('id',q.id);if(r.error)throw r.error;await loadItems();}catch(e){feedback(e.message,true);}finally{approve.disabled=false;}});actions.appendChild(approve);}
  if(q.status!=='archived'){var archive=el('button','aqb-button alt','Archive');archive.type='button';archive.addEventListener('click',async function(){if(!confirm('Archive this question?'))return;var r=await db.from('academic_question_bank_items').update({status:'archived',updated_by:user.id,updated_at:new Date().toISOString()}).eq('id',q.id);if(r.error)feedback(r.error.message,true);else loadItems();});actions.appendChild(archive);}
  row.append(check,info,actions);target.appendChild(row);
 });
}
async function loadItems(){var r=await db.from('academic_question_bank_items').select('id,prompt,question_type,status,difficulty,points,source_name,created_at').order('created_at',{ascending:false}).limit(300);if(r.error)throw r.error;items=r.data||[];var stats=document.getElementById('aqbStats');if(stats){var counts={draft:0,approved:0,archived:0};items.forEach(x=>counts[x.status]=(counts[x.status]||0)+1);stats.textContent='';[items.length+' questions loaded',counts.approved+' approved',counts.draft+' awaiting review',counts.archived+' archived'].forEach(x=>stats.appendChild(el('span','',x)));}renderItems();}
async function ready(){db=window.CV_SB;if(!db)return;try{var auth=await db.auth.getUser();user=auth.data&&auth.data.user;if(!user){root.textContent='Sign in with an administrator account to continue.';return;}var role=await db.from('profiles').select('role').eq('id',user.id).maybeSingle();if(role.error)throw role.error;if(!['admin','super_admin'].includes(role.data&&role.data.role)){root.textContent='Access restricted. Only authorised administrators can manage the question bank.';return;}
 var [a,s,c]=await Promise.all([db.from('academic_assessments').select('id,title,assessment_type,published').eq('published',false).order('created_at',{ascending:false}).limit(100),db.from('academic_exam_subjects').select('id,name').order('name').limit(500),db.from('academic_courses').select('id,course_code,title').order('course_code').limit(500)]);
 if(a.error)throw a.error;if(s.error)throw s.error;if(c.error)throw c.error;assessments=a.data||[];subjects=s.data||[];courses=c.data||[];makeUI();
 var subjectSelect=root.querySelectorAll('select')[1],courseSelect=root.querySelectorAll('select')[2];subjects.forEach(x=>{var o=el('option','',x.name);o.value=x.id;subjectSelect.appendChild(o);});courses.forEach(x=>{var o=el('option','',x.course_code+' · '+x.title);o.value=x.id;courseSelect.appendChild(o);});
 await loadItems();
 }catch(e){root.textContent='Could not initialise the question bank: '+(e.message||'Unknown error');}}
document.addEventListener('cv-ready',ready);document.addEventListener('cv-sdk-error',function(){root.textContent='Account service unavailable.';});if(window.CV_SB)ready();
})();