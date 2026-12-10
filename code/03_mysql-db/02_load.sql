-- =========================================================
-- 데이터 적재
-- 실행 전 확인:
--   1) Workbench 접속 설정 > Advanced > Others 에
--        OPT_LOCAL_INFILE=1
--   2) 서버 변수
--        SET GLOBAL local_infile = 1;
--   3) 경로에 한글이 있으면 Error Code 2 → 영문 경로(C:/data/)에 CSV를 둔다
-- =========================================================
USE subway_realestate;

SET GLOBAL local_infile = 1;

-- 1. station
LOAD DATA LOCAL INFILE 'C:/data/station.csv'
INTO TABLE station
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(station_id, station_name, line_name, route_order);

-- 2. subway_yearly
LOAD DATA LOCAL INFILE 'C:/data/subway_yearly.csv'
INTO TABLE subway_yearly
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(year, station_id, boarding, alighting, total_usage);

-- 3. realestate_trade
--    빈 값을 그냥 넣으면 MySQL이 0으로 저장해 버린다.
--    @변수로 받아서 NULLIF로 NULL 처리해야 평균이 왜곡되지 않는다.
LOAD DATA LOCAL INFILE 'C:/data/realestate_trade.csv'
INTO TABLE realestate_trade
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(year, station_id, house_type, trade_type, @sale, @dep, @rent)
SET sale_price   = NULLIF(@sale, ''),
    deposit      = NULLIF(@dep,  ''),
    monthly_rent = NULLIF(@rent, '');

-- 4. 적재 검증
SELECT 'station' AS tbl, COUNT(*) AS cnt FROM station          -- 33
UNION ALL
SELECT 'subway_yearly', COUNT(*) FROM subway_yearly            -- 165
UNION ALL
SELECT 'realestate_trade', COUNT(*) FROM realestate_trade;     -- 802751

-- 거래유형별 금액 컬럼 확인 (매매 85,582 / 전세 270,562 / 월세 446,607)
SELECT trade_type,
       COUNT(*)            AS 건수,
       COUNT(sale_price)   AS 거래금액_존재,
       COUNT(deposit)      AS 보증금_존재,
       COUNT(monthly_rent) AS 임대료_존재
FROM realestate_trade
GROUP BY trade_type;
