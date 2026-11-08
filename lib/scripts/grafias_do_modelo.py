"""
PONTO DE ATENÇÃO (provisório, desde a EUREKA 2026): troca, no banco, a grafia
científica de 6 espécies pela grafia que o modelo devolve.

A identificação busca a ficha pelo nome exatamente igual ao do modelo
(`getSnakeBySpecie` faz `.eq('specie', ...)`). Nestas 6 espécies o modelo usa
uma grafia diferente da do banco, então a identificação dava erro mesmo com a
ficha cadastrada. Na maioria dos casos o nome CORRETO é o do banco; a troca é
só para a identificação funcionar até o app ou o servidor aceitarem as duas
grafias. Feito isso, rode com --reverter para voltar aos nomes corretos.

Uso:
    python grafias_do_modelo.py                      # simulação: põe a grafia do modelo
    python grafias_do_modelo.py --gravar             # grava a grafia do modelo
    python grafias_do_modelo.py --reverter           # simulação: volta ao nome correto
    python grafias_do_modelo.py --reverter --gravar  # grava o nome correto de volta

Requer SUPABASE_URL e SUPABASE_SERVICE_KEY em lib/scripts/.env.
"""

import os
import sys

from dotenv import load_dotenv
from supabase import create_client, Client

load_dotenv()

supabase: Client = create_client(
    os.environ["SUPABASE_URL"],
    os.environ["SUPABASE_SERVICE_KEY"],
)

TABLE_NAME = "snakes"
DRY_RUN = "--gravar" not in sys.argv
REVERTER = "--reverter" in sys.argv

# id: (nome correto; grafia que o modelo devolve)
# Na suaçuboia o modelo é que está certo: o nome aceito hoje é Corallus
# hortulana (Reptile Database), e "hortulanus" é a grafia antiga que estava no
# banco. Por isso os dois lados são iguais e a reversão mantém "hortulana".
GRAFIAS = {
    29: ("Corallus hortulana", "Corallus hortulana"),
    122: ("Erythrolamprus macrosomus", "Erythrolamprus macrosoma"),
    154: ("Ninia hudsoni", "Ninia hudson"),
    191: ("Pseudoboa neuwiedii", "Pseudoboa neuwiedi"),
    252: ("Xenodon merremii", "Xenodon merremi"),
    254: ("Xenodon neuwiedii", "Xenodon neuwiedi"),
}


if __name__ == "__main__":

    atuais = {
        r["id"]: r["specie"]
        for r in supabase.table(TABLE_NAME)
        .select("id,specie")
        .in_("id", list(GRAFIAS))
        .execute()
        .data
    }

    mudancas = []
    for id_, (correto, do_modelo) in GRAFIAS.items():
        de, para = (do_modelo, correto) if REVERTER else (correto, do_modelo)
        atual = atuais.get(id_)
        if atual == para:
            print(f"  id {id_:3d}: já está como {para!r}")
        elif atual != de:
            print(f"  id {id_:3d}: ATENÇÃO, esperava {de!r} e encontrei {atual!r}; não mexo")
        else:
            mudancas.append((id_, de, para))
            print(f"  id {id_:3d}: {de!r} -> {para!r}")

    print(f"\n{len(mudancas)} de {len(GRAFIAS)} a alterar "
          f"({'voltando ao nome correto' if REVERTER else 'pondo a grafia do modelo'}).")

    if DRY_RUN:
        print("\nSIMULAÇÃO: nada foi gravado. Use --gravar para valer.")
        sys.exit(0)

    for id_, _, para in mudancas:
        supabase.table(TABLE_NAME).update({"specie": para}).eq("id", id_).execute()

    print(f"\nConcluído: {len(mudancas)} nomes alterados.")
