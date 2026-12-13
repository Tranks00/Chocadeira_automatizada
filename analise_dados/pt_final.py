import calcular_pt as c, pandas as pd, numpy as np
df = c.carregar()
rows = []; ex = []
for n, ini in c.NINHADAS.items():
    d = df[(df.ts >= ini) & (df.ts < ini + pd.Timedelta(days=c.DIAS_MAX[n]))].reset_index(drop=True)
    # 1) aquecimento inicial (maquina ligada para colocar os ovos): ate a ultima leitura
    #    muito fora (<36,15 ou >39,15) nas primeiras 6 h + 10 min
    prim = d[d.ts < d.ts.iloc[0] + pd.Timedelta(hours=6)]
    fora = prim[(prim.temperature < 36.15) | (prim.temperature > 39.15)]
    t_corte = (fora.ts.iloc[-1] + pd.Timedelta(minutes=10)) if len(fora) else d.ts.iloc[0]
    aquec = d.ts < t_corte
    # 2) erros de sensor: T <= 5 (zeros) ou T > 38 (conforme criterio do autor)
    erro_baixo = d.temperature <= 5
    erro_alto = d.temperature > 38.0
    ruim = aquec | erro_baixo | erro_alto | (d.humidity <= 0) | (d.humidity > 100)
    x = d[~ruim].reset_index(drop=True)
    ex.append(dict(Ninhada=n, total=len(d), corte_aquecimento=str(t_corte)[:16], n_aquec=int(aquec.sum()),
                   T_menor_5=int((erro_baixo & ~aquec).sum()), T_maior_38=int((erro_alto & ~aquec).sum()),
                   descartadas=int(ruim.sum()), pct_descartado=round(100 * ruim.mean(), 1)))
    dt = x.ts.shift(-1).sub(x.ts).dt.total_seconds().fillna(30)
    x["w"] = np.where(dt <= 90, dt, 0.0) / 30
    x["dia"] = ((x.ts - ini).dt.total_seconds() // 86400).astype(int) + 1
    lim = [c.limites(n, k) for k in x.dia]
    tmin = np.array([l[0] for l in lim]); tmax = np.array([l[1] for l in lim]); umin = np.array([l[2] for l in lim])
    umax = np.array([np.inf if l[3] is None else l[3] for l in lim])
    okt = (x.temperature >= tmin) & (x.temperature <= tmax)
    oku = np.where(np.isinf(umax), x.humidity > umin, (x.humidity >= umin) & (x.humidity <= umax))
    w = x.w.values
    rows.append(dict(Ninhada=n, N_total=round(w.sum()), N_faixa_T=round((w * okt).sum()), N_faixa_U=round((w * oku).sum()),
                     PT_T=round(100 * (w * okt).sum() / w.sum(), 2), PT_U=round(100 * (w * oku).sum() / w.sum(), 2),
                     horas=round(w.sum() * 30 / 3600, 1)))
print(pd.DataFrame(ex).to_string(index=False)); print()
out = pd.DataFrame(rows); print(out.to_string(index=False))
out.to_csv("resultado_pt_final.csv", index=False)

