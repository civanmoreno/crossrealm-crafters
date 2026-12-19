"""Extracts the Lua code from tests/run.py into a file so it can run with lua5.1 (no lupa needed).
Usage: python3 -I tests/extract.py <output.lua> <CrossRealmCrafters folder>"""
import sys
src = open(__file__.replace("extract.py", "run.py"), encoding="utf-8").read()
body = src.split("lua.execute(r'''")[1].rsplit("''')", 1)[0]
open(sys.argv[1], "w", encoding="utf-8").write('ROOT = "%s"\n' % sys.argv[2] + body)
