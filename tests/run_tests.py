"""Corre los tests GDScript del mod (tests/run_tests.gd).

Usa la variable GODOT3 si apunta a un binario de Godot 3. Si no, el Brotato.exe de
Steam con un paquete .pck vacío, para que no cargue el juego, el ModLoader ni Steam.

Uso:
    python -I tests/run_tests.py [--brotato RUTA]
"""
import argparse
import os
import struct
import subprocess
import sys
import tempfile

DEFAULT_BROTATO = r"C:\Program Files (x86)\Steam\steamapps\common\Brotato\Brotato.exe"


def empty_pck_bytes():
    """Paquete formato 1 (Godot 3.x) con un project.binary sin entradas."""
    path = b"res://project.binary"
    data = b"ECFG" + b"\0" * 4
    header = b"GDPC" + struct.pack("<4I", 1, 3, 7, 0) + b"\0" * 64 + struct.pack("<I", 1)
    entry_length = 4 + len(path) + 8 + 8 + 16
    entry = struct.pack("<I", len(path)) + path
    entry += struct.pack("<QQ", len(header) + entry_length, len(data)) + b"\0" * 16
    return header + entry + data


def build_command(runner, godot=None, brotato=DEFAULT_BROTATO, pck_path=None):
    if godot:
        return [godot, "--no-window", "-s", runner]
    return [brotato, "--main-pack", pck_path, "--no-window", "-s", runner]


def run(command):
    # Brotato.exe es una app de ventana: Windows solo le pasa la salida si se le dan
    # los handles explícitos, así que se captura y se reimprime.
    result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    # Bytes directos: con -I no vale PYTHONIOENCODING y la consola cp1252 no puede
    # escribir lo que el motor imprime en UTF-8.
    sys.stdout.flush()
    sys.stdout.buffer.write(result.stdout)
    sys.stdout.buffer.flush()
    return result.returncode


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--brotato", default=DEFAULT_BROTATO)
    args = parser.parse_args(argv)
    runner = os.path.join(os.path.dirname(os.path.abspath(__file__)), "run_tests.gd")
    godot = os.environ.get("GODOT3")
    if godot:
        return run(build_command(runner, godot=godot))
    if not os.path.isfile(args.brotato):
        print("No encontre Godot 3 ni Brotato.exe. Defini GODOT3 o pasa --brotato.")
        return 2
    pck_path = os.path.join(tempfile.gettempdir(), "bo_tests_empty.pck")
    with open(pck_path, "wb") as handle:
        handle.write(empty_pck_bytes())
    return run(build_command(runner, brotato=args.brotato, pck_path=pck_path))


if __name__ == "__main__":
    sys.exit(main())
