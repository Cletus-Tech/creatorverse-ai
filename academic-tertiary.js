(function(){
'use strict';
var root=document.getElementById('institutionResults');
var search=document.getElementById('institutionSearch');
var clear=document.getElementById('clearInstitutionSearch');
var status=document.getElementById('catalogueStatus');
var filters=[].slice.call(document.querySelectorAll('.tertiary-filters button'));
var type='all',ownership='all',db=null,trail=[],request=0;\nvar ownershipFilters=document.getElementById('ownershipFilters');\nvar ownershipButtons=[].slice.call(document.querySelectorAll('.tertiary-ownership-filters button'));
function el(tag,cls,txt){var n=document.createElement(tag);if(cls)n.className=cls;if(txt!==undefined)n.textContent=txt;return n;}
function node(title,description,detail){root.textContent='';var box=el('div','catalogue-empty');box.appendChild(el('b','','CV'));box.appendChild(el('h3','',title));box.appendChild(el('p','',description));if(detail)box.appendChild(el('small','',detail));root.appendChild(box);}
function crumbs(){var bar=el('div','academic-crumbs');var home=el('button','academic-crumb','Institutions');home.type='button';home.addEventListener('click',function(){trail=[];renderInstitutions();});bar.appendChild(home);trail.forEach(function(item,i){bar.appendChild(el('span','academic-crumb-sep','/'));var b=el('button','academic-crumb',item.label);b.type='button';b.addEventListener('click',function(){trail=trail.slice(0,i+1);loadLevel();});bar.appendChild(b);});root.appendChild(bar);}
function cards(rows,kind,onPick){var grid=el('div','institution-card-grid');rows.forEach(function(row){var b=el('button','institution-card');b.type='button';if(row.logo_url){var logo=el('img','');logo.src=row.logo_url;logo.alt=(row.name||'Institution')+' official logo';logo.width=54;logo.height=54;logo.style.objectFit='contain';logo.referrerPolicy='no-referrer';b.appendChild(logo);}else b.appendChild(el('span','',kind));b.appendChild(el('strong','',row.name||row.title||row.course_code||'Untitled'));var detail=[row.city,row.state_region,row.country_code,row.year_established?'Est. '+row.year_established:null,row.qualification,row.course_code,row.credit_units!=null?row.credit_units+' units':null].filter(Boolean).join(' · ');if(row.description)detail=row.description;if(detail)b.appendChild(el('small','',detail));b.appendChild(el('em','','Open →'));b.addEventListener('click',function(){onPick(row);});grid.appendChild(b);});root.appendChild(grid);}
function institutionLinks(row){if(!row)return;var panel=el('div','institution-card');panel.style.display='flex';panel.style.flexDirection='row';panel.style.alignItems='center';panel.style.gap='14px';if(row.logo_url){var img=el('img','');img.src=row.logo_url;img.alt=row.name+' official logo';img.width=68;img.height=68;img.style.objectFit='contain';img.referrerPolicy='no-referrer';panel.appendChild(img);}var info=el('div','');info.style.flex='1';info.appendChild(el('strong','',row.name));info.appendChild(el('small','', 'Official institution links'));panel.appendChild(info);[['Official website',row.official_website],['Admissions portal',row.official_admissions_url]].forEach(function(item){if(!item[1])return;try{var u=new URL(item[1]);if(!['https:','http:'].includes(u.protocol))return;var a=el('a','academic-resource-link',item[0]+' ↗');a.href=u.href;a.target='_blank';a.rel='noopener noreferrer';panel.appendChild(a);}catch(_){}});root.appendChild(panel);}
function fail(e){console.error('CreatorVerse Academic catalogue:',e);status.textContent='Catalogue unavailable';node('We could not load this academic catalogue','Please refresh and try again. Your learning records have not been changed.','If the issue continues, contact CreatorVerse support.');}
async function query(table,columns,field,value,extra){var q=db.from(table).select(columns).eq(field,value).eq('published',true).order('sort_order',{ascending:true});if(extra)q=extra(q);var r=await q;if(r.error)throw r.error;return r.data||[];}
async function renderInstitutions(){
 if(!db){node('Connecting to the verified institution directory','Please wait while CreatorVerse connects to its academic catalogue.');return;}
 var seq=++request;status.textContent='Loading directory…';root.textContent='';
 try{var q=db.from('academic_institutions').select('id,slug,name,institution_type,ownership_type,year_established,city,state_region,country_code,logo_url,official_website,official_admissions_url').eq('published',true).eq('verification_status','verified').order('name');if(type!=='all')q=q.eq('institution_type',type);if(type==='university'&&ownership!=='all')q=q.eq('ownership_type',ownership);var term=(search.value||'').replace(/[(),.%]/g,' ').trim();if(term)q=q.or('name.ilike.%'+term+'%,city.ilike.%'+term+'%,state_region.ilike.%'+term+'%');var r=await q;if(seq!==request)return;if(r.error)throw r.error;status.textContent='Verified directory · '+r.data.length+' institutions';if(!r.data.length){node('No published institutions yet','The verified directory is connected, but no institution records have been published for this filter.','Institutions appear only after an administrator verifies and publishes their official details.');return;}cards(r.data,'Verified '+(type==='all'?'institution':type),function(row){trail=[{kind:'institution',id:row.id,label:row.name,row:row}];loadLevel();});}
 catch(e){if(seq===request)fail(e);}
}
async function loadLevel(){
 if(!db||!trail.length)return renderInstitutions();
 var seq=++request,cur=trail[trail.length-1];root.textContent='';crumbs();if(cur.kind==='institution')institutionLinks(cur.row);status.textContent='Loading '+cur.kind+'…';
 try{
  var rows=[],table='',field='',columns='id,name,description,sort_order';
  if(cur.kind==='institution'){table='academic_faculties';field='institution_id';columns='id,name,description,sort_order';}
  else if(cur.kind==='faculty'){table='academic_departments';field='faculty_id';columns='id,name,description,sort_order';}
  else if(cur.kind==='department'){table='academic_programmes';field='department_id';columns='id,name,description,qualification,programme_code,duration_years,sort_order';}
  else if(cur.kind==='programme'){table='academic_programme_levels';field='programme_id';columns='id,label,level_code,sort_order';}
  else if(cur.kind==='level'){
   var terms=await db.from('academic_terms').select('id,name,academic_year,term_index,starts_on,ends_on').eq('institution_id',trail[0].id).eq('published',true).order('academic_year',{ascending:false}).order('term_index');
   if(terms.error)throw terms.error;rows=terms.data||[];
  }
  else if(cur.kind==='term'){
   var courseQuery=db.from('academic_courses').select('id,course_code,title,description,credit_units').eq('programme_level_id',trail[trail.length-2].id).eq('term_id',cur.id).eq('published',true).eq('status','published').order('course_code');
   var courseResult=await courseQuery;if(courseResult.error)throw courseResult.error;rows=courseResult.data||[];
  }
  else if(cur.kind==='course'){table='academic_course_resources';field='course_id';columns='id,title,description,resource_type,external_url,storage_path,file_name,sort_order';}
  else return;
  if(table){
   var q=db.from(table).select(columns).eq(field,cur.id).eq('published',true);
   if(cur.kind==='faculty')q=q.eq('institution_id',trail[0].id);
   if(cur.kind==='course')q=q.order('sort_order',{ascending:true});
   else q=q.order('sort_order',{ascending:true});
   var result=await q;if(result.error)throw result.error;rows=result.data||[];
  }
  if(seq!==request)return;
  status.textContent=cur.label+' · '+rows.length+' items';
  if(!rows.length){
   var what=cur.kind==='level'?'published academic terms':cur.kind==='term'?'published courses':cur.kind==='course'?'learning resources':'published '+(cur.kind==='institution'?'faculties':cur.kind==='faculty'?'departments':cur.kind==='department'?'programmes':'levels');
   var box=el('div','catalogue-empty');box.appendChild(el('b','','CV'));box.appendChild(el('h3','',cur.kind==='course'?'No resources published yet':cur.kind==='term'?'No courses published for this semester':'This section is being prepared'));box.appendChild(el('p','', 'There are no '+what+' under '+cur.label+' yet. The academic administrator can add and publish verified content.'));root.appendChild(box);return;
  }
  if(cur.kind==='course'){await renderResources(rows);return;}
  if(cur.kind==='term'){cards(rows,'Course',function(row){location.href='academic-course.html?id='+encodeURIComponent(row.id);});return;}
  if(cur.kind==='level'){cards(rows,'Academic term / semester',function(row){trail.push({id:row.id,kind:'term',label:row.name+' · '+row.academic_year,row:row});loadLevel();});return;}
  var kind=cur.kind==='institution'?'Faculty / School':cur.kind==='faculty'?'Department':cur.kind==='department'?'Programme':'Level / Stage';
  cards(rows,kind,function(row){var next={id:row.id,kind:cur.kind==='institution'?'faculty':cur.kind==='faculty'?'department':cur.kind==='department'?'programme':'level',label:row.name||row.label||row.title||row.course_code,row:row};trail.push(next);loadLevel();});
 }catch(e){if(seq===request)fail(e);}
}
async function renderResources(rows){
 var grid=el('div','institution-card-grid'),user=null,progress={};
 try{var auth=await db.auth.getUser();user=auth.data&&auth.data.user;if(user&&rows.length){var ids=rows.map(function(x){return x.id;});var p=await db.from('academic_learning_progress').select('resource_id,completed_at').eq('user_id',user.id).in('resource_id',ids);if(p.error)throw p.error;(p.data||[]).forEach(function(x){progress[x.resource_id]=x;});}}
 catch(e){console.warn('Academic progress could not be loaded',e);}
 for(const r of rows){
  var card=el('article','institution-card');card.appendChild(el('span','',r.resource_type.replace(/_/g,' ')));card.appendChild(el('strong','',r.title));if(r.description)card.appendChild(el('small','',r.description));
  var url=r.external_url;if(!url&&r.storage_path){try{var signed=await db.storage.from('academic-resources').createSignedUrl(r.storage_path,3600);if(!signed.error)url=signed.data.signedUrl;}catch(e){console.warn('Could not sign academic resource',e);}}
  if(url){var link=el('a','academic-resource-link','Open resource ↗');link.href=url;link.target='_blank';link.rel='noopener noreferrer';link.addEventListener('click',function(){if(!user)return;db.from('academic_learning_progress').upsert({user_id:user.id,resource_id:r.id,completed_at:progress[r.id]?progress[r.id].completed_at:null,last_opened_at:new Date().toISOString()},{onConflict:'user_id,resource_id'}).then(function(result){if(result.error)console.warn('Progress update failed',result.error);});});card.appendChild(link);}
  if(user){var wrap=el('label','academic-progress-toggle');const check=el('input');check.type='checkbox';check.checked=!!(progress[r.id]&&progress[r.id].completed_at);check.addEventListener('change',async function(){check.disabled=true;var result=await db.from('academic_learning_progress').upsert({user_id:user.id,resource_id:r.id,completed_at:check.checked?new Date().toISOString():null,last_opened_at:new Date().toISOString()},{onConflict:'user_id,resource_id'});check.disabled=false;if(result.error){check.checked=!check.checked;console.error(result.error);status.textContent='Could not save progress';}});wrap.appendChild(check);wrap.appendChild(document.createTextNode(' Mark completed'));card.appendChild(wrap);}
  else card.appendChild(el('small','','Sign in to save your course progress across devices.'));
  grid.appendChild(card);
 }
 root.appendChild(grid);
}
function ready(){if(window.CV_SB){db=window.CV_SB;renderInstitutions();}}
search.addEventListener('input',function(){if(!trail.length)renderInstitutions();});
clear.addEventListener('click',function(){search.value='';search.focus();trail=[];renderInstitutions();});
filters.forEach(function(b){b.addEventListener('click',function(){type=b.dataset.type;ownership='all';trail=[];filters.forEach(function(x){x.classList.toggle('active',x===b);x.setAttribute('aria-pressed',String(x===b));});if(ownershipFilters)ownershipFilters.hidden=type!=='university';ownershipButtons.forEach(function(x){var active=x.dataset.ownership==='all';x.classList.toggle('active',active);x.setAttribute('aria-pressed',String(active));});renderInstitutions();});});
ownershipButtons.forEach(function(b){b.addEventListener('click',function(){ownership=b.dataset.ownership;trail=[];ownershipButtons.forEach(function(x){var active=x===b;x.classList.toggle('active',active);x.setAttribute('aria-pressed',String(active));});renderInstitutions();});});
document.addEventListener('cv-ready',ready);document.addEventListener('cv-sdk-error',function(){fail(new Error('Supabase client unavailable'));});
if(window.CV_SB)ready();else node('Connecting to the academic directory','Loading verified institutions and their academic structures.');
})();