(function(){
'use strict';
var root=document.getElementById('gradingRoot'),db=null,user=null;
function el(t,c,x){var n=document.createElement(t);if(c)n.className=c;if(x!==undefined)n.textContent=x;return n;}
function showError(msg){var n=el('p','aqb-feedback error',msg);root.prepend(n);}
function isManual(q,key){return ['essay','code','image_based','audio_based','video_based'].includes(q.question_type)||(q.question_type==='hotspot'&&(!key||!key.correct_answer||typeof key.correct_answer!=='object'||Array.isArray(key.correct_answer)))||(q.question_type==='passage'&&(!Array.isArray(q.options)||q.options.length===0));}
async function load(){
 root.textContent='Loading grading queue…';
 var r=await db.from('academic_assessment_attempts').select('id,assessment_id,user_id,answers,question_order,score,max_score,status,grading_status,submitted_at').eq('grading_status','pending_review').in('status',['submitted','expired','flagged']).order('submitted_at',{ascending:true}).limit(100);
 if(r.error)throw r.error;
 var attempts=r.data||[];root.textContent='';
 var intro=el('section','aqb-panel');intro.append(el('h2','','Awaiting examiner review'),el('p','aqb-muted',attempts.length+' attempt(s) require manual marking. Grade every subjective question before finalising a result.'));root.appendChild(intro);
 if(!attempts.length){root.appendChild(el('div','aqb-empty','The grading queue is clear. No submitted attempts are awaiting manual review.'));return;}
 var ids=Array.from(new Set(attempts.map(x=>x.assessment_id)));
 var [assessments,questions]=await Promise.all([db.from('academic_assessments').select('id,title').in('id',ids),db.from('academic_assessment_questions').select('id,assessment_id,prompt,question_type,options,points').in('assessment_id',ids).eq('published',true)]);
 if(assessments.error)throw assessments.error;if(questions.error)throw questions.error;var questionIds=(questions.data||[]).map(q=>q.id);var keyResult=questionIds.length?await db.from('academic_assessment_answer_keys').select('question_id,marking_rubric,correct_answer').in('question_id',questionIds):{data:[],error:null};if(keyResult.error)throw keyResult.error;var keyById={};(keyResult.data||[]).forEach(k=>keyById[k.question_id]=k);
 var titles={};(assessments.data||[]).forEach(x=>titles[x.id]=x.title);
 attempts.forEach(function(attempt){
  var card=el('section','aqb-panel aqb-list'),manual=(questions.data||[]).filter(q=>q.assessment_id===attempt.assessment_id&&isManual(q,keyById[q.id])&&attempt.answers&&attempt.answers[q.id]!=null&&(!Array.isArray(attempt.question_order)||attempt.question_order.length===0||attempt.question_order.includes(q.id)));
  card.append(el('h2','',titles[attempt.assessment_id]||'Assessment'),el('p','aqb-muted','Candidate: '+attempt.user_id+' · Submitted: '+new Date(attempt.submitted_at).toLocaleString()+' · Status: '+attempt.status+' · Auto-marked: '+(attempt.score||0)+' / '+(attempt.max_score||0)));
  var scores={},scoreFields=[];if(attempt.status==='flagged'&&!manual.length)card.appendChild(el('p','aqb-feedback error','This attempt was auto-submitted by proctoring and contains no subjective responses. Review the event history, then finalise the objective score to resolve the flag.'));
  manual.forEach(function(q,index){
   var answer=attempt.answers&&attempt.answers[q.id],box=el('div','aqb-row');box.style.cssText='padding:14px 0;border-bottom:1px solid #dce5df';
   box.append(el('p','', (index+1)+'. '+q.prompt),el('span','aqb-tag',q.question_type.replace(/_/g,' ')+' · '+q.points+' marks'));
   if(keyById[q.id]&&keyById[q.id].marking_rubric){var rubric=keyById[q.id].marking_rubric;box.appendChild(el('p','aqb-muted','Marking rubric: '+(typeof rubric==='string'?rubric:(rubric.criteria||JSON.stringify(rubric)))));}
   var response=el('pre','aqb-help',answer==null?'No response supplied':typeof answer==='string'?answer:JSON.stringify(answer,null,2));response.style.whiteSpace='pre-wrap';response.style.overflowWrap='anywhere';box.append(el('h4','','Candidate response'),response);
   var field=el('label','aqb-field');field.appendChild(el('span','', 'Awarded marks (0–'+q.points+')'));var input=el('input');input.type='number';input.min='0';input.max=String(q.points);input.step='0.01';input.value='0';field.appendChild(input);box.appendChild(field);scoreFields.push({id:q.id,max:Number(q.points),input:input});card.appendChild(box);
  });
  var feedback=el('label','aqb-field');feedback.style.marginTop='12px';feedback.appendChild(el('span','','Examiner feedback'));var note=el('textarea');note.rows=3;note.placeholder='Feedback visible according to the result release policy';feedback.appendChild(note);card.appendChild(feedback);
  var save=el('button','aqb-button',attempt.status==='flagged'&&!manual.length?'Resolve proctoring review':'Finalise grading');save.type='button';save.addEventListener('click',async function(){
   var payload={};for(var i=0;i<scoreFields.length;i++){var f=scoreFields[i],n=Number(f.input.value);if(!Number.isFinite(n)||n<0||n>f.max){showError('Check the mark entered for each question.');return;}payload[f.id]=n;}
   if(Object.keys(payload).length!==manual.length){showError('All subjective questions must be graded.');return;}
   save.disabled=true;save.textContent='Saving grade…';
   try{var out=await db.rpc('admin_grade_academic_assessment_attempt',{p_attempt_id:attempt.id,p_question_scores:payload,p_feedback:note.value||null});if(out.error)throw out.error;save.textContent='Graded · '+out.data.percentage+'%';await load();}
   catch(e){showError(e.message||'Could not save grading.');save.disabled=false;save.textContent=attempt.status==='flagged'&&!manual.length?'Resolve proctoring review':'Finalise grading';}
  });card.appendChild(save);root.appendChild(card);
 });
}
async function ready(){db=window.CV_SB;if(!db)return;try{var a=await db.auth.getUser();user=a.data&&a.data.user;if(!user){root.textContent='Sign in as an administrator.';return;}var p=await db.from('profiles').select('role').eq('id',user.id).maybeSingle();if(p.error)throw p.error;if(!['admin','super_admin'].includes(p.data&&p.data.role)){root.textContent='Access restricted to authorised administrators.';return;}await load();}catch(e){root.textContent='Could not load the grading queue: '+(e.message||'Unknown error');}}
document.addEventListener('cv-ready',ready);if(window.CV_SB)ready();
})();