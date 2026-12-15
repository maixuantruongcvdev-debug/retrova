"""Builds the games that come with Retrova into assets/featured.

Part of Retrova, AGPL-3.0. Run `python3 tool/games/make.py`. Everything here
was made for these games; nothing is taken from another one.
"""
import importlib
import pathlib

from kit import build

OUT = pathlib.Path(__file__).parent.parent.parent / "assets/featured"

for name in ("signal", "comet", "echo"):
    rom = build(importlib.import_module(f"pictures.{name}"))
    (OUT / f"{name}.gbc").write_bytes(rom)
    print(f"{name}.gbc written")
