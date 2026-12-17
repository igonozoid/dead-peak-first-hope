# DEAD PEAK: First Hope — app (Godot 4.7)

Vertical slice do Marco 1 (M1): cartela de abertura "Dia 0", o carro da oficina com
3 controles (frente, trás, propulsor), Garagem com 7 slots e um trecho do Ato I para o
loop corrida → sucata → upgrade (ADR-003: sem prólogo a pé/skate/patinete/bicicleta).
Tudo desenhado, iluminado e sintetizado por código: nenhuma imagem, som ou fonte externa.

## Rodar

```bash
godot --path app                 # jogo (Godot 4.7, renderizador Compatibility)
godot --headless --path app -s tests/test_runner.gd   # testes: termina em RESULT: ALL PASS
```

O runner roda a física 8x mais rápido que o tempo real (480 ticks/s com time_scale 8,
passo de jogo continua 1/60 s) e leva ~30 s. Ele não toca no save do jogador. O
piloto automático pilota o Ato I três vezes (de fábrica, com upgrades no nível 2 e com
tudo no máximo) e imprime a distância de cada uma, para acompanhar o balanceamento.

Capturas de tela para revisão (precisa de vídeo, não roda em `--headless`):

```bash
godot --path app -s tests/shots.gd -- /tmp/shots
```

## Controles (MECHANICS.md §1)

Só 3 ações de jogo (`core/input_setup.gd`), mais a pausa:

| Ação | Teclas | Gamepad | Toque |
|---|---|---|---|
| `acelerar` — frente; no ar, nariz para cima | D, → | A, alavanca →, gatilho direito | ▶ inferior direito |
| `frear` — trás: freia e depois dá ré; no ar, nariz para baixo | A, ← | B, alavanca ←, gatilho esquerdo | ◀ inferior esquerdo |
| `propulsor` — especial | Espaço, Shift | X | acima do ▶ |
| `pausa` | Esc | Start | ❚❚, Voltar |

Console de debug (`=`): `ajuda`, `god`, `combustivel`, `sucata N`, `ato N`, `desbloquear_tudo`.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `core/` | Regras puras sem nós visuais: escala e economia (`balance.gd`), 7 upgrades e custos (`upgrade_defs.gd`), perfil do carro com upgrades (`ride_profiles.gd`), estado da campanha (com migração do save antigo), save JSON, comandos do console, mapa de entradas |
| `game/` | Autoload `Game` (fluxo de telas), fase jogável (`level.gd`), física do carro (`vehicle.gd`), terreno procedural (`terrain_gen.gd` puro + `terrain.gd`), infectados, destroços, definição da fase |
| `gfx/` | Paleta (ART_BIBLE), desenho procedural do carro (peças por upgrade) e das pessoas, fundo em parallax assado uma vez em SubViewport, texturas de luz geradas |
| `audio/` | `sfx.gd` (sons sintetizados na inicialização) e `engine_synth.gd` (ronco do motor por RPM em tempo real) |
| `ui/` | Boot IGNF LAB, menu, configurações, Sobre, cartelas, HUD, controles de toque (3 botões), garagem, resumo da corrida, pausa e console |
| `i18n/` | `pt_BR.po` (fonte), `en.po`, `es.po`, gerados por `tools/i18n.py` a partir de `tools/translations.json` |
| `tests/` | `test_runner.gd` (suíte headless) e `shots.gd` (capturas) |

Os scripts se referenciam por `preload` (sem `class_name`), então a suíte roda num
clone limpo, sem a pasta `.godot` importada.

## Física do carro

`vehicle.gd` (RigidBody2D): dois eixos com 46 px entre si; cada roda é um círculo
varrido para baixo a partir da carroceria (mola + amortecedor calculados a partir de
`sag` e `damping_ratio`), tração nas 4 rodas ao longo da tangente do chão limitada pela
aderência e aplicada no centro de massa (não empina por tecla). No ar, `acelerar`/`frear`
viram comando de giro (nariz para cima/baixo) com um limite suave perto de 0,9 rad; sem
comando, a assistência de pouso nivela. A queda é a cabine (teto) tocar o chão ou o
carro ficar de cabeça para baixo apoiado. O propulsor perde força acima de 1,3× a
velocidade máxima. `core/ride_profiles.gd` tem os números e aplica os upgrades (pneus
maiores mudam o raio da roda e o vão livre).

## Traduções

Textos de interface usam `tr("texto em português")`. Depois de criar ou mudar textos:

```bash
cd app && python3 tools/i18n.py   # regenera os .po; acusa traduções faltando
```

A suíte falha se algum `tr()` do código não estiver nos `.po`, se faltar tradução ou se
sobrar texto nos `.po` que o código não usa mais. O `i18n.py` também tira essas chaves
órfãs de `tools/translations.json`.

## Exportar

`export_presets.cfg` tem Linux, Windows, macOS e Android, e `.github/workflows/build.yml`
roda a suíte e exporta (mesmo pipeline do IRONVEIL, com envio ao itch.io por tag `v*`).
