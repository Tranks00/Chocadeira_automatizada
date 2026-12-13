import calcular_pt as c, pandas as pd, numpy as np
df = c.carregar()
rows = []; ex = []
for n, ini in c.NINHADAS.items():
    d = df[(df.ts >= ini) & (df.ts < ini + pd.Timedelta(days=c.DIAS_MAX[n]))].reset_index(drop=True)
    # 1) aquecimento inicial: descarta ate a 1a leitura >= 37.0 sustentada (mediana movel)
    med_t = d.temperature.rolling(11, center=True, min_periods=1).median()
    med_u = d.humidity.rolling(11, center=True, min_periods=1).median()
    ini_ok = int(np.argmax((med_t >= 37.0).values))
    # 2) outliers: desvio da mediana movel (11 leituras ~5 min) > 0.8 C ou > 8 % UR; fora da faixa fisica
    spike_t = (d.temperature - med_t).abs() > 0.8
    spike_u = (d.humidity - med_u).abs() > 8
    fis = ~(d.temperature.between(30, 45) & d.humidity.between(10, 100))
    ruim = spike_t | spike_u | fis
    ruim.iloc[:ini_ok] = True
    x = d[~ruim].reset_index(drop=True)
    ex.append(dict(Ninhada=n, total=len(d), aquecimento=ini_ok, spike_T=int(spike_t.sum()), spike_U=int(spike_u.sum()),
                   fora_fisico=int(fis.sum()), descartadas=int(ruim.sum())))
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
                     PT_T=round(100 * (w * okt).sum() / w.sum(), 2), PT_U=round(100 * (w * oku).sum() / w.sum(), 2)))
print(pd.DataFrame(ex).to_string(index=False)); print()
print(pd.DataFrame(rows).to_string(index=False))
# amostra de leituras descartadas por spike na ninhada 1
d = df[(df.ts >= c.NINHADAS[1]) & (df.ts < c.NINHADAS[1] + pd.Timedelta(days=22))].reset_index(drop=True)
m = d.temperature.rolling(11, center=True, min_periods=1).median()
print(d[(d.temperature - m).abs() > 0.8][["ts", "temperature", "humidity"]].head(12).to_string())

