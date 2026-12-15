-- staging.store_raw 원본 프로파일링 (2단계)
-- 실행: 레포 루트에서
--   docker exec -i -e PGPASSWORD="$MD_OWNER_PASSWORD" marketdata-pg \
--     psql -h 127.0.0.1 -U md_owner -d marketdata -f - < db/profiling/01_profile_store_raw.sql
--
-- 읽기만 한다 (데이터를 바꾸지 않음). 결과는 docs/data-profile.md 에 기록한다.
-- 빈 값은 두 종류를 따로 센다: NULL(따옴표 없는 빈 칸) / '' (따옴표 있는 빈 문자열)

\pset footer off
\timing on

\echo
\echo '=== [1] 전체 건수와 식별자(상가업소번호) ==='
SELECT count(*)                                          AS total_rows,
       count(DISTINCT store_id)                          AS distinct_store_id,
       count(*) - count(DISTINCT store_id)               AS dup_extra_rows,
       count(*) FILTER (WHERE store_id IS NULL OR store_id = '') AS empty_store_id
FROM staging.store_raw;

\echo
\echo '=== [2] 컬럼별 누락·고유값·길이 (NULL / 빈 문자열 따로) ==='
WITH kv AS (
    SELECT key, value
    FROM staging.store_raw r,
         jsonb_each_text(to_jsonb(r) - 'loaded_at')
)
SELECT key                                              AS column_name,
       count(*) FILTER (WHERE value IS NULL)            AS null_cnt,
       count(*) FILTER (WHERE value = '')               AS empty_cnt,
       round(100.0 * count(*) FILTER (WHERE value IS NULL OR value = '') / count(*), 2) AS missing_pct,
       count(DISTINCT value)                            AS distinct_cnt,
       min(length(value)) FILTER (WHERE value <> '')    AS min_len,
       max(length(value))                               AS max_len
FROM kv
GROUP BY key
ORDER BY array_position(ARRAY[
  'store_id','store_name','branch_name','ind_l_code','ind_l_name','ind_m_code','ind_m_name',
  'ind_s_code','ind_s_name','ksic_code','ksic_name','sido_code','sido_name','sigungu_code',
  'sigungu_name','adm_dong_code','adm_dong_name','legal_dong_code','legal_dong_name','jibun_code',
  'land_type_code','land_type_name','jibun_main_no','jibun_sub_no','jibun_addr','road_code',
  'road_name','bldg_main_no','bldg_sub_no','bldg_mgmt_no','bldg_name','road_addr','old_zipcode',
  'new_zipcode','dong_info','floor_info','ho_info','longitude','latitude'], key);

\echo
\echo '=== [3] 형식 위반 건수 (값이 있는 행 중 예상 형식과 다른 것) ==='
SELECT rule, expected, violations
FROM (
  SELECT 1 o, 'store_id'        rule, 'MA+숫자10+(숫자|A)+숫자7' expected, count(*) FILTER (WHERE store_id !~ '^MA[0-9]{10}[0-9A][0-9]{7}$') violations FROM staging.store_raw WHERE store_id <> ''
  UNION ALL SELECT 2, 'ind_l_code',      '영문1 + 숫자1',     count(*) FILTER (WHERE ind_l_code      !~ '^[A-Z][0-9]$')      FROM staging.store_raw WHERE ind_l_code <> ''
  UNION ALL SELECT 3, 'ind_m_code',      '영문1 + 숫자3',     count(*) FILTER (WHERE ind_m_code      !~ '^[A-Z][0-9]{3}$')   FROM staging.store_raw WHERE ind_m_code <> ''
  UNION ALL SELECT 4, 'ind_s_code',      '영문1 + 숫자5',     count(*) FILTER (WHERE ind_s_code      !~ '^[A-Z][0-9]{5}$')   FROM staging.store_raw WHERE ind_s_code <> ''
  UNION ALL SELECT 5, 'ksic_code',       '영문1 + 숫자5',     count(*) FILTER (WHERE ksic_code       !~ '^[A-Z][0-9]{5}$')   FROM staging.store_raw WHERE ksic_code <> ''
  UNION ALL SELECT 6, 'sido_code',       '숫자 2',            count(*) FILTER (WHERE sido_code       !~ '^[0-9]{2}$')        FROM staging.store_raw WHERE sido_code <> ''
  UNION ALL SELECT 7, 'sigungu_code',    '숫자 5',            count(*) FILTER (WHERE sigungu_code    !~ '^[0-9]{5}$')        FROM staging.store_raw WHERE sigungu_code <> ''
  UNION ALL SELECT 8, 'adm_dong_code',   '숫자 8',            count(*) FILTER (WHERE adm_dong_code   !~ '^[0-9]{8}$')        FROM staging.store_raw WHERE adm_dong_code <> ''
  UNION ALL SELECT 9, 'legal_dong_code', '숫자 10',           count(*) FILTER (WHERE legal_dong_code !~ '^[0-9]{10}$')       FROM staging.store_raw WHERE legal_dong_code <> ''
  UNION ALL SELECT 10,'jibun_code',      '숫자 19',           count(*) FILTER (WHERE jibun_code      !~ '^[0-9]{19}$')       FROM staging.store_raw WHERE jibun_code <> ''
  UNION ALL SELECT 11,'road_code',       '숫자 12',           count(*) FILTER (WHERE road_code       !~ '^[0-9]{12}$')       FROM staging.store_raw WHERE road_code <> ''
  UNION ALL SELECT 12,'bldg_mgmt_no',    '숫자 25',           count(*) FILTER (WHERE bldg_mgmt_no    !~ '^[0-9]{25}$')       FROM staging.store_raw WHERE bldg_mgmt_no <> ''
  UNION ALL SELECT 13,'old_zipcode',     '숫자 6',            count(*) FILTER (WHERE old_zipcode     !~ '^[0-9]{6}$')        FROM staging.store_raw WHERE old_zipcode <> ''
  UNION ALL SELECT 14,'new_zipcode',     '숫자 5',            count(*) FILTER (WHERE new_zipcode     !~ '^[0-9]{5}$')        FROM staging.store_raw WHERE new_zipcode <> ''
  UNION ALL SELECT 15,'jibun_main_no',   '정수',              count(*) FILTER (WHERE jibun_main_no   !~ '^[0-9]+$')          FROM staging.store_raw WHERE jibun_main_no <> ''
  UNION ALL SELECT 16,'jibun_sub_no',    '정수',              count(*) FILTER (WHERE jibun_sub_no    !~ '^[0-9]+$')          FROM staging.store_raw WHERE jibun_sub_no <> ''
  UNION ALL SELECT 17,'bldg_main_no',    '정수',              count(*) FILTER (WHERE bldg_main_no    !~ '^[0-9]+$')          FROM staging.store_raw WHERE bldg_main_no <> ''
  UNION ALL SELECT 18,'bldg_sub_no',     '정수',              count(*) FILTER (WHERE bldg_sub_no     !~ '^[0-9]+$')          FROM staging.store_raw WHERE bldg_sub_no <> ''
  UNION ALL SELECT 19,'longitude',       '소수',              count(*) FILTER (WHERE longitude       !~ '^-?[0-9]+(\.[0-9]+)?$') FROM staging.store_raw WHERE longitude <> ''
  UNION ALL SELECT 20,'latitude',        '소수',              count(*) FILTER (WHERE latitude        !~ '^-?[0-9]+(\.[0-9]+)?$') FROM staging.store_raw WHERE latitude <> ''
) t ORDER BY o;

\echo
\echo '=== [4] 계층 일관성 (하위 코드가 상위 코드로 시작하는지) ==='
SELECT rule, violations FROM (
SELECT 1 AS o, 'ind_m_code가 ind_l_code로 시작하지 않음'           AS rule, count(*) AS violations FROM staging.store_raw WHERE left(ind_m_code, 2)       <> ind_l_code
UNION ALL SELECT 2, 'ind_s_code가 ind_m_code로 시작하지 않음',         count(*) FROM staging.store_raw WHERE left(ind_s_code, 4)       <> ind_m_code
UNION ALL SELECT 3, 'sigungu_code가 sido_code로 시작하지 않음',        count(*) FROM staging.store_raw WHERE left(sigungu_code, 2)     <> sido_code
UNION ALL SELECT 4, 'adm_dong_code가 sigungu_code로 시작하지 않음',    count(*) FROM staging.store_raw WHERE left(adm_dong_code, 5)    <> sigungu_code
UNION ALL SELECT 5, 'legal_dong_code가 sigungu_code로 시작하지 않음',  count(*) FROM staging.store_raw WHERE left(legal_dong_code, 5)  <> sigungu_code
UNION ALL SELECT 6, 'jibun_code가 legal_dong_code로 시작하지 않음',    count(*) FROM staging.store_raw WHERE left(jibun_code, 10)      <> legal_dong_code
) t ORDER BY o;

\echo
\echo '=== [5] 코드 하나에 이름이 여러 개인 경우 (코드표로 분리할 수 있는지) ==='
SELECT code_type, codes, codes_with_multi_names FROM (
SELECT 1 AS o, 'ind_l' AS code_type, count(*) AS codes, count(*) FILTER (WHERE n > 1) AS codes_with_multi_names FROM (SELECT ind_l_code, count(DISTINCT ind_l_name) n FROM staging.store_raw GROUP BY 1) t
UNION ALL SELECT 2, 'ind_m',      count(*), count(*) FILTER (WHERE n > 1) FROM (SELECT ind_m_code,      count(DISTINCT ind_m_name) n      FROM staging.store_raw GROUP BY 1) t
UNION ALL SELECT 3, 'ind_s',      count(*), count(*) FILTER (WHERE n > 1) FROM (SELECT ind_s_code,      count(DISTINCT ind_s_name) n      FROM staging.store_raw GROUP BY 1) t
UNION ALL SELECT 4, 'ksic',       count(*), count(*) FILTER (WHERE n > 1) FROM (SELECT ksic_code,       count(DISTINCT ksic_name) n       FROM staging.store_raw GROUP BY 1) t
UNION ALL SELECT 5, 'sigungu',    count(*), count(*) FILTER (WHERE n > 1) FROM (SELECT sigungu_code,    count(DISTINCT sigungu_name) n    FROM staging.store_raw GROUP BY 1) t
UNION ALL SELECT 6, 'adm_dong',   count(*), count(*) FILTER (WHERE n > 1) FROM (SELECT adm_dong_code,   count(DISTINCT adm_dong_name) n   FROM staging.store_raw GROUP BY 1) t
UNION ALL SELECT 7, 'legal_dong', count(*), count(*) FILTER (WHERE n > 1) FROM (SELECT legal_dong_code, count(DISTINCT legal_dong_name) n FROM staging.store_raw GROUP BY 1) t
UNION ALL SELECT 8, 'land_type',  count(*), count(*) FILTER (WHERE n > 1) FROM (SELECT land_type_code,  count(DISTINCT land_type_name) n  FROM staging.store_raw GROUP BY 1) t
UNION ALL SELECT 9, 'road',       count(*), count(*) FILTER (WHERE n > 1) FROM (SELECT road_code,       count(DISTINCT road_name) n       FROM staging.store_raw GROUP BY 1) t
) t ORDER BY o;

\echo
\echo '=== [6] 범위 점검: 시도, 좌표 ==='
SELECT sido_code, sido_name, count(*) AS rows FROM staging.store_raw GROUP BY 1, 2 ORDER BY 3 DESC;

SELECT min(longitude::numeric) AS min_lon, max(longitude::numeric) AS max_lon,
       min(latitude::numeric)  AS min_lat, max(latitude::numeric)  AS max_lat,
       count(*) FILTER (WHERE longitude::numeric NOT BETWEEN 126.7 AND 127.3
                           OR latitude::numeric  NOT BETWEEN 37.4  AND 37.75) AS outside_seoul_box
FROM staging.store_raw
WHERE longitude ~ '^-?[0-9]+(\.[0-9]+)?$' AND latitude ~ '^-?[0-9]+(\.[0-9]+)?$';

\echo
\echo '=== [7] 업종 대분류별 건수 ==='
SELECT ind_l_code, ind_l_name, count(*) AS rows,
       round(100.0 * count(*) / sum(count(*)) OVER (), 1) AS pct
FROM staging.store_raw GROUP BY 1, 2 ORDER BY 3 DESC;

\echo
\echo '=== [8] 상가업소번호 중복 예시 (있을 때만, 최대 5건) ==='
SELECT store_id, count(*) AS dup_cnt
FROM staging.store_raw GROUP BY store_id HAVING count(*) > 1
ORDER BY 2 DESC, 1 LIMIT 5;
