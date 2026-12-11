"""Declaração do componente do painel (precisa ficar num módulo de verdade, não numa página)."""
from pathlib import Path

import streamlit.components.v1 as components

painel = components.declare_component("painel", path=str(Path(__file__).parent.parent / "painel"))

# Tela de login (Supabase Auth no navegador)
login = components.declare_component("login", path=str(Path(__file__).parent.parent / "login"))
