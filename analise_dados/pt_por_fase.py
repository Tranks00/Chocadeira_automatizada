import calcular_pt as c, pandas as pd, numpy as np
df = c.carregar()
rows = []
for n, ini in c.NINHADAS.items():
    d = df[(df.ts >= ini) & (df.ts < ini + pd.Timedelta(days=c.DIAS_MAX[n]))].reset_index(drop=True)
    d = d[(d.temperature.between(20, 45)) & (d.humidity.between(0.1, 100))].reset_index(drop=True)
    dt = d.ts.shift(-1).sub(d.ts).dt.total_seconds().fillna(30)
    d["w"] = np.where(dt <= 90, dt, 0.0) / 30
    d["dia"] = ((d.ts - ini).dt.total_seconds() // 86400).astype(int) + 1
    for fase, m in (("1 (dias 1-17)", d.dia < 18), ("2 (dia 18+)", d.dia >= 18)):
        x = d[m]
        lim = c.limites(n, 1 if fase.startswith("1") else 18)
        okt = x.temperature.between(lim[0], lim[1])
        oku = x.humidity.between(lim[2], lim[3]) if lim[3] else x.humidity > lim[2]
        w = x.w
        wm = lambda s: float((s * w).sum() / w.sum())
        rows.append(dict(Ninhada=n, Fase=fase, T_media=round(wm(x.temperature), 2),
                         T_p5=round(x.temperature.quantile(.05), 2), T_p95=round(x.temperature.quantile(.95), 2),
                         PT_T=round(100 * (w * okt).sum() / w.sum(), 1), U_media=round(wm(x.humidity), 1),
                         PT_U=round(100 * (w * oku).sum() / w.sum(), 1),
                         T_abaixo=round(100 * (w * (x.temperature < lim[0])).sum() / w.sum(), 1),
                         T_acima=round(100 * (w * (x.temperature > lim[1])).sum() / w.sum(), 1)))
print(pd.DataFrame(rows).to_string(index=False))

