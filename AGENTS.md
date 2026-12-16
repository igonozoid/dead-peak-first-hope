# AGENTS.md — DEAD PEAK: First Hope (IGNF LAB)

## Identidade Técnica
- **Estúdio:** IGNF LAB
- **Engine:** Godot 4.7 (GDScript 2.0 com tipagem estática, renderizador Compatibility)
- **Resolução Base:** 640×360 (paisagem), modos Leve e Nítida, além de filtro VGA opcional.
- **Zero Assets Externos:** Toda arte (terreno, veículos, personagens, partículas, interface), iluminação 2D dinâmica e áudio (efeitos, ronco de motor por RPM e trilha adaptativa) são 100% procedurais por código.

## Arquitetura de Diretórios
- `app/core/`: Regras puras, estado da campanha, economia, save e gerador de sementes (sem nós visuais).
- `app/game/`: Cenas jogáveis (prólogo a pé e 2 rodas leves, veículos motorizados, terreno multicamada, infectados e chefões).
- `app/gfx/`: Desenho procedural (`_draw()`), shaders 2D, iluminação dinâmica e cache de texturas estáticas.
- `app/audio/`: Síntese sonora em tempo real para motores, impactos, chuva, esporos e trilha por ato.
- `app/ui/`: HUD, Garagem, Mapa da Montanha, Arquivo Soviético e Menus.
- `app/i18n/`: Arquivos de tradução `.po` (`pt_BR` como idioma-fonte, `en` e `es`).
- `app/tests/`: Suíte headless executada via linha de comando (`RESULT: ALL PASS`).

## Regras de Desenvolvimento
- Consultar `docs/PRD.md`, `docs/CANON.md`, `docs/MECHANICS.md` e `docs/MAPA_TELAS.md` antes de implementar novos módulos.
- Separar estritamente a simulação física (`_physics_process`) da renderização (`_draw`).
- Manter ativo o console de testes na tecla `=` para depuração rápida.
