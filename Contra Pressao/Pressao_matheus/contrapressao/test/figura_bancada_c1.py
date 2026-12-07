"""Figura da bancada com o C1 (IMC, λ = 0,8 s): pressão e posição em 4 setpoints.

0,06, 0,08 e 0,12 bar: logs de 03/12 com o C1. 0,10 bar: log de 02/12 (log_set01bar.txt),
feito com kp 122,9 · ki 863,7 · kd 0 (indicado no painel).

Mesmas métricas do metricas_degrau.m / função custo (Mp, e_ss, Tr, Ts) + partidas/s.

    python test/figura_bancada_c1.py            -> ../slides/bancada_lambda08_v2.png
"""
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np
from matplotlib.ticker import FuncFormatter

AQUI = Path(__file__).resolve().parent
LOGS = AQUI.parent / "logs"
SAIDA = AQUI.parent.parent / "slides" / "bancada_lambda08_v2.png"

ENSAIOS = [  # arquivo, rótulo, nota (ganhos diferentes do C1)
    ("device-monitor-261203-130948.log", "setpoint 0,06 bar", ""),
    ("device-monitor-261203-124953.log", "setpoint 0,08 bar", ""),
    ("../matlab/log_set01bar.txt", "setpoint 0,10 bar*", "*ganhos kp 122,9 · ki 863,7 · kd 0"),
    ("device-monitor-261203-125657.log", "setpoint 0,12 bar", ""),
]
T_ANTES, T_FIM = 1.0, 24.0          # s antes do AUTO e duração mostrada (igual nos 4)
COR_P, COR_POS, COR_SP = "#2a6fdb", "#d95f02", "#333333"


def le_log(arq):
    """Devolve t (s), p (bar), pos (%), pwm, instante do AUTO e setpoint."""
    t, p, pos, pwm = [], [], [], []
    t_auto = sp = None
    for s in arq.read_text(encoding="utf-8", errors="ignore").splitlines():
        if s.startswith("T,") and not s.startswith("T,tempo"):
            c = s[2:].split(",")
            try:
                t.append(float(c[0]) / 1000); p.append(float(c[1]))
                pos.append(float(c[2])); pwm.append(float(c[3]))
            except (ValueError, IndexError):
                continue
        elif s.startswith("# AUTO: setpoint") and t_auto is None:
            sp = float(s.split("setpoint")[1].split()[0])
            t_auto = t[-1] if t else 0.0
        elif s.startswith("# MANUAL") and t_auto is not None:
            break
    return np.array(t) - t_auto, np.array(p), np.array(pos), np.array(pwm), sp


def media_movel(x, n):
    n = max(1, int(round(n)))
    h = n // 2
    xe = np.r_[np.full(h, x[0]), x, np.full(n - 1 - h, x[-1])]
    return np.convolve(xe, np.ones(n) / n, mode="valid")


def metricas(t, p, pwm, sp):
    """Mesmas definições do metricas_degrau.m."""
    Ts_am = np.median(np.diff(t))
    y0 = p[(t >= -1.0) & (t < 0)].mean()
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
    faixa = max(0.05 * abs(D), 3 * np.std(yts[ss]))
    dentro = np.abs(yts - sp) <= faixa
    n = int(round(2.0 / Ts_am)); Tset = np.nan; corrida = 0
    for i, d in enumerate(dentro):
        corrida = corrida + 1 if d else 0
        if corrida >= n:
            Tset = tt[i - n + 1]; break
    partidas = np.sum((ww[1:] != 0) & (ww[:-1] == 0)) / (tt[-1] - tt[0])
    return dict(Mp=100 * Mp, ess=1000 * ess, Tr=Tr, Ts=Tset, part=partidas,
                desvio=1000 * np.std(yy[tt >= 3]))


def virgula(fmt):
    return FuncFormatter(lambda v, _: format(v, fmt).replace(".", ","))


def main():
    plt.rcParams.update({"font.size": 10, "axes.spines.top": False, "axes.spines.right": False,
                         "axes.edgecolor": "#999999", "axes.titlesize": 11})
    fig, ax = plt.subplots(len(ENSAIOS), 2, figsize=(12, 9.5), sharex=True,
                           gridspec_kw={"width_ratios": [1.6, 1]})
    for r, (arq, rot, nota) in enumerate(ENSAIOS):
        t, p, pos, pwm, sp = le_log(LOGS / arq)
        m = metricas(t, p, pwm, sp)
        k = (t >= -T_ANTES) & (t <= T_FIM)
        a = ax[r, 0]
        a.plot(t[k], p[k], color=COR_P, lw=1.2, label="pressão medida")
        a.axhline(sp, color=COR_SP, lw=1.2, ls="--", label="setpoint")
        a.set_ylim(-0.01, 0.16)
        a.set_ylabel("pressão (bar)")
        a.yaxis.set_major_formatter(virgula(".2f"))
        a.set_title(f"{rot}", loc="left", fontweight="bold")
        txt = (f"Mp {m['Mp']:.0f} %  ·  e_ss {m['ess']:+.1f} mbar  ·  Tr {m['Tr']:.2f} s  ·  "
               f"Ts {m['Ts']:.2f} s  ·  ±{m['desvio']:.1f} mbar").replace(".", ",")
        a.set_title(txt, loc="right", fontsize=9, color="#444444")
        b = ax[r, 1]
        b.plot(t[k], pos[k], color=COR_POS, lw=1.2, drawstyle="steps-post")
        b.set_ylim(0, 80)
        b.set_ylabel("posição (%)")
        b.set_title(f"{m['part']:.2f} partidas/s".replace(".", ","), loc="right",
                    fontsize=9, color="#444444")
        for c in (a, b):
            c.grid(True, color="#e5e5e5", lw=0.8)
            c.set_xlim(-T_ANTES, T_FIM)
        if nota:
            b.set_title(nota, loc="left", fontsize=9, color="#b54708")
        if r == 0:
            a.legend(loc="upper left", ncol=2, frameon=False, fontsize=9)
            b.set_title("posição estimada da válvula", loc="left", fontweight="bold")
        print(f"{rot:28s} " + " ".join(f"{kk}={v:.3f}" for kk, v in m.items()))
    for c in ax[-1]:
        c.set_xlabel("tempo desde a entrada em AUTO (s)")
    fig.suptitle("Bancada, controlador C1 (IMC, λ = 0,8 s): kp 138,2 · ki 722,9 · kd 1,77"
                 " (*exceto 0,10 bar)",
                 fontsize=13, fontweight="bold", x=0.01, ha="left")
    fig.tight_layout()
    SAIDA.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(SAIDA, dpi=200)
    print("salvo em", SAIDA)


if __name__ == "__main__":
    main()
