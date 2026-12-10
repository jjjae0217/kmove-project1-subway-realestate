-- =========================================================
-- 분석 쿼리 (발표 목차 순서)
-- =========================================================
USE subway_realestate;

-- ---------------------------------------------------------
-- [3장] 역별 현황 : 이용량 TOP10 vs 아파트 매매가 TOP10
-- ---------------------------------------------------------
SELECT station_name, total_usage,
       RANK() OVER (ORDER BY total_usage DESC) AS usage_rank
FROM   v_market_agg
WHERE  year = 2025 AND house_type = '아파트' AND trade_type = '매매'
ORDER  BY total_usage DESC
LIMIT  10;

SELECT station_name, rep_price,
       RANK() OVER (ORDER BY rep_price DESC) AS price_rank
FROM   v_market_agg
WHERE  year = 2025 AND house_type = '아파트' AND trade_type = '매매'
ORDER  BY rep_price DESC
LIMIT  10;

-- 이용량 순위와 가격 순위 차이가 큰 역
SELECT station_name, total_usage, rep_price,
       RANK() OVER (ORDER BY total_usage DESC) AS usage_rank,
       RANK() OVER (ORDER BY rep_price  DESC) AS price_rank,
       CAST(RANK() OVER (ORDER BY total_usage DESC) AS SIGNED)
     - CAST(RANK() OVER (ORDER BY rep_price  DESC) AS SIGNED) AS rank_gap   -- RANK()는 UNSIGNED라 그냥 빼면 음수에서 오류
FROM   v_market_agg
WHERE  year = 2025 AND house_type = '아파트' AND trade_type = '매매'
ORDER  BY ABS(rank_gap) DESC;


-- ---------------------------------------------------------
-- [4장] 상관계수
--   MySQL에는 CORR() 함수가 없어서 피어슨 공식을 직접 구현
--     r = ( E[xy] - E[x]E[y] ) / ( sd_pop(x) * sd_pop(y) )
--   n이 30 내외라 |r| < 0.36이면 통계적으로 유의하다고 보기 어렵다
-- ---------------------------------------------------------
SELECT
    house_type, trade_type, year,
    COUNT(*) AS n,
    ROUND(
      ( AVG(total_usage * rep_price) - AVG(total_usage) * AVG(rep_price) )
      / NULLIF(STDDEV_POP(total_usage) * STDDEV_POP(rep_price), 0)
    , 3) AS corr_r
FROM   v_market_agg
WHERE  rep_price IS NOT NULL
GROUP  BY house_type, trade_type, year
ORDER  BY house_type, trade_type, year;

-- 연도를 합쳐 유형별 한 줄 요약
SELECT
    house_type, trade_type, COUNT(*) AS n,
    ROUND(
      ( AVG(total_usage * rep_price) - AVG(total_usage) * AVG(rep_price) )
      / NULLIF(STDDEV_POP(total_usage) * STDDEV_POP(rep_price), 0)
    , 3) AS corr_r
FROM   v_market_agg
WHERE  rep_price IS NOT NULL
GROUP  BY house_type, trade_type
ORDER  BY corr_r DESC;


-- ---------------------------------------------------------
-- [5장] 역 성격 4분면
-- ---------------------------------------------------------
SELECT quadrant, COUNT(*) AS 역수,
       GROUP_CONCAT(station_name ORDER BY z_usage DESC SEPARATOR ', ') AS 역목록
FROM   v_quadrant
WHERE  year = 2025 AND house_type = '아파트' AND trade_type = '매매'
GROUP  BY quadrant
ORDER  BY FIELD(quadrant, '교통허브·고가', '교통허브·중저가', '주거중심·고가', '주거중심·중저가');

-- 교통량 대비 가격이 유난히 낮은 역 / 높은 역
SELECT station_name, total_usage, rep_price, z_usage, z_price, price_premium_gap, quadrant
FROM   v_quadrant
WHERE  year = 2025 AND house_type = '아파트' AND trade_type = '매매'
ORDER  BY price_premium_gap;          -- 앞쪽: 이용량 대비 저평가 / 뒤쪽: 고평가

-- 연도별로 분면이 바뀌는 역
SELECT station_name,
       COUNT(DISTINCT quadrant) AS 분면수,
       GROUP_CONCAT(CONCAT(year, ':', quadrant) ORDER BY year SEPARATOR ' | ') AS 이력
FROM   v_quadrant
WHERE  house_type = '아파트' AND trade_type = '매매'
GROUP  BY station_name
HAVING 분면수 > 1
ORDER  BY 분면수 DESC;


-- ---------------------------------------------------------
-- [6장] 2022 -> 2025 변화 분석
-- ---------------------------------------------------------
SELECT station_name, usage_change_pct, price_change_pct,
       ROUND(price_change_pct - usage_change_pct, 1) AS gap
FROM   v_yoy_change
WHERE  house_type = '아파트' AND trade_type = '매매'
ORDER  BY usage_change_pct DESC;

-- 변화율끼리의 상관
SELECT house_type, trade_type, COUNT(*) AS n,
       ROUND(
         ( AVG(usage_change_pct * price_change_pct)
           - AVG(usage_change_pct) * AVG(price_change_pct) )
         / NULLIF(STDDEV_POP(usage_change_pct) * STDDEV_POP(price_change_pct), 0)
       , 3) AS corr_change
FROM   v_yoy_change
GROUP  BY house_type, trade_type
ORDER  BY corr_change DESC;


-- ---------------------------------------------------------
-- [7장] 심층 분석 대상 역
--   강남(교통허브·고가) / 신림(교통허브·중저가) / 방배(주거중심·고가) / 성수(이용량 급증)
-- ---------------------------------------------------------
SELECT year, station_name, house_type, trade_type,
       trade_cnt, rep_price, total_usage
FROM   v_market_agg
WHERE  station_name IN ('강남', '신림', '방배', '성수')
ORDER  BY station_name, house_type, trade_type, year;
