"""
Ajusta no Supabase os campos das serpentes opistóglifas para combinarem com o
aviso de risco médio do app.

O aviso cita o Ministério da Saúde, que trata as opistóglifas como peçonhentas
sem importância em saúde: elas têm presa inoculadora, no fundo da boca. O banco,
porém, as marcava como "Não peçonhenta / sem relevância clínica", e a ficha
dizia uma coisa no campo e outra no aviso.

Para toda linha com dentition_type = Opistóglifa, grava:
    poisonous      = true                        (ficha: "Peçonhenta: Sim")
    venom_type     = "Sem interesse médico"
    venom_type_en  = "Of no medical importance"

O nível de risco não muda: ele vem da dentição, e opistóglifa continua risco
médio. O campo `poisonous` só decide o risco quando a dentição não é
reconhecida.

Pode rodar de novo a qualquer momento, por exemplo depois de passar mais
espécies para opistóglifa com apply_denticao.py: só grava o que estiver
diferente.

Uso:
    python apply_opistoglifas.py           # simulação, não grava nada
    python apply_opistoglifas.py --gravar  # grava de verdade

Requer SUPABASE_URL e SUPABASE_SERVICE_KEY em lib/scripts/.env.
"""

import os
import sys
from collections import Counter

from dotenv import load_dotenv
from supabase import create_client, Client

load_dotenv()

supabase: Client = create_client(
    os.environ["SUPABASE_URL"],
    os.environ["SUPABASE_SERVICE_KEY"],
)

TABLE_NAME = "snakes"

DRY_RUN = "--gravar" not in sys.argv

NOVO = {
    "poisonous": True,
    "venom_type": "Sem interesse médico",
    "venom_type_en": "Of no medical importance",
}


if __name__ == "__main__":

    linhas = (
        supabase.table(TABLE_NAME)
        .select("id,specie,poisonous,venom_type,venom_type_en")
        .eq("dentition_type", "Opistóglifa")
        .order("specie")
        .execute()
        .data
    )

    mudancas = []
    for linha in linhas:
        dados = {
            campo: valor
            for campo, valor in NOVO.items()
            if linha.get(campo) != valor
        }
        if dados:
            mudancas.append((linha, dados))

    print(f"Opistóglifas no banco: {len(linhas)}")
    print(f"  a atualizar: {len(mudancas)}")

    for campo, valor_novo in NOVO.items():
        print(f"\n{campo}:")
        for valor, n in Counter(linha.get(campo) for linha in linhas).most_common():
            print(f"  {n:4d}  {valor!r}")
        print(f"  passa a ser {valor_novo!r}")

    if DRY_RUN:
        print("\nSIMULAÇÃO: nada foi gravado. Use --gravar para valer.")
        sys.exit(0)

    for linha, dados in mudancas:
        supabase.table(TABLE_NAME).update(dados).eq("id", linha["id"]).execute()

    print(f"\nConcluído: {len(mudancas)} opistóglifas atualizadas.")
