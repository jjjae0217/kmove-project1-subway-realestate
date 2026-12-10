# 코드

프로젝트 기간(08.18 ~ 09.04)에 작성한 코드를 단계별로 모았습니다. 제가 맡은 부분은 부동산 데이터 전처리·통합, 지하철 데이터 결합, MySQL DB 구축입니다.
원본 데이터(국토교통부 실거래가, 서울 열린데이터광장 승하차)는 용량과 재배포 문제로 넣지 않았습니다.

```
국토교통부 실거래가(엑셀·CSV)          서울 열린데이터광장 승하차(일별)
        │ 01_filter                            │
        ▼                                      │
2호선 역세권 거래 (802,751행)                  │
        └────────────── 02_join ───────────────┘
                          ▼
           부동산 × 지하철 결합 데이터 (10개 컬럼)
                          │ 03_mysql-db
                          ▼
      station / subway_yearly / realestate_trade + 분석 뷰 3개
                          │ 04_powerbi
                          ▼
                   Power BI 대시보드 (9.4.pbix)
```

| 단계 | 파일 | 내용 |
|---|---|---|
| 01 필터링 (08.18) | `01_filter/filter_line2.py` | 시군구를 (구, 동)으로 나눠 2호선 역과 정확히 매칭. 부분 문자열로 찾으면 "정동"이 "묵정동"에도 걸려서 튜플 비교로 바꿈. 매매 4종(엑셀, `header=12`)과 전월세(CSV, cp949)를 각각 처리 |
| 02 결합 (08.21) | `02_join/join_부동산_지하철.py` | 지하철을 연도 × 역명(165행)으로 먼저 집계한 뒤 LEFT JOIN. `validate="m:1"`로 키 중복을 막고 `indicator=True`로 매칭 실패 0건 확인 |
| | `02_join/join_mysql.sql` | 같은 결합을 MySQL Workbench에서. Import Wizard 인코딩 오류 대신 `LOAD DATA LOCAL INFILE`, Error 2068·Error 2 해결 과정 포함 |
| 03 DB (08.24) | `03_mysql-db/00_make_tables.py` | 결합 데이터를 역 마스터 / 연도별 이용량 / 개별 거래 3개 테이블용 CSV로 분리 |
| | `03_mysql-db/01_schema.sql` | PK·FK·인덱스를 둔 정규화 스키마 (스타 스키마) |
| | `03_mysql-db/02_load.sql` | 빈 값이 0으로 들어가지 않도록 `@변수` + `NULLIF`로 적재, 거래유형별 건수 검증 |
| | `03_mysql-db/03_views.sql` | `v_market_agg`(연도×역×주택유형×거래유형 집계), `v_quadrant`(z-score 4분면), `v_yoy_change`(2022→2025 변화율) |
| | `03_mysql-db/04_analysis.sql` | 이용량·가격 순위 비교, MySQL에 없는 `CORR()`를 피어슨 공식으로 직접 계산, 4분면 분포, 변화율 상관 |
| 04 Power BI (08.28) | `04_powerbi/measures_24.dax` | DAX 쿼리 뷰에 한 번에 붙여 넣는 측정값 24개: 상관계수·유의성 판정, Z점수와 역 유형, 2022/2025 고정값과 변화율·중앙값 |

## 실행 순서
```bash
python 01_filter/filter_line2.py           # raw/ → out/
python 02_join/join_부동산_지하철.py        # 부동산·지하철 CSV → 결합 CSV
python 03_mysql-db/00_make_tables.py        # 결합 CSV → data/*.csv
```
그다음 MySQL Workbench에서 `01_schema.sql` → `02_load.sql` → `03_views.sql` → `04_analysis.sql` 순서로 실행합니다.
