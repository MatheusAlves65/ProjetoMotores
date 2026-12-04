"""
Separa os ensaios 'degrau' de um log do monitor serial em um arquivo por degrau,
no formato que o degraus_mq.py lê (logNN_dr.log).

Cada degrau vai de "# DEGRAU: indo para ..." até "# DEGRAU terminado ...".
Degraus interrompidos (sem a linha "D," de resultado) são ignorados.

Uso:
  python test/separa_degraus.py logs/device-monitor-261202-112405.log
  python test/separa_degraus.py log1.log log2.log --saida test/logs_degraus_60
  python test/separa_degraus.py log.log --inicio 9      -> numera a partir de log09_dr.log
  python test/separa_degraus.py log.log --desde-posicao  -> cada arquivo começa quando a
        válvula chega perto da posição inicial do degrau (descarta o trajeto até lá)

Depois:
  python test/degraus_mq.py test/logs_degraus_60
"""

import argparse
import os
import re
import sys

RE_INICIO = re.compile(r"^# DEGRAU: indo para")
RE_FIM = re.compile(r"^# DEGRAU terminado")
RE_AGORA = re.compile(r"^# DEGRAU: ([-\d.]+) -> ([-\d.]+) % agora")


RE_INDO = re.compile(r"^# DEGRAU: indo para ([-\d.]+) %")


def cortar_ate_posicao(bloco, tol):
    """Tira as linhas T do começo do bloco até a posição ficar a ±tol % da posição
    inicial do degrau (a válvula já chegou e está estabilizando)."""
    alvo = float(RE_INDO.match(bloco[0]).group(1))
    for i, x in enumerate(bloco[1:], start=1):
        if x.startswith("T,"):
            c = x.split(",")
            try:
                if abs(float(c[3]) - alvo) <= tol:
                    return [bloco[0]] + bloco[i:]
            except (IndexError, ValueError):
                pass
        elif RE_AGORA.match(x):                     # não chegou antes do degrau: mantém tudo
            break
    return bloco


def separar(caminho):
    """Devolve a lista de blocos (listas de linhas) de degraus completos."""
    with open(caminho, encoding="utf-8", errors="ignore") as f:
        linhas = [l.rstrip("\r\n") for l in f]
    blocos, atual = [], None
    for l in linhas:
        s = l.strip()
        if RE_INICIO.match(s):
            atual = [s]
        elif atual is not None:
            if s:                                   # descarta linhas vazias
                atual.append(s)
            if RE_FIM.match(s):
                completo = any(RE_AGORA.match(x) for x in atual) and \
                           any(x.startswith("D,") and not x.startswith("D,de_") for x in atual)
                if completo:
                    blocos.append(atual)
                atual = None
    return blocos


def main():
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("logs", nargs="+", help="log(s) do monitor serial")
    ap.add_argument("--saida", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "logs_degraus_60"),
                    help="pasta de saída (padrão: test/logs_degraus_60)")
    ap.add_argument("--desde-posicao", action="store_true",
                    help="começa cada arquivo quando a válvula chega à posição inicial do degrau")
    ap.add_argument("--tol", type=float, default=1.5,
                    help="tolerância em %% para --desde-posicao (padrão 1.5)")
    ap.add_argument("--inicio", type=int, default=None,
                    help="número do primeiro arquivo (padrão: continua depois dos que já existem)")
    args = ap.parse_args()

    os.makedirs(args.saida, exist_ok=True)
    n = args.inicio
    if n is None:
        existentes = [int(m.group(1)) for f in os.listdir(args.saida)
                      if (m := re.match(r"log(\d+)_dr\.log$", f))]
        n = max(existentes, default=0) + 1

    total = 0
    for caminho in args.logs:
        blocos = separar(caminho)
        print(f"{os.path.basename(caminho)}: {len(blocos)} degrau(s) completo(s)")
        for b in blocos:
            if args.desde_posicao:
                b = cortar_ate_posicao(b, args.tol)
            destino = os.path.join(args.saida, f"log{n:02d}_dr.log")
            with open(destino, "w", encoding="utf-8", newline="\n") as f:
                f.write("\n".join(b) + "\n")
            agora = next(RE_AGORA.match(x) for x in b if RE_AGORA.match(x))
            d = next(x for x in b if x.startswith("D,") and not x.startswith("D,de_")).split(",")
            print(f"  {os.path.basename(destino)}: {agora.group(1)} -> {agora.group(2)} %  "
                  f"K = {float(d[6]):.5f} bar/%  tau = {float(d[9]):.3f} s  L = {float(d[10]):.3f} s")
            n += 1
            total += 1
    print(f"{total} arquivo(s) em {args.saida}")


if __name__ == "__main__":
    main()
