# -*- coding: utf-8 -*-
"""
Gera as 3 figuras de telemetria (Temperatura e Umidade) em alta qualidade (300 DPI)
para inclusão no documento LaTeX do PFC 2 (Ninhadas 1, 2 e 3).
"""
import os
import shutil

# Garante diretório de cache do Matplotlib acessível no ambiente local
os.environ.setdefault("MPLCONFIGDIR", os.path.abspath(".mplconfig"))
os.makedirs(os.environ["MPLCONFIGDIR"], exist_ok=True)

import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

# Estilo limpo acadêmico (compatível com diferentes versões do Matplotlib)
for style_name in ("seaborn-v0_8-whitegrid", "seaborn-whitegrid", "bmh"):
    if style_name in plt.style.available:
        plt.style.use(style_name)
        break

plt.rcParams.update({
    "font.family": "sans-serif",
    "font.size": 10,
    "axes.titlesize": 11,
    "axes.titleweight": "bold",
    "axes.labelsize": 10,
    "axes.labelweight": "bold",
    "xtick.labelsize": 9,
    "ytick.labelsize": 9,
    "legend.fontsize": 9,
    "figure.titlesize": 12,
    "figure.titleweight": "bold",
})

CACHE_CSV = "telemetria_firebase_cache.csv"

NINHADAS = {
    1: pd.Timestamp("2026-08-13 00:00", tz="America/Sao_Paulo"),
    2: pd.Timestamp("2026-09-10 00:00", tz="America/Sao_Paulo"),
    3: pd.Timestamp("2026-10-07 00:00", tz="America/Sao_Paulo"),
}
DIAS_ATIVOS = {1: 22, 2: 22, 3: 21}


def carregar_dados():
    df = pd.read_csv(CACHE_CSV)
    df = df[df["epoch"] > 1_000_000_000].dropna(subset=["temperature", "humidity"])
    df["ts"] = pd.to_datetime(df["epoch"], unit="s", utc=True).dt.tz_convert("America/Sao_Paulo")
    return df.sort_values("ts").reset_index(drop=True)


def preparar_ninhada(df, n):
    ini = NINHADAS[n]
    fim = ini + pd.Timedelta(days=DIAS_ATIVOS[n])
    d = df[(df["ts"] >= ini) & (df["ts"] < fim)].copy()

    # 1. Remove transiente inicial de aquecimento ao ligar para acomodar os ovos
    prim = d[d["ts"] < d["ts"].iloc[0] + pd.Timedelta(hours=6)]
    fora = prim[(prim["temperature"] < 36.15) | (prim["temperature"] > 39.15)]
    t0 = (fora["ts"].iloc[-1] + pd.Timedelta(minutes=10)) if len(fora) else d["ts"].iloc[0]
    d = d[d["ts"] >= t0]

    # 2. Remove erros de leitura do sensor (0-5 °C, < 35 °C inativo ou > 38.0 °C)
    d = d[
        (d["temperature"] >= 35.0)
        & (d["temperature"] <= 38.0)
        & (d["humidity"] >= 30.0)
        & (d["humidity"] <= 95.0)
    ].copy()

    # 3. Consolida por hora (igual aos gráficos do aplicativo)
    d["hora"] = d["ts"].dt.floor("h")
    g = (
        d.groupby("hora")
        .agg(
            temperature=("temperature", lambda s: round(s.mean(), 2)),
            humidity=("humidity", lambda s: round(s.mean(), 2)),
        )
        .reset_index()
    )

    # Converte carimbos de tempo para escala contínua de Dias (0 a 23)
    g["dias"] = (g["hora"] - ini).dt.total_seconds() / 86400.0
    return g


def plotar_ninhada(g, n):
    fig, (ax_temp, ax_umid) = plt.subplots(
        nrows=2,
        ncols=1,
        sharex=True,
        figsize=(10, 6.2),
        dpi=300,
    )

    # Limites de temperatura da Fase 2 conforme a ninhada
    t_f2_min, t_f2_max = (37.5, 37.7) if n == 1 else (37.3, 37.5)

    # ── SUBPLOT SUPERIOR: TEMPERATURA ─────────────────────────────────────
    ax_temp.set_xlim(0, 23)
    ax_temp.set_ylim(35, 40)

    # Corredor de estabilidade usando axhspan (xmin/xmax normalizados de 0 a 23)
    ax_temp.axhspan(
        37.5, 37.8,
        xmin=0.0 / 23.0, xmax=18.0 / 23.0,
        color="#FFCC80", alpha=0.35,
        label="Corredor de Estabilidade (Faixa Ideal)",
    )
    ax_temp.axhspan(
        t_f2_min, t_f2_max,
        xmin=18.0 / 23.0, xmax=23.0 / 23.0,
        color="#FFCC80", alpha=0.35,
    )

    # Linhas horizontais pontilhadas de limite (Dias 0 a 18 e Dias 18 a 23)
    ax_temp.hlines(
        [37.5, 37.8], xmin=0, xmax=18,
        colors="#D84315", linestyles=":", linewidth=1.4,
        label=f"Limites Ideais (F1: 37,5–37,8 °C | F2: {t_f2_min:.1f}–{t_f2_max:.1f} °C)".replace(".", ","),
    )
    ax_temp.hlines(
        [t_f2_min, t_f2_max], xmin=18, xmax=23,
        colors="#D84315", linestyles=":", linewidth=1.4,
    )
    ax_temp.axvline(18, color="#757575", linestyle="--", linewidth=1.0, alpha=0.7, label="Transição Fase 1 → Fase 2 (Dia 18)")

    # Linha de medição do sensor (fina, nítida e azul escuro)
    ax_temp.plot(
        g["dias"], g["temperature"],
        color="#0D3B66", linewidth=1.1, alpha=0.95,
        label="Temperatura Medida (°C)",
    )

    ax_temp.set_ylabel("Temperatura (°C)")
    ax_temp.legend(loc="upper right", frameon=True, facecolor="white", framealpha=0.9)
    ax_temp.grid(True, linestyle="-", linewidth=0.5, alpha=0.6)

    # ── SUBPLOT INFERIOR: UMIDADE ─────────────────────────────────────────
    ax_umid.set_xlim(0, 23)
    ax_umid.set_ylim(40, 80)

    # Corredor de estabilidade de umidade (Dias 0 a 18: [50, 60] | Dias 18 a 23: > 60)
    ax_umid.axhspan(
        50, 60,
        xmin=0.0 / 23.0, xmax=18.0 / 23.0,
        color="#FFCC80", alpha=0.35,
        label="Corredor de Estabilidade (Faixa Ideal)",
    )
    ax_umid.axhspan(
        60, 80,
        xmin=18.0 / 23.0, xmax=23.0 / 23.0,
        color="#FFCC80", alpha=0.35,
    )

    # Linhas horizontais pontilhadas de limite (Dias 0 a 18: 50% e 60% | Dias 18 a 23: mínimo de 60%)
    ax_umid.hlines(
        [50, 60], xmin=0, xmax=18,
        colors="#D84315", linestyles=":", linewidth=1.4,
        label="Limites Ideais (F1: 50–60% | F2: > 60%)",
    )
    ax_umid.hlines(
        [60], xmin=18, xmax=23,
        colors="#D84315", linestyles=":", linewidth=1.4,
    )
    ax_umid.axvline(18, color="#757575", linestyle="--", linewidth=1.0, alpha=0.7)

    # Linha de medição do sensor (fina, nítida e verde escuro)
    ax_umid.plot(
        g["dias"], g["humidity"],
        color="#1B5E20", linewidth=1.1, alpha=0.95,
        label="Umidade Relativa Medida (%)",
    )

    ax_umid.set_ylabel("Umidade (%)")
    ax_umid.set_xlabel("Tempo (Dias)")
    ax_umid.set_xticks(range(0, 24))
    ax_umid.legend(loc="upper left", frameon=True, facecolor="white", framealpha=0.9)
    ax_umid.grid(True, linestyle="-", linewidth=0.5, alpha=0.6)

    fig.tight_layout()

    png_name = f"grafico_ninhada{n}.png"
    pdf_name = f"grafico_ninhada{n}.pdf"
    for fpath in (png_name, pdf_name):
        if os.path.exists(fpath):
            try:
                os.remove(fpath)
            except OSError:
                pass
    fig.savefig(png_name, dpi=300, bbox_inches="tight")
    fig.savefig(pdf_name, dpi=300, bbox_inches="tight")
    plt.close(fig)

    # Copia também para a pasta de figuras do LaTeX (PFC2_Frank_2/figuras) se existir
    fig_dir = os.path.join("PFC2_Frank_2", "figuras")
    if os.path.isdir(fig_dir):
        shutil.copyfile(png_name, os.path.join(fig_dir, f"grafico_ciclo{n}.png"))
        shutil.copyfile(pdf_name, os.path.join(fig_dir, f"grafico_ciclo{n}.pdf"))

    print(f"[OK] Ninhada {n}: {len(g)} pontos plotados -> {png_name} e {pdf_name}")


if __name__ == "__main__":
    df_all = carregar_dados()
    for num_ninhada in (1, 2, 3):
        dados_ninhada = preparar_ninhada(df_all, num_ninhada)
        plotar_ninhada(dados_ninhada, num_ninhada)

