<div align="center">

<img src="app/icon.svg" width="112" alt="Emblema do DEAD PEAK: um pico escuro com a antena do bunker no topo, esporos ciano e âmbar no ar e uma estrada enferrujada na base">

# DEAD PEAK: First Hope

**Ação e física veicular em 2D: fuja da cidade infectada, improvise o que tiver rodas e suba a montanha até o bunker soviético que guarda a cura.**

[![build](https://github.com/igonozoid/dead-peak-first-hope/actions/workflows/build.yml/badge.svg)](https://github.com/igonozoid/dead-peak-first-hope/actions/workflows/build.yml)
![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478cbf?logo=godotengine&logoColor=white)
![Plataformas](https://img.shields.io/badge/Windows%20·%20Linux%20·%20macOS%20·%20Android-grey)
![Status](https://img.shields.io/badge/status-protótipo%20(M1)-d9493a)
![Idiomas](https://img.shields.io/badge/PT%20·%20EN%20·%20ES-3d4f3d)

<img src="docs/screenshots/07_ato1_moto.png" alt="Kaelen sobe a Estrada Vicinal de moto, com o propulsor aceso e o farol cortando a noite, enquanto um infectado espera no alto do morro" width="100%">

</div>

> [!WARNING]
> **Protótipo em desenvolvimento.** Este é um vertical slice: só o Prólogo e um trecho do Ato I
> estão jogáveis, e mecânicas, arte e balanceamento ainda vão mudar. Espere bugs e conteúdo
> incompleto.

---

## 📖 A história

**1986.** No pico isolado do **Monte Kholodny**, pesquisadores soviéticos do **Projeto Grib** tiram do
permafrost uma cepa fúngica pré-histórica, capaz de reanimar tecido morto e mudar o comportamento de
mamíferos. Depois de um incidente interno, o complexo é lacrado e esquecido.

**Dia 0.** O degelo solta os esporos na atmosfera. Em poucas horas, quem não carrega um marcador
genético raro, gente ou bicho, vira um hospedeiro canibal.

**Semana 3.** Uma transmissão automática em onda curta, em **4625 kHz**, repete as coordenadas do
Monte Kholodny e fala de amostras de imunidade guardadas no **Setor 4**.

**Kaelen Vance**, mecânico da zona metropolitana, sobreviveu ao colapso. Agora ele precisa sair da
cidade com o que encontrar pelo caminho, primeiro a pé, depois de skate, patinete e bicicleta, até
achar uma oficina, consertar uma moto e começar a subida.

| Etapa | Veículo | O caminho |
|---|---|---|
| **Prólogo — A Fuga da Cidade** | A pé · skate · patinete · bicicleta | Becos, ladeiras e destroços até a oficina abandonada |
| **Ato I — Estrada Vicinal** | **Moto** | Ágil e com saltos longos, mas pouco protegida contra hordas |
| **Ato II — Serra Esporulada** | **Sedan urbano** | Grade frontal, propulsor e tanque maior na serra tomada por esporos |
| **Ato III — Perímetro Soviético** | **Picape 4x4** | Rochas, lobos e ursos infectados, e o portão do bunker |

*First Hope* é o primeiro capítulo de uma trilogia, que segue em *Rising Tide* (o dilúvio) e
*Zero Hour* (a corrida até a órbita).

## 🖼️ Telas

<table>
  <tr>
    <td><img src="docs/screenshots/01_menu.png" alt="Menu principal com o Monte Kholodny sob esporos"><br><sub>O menu, com o Monte Kholodny sob a chuva de esporos</sub></td>
    <td><img src="docs/screenshots/02_a_pe.png" alt="Fase 0.1, a pé, com lanterna"><br><sub><b>Fase 0.1</b> — a pé, de lanterna e bastão no beco</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/03_skate.png" alt="Fase 0.2, de skate, rumo a uma rampa"><br><sub><b>Fase 0.2</b> — embalo de skate ladeira abaixo</sub></td>
    <td><img src="docs/screenshots/04_bicicleta.png" alt="Fase 0.4, de bicicleta, com um infectado à frente"><br><sub><b>Fase 0.4</b> — fôlego contado até a oficina</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/05_garagem.png" alt="Garagem com a moto de fábrica"><br><sub>A Garagem, com a moto como saiu da oficina</sub></td>
    <td><img src="docs/screenshots/06_garagem_upgrades.png" alt="Garagem com a moto cheia de upgrades"><br><sub>A mesma moto com grade, propulsor e arma de teto</sub></td>
  </tr>
</table>

## 🎮 Como se joga

Corra, gaste o combustível, junte sucata e volte mais forte. Cada tentativa termina quando o tanque
seca ou o chassi não aguenta mais, e a sucata vem da distância percorrida, dos infectados atropelados
e das caixas quebradas. Na Garagem, ela vira peça nova, e a próxima corrida vai mais longe.

- **Prólogo em quatro micro-fases**: correr e golpear a pé, embalar e girar no ar de skate, desviar
  de patinete e administrar o fôlego na bicicleta.
- **Uma física de duas rodas para tudo**: suspensão com mola e amortecedor, tração limitada pela
  aderência e controle de inclinação no ar, com ajuda no pouso.
- **7 categorias de upgrade**: motor, transmissão, pneus e suspensão, tanque, grade e blindagem,
  propulsor e arma de teto. Cada peça comprada aparece na hora no veículo.
- **Terreno procedural** gerado por semente, com rampas, ladeiras e checkpoints de altitude.
- **Ronco do motor sintetizado em tempo real** conforme o RPM, e todos os efeitos gerados por código.
- **Três idiomas**: Português, English e Español.
- **Console de testes** na tecla `=`: `ajuda`, `god`, `combustivel`, `sucata N`, `ato N`,
  `fase 0.1..0.4` e `desbloquear_tudo`.

### Controles

| Ação | Teclado | Controle |
|---|---|---|
| Acelerar / correr / pedalar / remar | **D** ou → | A / analógico |
| Frear / ré | **A** ou ← | B / analógico |
| Pular (no chão) / inclinar no ar | **W** / **S** ou ↑ / ↓ | Analógico |
| Propulsor · impulso · arrancada · bastão | **Espaço** ou **Shift** | X |
| Pausa | Esc | Start |
| Console de testes | **=** | — |

As teclas podem ser trocadas em **Configurações**, que também tem idioma, resolução, volumes,
gore e efeitos.

### Visual

Nada de imagem, som ou fonte externa: terreno, veículos, personagens, partículas, interface, luz e
áudio são todos gerados por código. A paleta mistura cinza-ardósia, verde-musgo seco e ocre
enferrujado, cortados pelo ciano e âmbar dos esporos e pelos faróis. A luz 2D é dinâmica (faróis,
lanternas, faíscas, relâmpagos), e as camadas de fundo (cidade em ruínas, pinheiros, picos nevados)
são desenhadas uma vez só e guardadas como textura, para manter 60 FPS em GPU integrada. Em
**Configurações → Resolução**, *Leve* desenha em 640×360 e amplia; *Nítida* desenha na resolução
da tela.

## 🗺️ Situação do projeto

O jogo está no **Marco 1 (vertical slice)**: o Prólogo inteiro jogável, a transição para a moto, a
Garagem com os 7 upgrades e um trecho de 1,5 km do Ato I para fechar o ciclo corrida → sucata →
upgrade.

| Marco | Conteúdo | |
|---|---|---|
| **M1 — Vertical slice** | Prólogo 0.1 a 0.4, moto, Garagem básica | ✅ |
| **M2 — Ciclo completo** | Física dos 3 veículos, 7 upgrades, desmonte dinâmico das peças, combustível | ⏳ |
| **M3 — Conteúdo e lore** | Os 3 Atos com rotas altas e baixas, fauna infectada, chefões de portão, 24 Arquivos Soviéticos | ⏳ |
| **M4 — Polimento e release** | Áudio e luz completos, traduções, builds para desktop, Android e itch.io | ⏳ |

O plano completo está em [`docs/`](docs/): [PRD](docs/PRD.md), [cânone](docs/CANON.md),
[mecânicas](docs/MECHANICS.md), [mapa de telas](docs/MAPA_TELAS.md) e [bíblia de arte](docs/ART_BIBLE.md); as decisões tomadas ficam em
[DECISOES.md](docs/DECISOES.md).

## 🛠️ Rodar a partir do código

Precisa do [Godot 4.7](https://godotengine.org/download) (versão padrão, não a .NET).

```bash
git clone https://github.com/igonozoid/dead-peak-first-hope.git
```

```bash
cd dead-peak-first-hope && godot --path app
```

Ou abra o Godot, clique em **Importar** e escolha `app/project.godot`.

Testes headless (terminam em `RESULT: ALL PASS`):

```bash
godot --headless --path app -s tests/test_runner.gd
```

Estrutura do código, física de duas rodas e traduções estão em [`app/README.md`](app/README.md).
### Publicar uma versão

As versões são geradas e publicadas nesta máquina, sem o GitHub Actions:

```bash
tools/publicar.sh 0.2.0
```

O script roda os testes, exporta Linux, Windows, macOS e Android, cria a tag `v0.2.0` e um
Release de pré-lançamento com os pacotes e, se `ITCH_GAME` estiver definido, envia ao itch.io.
Com `SEM_RELEASE=1`, só gera os pacotes em `build/dist/`. O workflow
[`.github/workflows/build.yml`](.github/workflows/build.yml) só roda quando acionado à mão na aba
Actions. O motivo está na
[ADR-002](docs/DECISOES.md#adr-002--versões-são-geradas-e-publicadas-localmente-o-ci-só-roda-à-mão).

## 📜 Créditos

Design, código, arte procedural, áudio e textos: IGNF Lab, com Claude (Anthropic). Feito em Godot 4.
