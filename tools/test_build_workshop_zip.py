"""Tests de tools/build_workshop_zip.py.

Uso: python -m unittest discover -s tools -p "test_*.py"
"""
import json
import os
import sys
import tempfile
import unittest
import zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import build_workshop_zip as build  # noqa: E402


def _write(path, content):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="") as handle:
        handle.write(content)


class FakeMod:
    """Árbol mínimo con la forma del repo del mod."""

    def __init__(self, root):
        self.root = root
        _write(os.path.join(root, "manifest.json"), json.dumps({
            "name": "BrotatoOnline",
            "namespace": "six666",
            "version_number": "6.6.6",
            "description": "联机mod",
            "website_url": "",
            "dependencies": [],
            "extra": {"godot": {"authors": ["six666"], "description_rich": "x", "incompatibilities": []}},
        }, ensure_ascii=False))
        _write(os.path.join(root, "mod_main.gd"), 'const MOD_DIR = "six666-BrotatoOnline"\r\n')
        _write(os.path.join(root, "LICENSE"), "GPL\n")
        _write(os.path.join(root, "scripts", "a.gd"), 'preload("res://mods-unpacked/six666-BrotatoOnline/scripts/b.gd")\n')
        _write(os.path.join(root, "scripts", "guard.gd"), 'const OFFICIAL = "six666" + "-BrotatoOnline"\n')
        _write(os.path.join(root, "extensions", "e.gd"), 'get_node("/root/ModLoader/six666-BrotatoOnline/X")\n')
        _write(os.path.join(root, "translations", "t_es.txt"), "key,text\nK,ñandú\n")
        _write(os.path.join(root, "tests", "test_x.gd"), "no va al zip\n")
        _write(os.path.join(root, "README.md"), "no va al zip\n")


class ValidationTests(unittest.TestCase):
    def test_id_valido(self):
        self.assertEqual(build.validate_mod_id("DonarMod", "BrotatoOnline"), "DonarMod-BrotatoOnline")

    def test_id_invalido(self):
        for namespace, name in (("Do", "BrotatoOnline"), ("Donar-Mod", "X1y"), ("Donar Mod", "Abc"), ("six666", "BrotatoOnline")):
            with self.assertRaises(ValueError, msg=(namespace, name)):
                build.validate_mod_id(namespace, name)

    def test_version(self):
        self.assertEqual(build.validate_version("1.0.0"), "1.0.0")
        for version in ("1.0", "01.0.0", "1.0.0-donar", "v1.0.0", "1" * 15 + ".0.0"):
            with self.assertRaises(ValueError, msg=version):
                build.validate_version(version)


class ManifestTests(unittest.TestCase):
    def test_manifest_propio_conserva_credito(self):
        original = {"name": "BrotatoOnline", "namespace": "six666", "version_number": "6.6.6",
                    "extra": {"godot": {"authors": ["six666"], "compatible_mod_loader_version": ["6.3.0"]}}}
        manifest = build.build_manifest(original, "DonarMod", "BrotatoOnline", "1.2.3")
        self.assertEqual(manifest["namespace"], "DonarMod")
        self.assertEqual(manifest["version_number"], "1.2.3")
        self.assertEqual(manifest["extra"]["godot"]["authors"], ["six666"])
        self.assertEqual(manifest["extra"]["godot"]["compatible_mod_loader_version"], ["6.3.0"])
        self.assertIn("no oficial", manifest["description"])
        self.assertEqual(original["namespace"], "six666", "no debe modificar el original")


class BuildZipTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.src = os.path.join(self.tmp.name, "src")
        FakeMod(self.src)
        self.out = os.path.join(self.tmp.name, "out.zip")

    def tearDown(self):
        self.tmp.cleanup()

    def _read_zip(self):
        with zipfile.ZipFile(self.out) as archive:
            return {name: archive.read(name) for name in archive.namelist()}

    def test_estructura_y_archivos_incluidos(self):
        mod_id = build.build_zip(self.src, self.out)
        names = set(self._read_zip())
        root = "mods-unpacked/" + mod_id + "/"
        self.assertEqual(names, {
            root + "manifest.json", root + "mod_main.gd", root + "LICENSE",
            root + "scripts/a.gd", root + "scripts/guard.gd", root + "extensions/e.gd",
            root + "translations/t_es.txt",
        })

    def test_reemplaza_el_id_en_scripts(self):
        build.build_zip(self.src, self.out)
        files = self._read_zip()
        root = "mods-unpacked/DonarMod-BrotatoOnline/"
        self.assertEqual(files[root + "mod_main.gd"], b'const MOD_DIR = "DonarMod-BrotatoOnline"\r\n')
        self.assertIn(b"res://mods-unpacked/DonarMod-BrotatoOnline/scripts/b.gd", files[root + "scripts/a.gd"])
        self.assertIn(b"/root/ModLoader/DonarMod-BrotatoOnline/X", files[root + "extensions/e.gd"])
        for name, data in files.items():
            self.assertNotIn(b"six666-BrotatoOnline", data, name)

    def test_respeta_el_id_armado_en_dos_partes(self):
        build.build_zip(self.src, self.out)
        guard = self._read_zip()["mods-unpacked/DonarMod-BrotatoOnline/scripts/guard.gd"]
        self.assertEqual(guard, b'const OFFICIAL = "six666" + "-BrotatoOnline"\n')

    def test_conserva_utf8(self):
        build.build_zip(self.src, self.out)
        text = self._read_zip()["mods-unpacked/DonarMod-BrotatoOnline/translations/t_es.txt"].decode("utf-8")
        self.assertIn("ñandú", text)

    def test_manifest_del_zip(self):
        build.build_zip(self.src, self.out, version="2.0.1")
        manifest = json.loads(self._read_zip()["mods-unpacked/DonarMod-BrotatoOnline/manifest.json"].decode("utf-8"))
        self.assertEqual((manifest["namespace"], manifest["name"], manifest["version_number"]), ("DonarMod", "BrotatoOnline", "2.0.1"))

    def test_falta_archivo_obligatorio(self):
        os.remove(os.path.join(self.src, "LICENSE"))
        with self.assertRaises(FileNotFoundError):
            build.build_zip(self.src, self.out)


if __name__ == "__main__":
    unittest.main()
