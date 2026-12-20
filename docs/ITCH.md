# Página no itch.io

Endereço: **https://igonoz.itch.io/dead-peak-first-hope** (o mesmo nome que o
`tools/publicar.sh` usa com `ITCH_GAME=igonoz/dead-peak-first-hope` no `.env`).

## Criar a página (uma vez, no site)

Em https://itch.io/game/new:

| Campo | Valor |
|---|---|
| Title | DEAD PEAK: First Hope |
| Project URL | dead-peak-first-hope |
| Short description | Fuja da cidade infectada num carro velho e suba a montanha até o bunker soviético. |
| Classification | Games |
| Kind of project | Downloadable |
| Release status | Prototype |
| Pricing | No payments (ou "$0 or donate") |
| Genre | Action |
| Tags | driving, zombies, physics, upgrades, 2d, procedural-generation, singleplayer, post-apocalyptic |
| Visibility | Draft (até a primeira versão estar boa) |

Os arquivos não precisam ser enviados pelo site: o butler manda Linux, Windows, macOS e
Android com `tools/publicar.sh`.

## Descrição

**1986.** No Monte Kholodny, pesquisadores soviéticos acordam um fungo pré-histórico. **Semana 3
do colapso:** uma rádio em 4625 kHz fala de amostras de imunidade no Setor 4, lá no alto.

Você é Kaelen, mecânico, com um hatch velho que mal pega no tranco. Atropele a horda, salte rampas,
gire o carro no ar e chegue o mais longe que o tanque deixar. À noite o comboio acampa, a sucata
vira motor, blindagem, propulsor e arma de teto, e a enchente sobe mais um pouco pela estrada.

- 6 trechos de montanha, do vale ao portão do Setor 4
- 4 veículos achados na estrada: hatch, picape 4x4, trator de esteiras e caminhão 6x6
- 7 upgrades que aparecem no carro
- 24 Arquivos Soviéticos para achar
- Arte, luz, motor e trilha metal 100% gerados por código
- Português, inglês e espanhol; teclado, controle e toque

*Protótipo em desenvolvimento: espere bugs e balanceamento mudando.*

Feito pelo IGNF LAB.

### English

Flee the infected city in a beat-up hatchback and climb the mountain to the Soviet bunker that holds
the cure. Smash through the horde, jump ramps, flip in mid-air and get as far as your fuel allows. At
night the convoy makes camp, scrap turns into engine, armor, booster and roof gun, and the flood
creeps further up the road. Prototype in development.

## Tema da página

Cores tiradas da paleta do jogo (`app/gfx/palette.gd`): fundo `#0c1118` (céu), painel `#1b222c`
(ardósia, 92% de opacidade), texto `#e6e0d2`, links `#ffb347` (esporo âmbar), botões `#d9493a`
(perigo). Banner `docs/itch/banner_960x300.png` e fundo fixo `docs/itch/fundo_1920x1200.png`
(céu noturno com esporos e serras).
