"""
Converte CSV em arquivo .mat (MATLAB).

Cada coluna do CSV vira uma variável no .mat, com o nome do cabeçalho
(ajustado para ser um nome válido no MATLAB). Também são gravados:
  dados     matriz N x M com todas as colunas numéricas
  colunas   nomes das colunas de 'dados', na mesma ordem

Aceita CSV com ',' e ponto decimal (padrão) ou com ';' e vírgula decimal
(Excel em português, ex.: gerado com log_para_csv.py --excel); detecta sozinho.
Células vazias viram NaN.

Uso:
  python test/csv_para_mat.py test/degraus_mq_normalizado_dr.csv      -> mesmo nome .mat
  python test/csv_para_mat.py test/*.csv                                -> um .mat por CSV
  python test/csv_para_mat.py dados.csv --saida ensaio.mat

No MATLAB:
  load('degraus_mq_normalizado_dr.mat')
  plot(t_s, pressao_bar)

Requer: numpy, scipy
"""

import argparse
import csv
import glob
import os
import re
import sys

import numpy as np
from scipy.io import savemat


def nome_matlab(nome, usados):
    """Nome de variável válido no MATLAB: letras, dígitos e _, começa com letra, <= 63."""
    s = re.sub(r"\W", "_", nome.strip(), flags=re.ASCII).strip("_") or "coluna"
    if not s[0].isalpha():
        s = "c_" + s
    s = s[:63]
    base, k = s, 2
    while s in usados:
        s = f"{base[:60]}_{k}"
        k += 1
    usados.add(s)
    return s


def numero(x, virgula):
    x = x.strip()
    if virgula:
        x = x.replace(".", "").replace(",", ".") if "," in x else x
    try:
        return float(x)
    except ValueError:
        return None


def converter(caminho, saida=None):
    with open(caminho, encoding="utf-8-sig", errors="ignore", newline="") as f:
        texto = f.read()
    primeira = texto.splitlines()[0] if texto else ""
    sep = ";" if primeira.count(";") > primeira.count(",") else ","
    virgula = sep == ";"

    linhas = [l for l in csv.reader(texto.splitlines(), delimiter=sep) if any(c.strip() for c in l)]
    if len(linhas) < 2:
        print(f"{caminho}: sem dados")
        return None
    cab, corpo = linhas[0], linhas[1:]
    ncol = len(cab)

    usados, variaveis, num_nomes, num_cols = set(), {}, [], []
    for j, nome in enumerate(cab):
        bruto = [l[j] if j < len(l) else "" for l in corpo]
        vals = [numero(x, virgula) for x in bruto]
        var = nome_matlab(nome, usados)
        # coluna numérica se todo valor não vazio for número
        if all(v is not None or not x.strip() for v, x in zip(vals, bruto)):
            col = np.array([np.nan if v is None else v for v in vals], dtype=float)
            variaveis[var] = col.reshape(-1, 1)          # vetor coluna no MATLAB
            num_nomes.append(var)
            num_cols.append(col)
        else:
            variaveis[var] = np.array(bruto, dtype=object).reshape(-1, 1)  # cell de texto

    if num_cols:
        variaveis["dados"] = np.column_stack(num_cols)
        variaveis["colunas"] = np.array(num_nomes, dtype=object)
    variaveis["arquivo_origem"] = os.path.basename(caminho)

    saida = saida or os.path.splitext(caminho)[0] + ".mat"
    savemat(saida, variaveis, do_compression=True, oned_as="column")
    print(f"{caminho} -> {saida}  ({len(corpo)} linhas, {ncol} colunas: {', '.join(num_nomes)})")
    return saida


def main():
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("csv", nargs="+", help="arquivo(s) .csv (aceita curinga, ex.: test/*.csv)")
    ap.add_argument("--saida", help="nome do .mat (só com um arquivo de entrada)")
    args = ap.parse_args()
    arquivos = [a for p in args.csv for a in (glob.glob(p) or [p])]
    if args.saida and len(arquivos) > 1:
        sys.exit("--saida só pode ser usado com um arquivo de entrada")
    for a in arquivos:
        converter(a, args.saida)


if __name__ == "__main__":
    main()
