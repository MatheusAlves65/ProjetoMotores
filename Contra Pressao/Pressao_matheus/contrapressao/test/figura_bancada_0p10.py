"""Bancada a 0,10 bar: C1, C2 e os dois ganhos do DE (melhor da planta A e da planta B).

Mesmo layout e métricas da figura do C1 (figura_bancada_c1.metricas). Também imprime as
métricas com a definição de Ts do relatório (figura_bancada_c2.metricas).

    python test/figura_bancada_0p10.py   -> ../slides/bancada_0p10_C1_C2_DE.png
"""
import matplotlib.pyplot as plt

import figura_bancada_c1 as c1
import figura_bancada_c2 as c2

LOGS = c1.LOGS
SAIDA = c1.AQUI.parent.parent / "slides" / "bancada_0p10_C1_C2_DE.png"

ENSAIOS = [  # rótulo, ganhos
    ("C1 (IMC, λ = 0,8 s)", "kp 138,2 · ki 722,9 · kd 1,77"),
    ("DE, melhor da planta A", "kp 31,5 · ki 549,5 · kd 12,15"),
    ("C2 (IMC PI, λ = 0,4 s)", "kp 160,8 · ki 753 · kd 0"),
    ("DE, melhor da planta B", "kp 69,7 · ki 777,1 · kd 0"),
]


def carrega():
    t, p, pos, pwm, sp = c1.le_log(LOGS / "../matlab/log_set01bar.txt")
    yield t, p, pos, pwm, sp
    yield c1.le_log(LOGS / "bancada_DE_A_0p10.log")
    yield next(tr for tr in c2.le_trechos(c2.LOG) if abs(tr[4] - 0.10) < 1e-6)
    yield c1.le_log(LOGS / "bancada_DE_B_0p10.log")


def main():
    plt.rcParams.update({"font.size": 10, "axes.spines.top": False, "axes.spines.right": False,
                         "axes.edgecolor": "#999999", "axes.titlesize": 11})
    fig, ax = plt.subplots(len(ENSAIOS), 2, figsize=(12, 9.5), sharex=True,
                           gridspec_kw={"width_ratios": [1.6, 1]})
    print(f"{'':26s} {'Mp%':>5s} {'ess':>6s} {'Tr':>5s} {'Ts':>6s} {'Ts_rel':>6s} "
          f"{'desv':>5s} {'part/s':>6s}")
    for r, ((rot, gan), (t, p, pos, pwm, sp)) in enumerate(zip(ENSAIOS, carrega())):
        m = c1.metricas(t, p, pwm, sp)
        mr = c2.metricas(t, p, pwm, sp)
        print(f"{rot:26s} {m['Mp']:5.0f} {m['ess']:+6.1f} {m['Tr']:5.2f} {m['Ts']:6.2f} "
              f"{mr['Ts']:6.2f} {m['desvio']:5.1f} {m['part']:6.2f}")
        k = (t >= -c1.T_ANTES) & (t <= c1.T_FIM)
        a = ax[r, 0]
        a.plot(t[k], p[k], color=c1.COR_P, lw=1.2, label="pressão medida")
        a.axhline(sp, color=c1.COR_SP, lw=1.2, ls="--", label="setpoint")
        a.set_ylim(-0.01, 0.16)
        a.set_ylabel("pressão (bar)")
        a.yaxis.set_major_formatter(c1.virgula(".2f"))
        a.set_title(rot, loc="left", fontweight="bold")
        txt = (f"Mp {m['Mp']:.0f} %  ·  e_ss {m['ess']:+.1f} mbar  ·  Tr {m['Tr']:.2f} s  ·  "
               f"Ts {m['Ts']:.2f} s  ·  ±{m['desvio']:.1f} mbar").replace(".", ",")
        a.set_title(txt, loc="right", fontsize=9, color="#444444")
        b = ax[r, 1]
        b.plot(t[k], pos[k], color=c1.COR_POS, lw=1.2, drawstyle="steps-post")
        b.set_ylim(0, 80)
        b.set_ylabel("posição (%)")
        b.set_title(gan, loc="left", fontsize=9, color="#444444")
        b.set_title(f"{m['part']:.2f} partidas/s".replace(".", ","), loc="right",
                    fontsize=9, color="#444444")
        for c in (a, b):
            c.grid(True, color="#e5e5e5", lw=0.8)
            c.set_xlim(-c1.T_ANTES, c1.T_FIM)
        if r == 0:
            a.legend(loc="upper left", ncol=2, frameon=False, fontsize=9)
    for c in ax[-1]:
        c.set_xlabel("tempo desde a entrada em AUTO (s)")
    fig.suptitle("Bancada, setpoint 0,10 bar: controladores convencionais × DE",
                 fontsize=13, fontweight="bold", x=0.01, ha="left")
    fig.tight_layout()
    fig.savefig(SAIDA, dpi=200)
    print("salvo em", SAIDA)


if __name__ == "__main__":
    main()
