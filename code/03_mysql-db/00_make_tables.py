"""부동산_지하철_join후.csv(802,751행)를 DB 적재용 3개 테이블 CSV로 나눈다.

station.csv          : 2호선 33개 역 (노선 순서 포함)
subway_yearly.csv    : 연도 x 역 지하철 이용량 (165행)
realestate_trade.csv : 개별 거래 (802,751행)
"""
import os

import pandas as pd

df = pd.read_csv("부동산_지하철_join후.csv")
os.makedirs("data", exist_ok=True)

# 시청 → 충정로 노선 순서
order = ["시청", "신당", "상왕십리", "왕십리", "한양대", "성수", "용답", "용두", "신설동", "건대입구", "구의",
         "잠실나루", "잠실", "삼성", "강남", "교대", "방배", "사당", "봉천", "신림", "신대방", "구로디지털단지",
         "대림", "신도림", "양천구청", "문래", "영등포구청", "당산", "합정", "홍대입구", "이대", "아현", "충정로"]
assert set(order) == set(df.역명.unique()), set(df.역명.unique()) ^ set(order)

station = pd.DataFrame({"station_id": range(1, 34), "station_name": order,
                        "line_name": "2호선", "route_order": range(1, 34)})
station.to_csv("data/station.csv", index=False, encoding="utf-8-sig")
sid = dict(zip(station.station_name, station.station_id))

# 지하철: 연도 x 역마다 값이 같으므로 첫 값만 사용
sub = df.groupby(["연도", "역명"], as_index=False).agg(
    boarding=("총승차", "first"), alighting=("총하차", "first"), total_usage=("총이용량", "first"))
sub["station_id"] = sub.역명.map(sid)
sub = (sub.rename(columns={"연도": "year"})
          [["year", "station_id", "boarding", "alighting", "total_usage"]]
          .sort_values(["year", "station_id"]))
sub.to_csv("data/subway_yearly.csv", index=False, encoding="utf-8-sig")

# 부동산: 거래 단위 그대로, 역명 → station_id
re_ = df.copy()
re_["station_id"] = re_.역명.map(sid)
re_ = re_.rename(columns={"연도": "year", "주택유형": "house_type", "거래유형": "trade_type",
                          "거래금액": "sale_price", "보증금": "deposit", "임대료": "monthly_rent"})
re_ = re_[["year", "station_id", "house_type", "trade_type", "sale_price", "deposit", "monthly_rent"]]
re_.to_csv("data/realestate_trade.csv", index=False, encoding="utf-8-sig")

print(station.shape, sub.shape, re_.shape)   # (33, 4) (165, 5) (802751, 7)
