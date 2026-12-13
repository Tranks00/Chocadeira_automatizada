import calcular_pt as c, pandas as pd
pd.set_option("display.width", 200)
df = c.carregar()
print("total", len(df), "dup ts", df.ts.duplicated().sum())
for n, i in c.NINHADAS.items():
    d = df[(df.ts >= i) & (df.ts < i + pd.Timedelta(days=c.DIAS_MAX[n]))].copy()
    d["dia"] = ((d.ts - i).dt.total_seconds() // 86400).astype(int) + 1
    g = d.groupby("dia").agg(n=("temperature", "size"), tmed=("temperature", "mean"),
                             tmin=("temperature", "min"), tmax=("temperature", "max"),
                             umed=("humidity", "mean"))
    inrange = d[(d.temperature >= 37.5) & (d.temperature <= 37.8)].groupby("dia").size()
    g["pt_fase1"] = (100 * inrange / g.n).round(1)
    print("\nNINHADA", n)
    print("quantis temp", d.temperature.quantile([.01, .05, .25, .5, .75, .95, .99]).round(2).tolist())
    print("leituras 0<=T<20:", (d.temperature < 20).sum(), " T>42:", (d.temperature > 42).sum())
    print(g.round(2).to_string())

