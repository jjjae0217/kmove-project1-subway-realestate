-- =====================================================================
-- MySQL Workbench에서 부동산 x 지하철 JOIN
--   Import Wizard는 한글 CSV를 cp949로 읽다가 깨져서 LOAD DATA로 직접 적재
--   지하철은 일별 데이터라 연도 x 역명으로 먼저 집계한 뒤 JOIN (fan-out 방지)
-- =====================================================================
USE subway_realestate;

-- 1) 테이블
CREATE TABLE IF NOT EXISTS real_estate (
    역명      VARCHAR(20),
    연도      INT,
    거래금액  INT,
    주택유형  VARCHAR(20),
    거래유형  VARCHAR(10),
    보증금    INT,
    임대료    INT
);

CREATE TABLE IF NOT EXISTS subway (
    연도          INT,
    역명          VARCHAR(20),
    승차총승객수  INT,
    하차총승객수  INT,
    총이용량      INT
);

-- 2) CSV 적재
--   Error 2068 → 접속 설정 Advanced > Others 에 OPT_LOCAL_INFILE=1 후 재접속
--   Error 2    → 경로 확인. 한글 폴더 대신 영문 경로(C:/data/) 사용
SET GLOBAL local_infile = 1;

LOAD DATA LOCAL INFILE 'C:/data/부동산_통합_최종.csv'
INTO TABLE real_estate
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'C:/data/지하철_통합_최종.csv'
INTO TABLE subway
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

SELECT COUNT(*) FROM real_estate;   -- 802751
SELECT COUNT(*) FROM subway;        -- 55209

-- 3) 역명 표기가 서로 다른 게 없는지 먼저 확인 (0행이면 정상)
SELECT DISTINCT r.역명
FROM real_estate r
LEFT JOIN subway s ON r.역명 = s.역명
WHERE s.역명 IS NULL;

-- 4) 지하철을 연도 x 역명으로 집계한 뒤 LEFT JOIN
--   AVG는 일평균. 2026년은 212일치뿐이라 SUM으로 비교하면 왜곡된다
DROP TABLE IF EXISTS final_merged;

CREATE TABLE final_merged AS
SELECT
    r.연도, r.역명, r.주택유형, r.거래유형, r.거래금액, r.보증금, r.임대료,
    s.일평균승차, s.일평균하차, s.일평균이용량
FROM real_estate r
LEFT JOIN (
    SELECT
        연도, 역명,
        ROUND(AVG(승차총승객수)) AS 일평균승차,
        ROUND(AVG(하차총승객수)) AS 일평균하차,
        ROUND(AVG(총이용량))     AS 일평균이용량
    FROM subway
    GROUP BY 연도, 역명
) s
ON r.연도 = s.연도 AND r.역명 = s.역명;

SELECT COUNT(*) FROM final_merged;       -- 802751 (행 수 보존)
SELECT * FROM final_merged LIMIT 10;
