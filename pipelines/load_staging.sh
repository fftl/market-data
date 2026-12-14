#!/bin/bash
# 원본 CSV를 staging.store_raw 에 그대로 적재한다 (TRUNCATE 후 COPY).
# 사용: 레포 루트에서  bash pipelines/load_staging.sh <CSV 파일 경로>
#
# - 실행 계정: md_loader (적재 전용. 테이블 생성 권한 없음)
# - 파일은 서버(호스트)에 있고, 표준입력으로 컨테이너 안 psql에 흘려보낸다 (볼륨 마운트 불필요)
# - 끝나면 파일 줄 수와 적재 행 수를 비교해 출력한다
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a

CSV="${1:?CSV 파일 경로를 인자로 주세요}"
[ -f "$CSV" ] || { echo "파일 없음: $CSV"; exit 1; }
C=marketdata-pg

psql_loader() {
  docker exec -i -e PGPASSWORD="$MD_LOADER_PASSWORD" "$C" \
    psql -h 127.0.0.1 -U md_loader -d marketdata -v ON_ERROR_STOP=1 -tA "$@"
}

COLS="store_id, store_name, branch_name, ind_l_code, ind_l_name, ind_m_code, ind_m_name,
ind_s_code, ind_s_name, ksic_code, ksic_name, sido_code, sido_name, sigungu_code, sigungu_name,
adm_dong_code, adm_dong_name, legal_dong_code, legal_dong_name, jibun_code, land_type_code,
land_type_name, jibun_main_no, jibun_sub_no, jibun_addr, road_code, road_name, bldg_main_no,
bldg_sub_no, bldg_mgmt_no, bldg_name, road_addr, old_zipcode, new_zipcode, dong_info,
floor_info, ho_info, longitude, latitude"
COLS=$(echo "$COLS" | tr -d '\n')

echo "파일: $CSV ($(du -h "$CSV" | cut -f1))"
file_lines=$(wc -l < "$CSV")

psql_loader -c "TRUNCATE staging.store_raw" >/dev/null

start=$(date +%s.%N)
copy_out=$(psql_loader -c "\copy staging.store_raw ($COLS) FROM STDIN WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')" < "$CSV")
end=$(date +%s.%N)

rows=$(psql_loader -c "SELECT count(*) FROM staging.store_raw")
elapsed=$(awk -v s="$start" -v e="$end" 'BEGIN{printf "%.2f", e-s}')

echo "COPY 결과       : $copy_out"
echo "파일 줄 수      : $file_lines (헤더 1줄 포함)"
echo "적재 행 수      : $rows"
echo "줄 수 - 1 - 행 수: $((file_lines - 1 - rows))  (0이 아니면 값 안에 줄바꿈이 있는 행이 있다는 뜻)"
echo "COPY 소요 시간  : ${elapsed}초"
