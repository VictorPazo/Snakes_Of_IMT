"""
Cria no Supabase as fichas das espécies que o modelo reconhece e que ainda não
estavam na tabela `snakes`, a partir de `fichas_novas.csv` revisado à mão.

O CSV já vem com família e dentição iguais às das espécies do mesmo gênero que
estão no banco. Revise a coluna `denticao` (aceita Áglifa, Opistóglifa,
Proteróglifa ou Solenóglifa, com ou sem acento) e, se quiser, preencha
`nome_popular` e `descricao`. As colunas de referência são ignoradas.

O resto sai da dentição, no mesmo padrão das fichas que já existem:
    Áglifa       peçonhenta: não; veneno "Não peçonhenta / sem relevância clínica"
    Opistóglifa  peçonhenta: sim; veneno "Sem interesse médico"
    Proteróglifa e Solenóglifa: veneno e soro copiados de uma espécie do mesmo
                 gênero e com a mesma dentição; sem ela, o script recusa a linha.

Nome popular ou descrição em branco ficam vazios no banco, e não "REVISAR": o
app mostra o nome científico no título e "Sem descrição" na ficha.

A foto não sobe por aqui: suba no bucket `snake-species` com o nome exato da
coluna `arquivo_da_foto`.

Uso:
    python insert_fichas_novas.py           # simulação, não grava nada
    python insert_fichas_novas.py --gravar  # grava de verdade

Requer SUPABASE_URL e SUPABASE_SERVICE_KEY em lib/scripts/.env.
"""

import csv
import os
import sys
import unicodedata

from dotenv import load_dotenv
from supabase import create_client, Client

load_dotenv()

supabase: Client = create_client(
    os.environ["SUPABASE_URL"],
    os.environ["SUPABASE_SERVICE_KEY"],
)

TABLE_NAME = "snakes"
INPUT_FILE = "fichas_novas.csv"
DRY_RUN = "--gravar" not in sys.argv

TIPOS = {
    "aglifa": "Áglifa",
    "opistoglifa": "Opistóglifa",
    "proteroglifa": "Proteróglifa",
    "solenoglifa": "Solenóglifa",
}

# Mesmo texto das fichas que já existem com essas dentições.
SEM_SORO = {
    "Áglifa": (False, "Não peçonhenta / sem relevância clínica",
               "Not venomous / no clinical relevance"),
    "Opistóglifa": (True, "Sem interesse médico", "Of no medical importance"),
}

# Terminações de gênero ignoradas na comparação, como no catálogo do app
# (lib/utils/specie_match.dart), para não duplicar uma espécie com outra grafia.
TERMINACOES = ["us", "um", "is", "ii", "ae", "i", "a", "e"]


def sem_acento(texto):
    texto = unicodedata.normalize("NFKD", texto.strip().lower())
    return "".join(c for c in texto if not unicodedata.combining(c))


def chave(nome):
    partes = sem_acento(nome.replace("_", " ")).split()
    if len(partes) < 2:
        return " ".join(partes)
    genero, epiteto = partes[0], partes[1]
    for t in TERMINACOES:
        if epiteto.endswith(t) and len(epiteto) - len(t) >= 4:
            epiteto = epiteto[: -len(t)]
            break
    return f"{genero} {epiteto}"


def vazio_para_none(valor):
    valor = (valor or "").strip()
    return valor or None


if __name__ == "__main__":

    with open(INPUT_FILE, "r", encoding="utf-8-sig", newline="") as f:
        linhas = list(csv.DictReader(f))

    banco = supabase.table(TABLE_NAME).select("*").execute().data
    ja_existem = {chave(r["specie"]): r["specie"] for r in banco}

    fichas, problemas = [], []
    for linha in linhas:
        specie = (linha.get("specie") or "").strip()
        if not specie:
            continue

        if chave(specie) in ja_existem:
            problemas.append(f"{specie}: já existe no banco como {ja_existem[chave(specie)]!r}")
            continue

        denticao = TIPOS.get(sem_acento(linha.get("denticao") or ""))
        if denticao is None:
            problemas.append(f"{specie}: dentição {linha.get('denticao')!r} não reconhecida")
            continue

        familia = (linha.get("familia") or "").strip()
        if not familia:
            problemas.append(f"{specie}: falta a família")
            continue

        genero = specie.split()[0]
        if denticao in SEM_SORO:
            peconhenta, veneno, veneno_en = SEM_SORO[denticao]
            soro = soro_en = None
        else:
            modelo = next((r for r in banco
                           if r["genus"] == genero and r["dentition_type"] == denticao), None)
            if modelo is None:
                problemas.append(f"{specie}: {denticao} sem outra {genero} {denticao} no "
                                 "banco para copiar veneno e soro; preencha à mão")
                continue
            peconhenta = True
            veneno, veneno_en = modelo["venom_type"], modelo["venom_type_en"]
            soro, soro_en = modelo["effective_antivenom"], modelo["effective_antivenom_en"]

        arquivo = vazio_para_none(linha.get("arquivo_da_foto")) or \
            specie.lower().replace(" ", "_") + ".jpg"

        fichas.append({
            "specie": specie,
            "genus": genero,
            "family": familia,
            "dentition_type": denticao,
            "poisonous": peconhenta,
            "venom_type": veneno,
            "venom_type_en": veneno_en,
            "effective_antivenom": soro,
            "effective_antivenom_en": soro_en,
            "popular_name_pt": vazio_para_none(linha.get("nome_popular")),
            "popular_name_en": None,
            "description": vazio_para_none(linha.get("descricao")),
            "description_en": None,
            "image_name": arquivo,
            "translation_reviewed": False,
        })

    print(f"Linhas no CSV: {len(linhas)} | fichas a criar: {len(fichas)}")
    for ficha in fichas:
        print(f"  {ficha['specie']:30s} {ficha['dentition_type']:12s} "
              f"peçonhenta={'sim' if ficha['poisonous'] else 'não':3s} "
              f"foto={ficha['image_name']:36s} "
              f"nome={ficha['popular_name_pt'] or '(vazio)'}")

    if problemas:
        print("\nLinhas recusadas, corrija no CSV e rode de novo:")
        for p in problemas:
            print(f"  {p}")
        sys.exit(1)

    if DRY_RUN:
        print("\nSIMULAÇÃO: nada foi gravado. Use --gravar para valer.")
        sys.exit(0)

    criadas = supabase.table(TABLE_NAME).insert(fichas).execute().data
    print(f"\nConcluído: {len(criadas)} fichas criadas (ids {min(c['id'] for c in criadas)}"
          f" a {max(c['id'] for c in criadas)}).")
