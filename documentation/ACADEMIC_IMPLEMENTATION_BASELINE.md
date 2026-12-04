# CreatorVerse Academic — implementation baseline

Date: 2026-12-04
Status: Phase 1 foundation implemented; vertical-slice delivery continues.

## Product boundary

CreatorVerse Academic is a first-class division of CreatorVerse and ships on the existing website plus the independent Flutter Android/iOS client. It is not Syntax Studio and it is not the CreatorVerse Academy partner-admissions workflow.

Two distinct academic pathways:
- Secondary: WAEC, NECO, JAMB, GCE and other approved examination pathways, organised as exam board → subject → syllabus topic → lesson/resource → practice and mock assessment.
- Tertiary: institution → faculty/school → department → programme → level/stage → academic term/semester → course → lecture materials/resources.

Academic institution records must be source-verified before public publication. Never seed guessed faculty/department/course data or present a blank catalogue as populated.

## Existing CreatorVerse Academy boundary

The existing CreatorVerse Academy remains the digital-skills and creator/instructor/teacher/exhibitor admissions product. Its existing users, course catalogue, applications, interviews, payments, progress and certificates must be preserved. Normal academic students must not be routed into partner applications or interviews.

## Data model delivered 2026-12-04

Additive Supabase migration: `20261204181336_creatorverse_academic_catalogue_foundation`.

Tables:
- Tertiary: academic_institutions, academic_faculties, academic_departments, academic_programmes, academic_programme_levels, academic_terms, academic_courses, academic_course_resources.
- Secondary: academic_exam_boards, academic_exam_subjects, academic_exam_topics, academic_exam_resources.
- Student: academic_learning_progress.

All tables have RLS. Public reads are limited to published catalogue rows, and tertiary institutions must be verified and published. Writes are restricted to admin/super_admin policies. Learning progress is user-owned.

## Implemented client work

- Website tertiary directory queries the verified live catalogue and supports institution → faculty → department → programme → level → course → resource navigation.
- Website examination pathways query published boards, subjects, syllabus topics and learning resources.
- Unified Super Admin console includes Academic Catalogue management forms for institutions, academic structures, courses, exam boards, subjects, topics and resources, including record editing.
- Flutter Academic landing, examination browser and tertiary catalogue screens query the same Supabase tables natively.
- Flutter app route handling opens examination subject pathways natively.

## Known limitations / next milestones

1. Add and verify initial institution/exam-board records through the admin console; do not publish until source review is complete.
2. Build secure CBT/assessment schema and server-side grading so answer keys are never exposed to student clients.
3. Add secure private PDF/file upload and signed-download workflows. Current resource records accept a private storage path or external URL; private storage delivery is not yet connected.
4. Add student academic profile, course registration/enrolment, progress across exam resources, GPA calculator, timetable and study planner.
5. Add course note reader, offline cache and revision/recall experience.
6. Extend admin analytics, moderation, audit logs and bulk import with validation.
7. Run full browser, Android and iOS QA, accessibility, performance and security review.

## Release rule

A screen or schema is not a completed workflow until it has populated test data, role-based end-to-end tests and successful deployment/build evidence. No feature may be called live solely because a table or UI exists.
