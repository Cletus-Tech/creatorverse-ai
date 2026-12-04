-- Initial verified Nigerian Academic catalogue entries.
-- Sources: official FUTA, WAEC, NECO and JAMB websites.
insert into public.academic_institutions
(slug,name,institution_type,country_code,state_region,city,official_website,verification_status,published,verified_source_url,verified_at)
values('futa','Federal University of Technology, Akure','university','NG','Ondo','Akure','https://www.futa.edu.ng/','verified',true,'https://www.futa.edu.ng/',now())
on conflict(slug) do update set name=excluded.name,institution_type=excluded.institution_type,country_code=excluded.country_code,state_region=excluded.state_region,city=excluded.city,official_website=excluded.official_website,verification_status='verified',published=true,verified_source_url=excluded.verified_source_url,verified_at=now(),updated_at=now();
insert into public.academic_faculties(institution_id,name,slug,published,sort_order)
select i.id,v.name,v.slug,true,v.sort_order from public.academic_institutions i
cross join (values
 ('School of Earth and Mineral Sciences','sems',1),
 ('School of Life Sciences','sls',2),
 ('School of Physical Sciences','sps',3),
 ('School of Logistics and Innovation Technology','slit',4),
 ('School of Infrastructure, Minerals and Manufacturing Engineering','simme',5),
 ('School of Electrical Systems Engineering','sese',6),
 ('School of Agriculture and Agricultural Technology','saat',7),
 ('School of Environmental Technology','set',8),
 ('College of Health Sciences','chs',9),
 ('School of Computing','soc',10),
 ('School of Postgraduate Studies','spgs',11)
) as v(name,slug,sort_order) where i.slug='futa'
on conflict(institution_id,slug) do update set name=excluded.name,published=true,sort_order=excluded.sort_order;
insert into public.academic_exam_boards(slug,name,description,country_code,official_website,published,sort_order)
values
('waec','West African Examinations Council (WAEC)','Official WAEC examination and candidate services. Subject lists and learning resources will be added only after the applicable syllabus is checked.','NG','https://www.waeconline.org.ng/',true,1),
('neco','National Examinations Council (NECO)','Official NECO examination pathways. Subject lists and learning resources will be added only after the applicable syllabus is checked.','NG','https://neco.gov.ng/',true,2),
('jamb','Joint Admissions and Matriculation Board (JAMB)','Official JAMB UTME and admissions pathway. Subject combinations and topic materials will be added only after the current official syllabus is checked.','NG','https://www.jamb.gov.ng/',true,3)
on conflict(slug) do update set name=excluded.name,description=excluded.description,official_website=excluded.official_website,published=true,sort_order=excluded.sort_order;
