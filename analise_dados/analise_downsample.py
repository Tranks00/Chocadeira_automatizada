# -*- coding: utf-8 -*-
import os
import pandas as pd
import numpy as np
import calcular_pt as c

CACHE_CSV = "telemetria_firebase_cache.csv"

if os.path.exists(CACHE_CSV):
    df = pd.read_csv(CACHE_CSV)
    df["ts"] = pd.to_datetime(df["epoch"], unit="s", utc=True).dt.tz_convert("America/Sao_Paulo")
    df = df.sort_values("ts").reset_index(drop=True)
else:
    df = c.carregar()
    df[["epoch", "temperature", "humidity"]].to_csv(CACHE_CSV, index=False)

print("=== 1) ANALISE COM MEDIA HORARIA (IGUAL AOS GRAFICOS DO APP: _downsample 1h) ===")
rows_1h = []
for n, ini in c.NINHADAS.items():
    fim = ini + pd.Timedelta(days=c.DIAS_MAX[n])
    d = df[(df.ts >= ini) & (df.ts < fim)].copy()
    # Filtra erros de sensor antes da media horaria: T <= 5 ou T > 38.0 (ou na Fase 1/2 picos espúrios) e aquecimento inicial
    prim = d[d.ts < d.ts.iloc[0] + pd.Timedelta(hours=6)]
    fora = prim[(prim.temperature < 36.15) | (prim.temperature > 39.15)]
    t_corte_ini = (fora.ts.iloc[-1] + pd.Timedelta(minutes=10)) if len(fora) else d.ts.iloc[0]
    d = d[d.ts >= t_corte_ini]
    # Remove leituras invalidas de sensor (<= 5 C, > 38.0 C, umidade fora de 30..95)
    d_clean = d[(d.temperature > 35.0) & (d.temperature <= 38.0) & (d.humidity >= 30.0) & (d.humidity <= 95.0)].copy()

    # Agrupa por hora exata (igual ao _downsample do app Flutter, arredondando para 1 casa decimal)
    d_clean["hora"] = d_clean.ts.dt.floor("h")
    g = d_clean.groupby("hora").agg(
        temperature=("temperature", lambda s: round(s.mean(), 1)),
        humidity=("humidity", lambda s: round(s.mean(), 1)),
    ).reset_index()

    g["dia_ativo"] = ((g["hora"] - ini).dt.total_seconds() // 86400).astype(int) + 1
    ok_t, ok_u = [], []
    for _, r in g.iterrows():
        tmin, tmax, umin, umax = c.limites(n, r["dia_ativo"])
        ok_t.append(tmin <= r["temperature"] <= tmax)
        ok_u.append(r["humidity"] > umin if umax is None else umin <= r["humidity"] <= umax)
    nt = len(g)
    ft = sum(ok_t)
    fu = sum(ok_u)
    rows_1h.append({
        "Ninhada": n,
        "N_total_horas": nt,
        "N_faixa_Temp": ft,
        "N_faixa_Umid": fu,
        "PT_Temp_%": round(100 * ft / nt, 2),
        "PT_Umid_%": round(100 * fu / nt, 2),
    })
print(pd.DataFrame(rows_1h).to_string(index=False))

print("\n=== 2) DISTRIBUICAO DAS HORAS FORA DA FAIXA (1h) ===")
for n, ini in c.NINHADAS.items():
    fim = ini + pd.Timedelta(days=c.DIAS_MAX[n])
    d = df[(df.ts >= ini) & (df.ts < fim)].copy()
    prim = d[d.ts < d.ts.iloc[0] + pd.Timedelta(hours=6)]
    fora = prim[(prim.temperature < 36.15) | (prim.temperature > 39.15)]
    t_corte_ini = (fora.ts.iloc[-1] + pd.Timedelta(minutes=10)) if len(fora) else d.ts.iloc[0]
    d = d[d.ts >= t_corte_ini]
    d_clean = d[(d.temperature > 35.0) & (d.temperature <= 38.0) & (d.humidity >= 30.0) & (d.humidity <= 95.0)].copy()
    d_clean["hora"] = d_clean.ts.dt.floor("h")
    g = d_clean.groupby("hora").agg(
        temperature=("temperature", lambda s: round(s.mean(), 1)),
        humidity=("humidity", lambda s: round(s.mean(), 1)),
    ).reset_index()
    g["dia_ativo"] = ((g["hora"] - ini).dt.total_seconds() // 86400).astype(int) + 1
    for fase_nome, cond in [("Fase 1 (1-17)", g.dia_ativo < 18), ("Fase 2 (18+)", g.dia_ativo >= 18)]:
        sub = g[cond]
        print(f"Ninhada {n} {fase_nome}: n={len(sub)}, temp value_counts:")
        print(sub.temperature.value_counts().sort_index().to_dict())
        print(f"   umid min={sub.humidity.min()}, p10={sub.humidity.quantile(0.1):.1f}, med={sub.humidity.median():.1f}, p90={sub.humidity.quantile(0.9):.1f}, max={sub.humidity.max()}")

