import calcular_pt as c, pandas as pd, numpy as np
df = c.carregar()
PASSO = 30.0     # s, intervalo nominal
GAP_MAX = 90.0   # s, acima disso considera ESP offline (nao conta)

rows = []
for n, ini in c.NINHADAS.items():
    fim = ini + pd.Timedelta(days=c.DIAS_MAX[n])
    d = df[(df.ts >= ini) & (df.ts < fim)].reset_index(drop=True)
    dt = d.ts.shift(-1).sub(d.ts).dt.total_seconds().fillna(PASSO)
    d["w"] = np.where(dt <= GAP_MAX, dt, 0.0) / PASSO   # peso em "leituras de 30 s"
    d["dia"] = ((d.ts - ini).dt.total_seconds() // 86400).astype(int) + 1
    lim = [c.limites(n, x) for x in d.dia]
    tmin = np.array([l[0] for l in lim]); tmax = np.array([l[1] for l in lim])
    umin = np.array([l[2] for l in lim])
    umax = np.array([np.inf if l[3] is None else l[3] for l in lim])
    ok_t = (d.temperature >= tmin) & (d.temperature <= tmax)
    ok_u = np.where(np.isinf(umax), d.humidity > umin, (d.humidity >= umin) & (d.humidity <= umax))
    glitch = (d.temperature < 20) | (d.temperature > 45) | (d.humidity <= 0) | (d.humidity > 100)
    for nome, mask in (("bruto", np.ones(len(d), bool)), ("sem_glitch", ~glitch.values)):
        w = d.w.values * mask
        nt = w.sum()
        rows.append(dict(Ninhada=n, versao=nome, N_total=round(nt), N_faixa_T=round((w * ok_t).sum()),
                         N_faixa_U=round((w * ok_u).sum()),
                         PT_T=round(100 * (w * ok_t).sum() / nt, 2), PT_U=round(100 * (w * ok_u).sum() / nt, 2),
                         horas=round(nt * PASSO / 3600, 1), leituras=int(mask.sum()), descartadas=int((~mask).sum())))
out = pd.DataFrame(rows)
print(out.to_string(index=False))
out.to_csv("resultado_pt_ponderado.csv", index=False)

