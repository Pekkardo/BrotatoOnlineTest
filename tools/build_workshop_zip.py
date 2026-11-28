"""Arma el zip para el Steam Workshop con el id propio del mod.

El código del repo conserva el id original (six666-BrotatoOnline) para que traer
cambios del mod original siga siendo simple. Este script copia los archivos del mod
a mods-unpacked/<namespace>-<nombre>/, reemplaza el id en los scripts y ajusta el
manifest.

Uso:
    python tools/build_workshop_zip.py --version 1.0.0
"""
import argparse
import json
import os
import re
import sys
import zipfile

ORIGINAL_ID = "six666-BrotatoOnline"
DEFAULT_NAMESPACE = "DonarMod"
DEFAULT_NAME = "BrotatoOnline"
DEFAULT_VERSION = "1.0.0"
TEXT_EXTENSIONS = (".gd", ".txt", ".json", ".cfg", ".md")
ROOT_FILES = ("manifest.json", "mod_main.gd", "LICENSE")
MOD_FOLDERS = ("extensions", "scripts", "translations")
DESCRIPTION = "Brotato Online con Donar (versión no oficial)"
DESCRIPTION_RICH = (
    "Versión no oficial de Brotato Online (six666) que agrega donar ítems de la "
    "tienda y de las cajas de fin de oleada a otro jugador. No es compatible con el "
    "mod oficial en la misma partida."
)

_NAME_RE = re.compile(r"^[A-Za-z0-9_]{3,}$")
_SEMVER_RE = re.compile(r"^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$")


def validate_mod_id(namespace, name):
    """Mismas reglas que el ModLoader 6.3.0: letras, números o _, 3+ caracteres cada parte."""
    for part, label in ((namespace, "namespace"), (name, "nombre")):
        if not _NAME_RE.match(part):
            raise ValueError("%s inválido para el ModLoader: %r" % (label, part))
    mod_id = "%s-%s" % (namespace, name)
    if len(mod_id) < 7:
        raise ValueError("id demasiado corto: %r" % mod_id)
    if mod_id == ORIGINAL_ID:
        raise ValueError("el id no puede ser el del mod original")
    return mod_id


def validate_version(version):
    if not _SEMVER_RE.match(version) or len(version) > 16:
        raise ValueError("versión inválida para el ModLoader (usar X.Y.Z): %r" % version)
    return version


def rename_mod_id(text, new_id):
    return text.replace(ORIGINAL_ID, new_id)


def build_manifest(original, namespace, name, version):
    manifest = json.loads(json.dumps(original))
    manifest["namespace"] = namespace
    manifest["name"] = name
    manifest["version_number"] = version
    manifest["description"] = DESCRIPTION
    godot = manifest.setdefault("extra", {}).setdefault("godot", {})
    godot["description_rich"] = DESCRIPTION_RICH
    authors = list(godot.get("authors", []))
    if "six666" not in authors:
        authors.insert(0, "six666")
    godot["authors"] = authors
    return manifest


def collect_mod_files(src_dir):
    """Archivos que van al zip, como (ruta absoluta, ruta relativa con '/')."""
    files = []
    for name in ROOT_FILES:
        path = os.path.join(src_dir, name)
        if not os.path.isfile(path):
            raise FileNotFoundError(path)
        files.append((path, name))
    for folder in MOD_FOLDERS:
        base = os.path.join(src_dir, folder)
        for dirpath, dirnames, filenames in os.walk(base):
            dirnames.sort()
            for filename in sorted(filenames):
                full = os.path.join(dirpath, filename)
                files.append((full, os.path.relpath(full, src_dir).replace(os.sep, "/")))
    return files


def build_zip(src_dir, out_path, namespace=DEFAULT_NAMESPACE, name=DEFAULT_NAME, version=DEFAULT_VERSION):
    mod_id = validate_mod_id(namespace, name)
    validate_version(version)
    root = "mods-unpacked/" + mod_id
    with zipfile.ZipFile(out_path, "w", zipfile.ZIP_DEFLATED) as archive:
        for full, rel in collect_mod_files(src_dir):
            with open(full, "rb") as handle:
                data = handle.read()
            if rel == "manifest.json":
                manifest = build_manifest(json.loads(data.decode("utf-8")), namespace, name, version)
                data = (json.dumps(manifest, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
            elif rel.endswith(TEXT_EXTENSIONS):
                data = rename_mod_id(data.decode("utf-8"), mod_id).encode("utf-8")
            archive.writestr(root + "/" + rel, data)
    return mod_id


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    parser.add_argument("--version", default=DEFAULT_VERSION)
    parser.add_argument("--namespace", default=DEFAULT_NAMESPACE)
    parser.add_argument("--name", default=DEFAULT_NAME)
    parser.add_argument("--src", default=repo)
    parser.add_argument("--out-dir", default=os.path.join(repo, "dist"))
    args = parser.parse_args(argv)
    os.makedirs(args.out_dir, exist_ok=True)
    mod_id = validate_mod_id(args.namespace, args.name)
    out_path = os.path.join(args.out_dir, mod_id + ".zip")
    build_zip(args.src, out_path, args.namespace, args.name, args.version)
    # Sin acentos: la consola de PowerShell 5.1 los muestra mal.
    print("Zip listo: %s (id %s, version %s)" % (out_path, mod_id, args.version))
    return 0


if __name__ == "__main__":
    sys.exit(main())
