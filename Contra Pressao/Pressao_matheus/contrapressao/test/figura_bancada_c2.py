"""Figura da bancada com o C2 (IMC PI, λ = 0,4 s): pressão nos 4 setpoints.

Os quatro degraus (0,06 / 0,08 / 0,10 / 0,12 bar) estão num único log
(logs/bancada_C2_4setpoints.log); cada trecho vai do "# AUTO" ao "# MANUAL" seguinte.

Mesmo layout (pressão + posição) e mesmas métricas da figura do C1
(figura_bancada_c1.metricas), para as duas figuras serem comparáveis lado a lado.

    python test/figura_bancada_c2.py   -> ../slides/bancada_C2_4setpoints.png
"""
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np
from matplotlib.ticker import FuncFormatter

AQUI = Path(__file__).resolve().parent
LOG = AQUI.parent / "logs" / "bancada_C2_4setpoints.log"
SAIDA = AQUI.parent.parent / "slides" / "bancada_C2_4setpoints.png"
T_ANTES, T_FIM = 1.0, 24.0
COR_P, COR_SP, COR_FX = "#2a6fdb", "#333333", "#d9d9d9"


def le_trechos(arq):
    """Lista de (t, p, pos, pwm, sp), com t = 0 na entrada em AUTO."""
    t, p, pos, pwm, trechos = [], [], [], [], []
    t_auto = sp = None
    for s in arq.read_text(encoding="utf-8", errors="ignore").splitlines():
        if s.startswith("T,") and not s.startswith("T,tempo"):
            c = s[2:].split(",")
            try:
                v = [float(x) for x in c[:4]]
            except (ValueError, IndexError):
                continue
            t.append(v[0] / 1000); p.append(v[1]); pos.append(v[2]); pwm.append(v[3])
        elif s.startswith("# AUTO: setpoint"):
            sp = float(s.split("setpoint")[1].split()[0])
            t_auto = t[-1]
        elif s.startswith("# MANUAL") and t_auto is not None:
            T = np.array(t)
            k = (T >= t_auto - T_ANTES) & (T <= t[-1])
            trechos.append((T[k] - t_auto, np.array(p)[k], np.array(pos)[k],
                            np.array(pwm)[k], sp))
            t_auto = None
    return trechos


def media_movel(x, n):
    n = max(1, int(round(n)))
    h = n // 2
    xe = np.r_[np.full(h, x[0]), x, np.full(n - 1 - h, x[-1])]
    return np.convolve(xe, np.ones(n) / n, mode="valid")


def metricas(t, p, pwm, sp):
    Ts_am = np.median(np.diff(t))
    y0 = p[(t >= -T_ANTES) & (t < 0)].mean()
    k = (t >= 0) & (t <= T_FIM)
    tt, yy, ww = t[k], p[k], pwm[k]
    D = sp - y0
    yn = (media_movel(yy, 0.2 / Ts_am) - y0) / D
    Mp = max(0.0, yn.max() - 1)
    i10, i90 = np.argmax(yn >= 0.1), np.argmax(yn >= 0.9)
    Tr = tt[i90] - tt[i10] if (yn >= 0.9).any() else np.nan
    ss = tt >= tt[-1] - 3.0
    ess = np.mean(sp - yy[ss])
    yts = media_movel(yy, 1.0 / Ts_am)
    faixa = max(0.05 * abs(D), 0.005)
    dentro = np.abs(yts - sp) <= faixa
    n = int(round(2.0 / Ts_am)); Tset = np.nan; corrida = 0
    for i, d in enumerate(dentro):
        corrida = corrida + 1 if d else 0
        if corrida >= n:
            Tset = tt[i - n + 1]; break
    partidas = np.sum((ww[1:] != 0) & (ww[:-1] == 0)) / (tt[-1] - tt[0])
    reg = tt >= 5.0
    return dict(Mp=100 * Mp, ess=1000 * ess, Tr=Tr, Ts=Tset, part=partidas,
                desvio=1000 * np.std(yy[reg]), media=1000 * np.mean(yy[reg]),
                faixa=faixa)


def virgula(fmt):
    return FuncFormatter(lambda v, _: format(v, fmt).replace(".", ","))


def br(x, fmt):
    return "—" if np.isnan(x) else format(x, fmt).replace(".", ",")


def main():
    """Mesmo layout e mesmas métricas da figura do C1 (figura_bancada_c1.py)."""
    import figura_bancada_c1 as c1
    plt.rcParams.update({"font.size": 10, "axes.spines.top": False, "axes.spines.right": False,
                         "axes.edgecolor": "#999999", "axes.titlesize": 11})
    trechos = le_trechos(LOG)
    fig, ax = plt.subplots(len(trechos), 2, figsize=(12, 9.5), sharex=True,
                           gridspec_kw={"width_ratios": [1.6, 1]})
    for r, (t, p, pos, pwm, sp) in enumerate(trechos):
        m = c1.metricas(t, p, pwm, sp)
        k = (t >= -T_ANTES) & (t <= T_FIM)
        a = ax[r, 0]
        a.plot(t[k], p[k], color=c1.COR_P, lw=1.2, label="pressão medida")
        a.axhline(sp, color=c1.COR_SP, lw=1.2, ls="--", label="setpoint")
        a.set_ylim(-0.01, 0.16)
        a.set_ylabel("pressão (bar)")
        a.yaxis.set_major_formatter(virgula(".2f"))
        a.set_title(f"setpoint {br(sp, '.2f')} bar", loc="left", fontweight="bold")
        txt = (f"Mp {m['Mp']:.0f} %  ·  e_ss {m['ess']:+.1f} mbar  ·  Tr {m['Tr']:.2f} s  ·  "
               f"Ts {m['Ts']:.2f} s  ·  ±{m['desvio']:.1f} mbar").replace(".", ",")
        a.set_title(txt, loc="right", fontsize=9, color="#444444")
        b = ax[r, 1]
        b.plot(t[k], pos[k], color=c1.COR_POS, lw=1.2, drawstyle="steps-post")
        b.set_ylim(0, 80)
        b.set_ylabel("posição (%)")
        b.set_title(f"{m['part']:.2f} partidas/s".replace(".", ","), loc="right",
                    fontsize=9, color="#444444")
        for c in (a, b):
            c.grid(True, color="#e5e5e5", lw=0.8)
            c.set_xlim(-T_ANTES, T_FIM)
        if r == 0:
            a.legend(loc="upper left", ncol=2, frameon=False, fontsize=9)
            b.set_title("posição estimada da válvula", loc="left", fontweight="bold")
        print(f"sp {sp:.2f}: " + " ".join(f"{kk}={v:.3f}" for kk, v in m.items()))
    for c in ax[-1]:
        c.set_xlabel("tempo desde a entrada em AUTO (s)")
    fig.suptitle("Bancada, controlador C2 (IMC PI, λ = 0,4 s): kp 160,8 · ki 753 · kd 0",
                 fontsize=13, fontweight="bold", x=0.01, ha="left")
    fig.tight_layout()
    SAIDA.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(SAIDA, dpi=200)
    print("salvo em", SAIDA)


if __name__ == "__main__":
    main()
