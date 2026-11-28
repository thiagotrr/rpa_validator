"""Cria um usuário com senha no emulador do Auth e grava o claim de acesso. SÓ para o ambiente local.

Uso (dentro do container): python -m scripts.semear_local --email voce@teste.com --senha SenhaLocal123
"""

import argparse
import os
import sys

import httpx


def principal(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description="Semeia um usuário de teste no emulador do Firebase Auth")
    p.add_argument("--email", required=True)
    p.add_argument("--senha", required=True)
    p.add_argument("--claim", default="rpa_autorizado")
    a = p.parse_args(argv)

    host = os.environ.get("FIREBASE_AUTH_EMULATOR_HOST")
    projeto = os.environ.get("GCP_PROJECT", "")
    if not host or not projeto.startswith("demo-"):
        print("Recusado: exige FIREBASE_AUTH_EMULATOR_HOST e GCP_PROJECT começando com 'demo-'.", file=sys.stderr)
        return 2

    url = f"http://{host}/identitytoolkit.googleapis.com/v1/accounts:signUp"
    r = httpx.post(url, params={"key": "chave-local"}, json={"email": a.email, "password": a.senha}, timeout=10)
    if r.status_code != 200 and "EMAIL_EXISTS" not in r.text:
        print(f"Falha ao criar usuário: {r.text}", file=sys.stderr)
        return 1

    import firebase_admin
    from firebase_admin import auth

    firebase_admin.initialize_app(options={"projectId": projeto})
    u = auth.get_user_by_email(a.email)
    auth.set_custom_user_claims(u.uid, {**(u.custom_claims or {}), a.claim: True})
    print(f"Usuário local pronto: {a.email}")
    return 0


if __name__ == "__main__":
    raise SystemExit(principal())
