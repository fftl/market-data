-- 원본 CSV를 "그대로" 받는 스테이징 테이블 (2단계 프로파일링·3단계 적재의 출발점)
-- 실행 계정: md_owner (DDL 권한)
--
-- 설계 원칙
--   * 모든 컬럼을 text로 둔다. 원본 값을 변환 없이 보존해야
--     "숫자여야 하는데 문자가 들어 있는 값", "앞자리 0" 같은 문제를 프로파일링에서 찾을 수 있다.
--   * 제약조건(PK, NOT NULL)을 걸지 않는다. 중복·누락도 일단 받아 두고 점검한다.
--   * 컬럼명은 SQL에서 다루기 쉽게 영문으로 바꾸고, 원본 한글명은 COMMENT로 남긴다.
--   * 적재할 때마다 TRUNCATE 후 다시 넣는다 (분기별 원본은 파일·Parquet로 따로 보관).

DROP TABLE IF EXISTS staging.store_raw;

CREATE TABLE staging.store_raw (
    store_id         text,  -- 1  상가업소번호
    store_name       text,  -- 2  상호명
    branch_name      text,  -- 3  지점명
    ind_l_code       text,  -- 4  상권업종대분류코드
    ind_l_name       text,  -- 5  상권업종대분류명
    ind_m_code       text,  -- 6  상권업종중분류코드
    ind_m_name       text,  -- 7  상권업종중분류명
    ind_s_code       text,  -- 8  상권업종소분류코드
    ind_s_name       text,  -- 9  상권업종소분류명
    ksic_code        text,  -- 10 표준산업분류코드
    ksic_name        text,  -- 11 표준산업분류명
    sido_code        text,  -- 12 시도코드
    sido_name        text,  -- 13 시도명
    sigungu_code     text,  -- 14 시군구코드
    sigungu_name     text,  -- 15 시군구명
    adm_dong_code    text,  -- 16 행정동코드
    adm_dong_name    text,  -- 17 행정동명
    legal_dong_code  text,  -- 18 법정동코드
    legal_dong_name  text,  -- 19 법정동명
    jibun_code       text,  -- 20 지번코드
    land_type_code   text,  -- 21 대지구분코드
    land_type_name   text,  -- 22 대지구분명
    jibun_main_no    text,  -- 23 지번본번지
    jibun_sub_no     text,  -- 24 지번부번지
    jibun_addr       text,  -- 25 지번주소
    road_code        text,  -- 26 도로명코드
    road_name        text,  -- 27 도로명
    bldg_main_no     text,  -- 28 건물본번지
    bldg_sub_no      text,  -- 29 건물부번지
    bldg_mgmt_no     text,  -- 30 건물관리번호
    bldg_name        text,  -- 31 건물명
    road_addr        text,  -- 32 도로명주소
    old_zipcode      text,  -- 33 구우편번호
    new_zipcode      text,  -- 34 신우편번호
    dong_info        text,  -- 35 동정보
    floor_info       text,  -- 36 층정보
    ho_info          text,  -- 37 호정보
    longitude        text,  -- 38 경도
    latitude         text,  -- 39 위도
    loaded_at        timestamptz NOT NULL DEFAULT now()  -- 적재 시각 (원본에 없는 관리용 컬럼)
);

COMMENT ON TABLE staging.store_raw IS '소상공인시장진흥공단 상가(상권)정보 원본 CSV (서울). 모든 컬럼 text, 제약 없음';
COMMENT ON COLUMN staging.store_raw.store_id        IS '상가업소번호';
COMMENT ON COLUMN staging.store_raw.store_name      IS '상호명';
COMMENT ON COLUMN staging.store_raw.branch_name     IS '지점명';
COMMENT ON COLUMN staging.store_raw.ind_l_code      IS '상권업종대분류코드';
COMMENT ON COLUMN staging.store_raw.ind_l_name      IS '상권업종대분류명';
COMMENT ON COLUMN staging.store_raw.ind_m_code      IS '상권업종중분류코드';
COMMENT ON COLUMN staging.store_raw.ind_m_name      IS '상권업종중분류명';
COMMENT ON COLUMN staging.store_raw.ind_s_code      IS '상권업종소분류코드';
COMMENT ON COLUMN staging.store_raw.ind_s_name      IS '상권업종소분류명';
COMMENT ON COLUMN staging.store_raw.ksic_code       IS '표준산업분류코드';
COMMENT ON COLUMN staging.store_raw.ksic_name       IS '표준산업분류명';
COMMENT ON COLUMN staging.store_raw.sido_code       IS '시도코드';
COMMENT ON COLUMN staging.store_raw.sido_name       IS '시도명';
COMMENT ON COLUMN staging.store_raw.sigungu_code    IS '시군구코드';
COMMENT ON COLUMN staging.store_raw.sigungu_name    IS '시군구명';
COMMENT ON COLUMN staging.store_raw.adm_dong_code   IS '행정동코드';
COMMENT ON COLUMN staging.store_raw.adm_dong_name   IS '행정동명';
COMMENT ON COLUMN staging.store_raw.legal_dong_code IS '법정동코드';
COMMENT ON COLUMN staging.store_raw.legal_dong_name IS '법정동명';
COMMENT ON COLUMN staging.store_raw.jibun_code      IS '지번코드';
COMMENT ON COLUMN staging.store_raw.land_type_code  IS '대지구분코드';
COMMENT ON COLUMN staging.store_raw.land_type_name  IS '대지구분명';
COMMENT ON COLUMN staging.store_raw.jibun_main_no   IS '지번본번지';
COMMENT ON COLUMN staging.store_raw.jibun_sub_no    IS '지번부번지';
COMMENT ON COLUMN staging.store_raw.jibun_addr      IS '지번주소';
COMMENT ON COLUMN staging.store_raw.road_code       IS '도로명코드';
COMMENT ON COLUMN staging.store_raw.road_name       IS '도로명';
COMMENT ON COLUMN staging.store_raw.bldg_main_no    IS '건물본번지';
COMMENT ON COLUMN staging.store_raw.bldg_sub_no     IS '건물부번지';
COMMENT ON COLUMN staging.store_raw.bldg_mgmt_no    IS '건물관리번호';
COMMENT ON COLUMN staging.store_raw.bldg_name       IS '건물명';
COMMENT ON COLUMN staging.store_raw.road_addr       IS '도로명주소';
COMMENT ON COLUMN staging.store_raw.old_zipcode     IS '구우편번호';
COMMENT ON COLUMN staging.store_raw.new_zipcode     IS '신우편번호';
COMMENT ON COLUMN staging.store_raw.dong_info       IS '동정보';
COMMENT ON COLUMN staging.store_raw.floor_info      IS '층정보';
COMMENT ON COLUMN staging.store_raw.ho_info         IS '호정보';
COMMENT ON COLUMN staging.store_raw.longitude       IS '경도';
COMMENT ON COLUMN staging.store_raw.latitude        IS '위도';
COMMENT ON COLUMN staging.store_raw.loaded_at       IS '적재 시각 (관리용)';
