-- =========================================================
-- 2호선 역세권 부동산 분석 DB
-- MySQL 8.0 / MySQL Workbench 기준
-- =========================================================

DROP DATABASE IF EXISTS subway_realestate;
CREATE DATABASE subway_realestate
  DEFAULT CHARACTER SET utf8mb4
  DEFAULT COLLATE utf8mb4_unicode_ci;
USE subway_realestate;

-- ---------------------------------------------------------
-- 1. station : 역 마스터 (2호선 33개 역)
-- ---------------------------------------------------------
CREATE TABLE station (
    station_id    INT          NOT NULL,
    station_name  VARCHAR(20)  NOT NULL,
    line_name     VARCHAR(10)  NOT NULL DEFAULT '2호선',
    route_order   INT          NOT NULL COMMENT '노선 순서(시청=1 → 충정로=33)',
    PRIMARY KEY (station_id),
    UNIQUE KEY uk_station_name (station_name)
) COMMENT='2호선 역 마스터';

-- ---------------------------------------------------------
-- 2. subway_yearly : 연도 x 역 지하철 이용량 (165행)
-- ---------------------------------------------------------
CREATE TABLE subway_yearly (
    year         SMALLINT NOT NULL,
    station_id   INT      NOT NULL,
    boarding     BIGINT   NOT NULL COMMENT '총승차',
    alighting    BIGINT   NOT NULL COMMENT '총하차',
    total_usage  BIGINT   NOT NULL COMMENT '총이용량 = 승차+하차',
    PRIMARY KEY (year, station_id),
    CONSTRAINT fk_subway_station
        FOREIGN KEY (station_id) REFERENCES station(station_id)
) COMMENT='연도별 역별 지하철 이용량';

-- ---------------------------------------------------------
-- 3. realestate_trade : 개별 거래 (802,751행)
--    거래유형에 따라 채워지는 금액 컬럼이 다름
--      매매 -> sale_price
--      전세 -> deposit
--      월세 -> deposit + monthly_rent
-- ---------------------------------------------------------
CREATE TABLE realestate_trade (
    trade_id      BIGINT        NOT NULL AUTO_INCREMENT,
    year          SMALLINT      NOT NULL,
    station_id    INT           NOT NULL,
    house_type    VARCHAR(10)   NOT NULL COMMENT '아파트/연립다세대/단독다가구/오피스텔',
    trade_type    VARCHAR(10)   NOT NULL COMMENT '매매/전세/월세',
    sale_price    DECIMAL(15,2) NULL     COMMENT '거래금액(만원)',
    deposit       DECIMAL(15,2) NULL     COMMENT '보증금(만원)',
    monthly_rent  DECIMAL(15,2) NULL     COMMENT '임대료(만원)',
    PRIMARY KEY (trade_id),
    KEY idx_trade_group (year, station_id, house_type, trade_type),
    KEY idx_trade_type (trade_type, house_type),
    CONSTRAINT fk_trade_station
        FOREIGN KEY (station_id) REFERENCES station(station_id)
) COMMENT='2호선 역세권 부동산 개별 거래';
