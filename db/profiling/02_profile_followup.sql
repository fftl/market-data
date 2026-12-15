-- 01_profile_store_raw.sql 결과에서 해석이 필요한 항목 후속 점검 (2단계)
-- 실행 계정: md_owner / 읽기만 함

\pset footer off
\timing on

\echo
\echo '=== [A] 상가업소번호 형식 패턴 (숫자→9, 영문→A로 바꿔서 묶음) ==='
SELECT regexp_replace(regexp_replace(store_id, '[0-9]', '9', 'g'), '[A-Za-z]', 'A', 'g') AS pattern,
       length(store_id) AS len,
       count(*) AS rows,
       min(store_id) AS example_min,
       max(store_id) AS example_max
FROM staging.store_raw
GROUP BY 1, 2 ORDER BY 3 DESC LIMIT 10;

\echo
\echo '=== [B] 지번코드가 19자리가 아닌 행 (지번본번지 NULL과 같은 행인지) ==='
SELECT length(jibun_code) AS jibun_code_len,
       count(*) AS rows,
       count(*) FILTER (WHERE jibun_main_no IS NULL) AS main_no_null,
       min(jibun_code) AS example_code,
       min(jibun_addr) AS example_addr
FROM staging.store_raw
WHERE jibun_code !~ '^[0-9]{19}$'
GROUP BY 1;

\echo
\echo '=== [C] 도로명코드 하나에 도로명이 여러 개인 경우 ==='
SELECT road_code, road_name, count(*) AS rows
FROM staging.store_raw
WHERE road_code IN (SELECT road_code FROM staging.store_raw GROUP BY 1 HAVING count(DISTINCT road_name) > 1)
GROUP BY 1, 2 ORDER BY 1, 3 DESC;

\echo
\echo '=== [D] 이름이 같은데 코드가 다른 행정동·법정동 (동명이동 여부) ==='
SELECT 'adm_dong' AS type, adm_dong_name AS name, string_agg(DISTINCT sigungu_name || ':' || adm_dong_code, ', ') AS codes
FROM staging.store_raw GROUP BY adm_dong_name HAVING count(DISTINCT adm_dong_code) > 1
UNION ALL
SELECT 'legal_dong', legal_dong_name, string_agg(DISTINCT sigungu_name || ':' || legal_dong_code, ', ')
FROM staging.store_raw GROUP BY legal_dong_name HAVING count(DISTINCT legal_dong_code) > 1;

\echo
\echo '=== [E] 값 분포: 대지구분, 층정보 상위 15 ==='
SELECT land_type_code, land_type_name, count(*) AS rows FROM staging.store_raw GROUP BY 1, 2 ORDER BY 3 DESC;
SELECT floor_info, count(*) AS rows FROM staging.store_raw GROUP BY 1 ORDER BY 2 DESC LIMIT 15;

\echo
\echo '=== [F] 좌표 소수 자릿수 (짧은 값 = 정밀도가 낮은 좌표) ==='
SELECT CASE WHEN longitude !~ '\.' THEN '정수'
            ELSE length(split_part(longitude, '.', 2))::text || '자리' END AS lon_decimals,
       count(*) AS rows
FROM staging.store_raw GROUP BY 1 ORDER BY 2 DESC LIMIT 8;

\echo
\echo '=== [G] 건물(지번코드) 하나당 상가 수 분포 ==='
SELECT count(*) AS buildings,
       round(avg(n), 2) AS avg_stores,
       percentile_disc(0.5) WITHIN GROUP (ORDER BY n) AS median_stores,
       max(n) AS max_stores
FROM (SELECT jibun_code, count(*) n FROM staging.store_raw GROUP BY 1) t;

\echo
\echo '=== [H] 표준산업분류가 비어 있는 행의 업종 분포 ==='
SELECT ind_l_name, ind_s_name, count(*) AS rows
FROM staging.store_raw WHERE ksic_code = ''
GROUP BY 1, 2 ORDER BY 3 DESC LIMIT 10;
