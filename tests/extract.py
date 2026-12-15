"""Extrae el Lua de tests/run.py a un fichero para ejecutarlo con lua5.1 (sin lupa).
Uso: python3 -I tests/extract.py <salida.lua> <carpeta CrafterFinder>"""
import sys
src = open(__file__.replace("extract.py", "run.py"), encoding="utf-8").read()
body = src.split("lua.execute(r'''")[1].rsplit("''')", 1)[0]
open(sys.argv[1], "w", encoding="utf-8").write('ROOT = "%s"\n' % sys.argv[2] + body)
