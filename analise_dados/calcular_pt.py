# -*- coding: utf-8 -*-
"""
Tempo na Faixa de Controle (PT) por ninhada - Chocadeira Automatizada.
Calcula o PT (%) de Temperatura e Umidade sobre as medias horarias dos graficos,
descartando o aquecimento inicial e leituras de falha do sensor (T <= 5 C ou T > 38.0 C).

Fórmula:
    PT = (N_faixa / N_total) * 100
"""
import os
import pandas as pd

CACHE_CSV = "telemetria_firebase_cache.csv"
FIREBASE = "***"
AUTH = os.environ.get("FB_AUTH")

NINHADAS = {
    1: pd.Timestamp("2026-08-13 00:00", tz="America/Sao_Paulo"),
    2: pd.Timestamp("2026-09-10 00:00", tz="America/Sao_Paulo"),
    3: pd.Timestamp("2026-10-07 00:00", tz="America/Sao_Paulo"),
}
DIAS_MAX = {1: 22, 2: 22, 3: 21}
EPOCH_MIN = 1_000_000_000


def limites(ninhada, dia_ativo):
    # Fase inicial: do 1o ate o fim do 17o dia de incubacao ativo (dias 1 a 17)
    if dia_ativo <= 17:
        return 37.5, 37.8, 50.0, 60.0
    # Fase de eclosao: do 18o dia em diante
    if ninhada == 1:
        return 37.5, 37.7, 60.0, None
    return 37.3, 37.5, 60.0, None


def carregar():
    if os.path.exists(CACHE_CSV):
        df = pd.read_csv(CACHE_CSV)
    else:
        import requests
        params = {"auth": AUTH} if AUTH else {}
        raw = requests.get(f"{FIREBASE}/chocadeira/telemetry.json", params=params, timeout=300).json()
        df = pd.DataFrame(
            [{"epoch": int(k), "temperature": v.get("temperature"), "humidity": v.get("humidity")}
             for k, v in raw.items() if v]
        )
    df = df[df["epoch"] > EPOCH_MIN].dropna(subset=["temperature", "humidity"])
    df["ts"] = pd.to_datetime(df["epoch"], unit="s", utc=True).dt.tz_convert("America/Sao_Paulo")
    return df.sort_values("ts").reset_index(drop=True)


def calcular(df):
    linhas = []
    for n, ini in NINHADAS.items():
        fim = ini + pd.Timedelta(days=DIAS_MAX[n])
        d = df[(df["ts"] >= ini) & (df["ts"] < fim)].copy()
        if d.empty:
            continue
        # 1. Remove o momento inicial de aquecimento ao ligar para colocar os ovos
        prim = d[d["ts"] < d["ts"].iloc[0] + pd.Timedelta(hours=6)]
        fora = prim[(prim["temperature"] < 36.15) | (prim["temperature"] > 39.15)]
        t0 = (fora["ts"].iloc[-1] + pd.Timedelta(minutes=10)) if len(fora) else d["ts"].iloc[0]
        d = d[d["ts"] >= t0]

        # 2. Remove erros de sensor (0-5 C, < 35 C inativo ou > 38.0 C)
        d = d[(d["temperature"] >= 35.0) & (d["temperature"] <= 38.0) &
              (d["humidity"] >= 30.0) & (d["humidity"] <= 95.0)].copy()

        # 3. Agrupa por hora (igual ao _downsample dos graficos do aplicativo)
        d["hora"] = d["ts"].dt.floor("h")
        g = d.groupby("hora").agg(
            temperature=("temperature", lambda s: round(s.mean(), 1)),
            humidity=("humidity", lambda s: round(s.mean(), 1)),
        ).reset_index()

        # Dia de incubacao ativo: 1 no primeiro dia, 17 no 17o dia, 18 a partir do 18o dia
        g["dia_ativo"] = ((g["hora"] - ini).dt.total_seconds() // 86400).astype(int) + 1
        ok_t, ok_u = [], []
        for _, r in g.iterrows():
            tmin, tmax, umin, umax = limites(n, r["dia_ativo"])
            ok_t.append(tmin <= r["temperature"] <= tmax)
            ok_u.append(r["humidity"] > umin if umax is None else umin <= r["humidity"] <= umax)

        nt, ft, fu = len(g), sum(ok_t), sum(ok_u)
        linhas.append({
            "Ninhada": n,
            "N_total": nt,
            "N_faixa_Temp": ft,
            "N_faixa_Umid": fu,
            "PT_Temp_%": round(100 * ft / nt, 2),
            "PT_Umid_%": round(100 * fu / nt, 2),
        })
    return pd.DataFrame(linhas)


if __name__ == "__main__":
    out = calcular(carregar())
    print(out.to_string(index=False))
    out.to_csv("resultado_pt.csv", index=False)
