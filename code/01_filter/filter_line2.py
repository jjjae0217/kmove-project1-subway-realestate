# -*- coding: utf-8 -*-
"""국토교통부 실거래가 파일에서 2호선 역세권 거래만 골라 '역명' 컬럼을 붙인다.

- 매매(아파트/연립다세대/단독다가구/오피스텔): 엑셀, 위쪽 12줄이 안내문 → header=12
  '시군구' = "서울특별시 OO구 OO동" 을 구/동으로 나눠 매칭
- 전월세: CSV(cp949), '자치구명'·'법정동명' 컬럼이 이미 나뉘어 있음

동 이름을 부분 문자열로 찾으면 "정동"이 "묵정동"에도 걸리므로
(구, 동) 튜플이 정확히 같을 때만 매칭한다.
"""
import glob
import os

import pandas as pd

# (구, 동, 역명) — 한 동에 역이 여러 개 걸치면 실제 위치상 가까운 역 하나로 대표
LINE2_STATION = [
    ("중구", "정동", "시청"),
    ("중구", "신당동", "신당"),
    ("성동구", "상왕십리동", "상왕십리"),
    ("성동구", "하왕십리동", "왕십리"),
    ("성동구", "왕십리동", "왕십리"),
    ("성동구", "사근동", "한양대"),
    ("성동구", "성수동1가", "성수"),
    ("성동구", "용답동", "용답"),
    ("동대문구", "용두동", "용두"),
    ("동대문구", "신설동", "신설동"),
    ("광진구", "화양동", "건대입구"),
    ("광진구", "구의동", "구의"),
    ("송파구", "신천동", "잠실나루"),
    ("송파구", "잠실동", "잠실"),
    ("강남구", "삼성동", "삼성"),
    ("강남구", "역삼동", "강남"),
    ("서초구", "서초동", "교대"),
    ("서초구", "방배동", "방배"),
    ("동작구", "사당동", "사당"),
    ("동작구", "신대방동", "신대방"),
    ("관악구", "봉천동", "봉천"),
    ("관악구", "신림동", "신림"),
    ("구로구", "구로동", "구로디지털단지"),
    ("구로구", "신도림동", "신도림"),
    ("영등포구", "대림동", "대림"),
    ("영등포구", "문래동", "문래"),
    ("영등포구", "문래동2가", "문래"),
    ("영등포구", "문래동3가", "문래"),
    ("영등포구", "문래동4가", "문래"),
    ("영등포구", "문래동5가", "문래"),
    ("영등포구", "문래동6가", "문래"),
    ("영등포구", "당산동", "당산"),
    ("영등포구", "당산동1가", "영등포구청"),
    ("영등포구", "당산동2가", "영등포구청"),
    ("영등포구", "당산동3가", "당산"),
    ("영등포구", "당산동4가", "당산"),
    ("영등포구", "당산동5가", "영등포구청"),
    ("영등포구", "당산동6가", "영등포구청"),
    ("마포구", "합정동", "합정"),
    ("마포구", "동교동", "홍대입구"),
    ("마포구", "아현동", "아현"),
    ("서대문구", "대현동", "이대"),
    ("서대문구", "충정로2가", "충정로"),
    ("서대문구", "충정로3가", "충정로"),
    ("양천구", "신정동", "양천구청"),
]
STATION_MAP = {(gu, dong): st for gu, dong, st in LINE2_STATION}


def get_gu_dong(sigungu):
    """'서울특별시 강남구 역삼동' → ('강남구', '역삼동')"""
    parts = str(sigungu).split()
    return (parts[1], parts[2]) if len(parts) >= 3 else (None, None)


def put_station_first(df, key):
    df["역명"] = df[key].map(STATION_MAP)
    out = df[df[key].isin(STATION_MAP.keys())].drop(columns=[key]).copy()
    return out[["역명"] + [c for c in out.columns if c != "역명"]]


def filter_sale(path):
    """매매 실거래가 엑셀 1개 → 2호선 역세권만"""
    df = pd.read_excel(path, header=12)
    df["_key"] = df["시군구"].apply(get_gu_dong)
    return put_station_first(df, "_key")


def filter_rent(path):
    """전월세 CSV 1개 → 2호선 역세권만"""
    df = pd.read_csv(path, encoding="cp949")
    df["_key"] = list(zip(df["자치구명"], df["법정동명"]))
    return put_station_first(df, "_key")


if __name__ == "__main__":
    os.makedirs("out", exist_ok=True)

    # 1) 매매: 주택유형별로 연도 파일을 각각 필터링한 뒤 하나로 합침
    for house in ["아파트", "연립다세대", "단독다가구", "오피스텔"]:
        parts = []
        for path in sorted(glob.glob(f"raw/{house}/*.xlsx")):
            part = filter_sale(path)
            print(f"{path}: 2호선 {len(part):,}행")
            parts.append(part)
        merged = pd.concat(parts, ignore_index=True)
        merged.to_excel(f"out/{house}_2호선_2022-2026.xlsx", index=False)
        print(f"== {house} 통합 {len(merged):,}행")

    # 2) 전월세: 연도별 CSV → 하나로 합침
    parts = [filter_rent(p) for p in sorted(glob.glob("raw/전월세/*.csv"))]
    rent = pd.concat(parts, ignore_index=True)
    rent.to_csv("out/전월세_2호선_2022-2026.csv", index=False, encoding="utf-8-sig")
    print(f"== 전월세 통합 {len(rent):,}행")
