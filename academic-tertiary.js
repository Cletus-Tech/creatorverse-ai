(function(){
'use strict';
var root=document.getElementById('institutionResults');
var search=document.getElementById('institutionSearch');
var clear=document.getElementById('clearInstitutionSearch');
var status=document.getElementById('catalogueStatus');
var filters=[].slice.call(document.querySelectorAll('.tertiary-filters button'));
var type='all',db=null,trail=[],request=0;
function el(tag,cls,txt){var n=document.createElement(tag);if(cls)n.className=cls;if(txt!==undefined)n.textContent=txt;return n;}
function node(title,description,detail){root.textContent='';var box=el('div','catalogue-empty');box.appendChild(el('b','','CV'));box.appendChild(el('h3','',title));box.appendChild(el('p','',description));if(detail)box.appendChild(el('small','',detail));root.appendChild(box);}
function crumbs(){var bar=el('div','academic-crumbs');var home=el('button','academic-crumb','Institutions');home.type='button';home.addEventListener('click',function(){trail=[];renderInstitutions();});bar.appendChild(home);trail.forEach(function(item,i){bar.appendChild(el('span','academic-crumb-sep','/'));var b=el('button','academic-crumb',item.label);b.type='button';b.addEventListener('click',function(){trail=trail.slice(0,i+1);loadLevel();});bar.appendChild(b);});root.appendChild(bar);}
function cards(rows,kind,onPick){var grid=el('div','institution-card-grid');rows.forEach(function(row){var b=el('button','institution-card');b.type='button';b.appendChild(el('span','',kind));b.appendChild(el('strong','',row.name||row.title||row.course_code||'Untitled'));var detail=[row.city,row.state_region,row.country_code,row.qualification,row.course_code,row.credit_units!=null?row.credit_units+' units':null].filter(Boolean).join(' · ');if(row.description)detail=row.description;if(detail)b.appendChild(el('small','',detail));b.appendChild(el('em','','Open →'));b.addEventListener('click',function(){onPick(row);});grid.appendChild(b);});root.appendChild(grid);}
function fail(e){console.error('CreatorVerse Academic catalogue:',e);status.textContent='Catalogue unavailable';node('We could not load this academic catalogue','Please refresh and try again. Your learning records have not been changed.','If the issue continues, contact CreatorVerse support.');}
async function query(table,columns,field,value,extra){var q=db.from(table).select(columns).eq(field,value).eq('published',true).order('sort_order',{ascending:true});if(extra)q=extra(q);var r=await q;if(r.error)throw r.error;return r.data||[];}
async function renderInstitutions(){
 if(!db){node('Connecting to the verified institution directory','Please wait while CreatorVerse connects to its academic catalogue.');return;}
 var seq=++request;status.textContent='Loading directory…';root.textContent='';
 try{var q=db.from('academic_institutions').select('id,slug,name,institution_type,city,state_region,country_code').eq('published',true).eq('verification_status','verified').order('name');if(type!=='all')q=q.eq('institution_type',type);var term=(search.value||'').replace(/[(),.%]/g,' ').trim();if(term)q=q.or('name.ilike.%'+term+'%,city.ilike.%'+term+'%,state_region.ilike.%'+term+'%');var r=await q;if(seq!==request)return;if(r.error)throw r.error;status.textContent='Verified directory · '+r.data.length+' institutions';if(!r.data.length){node('No published institutions yet','The verified directory is connected, but no institution records have been published for this filter.','Institutions appear only after an administrator verifies and publishes their official details.');return;}cards(r.data,'Verified '+(type==='all'?'institution':type),function(row){trail=[{kind:'institution',id:row.id,label:row.name,row:row}];loadLevel();});}
 catch(e){if(seq===request)fail(e);}
}
async function loadLevel(){
 if(!db||!trail.length)return renderInstitutions();
 var seq=++request,cur=trail[trail.length-1];root.textContent='';crumbs();status.textContent='Loading '+cur.kind+'…';
 try{
  var rows=[],table='',field='',columns='id,name,description,sort_order';
  if(cur.kind==='institution'){table='academic_faculties';field='institution_id';columns='id,name,description,sort_order';}
  else if(cur.kind==='faculty'){table='academic_departments';field='faculty_id';columns='id,name,description,sort_order';}
  else if(cur.kind==='department'){table='academic_programmes';field='department_id';columns='id,name,description,qualification,programme_code,duration_years,sort_order';}
  else if(cur.kind==='programme'){table='academic_programme_levels';field='programme_id';columns='id,label,level_code,sort_order';}
  else if(cur.kind==='level'){table='academic_courses';field='programme_level_id';columns='id,course_code,title,description,credit_units,sort_order';}
  else if(cur.kind==='course'){table='academic_course_resources';field='course_id';columns='id,title,description,resource_type,external_url,storage_path,file_name,sort_order';}
  else return;
  if(cur.kind==='faculty') rows=await query(table,columns,field,cur.id,function(q){return q.eq('institution_id',trail[0].id);});
  else rows=await query(table,columns,field,cur.id);
  if(seq!==request)return;
  status.textContent=cur.label+' · '+rows.length+' items';
  if(!rows.length){var label=cur.kind==='course'?'learning resources':'published '+(cur.kind==='institution'?'faculties':cur.kind==='faculty'?'departments':cur.kind==='department'?'programmes':cur.kind==='programme'?'levels':'courses');var box=el('div','catalogue-empty');box.appendChild(el('b','','CV'));box.appendChild(el('h3','',cur.kind==='course'?'No resources published yet':'This section is being prepared'));box.appendChild(el('p','', 'There are no '+label+' under '+cur.label+' yet. The academic administrator can add and publish verified content.'));root.appendChild(box);return;}
  if(cur.kind==='course'){await renderResources(rows);return;}
  var kind=cur.kind==='institution'?'Faculty / School':cur.kind==='faculty'?'Department':cur.kind==='department'?'Programme':cur.kind==='programme'?'Level / Stage':'Course';
  cards(rows,kind,function(row){var next={id:row.id,kind:cur.kind==='institution'?'faculty':cur.kind==='faculty'?'department':cur.kind==='department'?'programme':cur.kind==='programme'?'level':'course',label:row.name||row.label||row.title||row.course_code,row:row};trail.push(next);loadLevel();});
 }catch(e){if(seq===request)fail(e);}
}
async function renderResources(rows){var grid=el('div','institution-card-grid');for(const r of rows){var card=el('article','institution-card');card.appendChild(el('span','',r.resource_type.replace(/_/g,' ')));card.appendChild(el('strong','',r.title));if(r.description)card.appendChild(el('small','',r.description));var url=r.external_url;if(!url&&r.storage_path){try{var signed=await db.storage.from('academic-resources').createSignedUrl(r.storage_path,3600);if(!signed.error)url=signed.data.signedUrl;}catch(e){console.warn('Could not sign academic resource',e);}}if(url){var link=el('a','academic-resource-link','Open resource ↗');link.href=url;link.target='_blank';link.rel='noopener noreferrer';card.appendChild(link);}else card.appendChild(el('small','','Resource file is not currently available.'));grid.appendChild(card);}root.appendChild(grid);}
function ready(){if(window.CV_SB){db=window.CV_SB;renderInstitutions();}}
search.addEventListener('input',function(){if(!trail.length)renderInstitutions();});
clear.addEventListener('click',function(){search.value='';search.focus();trail=[];renderInstitutions();});
filters.forEach(function(b){b.addEventListener('click',function(){type=b.dataset.type;trail=[];filters.forEach(function(x){x.classList.toggle('active',x===b);x.setAttribute('aria-pressed',String(x===b));});renderInstitutions();});});
document.addEventListener('cv-ready',ready);document.addEventListener('cv-sdk-error',function(){fail(new Error('Supabase client unavailable'));});
if(window.CV_SB)ready();else node('Connecting to the academic directory','Loading verified institutions and their academic structures.');
})();