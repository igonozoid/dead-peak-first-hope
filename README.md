<div align="center">

<img src="app/icon.svg" width="112" alt="Emblema do DEAD PEAK: um pico escuro com a antena do bunker no topo, esporos ciano e âmbar no ar e uma estrada enferrujada na base">

# DEAD PEAK: First Hope

**Ação e física veicular em 2D: fuja da cidade infectada num carro velho, transforme a lata-velha com sucata e suba a montanha até o bunker soviético que guarda a cura.**

[![build](https://github.com/igonozoid/dead-peak-first-hope/actions/workflows/build.yml/badge.svg)](https://github.com/igonozoid/dead-peak-first-hope/actions/workflows/build.yml)
![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478cbf?logo=godotengine&logoColor=white)
![Plataformas](https://img.shields.io/badge/Windows%20·%20Linux%20·%20macOS%20·%20Android-grey)
![Status](https://img.shields.io/badge/status-protótipo%20(M1)-d9493a)
![Idiomas](https://img.shields.io/badge/PT%20·%20EN%20·%20ES-3d4f3d)

<img src="docs/screenshots/09_toque_com_propulsor.png" alt="Kaelen sobe a Estrada Vicinal num hatch velho com aríete, arma de teto e propulsor aceso, com os 3 botões de toque na tela: Trás, Frente e Propulsor" width="100%">

</div>

> [!WARNING]
> **Protótipo em desenvolvimento.** Este é um vertical slice: só um trecho do Ato I
> está jogável, e mecânicas, arte e balanceamento ainda vão mudar. Espere bugs e conteúdo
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

**Kaelen Vance**, mecânico da zona metropolitana, sobreviveu ao colapso. Ele tira da oficina um
carro soviético velho, que mal pega no tranco, e foge da cidade rumo à serra.

| Etapa | Veículo | O caminho |
|---|---|---|
| **Ato I — Estrada Vicinal** | **Hatch velho da oficina** | Estável e fácil de guiar; ganha aríete, propulsor, arma de teto e pneus maiores |
| **Ato II — Serra Esporulada** | **Sedan urbano** | Grade frontal, propulsor e tanque maior na serra tomada por esporos |
| **Ato III — Perímetro Soviético** | **Picape 4x4** | Rochas, lobos e ursos infectados, e o portão do bunker |

*First Hope* é o primeiro capítulo de uma trilogia, que segue em *Rising Tide* (o dilúvio) e
*Zero Hour* (a corrida até a órbita).

## 🖼️ Telas

<table>
  <tr>
    <td><img src="docs/screenshots/01_menu.png" alt="Menu principal com o Monte Kholodny sob esporos"><br><sub>O menu, com o Monte Kholodny sob a chuva de esporos</sub></td>
    <td><img src="docs/screenshots/02_dia0.png" alt="Cartela Dia 0: Kaelen foge num carro velho da oficina e o rádio chia 4625 kHz"><br><sub><b>Dia 0</b> — a fuga começa no carro da oficina</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/03_garagem_fabrica.png" alt="Garagem com o hatch de fábrica"><br><sub>A Garagem, com o carro como saiu da oficina</sub></td>
    <td><img src="docs/screenshots/04_garagem_upgrades.png" alt="Garagem com o carro cheio de upgrades"><br><sub>O mesmo carro com aríete, galões, propulsor, arma de teto e pneus maiores</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/05_ato1_fabrica.png" alt="O carro de fábrica sobe a Estrada Vicinal à noite"><br><sub><b>Ato I</b> — o carro de fábrica na Estrada Vicinal</sub></td>
    <td><img src="docs/screenshots/09_toque_fabrica.png" alt="Ato I no celular com os 3 botões: Trás, Frente e Propulsor apagado"><br><sub>No celular, só 3 botões: ◀ Trás, ▶ Frente e Propulsor</sub></td>
  </tr>
</table>

## 🎮 Como se joga

Corra, gaste o combustível, junte sucata e volte mais forte. Cada tentativa termina quando o tanque
seca ou o carro capota, e a sucata vem da distância percorrida, dos infectados atropelados
e das caixas quebradas. Na Garagem, ela vira peça nova, e a próxima corrida vai mais longe.

- **Só 3 comandos, como em Earn to Die**: frente, trás e o propulsor. No ar, frente e trás giram o
  carro; sem comando, a ajuda no pouso nivela.
- **Um carro de verdade**: dois eixos, suspensão com mola e amortecedor, tração nas 4 rodas
  limitada pela aderência e centro de massa baixo. Só capota se o teto bater no chão.
- **7 categorias de upgrade**: motor, transmissão, pneus e suspensão, tanque, grade e blindagem,
  propulsor e arma de teto. Cada peça comprada aparece na hora no carro.
- **Terreno procedural** gerado por semente, com rampas, ladeiras e checkpoints de altitude.
- **Ronco do motor sintetizado em tempo real** conforme o RPM, e todos os efeitos gerados por código.
- **Três idiomas**: Português, English e Español.
- **Console de testes** na tecla `=`: `ajuda`, `god`, `combustivel`, `sucata N`, `ato N` e
  `desbloquear_tudo`.

### Controles

| Ação | Teclado | Controle | Celular |
|---|---|---|---|
| **Frente** (acelerar; no ar, nariz para cima) | **D** ou → | A, analógico ou gatilho direito | ▶ no canto inferior direito |
| **Trás** (frear e dar ré; no ar, nariz para baixo) | **A** ou ← | B, analógico ou gatilho esquerdo | ◀ no canto inferior esquerdo |
| **Propulsor** (depois de comprado) | **Espaço** ou **Shift** | X | botão acima do ▶ |
| Pausa | Esc | Start | ❚❚ ou Voltar |
| Console de testes | **=** | — | — |

Em **Configurações** ficam idioma, controles na tela, sons, volume, vibração, efeitos, gore e
resolução. O motivo de serem só 3 comandos está na
[ADR-003](docs/DECISOES.md#adr-003--só-carro-3-controles).

### Visual

Nada de imagem, som ou fonte externa: terreno, veículos, personagens, partículas, interface, luz e
áudio são todos gerados por código. A paleta mistura cinza-ardósia, verde-musgo seco e ocre
enferrujado, cortados pelo ciano e âmbar dos esporos e pelos faróis. A luz 2D é dinâmica (faróis,
lanternas, faíscas, relâmpagos), e as camadas de fundo (cidade em ruínas, pinheiros, picos nevados)
são desenhadas uma vez só e guardadas como textura, para manter 60 FPS em GPU integrada. Em
**Configurações → Resolução**, *Leve* desenha em 640×360 e amplia; *Nítida* desenha na resolução
da tela.

## 🗺️ Situação do projeto

O jogo está no **Marco 1 (vertical slice)**: a cartela de abertura, o carro da oficina com 3
controles, a Garagem com os 7 upgrades e um trecho de 1,5 km do Ato I para fechar o ciclo
corrida → sucata → upgrade. O prólogo a pé, de skate, patinete e bicicleta foi abandonado em
17/12/2026 ([ADR-003](docs/DECISOES.md#adr-003--só-carro-3-controles)).

| Marco | Conteúdo | |
|---|---|---|
| **M1 — Vertical slice** | Abertura, carro com 3 controles, Garagem, trecho do Ato I | ✅ |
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

Estrutura do código, física do carro e traduções estão em [`app/README.md`](app/README.md).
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
