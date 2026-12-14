"""Creative tactical AI levers (Stufe 1) & Reactive AI (Stufe 2) on both Lua backends."""
import importlib
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]


def run(backend, path):
    runtime = importlib.import_module('lupa.' + backend).LuaRuntime()
    runtime.execute("package.path=... .. '/?.lua;' .. package.path", ROOT.as_posix())
    return runtime.execute((ROOT / path).read_text(encoding='utf-8'))


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_creative_tactics(backend):
    assert run(backend, 'tests/unit/combat_intent/test_creative_tactics.lua') == 6


@pytest.mark.parametrize('backend', ['lua51', 'luajit21'])
def test_reactive_ai(backend):
    assert run(backend, 'tests/unit/combat_intent/test_reactive_ai.lua') == 5
