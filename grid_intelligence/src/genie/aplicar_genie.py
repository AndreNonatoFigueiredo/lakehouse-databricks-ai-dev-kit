"""Aplica o Genie space versionado em copiloto_operacoes.json.

Genie space ainda nao e recurso de bundle. Este script troca o marcador ${catalogo}
pelo catalogo do ambiente e cria o space, ou atualiza o existente com o mesmo titulo.

Uso:
    python src/genie/aplicar_genie.py --catalogo grid_dev --warehouse 3cbd134387a57bb9
"""
import argparse
import json
import pathlib
import subprocess

PERFIL = "grid_intelligence"
DEFINICAO = pathlib.Path(__file__).with_name("copiloto_operacoes.json")


def databricks(*args):
    saida = subprocess.run(["databricks", *args, "--profile", PERFIL, "-o", "json"],
                           capture_output=True, text=True, check=True)
    return json.loads(saida.stdout) if saida.stdout.strip() else {}


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--catalogo", required=True)
    p.add_argument("--warehouse", required=True)
    args = p.parse_args()

    definicao = json.loads(DEFINICAO.read_text(encoding="utf-8").replace("${catalogo}", args.catalogo))
    space = definicao["serialized_space"]
    corpo = {
        "title": definicao["title"],
        "description": definicao["description"],
        "warehouse_id": args.warehouse,
        "serialized_space": json.dumps(space, ensure_ascii=False),
    }

    existentes = databricks("genie", "list-spaces").get("spaces", [])
    atual = next((s for s in existentes if s.get("title") == definicao["title"]), None)

    if atual:
        databricks("genie", "update-space", atual["space_id"], "--json", json.dumps(corpo))
        print(f"atualizado: {atual['space_id']}")
    else:
        criado = databricks("genie", "create-space", "--json", json.dumps(corpo))
        print(f"criado: {criado['space_id']}")


if __name__ == "__main__":
    main()
