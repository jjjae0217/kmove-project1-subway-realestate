# -*- coding: utf-8 -*-
"""
부동산 x 지하철 JOIN (2호선 33개 역 / 2022~2026)

입력 (스크립트와 같은 폴더)
    부동산_통합_최종.csv   거래 1건 = 1행 (802,751행)
    지하철_통합_최종.csv   역 x 날짜 = 1행 (55,209행)

출력
    부동산_지하철_통합.csv       거래 원본 + 지하철 연도 합계 (10개 컬럼)
    지하철_연도역명_집계.csv     연도 x 역명 집계 (165행)
"""

import sys
from pathlib import Path

import pandas as pd

BASE = Path(__file__).parent
OUT = BASE


def load():
    real = pd.read_csv(BASE / "부동산_통합_최종.csv", encoding="utf-8-sig")
    subway = pd.read_csv(BASE / "지하철_통합_최종.csv", encoding="utf-8-sig")
    print(f"부동산: {real.shape}   (거래 1건 = 1행)")
    print(f"지하철: {subway.shape}   (역 x 날짜 = 1행)")
    return real, subway


def clean_keys(*dfs):
    """조인 키 정리. 공백 하나, int/str 차이 하나로 조인이 통째로 실패한다."""
    for df in dfs:
        df["역명"] = df["역명"].astype(str).str.strip()
        df["연도"] = df["연도"].astype(int)


def aggregate_subway(subway):
    """지하철을 연도 x 역명 단위로 집계.

    이 단계를 건너뛰고 바로 merge 하면 부동산 1행이 지하철 365행과
    곱해져 행 수가 폭발한다 (fan-out).
    2026년은 212일치뿐이라 연도 간 비교에서는 2022~2025만 쓴다.
    """
    agg = (
        subway.groupby(["연도", "역명"], as_index=False)
              .agg(총승차=("승차총승객수", "sum"),
                   총하차=("하차총승객수", "sum"),
                   총이용량=("총이용량", "sum"))
    )
    print(f"지하철 집계 후: {agg.shape}   (33역 x 5년 = 165행)")

    if agg.duplicated(["연도", "역명"]).sum():
        sys.exit("[중단] 지하철 집계에 중복 키가 있습니다. m:1 조인이 불가능합니다.")
    return agg


def join(real, subway_agg):
    """부동산 기준 LEFT JOIN."""
    merged = real.merge(
        subway_agg,
        on=["연도", "역명"],
        how="left",
        validate="m:1",     # 왼쪽 다수 <-> 오른쪽 1건 강제 검사
        indicator=True,
    )
    print(f"\n조인 결과: {merged.shape}")
    print(f"행 수 보존: {len(merged) == len(real)}")
    print(merged["_merge"].value_counts().to_string())

    fail = merged.loc[merged["_merge"] != "both", ["연도", "역명"]].drop_duplicates()
    print(f"매칭 실패 조합: {len(fail)}")
    if len(fail):
        print(fail.to_string(index=False))
    return merged.drop(columns="_merge")


def save(merged, subway_agg):
    cols = ["연도", "역명", "주택유형", "거래유형", "거래금액", "보증금", "임대료",
            "총승차", "총하차", "총이용량"]
    merged = merged[cols]
    merged.to_csv(OUT / "부동산_지하철_통합.csv", index=False, encoding="utf-8-sig")
    subway_agg.to_csv(OUT / "지하철_연도역명_집계.csv", index=False, encoding="utf-8-sig")
    print(f"\n저장 완료: {merged.shape}")


def main():
    real, subway = load()
    clean_keys(real, subway)
    subway_agg = aggregate_subway(subway)
    merged = join(real, subway_agg)
    save(merged, subway_agg)


if __name__ == "__main__":
    main()
