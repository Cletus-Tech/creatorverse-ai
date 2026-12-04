(function(){
'use strict';
var db=null,initialized=false,content=document.getElementById('primaryContent'),status=document.getElementById('primaryStatus'),heading=document.getElementById('primarySectionTitle'),crumbs=document.getElementById('primaryBreadcrumbs');
var state={level:null,subject:null,topic:null};
function node(tag,cls,text){var n=document.createElement(tag);if(cls)n.className=cls;if(text!==undefined)n.textContent=text;return n;}
function setStatus(message){status.textContent=message;}
function setCrumbs(){
 crumbs.textContent='';
 var items=[{label:'Levels',action:showLevels}];
 if(state.level)items.push({label:state.level.label,action:showSubjects});
 if(state.subject)items.push({label:state.subject.name,action:showTopics});
 if(state.topic)items.push({label:state.topic.title,action:showResources});
 items.forEach(function(item){var b=node('button','',item.label);b.type='button';b.addEventListener('click',item.action);crumbs.appendChild(b);});
}
function empty(message){content.textContent='';var box=node('div','primary-empty',message);box.style.gridColumn='1/-1';content.appendChild(box);}
function card(title,description,meta,action){
 var b=node('button','primary-card');b.type='button';b.appendChild(node('strong','',title));
 if(description)b.appendChild(node('span','',description));
 if(meta)b.appendChild(node('em','',meta));
 b.addEventListener('click',action);content.appendChild(b);
}
async function query(table,columns,filters){
 var q=db.from(table).select(columns).eq('published',true);
 Object.keys(filters||{}).forEach(function(k){q=q.eq(k,filters[k]);});
 var r=await q.order('sort_order');if(r.error)throw r.error;return r.data||[];
}
async function showLevels(){
 state={level:null,subject:null,topic:null};heading.textContent='Choose your level';setCrumbs();content.textContent='';setStatus('Loading published curricula…');
 try{var rows=await query('academic_primary_levels','id,label,country_code,curriculum_code,curriculum_authority,description,age_min,age_max,min_subject_count,max_subject_count',{});
  if(!rows.length){setStatus('');empty('No primary curriculum has been published yet. The pathway is ready; reviewed curriculum levels and subjects will appear here when an Academic administrator publishes them.');return;}
  setStatus(rows.length+' published learning level'+(rows.length===1?'':'s'));
  rows.forEach(function(r){var ages=r.age_min!=null?'Ages '+r.age_min+'–'+(r.age_max==null?'':r.age_max):'';var subjectCount=r.min_subject_count!=null?' · '+r.min_subject_count+'–'+r.max_subject_count+' subjects':'';card(r.label,r.description||r.curriculum_authority||r.curriculum_code,r.country_code+' · '+r.curriculum_code+(r.curriculum_authority?' · '+r.curriculum_authority:'')+(ages?' · '+ages:'')+subjectCount,function(){state.level=r;showSubjects();});});
 }catch(e){setStatus('');empty('The primary catalogue could not be loaded. Check your connection and try again.');console.error(e);}
}
async function showSubjects(){
 state.subject=null;state.topic=null;heading.textContent=state.level.label+' · Subjects';setCrumbs();content.textContent='';setStatus('Loading subjects…');
 try{var rows=await query('academic_primary_subjects','id,name,description,offering_type,offering_note',{level_id:state.level.id});
  if(!rows.length){setStatus('');empty('No subjects have been published for this level yet.');return;}
  setStatus(rows.length+' published subject'+(rows.length===1?'':'s'));
  rows.forEach(function(r){card(r.name,[r.description,r.offering_note].filter(Boolean).join(' · '),String(r.offering_type||'core').toUpperCase()+' · Open subject →',function(){state.subject=r;showTopics();});});
 }catch(e){setStatus('');empty('Subjects could not be loaded. Please try again.');console.error(e);}
}
async function showTopics(){
 state.topic=null;heading.textContent=state.subject.name+' · Topics';setCrumbs();content.textContent='';setStatus('Loading topics…');
 try{var rows=await query('academic_primary_topics','id,title,learning_objectives',{subject_id:state.subject.id});
  if(!rows.length){setStatus('');empty('No topics have been published for this subject yet.');return;}
  setStatus(rows.length+' published topic'+(rows.length===1?'':'s'));
  rows.forEach(function(r){card(r.title,r.learning_objectives,'View learning resources →',function(){state.topic=r;showResources();});});
 }catch(e){setStatus('');empty('Topics could not be loaded. Please try again.');console.error(e);}
}
async function openResource(r,link){
 try{
  var url=r.external_url||'';
  if(url){var parsed=new URL(url);if(!['http:','https:'].includes(parsed.protocol))throw new Error('Only secure web links are supported.');url=parsed.href;}
  if(!url&&r.storage_path){var signed=await db.storage.from('academic-resources').createSignedUrl(r.storage_path,900);if(signed.error)throw signed.error;url=signed.data.signedUrl;}
  if(!url)throw new Error('No resource link is available.');
  link.href=url;link.target='_blank';link.rel='noopener noreferrer';link.textContent='Open resource ↗';link.removeAttribute('aria-disabled');
 }catch(e){link.textContent='Resource unavailable';link.setAttribute('aria-disabled','true');console.error(e);}
}
async function showResources(){
 heading.textContent=state.topic.title+' · Learning resources';setCrumbs();content.textContent='';setStatus('Loading resources…');
 try{var rows=await query('academic_primary_resources','id,title,description,resource_type,external_url,storage_path',{topic_id:state.topic.id});
  if(!rows.length){setStatus('');empty('No learning resources have been published for this topic yet.');return;}
  setStatus(rows.length+' published resource'+(rows.length===1?'':'s'));
  rows.forEach(function(r){var b=node('article','primary-card');b.appendChild(node('strong','',r.title));if(r.description)b.appendChild(node('span','',r.description));b.appendChild(node('em','',r.resource_type.replace(/_/g,' ')));var a=node('a','', 'Preparing resource…');a.style.color='#8de0c6';a.setAttribute('aria-disabled','true');a.addEventListener('click',function(ev){if(a.getAttribute('aria-disabled')==='true')ev.preventDefault();});b.appendChild(a);content.appendChild(b);openResource(r,a);});
 }catch(e){setStatus('');empty('Learning resources could not be loaded. Please try again.');console.error(e);}
}
function ready(){if(initialized)return;db=window.CV_SB;if(!db){setStatus('Learning services are not available right now.');return;}initialized=true;showLevels();}
window.addEventListener('cv-ready',ready);if(window.CV_SB)ready();
})();