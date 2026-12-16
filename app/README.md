# DEAD PEAK: First Hope — app (Godot 4.7)

Vertical slice do Marco 1 (M1): Prólogo jogável (0.1 a pé, 0.2 skate, 0.3 patinete,
0.4 bicicleta), transição para a moto na oficina, Garagem com 7 slots e um trecho do
Ato I para o loop corrida → sucata → upgrade. Tudo desenhado, iluminado e sintetizado
por código: nenhuma imagem, som ou fonte externa.

## Rodar

```bash
godot --path app                 # jogo (Godot 4.7, renderizador Compatibility)
godot --headless --path app -s tests/test_runner.gd   # testes: termina em RESULT: ALL PASS
```

O runner roda a física 8x mais rápido que o tempo real (480 ticks/s com time_scale 8,
passo de jogo continua 1/60 s) e leva ~20 s. Ele não toca no save do jogador.

Capturas de tela para revisão (precisa de vídeo, não roda em `--headless`):

```bash
godot --path app -s tests/shots.gd -- /tmp/shots
```

## Controles (MECHANICS.md §1)

| Ação | Teclas |
|---|---|
| Acelerar / correr / pedalar / remar | D, → |
| Frear / ré | A, ← |
| Pular (a pé e no chão com skate, patinete e bicicleta) / inclinar no ar | W, ↑ / S, ↓ |
| Propulsor (moto) · impulso (skate, patinete) · arrancada (bicicleta) · bastão (a pé) | Espaço, Shift |
| Pausa | Esc |
| Console de debug | = |

Console: `ajuda`, `god`, `combustivel`, `sucata N`, `ato N`, `fase 0.1..0.4`, `desbloquear_tudo`.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `core/` | Regras puras sem nós visuais: escala e economia (`balance.gd`), 7 upgrades e custos (`upgrade_defs.gd`), perfis da base de duas rodas (`ride_profiles.gd`), estado da campanha, save JSON, comandos do console, mapa de entradas |
| `game/` | Autoload `Game` (fluxo de telas), fase jogável (`level.gd`), Kaelen a pé (`walker.gd`), física compartilhada de duas rodas (`two_wheeler.gd`), terreno procedural (`terrain_gen.gd` puro + `terrain.gd`), infectados, destroços, definição das fases |
| `gfx/` | Paleta (ART_BIBLE), desenho procedural de veículos e pessoas, fundo em parallax assado uma vez em SubViewport, texturas de luz geradas |
| `audio/` | `sfx.gd` (sons sintetizados na inicialização) e `engine_synth.gd` (ronco do motor por RPM em tempo real) |
| `ui/` | Boot IGNF LAB, menu, configurações, cartelas, HUD, garagem, resumo da corrida, pausa e console |
| `i18n/` | `pt_BR.po` (fonte), `en.po`, `es.po`, gerados por `tools/i18n.py` a partir de `tools/translations.json` |
| `tests/` | `test_runner.gd` (suíte headless) e `shots.gd` (capturas) |

Os scripts se referenciam por `preload` (sem `class_name`), então a suíte roda num
clone limpo, sem a pasta `.godot` importada.

## Física de duas rodas

Uma só base (`two_wheeler.gd`, RigidBody2D) para skate, patinete, bicicleta e moto:
cada roda é um círculo varrido para baixo a partir do chassi (mola + amortecedor
calculados a partir de `sag` e `damping_ratio`), tração ao longo da tangente do chão
limitada pela aderência, controle de inclinação no ar com assistência de pouso. Os
perfis em `core/ride_profiles.gd` mudam atrito, impulso, salto, fôlego e combustível;
os upgrades da garagem só alteram o perfil da moto.

## Traduções

Textos de interface usam `tr("texto em português")`. Depois de criar ou mudar textos:

```bash
cd app && python3 tools/i18n.py   # regenera os .po; acusa traduções faltando
```

A suíte falha se algum `tr()` do código não estiver nos `.po` ou faltar tradução.

## Exportar

`export_presets.cfg` tem Linux, Windows, macOS e Android, e `.github/workflows/build.yml`
roda a suíte e exporta (mesmo pipeline do IRONVEIL, com envio ao itch.io por tag `v*`).
