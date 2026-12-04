-- FUTA ICT pilot hierarchy, sourced from the official programme handbook.
-- No course, semester or calendar records are fabricated; those require current official curriculum/calendar evidence.
with school as (
 select i.id institution_id,f.id faculty_id
 from public.academic_institutions i
 join public.academic_faculties f on f.institution_id=i.id
 where i.slug='futa' and f.slug='sese'
), dept as (
 insert into public.academic_departments(institution_id,faculty_id,name,slug,description,published,sort_order)
 select institution_id,faculty_id,'Information and Communication Technology (ICT)','ict',
 'FUTA official programme profile: https://sese.futa.edu.ng/home/2795. The school overview also uses the name Information and Communication Technology Engineering; confirm the latest departmental naming with the school before changing this record.',
 true,1 from school
 on conflict(institution_id,slug) do update set faculty_id=excluded.faculty_id,name=excluded.name,description=excluded.description,published=true
 returning id,institution_id
), prog as (
 insert into public.academic_programmes(institution_id,department_id,name,slug,qualification,duration_years,published,sort_order)
 select institution_id,id,'Bachelor of Engineering in Information and Communication Technology','beng-ict',
 'B.Eng. (Hons)',5,true,1 from dept
 on conflict(department_id,slug) do update set name=excluded.name,qualification=excluded.qualification,duration_years=excluded.duration_years,published=true
 returning id
)
insert into public.academic_programme_levels(programme_id,label,level_code,sort_order,published)
select id,v.label,v.code,v.ord,true from prog
cross join (values ('100 Level','100L',1),('200 Level','200L',2),('300 Level','300L',3),('400 Level','400L',4),('500 Level','500L',5)) as v(label,code,ord)
on conflict(programme_id,label) do update set level_code=excluded.level_code,sort_order=excluded.sort_order,published=true;
