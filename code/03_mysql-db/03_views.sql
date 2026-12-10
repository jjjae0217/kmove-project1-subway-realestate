-- =========================================================
-- 분석 레이어 (뷰)
-- 원본 테이블은 그대로 두고, 분석은 전부 이 뷰 위에서 한다
-- =========================================================
USE subway_realestate;

-- ---------------------------------------------------------
-- v_market_agg : 분석의 기본 단위
--   연도 x 역 x 주택유형 x 거래유형 (약 1,728행)
--   rep_price = 거래유형별 대표 가격지표
--       매매 -> 평균 거래금액
--       전세 -> 평균 보증금
--       월세 -> 평균 임대료 (보증금은 avg_deposit으로 따로 확인)
-- ---------------------------------------------------------
DROP VIEW IF EXISTS v_market_agg;
CREATE VIEW v_market_agg AS
SELECT
    t.year,
    s.station_name,
    s.route_order,
    t.house_type,
    t.trade_type,
    COUNT(*)                        AS trade_cnt,
    ROUND(AVG(t.sale_price),   1)   AS avg_sale_price,
    ROUND(AVG(t.deposit),      1)   AS avg_deposit,
    ROUND(AVG(t.monthly_rent), 1)   AS avg_monthly_rent,
    ROUND(
        CASE t.trade_type
            WHEN '매매' THEN AVG(t.sale_price)
            WHEN '전세' THEN AVG(t.deposit)
            WHEN '월세' THEN AVG(t.monthly_rent)
        END, 1)                     AS rep_price,
    y.boarding,
    y.alighting,
    y.total_usage
FROM realestate_trade t
JOIN station       s ON s.station_id = t.station_id
JOIN subway_yearly y ON y.station_id = t.station_id
                    AND y.year       = t.year
GROUP BY t.year, s.station_name, s.route_order, t.house_type, t.trade_type,
         y.boarding, y.alighting, y.total_usage;


-- ---------------------------------------------------------
-- v_quadrant : 역 성격 4분면 분류
--   같은 (연도, 주택유형, 거래유형) 안에서 이용량과 가격을 각각 표준화(z-score)
--   -> 이용량 대비 가격이 높은/낮은 역을 구분
-- ---------------------------------------------------------
DROP VIEW IF EXISTS v_quadrant;
CREATE VIEW v_quadrant AS
WITH z AS (
    SELECT
        year, station_name, house_type, trade_type,
        trade_cnt, rep_price, total_usage,
        (total_usage - AVG(total_usage) OVER w)
            / NULLIF(STDDEV_SAMP(total_usage) OVER w, 0) AS z_usage,
        (rep_price   - AVG(rep_price)   OVER w)
            / NULLIF(STDDEV_SAMP(rep_price)   OVER w, 0) AS z_price
    FROM v_market_agg
    WHERE rep_price IS NOT NULL
    WINDOW w AS (PARTITION BY year, house_type, trade_type)
)
SELECT
    year, station_name, house_type, trade_type,
    trade_cnt, rep_price, total_usage,
    ROUND(z_usage, 3) AS z_usage,
    ROUND(z_price, 3) AS z_price,
    CASE
        WHEN z_usage >  0 AND z_price >  0 THEN '교통허브·고가'
        WHEN z_usage >  0 AND z_price <= 0 THEN '교통허브·중저가'
        WHEN z_usage <= 0 AND z_price >  0 THEN '주거중심·고가'
        ELSE                                    '주거중심·중저가'
    END AS quadrant,
    -- 이용량 대비 가격이 얼마나 높은가 (양수: 교통량에 비해 비싼 역)
    ROUND(z_price - z_usage, 3) AS price_premium_gap
FROM z;


-- ---------------------------------------------------------
-- v_yoy_change : 2022 -> 2025 변화율
--   2026년은 8월까지만 있는 부분 연도라 제외
-- ---------------------------------------------------------
DROP VIEW IF EXISTS v_yoy_change;
CREATE VIEW v_yoy_change AS
SELECT
    b.station_name,
    b.house_type,
    b.trade_type,
    b.rep_price   AS price_2022,
    e.rep_price   AS price_2025,
    ROUND((e.rep_price   / b.rep_price   - 1) * 100, 1) AS price_change_pct,
    b.total_usage AS usage_2022,
    e.total_usage AS usage_2025,
    ROUND((e.total_usage / b.total_usage - 1) * 100, 1) AS usage_change_pct
FROM v_market_agg b
JOIN v_market_agg e
  ON  e.station_name = b.station_name
  AND e.house_type   = b.house_type
  AND e.trade_type   = b.trade_type
  AND e.year = 2025
WHERE b.year = 2022
  AND b.rep_price IS NOT NULL
  AND e.rep_price IS NOT NULL;
