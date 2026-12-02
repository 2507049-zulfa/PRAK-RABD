DROP MATERIALIZED VIEW IF EXISTS mv_rekap_ipk_jurusan;
DROP VIEW IF EXISTS v_rekap_cabang_ipk_jurusan;
DROP TABLE IF EXISTS student, course, grade_report CASCADE;

-- 1. Buat tabel student (1.000 baris), course (50 baris), dan grade_report (50.000 baris).

-- Bersihkan objek lama jika ada
DROP MATERIALIZED VIEW IF EXISTS mv_rekap_ipk_jurusan;
DROP VIEW IF EXISTS v_rekap_ipk_jurusan;
DROP TABLE IF EXISTS grade_report, course, student CASCADE;

-- Tabel student (1.000 baris)
CREATE TABLE student (
    student_id VARCHAR(15) PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    major VARCHAR(20) NOT NULL,
    entry_year INT NOT NULL
);

-- Tabel course (50 baris)
CREATE TABLE course (
    course_id VARCHAR(15) PRIMARY KEY,
    course_name VARCHAR(100) NOT NULL,
    credits INT NOT NULL
);

-- Tabel grade_report (50.000 baris)
CREATE TABLE grade_report (
    grade_id SERIAL PRIMARY KEY,
    student_id VARCHAR(15) REFERENCES student(student_id),
    course_id VARCHAR(15) REFERENCES course(course_id),
    semester VARCHAR(20) NOT NULL,
    grade_point NUMERIC(3,2) NOT NULL
);

-- Isi 1.000 data mahasiswa
INSERT INTO student (student_id, name, major, entry_year)
SELECT
    'S' || LPAD(i::text, 5, '0'),
    'Mahasiswa ' || i,
    CASE (i % 5)
        WHEN 0 THEN 'cs'
        WHEN 1 THEN 'is'
        WHEN 2 THEN 'ee'
        WHEN 3 THEN 'me'
        ELSE 'ba'
    END,
    2021 + (i % 5)
FROM generate_series(1, 1000) AS i;

-- Isi 50 data mata kuliah
INSERT INTO course (course_id, course_name, credits)
SELECT
    'MK' || LPAD(i::text, 3, '0'),
    'Mata Kuliah ' || i,
    2 + (i % 3)
FROM generate_series(1, 50) AS i;

-- Isi 50.000 data nilai (grade_report)
INSERT INTO grade_report (student_id, course_id, semester, grade_point)
SELECT
    'S' || LPAD(((i % 1000) + 1)::text, 5, '0'),
    'MK' || LPAD(((i % 50) + 1)::text, 3, '0'),
    CASE (i % 4)
        WHEN 0 THEN '2024-1'
        WHEN 1 THEN '2024-2'
        WHEN 2 THEN '2025-1'
        ELSE '2025-2'
    END,
    ROUND((1.50 + ((i % 26) * 0.10))::numeric, 2)
FROM generate_series(1, 50000) AS i;

-- Perbarui statistik optimizer agar estimasi cost & rows akurat
ANALYZE student;
ANALYZE course;
ANALYZE grade_report;

-- Verifikasi jumlah baris
SELECT
    (SELECT COUNT(*) FROM student) AS total_student,
    (SELECT COUNT(*) FROM course) AS total_course,
    (SELECT COUNT(*) FROM grade_report) AS total_grade_report;

-- 2. Buat Standard View v_rekap_ipk_jurusan yang menghitung jumlah nilai yang masuk (COUNT) dan rata-rata nilai (AVG) per major (jurusan) dan semester. 
CREATE OR REPLACE VIEW v_rekap_ipk_jurusan AS
SELECT
    s.major,
    gr.semester,
    COUNT(gr.grade_id) AS jumlah_nilai,
    ROUND(AVG(gr.grade_point), 2) AS rata_rata_ipk
FROM student s
JOIN grade_report gr ON s.student_id = gr.student_id
JOIN course c ON gr.course_id = c.course_id
GROUP BY s.major, gr.semester;

-- 3. Jalankan EXPLAIN ANALYZE untuk filter major = 'CS' dan catat Execution Time serta Total Cost sebagai Baseline.  
EXPLAIN ANALYZE
SELECT * FROM v_rekap_ipk_jurusan
WHERE major = 'cs';

-- 4. Lakukan optimasi dengan mengubahnya menjadi Materialized View mv_rekap_ipk_jurusan (tambahkan indeks pada kolom major jika diperlukan). 
CREATE MATERIALIZED VIEW mv_rekap_ipk_jurusan AS
SELECT
    s.major,
    gr.semester,
    COUNT(gr.grade_id) AS jumlah_nilai,
    ROUND(AVG(gr.grade_point), 2) AS rata_rata_ipk
FROM student s
JOIN grade_report gr ON s.student_id = gr.student_id
JOIN course c ON gr.course_id = c.course_id
GROUP BY s.major, gr.semester;

-- Tambahkan indeks pada kolom major
CREATE INDEX idx_mv_rekap_ipk_major ON mv_rekap_ipk_jurusan (major);

-- Jalankan ulang EXPLAIN ANALYZE setelah optimasi
EXPLAIN ANALYZE
SELECT *
FROM mv_rekap_ipk_jurusan
WHERE major = 'cs';

