<div align="center">

<img src="app/icon.svg" width="112" alt="Emblema do DEAD PEAK: um pico escuro com a antena do bunker no topo, esporos ciano e âmbar no ar e uma estrada enferrujada na base">

# DEAD PEAK: First Hope

**Ação e física veicular em 2D: fuja da cidade infectada num carro velho, transforme a lata-velha com sucata e suba a montanha até o bunker soviético que guarda a cura.**

[![build](https://github.com/igonozoid/dead-peak-first-hope/actions/workflows/build.yml/badge.svg)](https://github.com/igonozoid/dead-peak-first-hope/actions/workflows/build.yml)
![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478cbf?logo=godotengine&logoColor=white)
![Plataformas](https://img.shields.io/badge/Windows%20·%20Linux%20·%20macOS%20·%20Android-grey)
![Status](https://img.shields.io/badge/status-protótipo%20(M1)-d9493a)
![Idiomas](https://img.shields.io/badge/PT%20·%20EN%20·%20ES-3d4f3d)

<img src="docs/screenshots/10_horda_sangue.png" alt="O hatch de Kaelen atropela uma horda de infectados na Estrada Vicinal à noite, com jato de sangue, pinheiros, prédios soviéticos e postes ao fundo" width="100%">

</div>

> [!WARNING]
> **Protótipo em desenvolvimento.** A subida inteira já está jogável, do começo ao portão
> do Setor 4, e mecânicas, arte e balanceamento ainda vão mudar. Espere bugs e conteúdo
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

A subida tem 6 trechos, da Estrada Vicinal ao portão do Setor 4. Cada corrida acaba quando o
combustível acaba; à noite o comboio acampa, a mecânica gasta a sucata em upgrades e a enchente sobe
um pouco mais pela estrada.

| Veículo | Onde aparece | Como anda |
|---|---|---|
| **Hatch da oficina** | Na largada | Leve e fácil de guiar; ganha aríete, propulsor, arma de teto e pneus maiores |
| **Picape 4x4** | Trecho 2, num posto | Mais tanque e mais lugar no banco de trás |
| **Trator de neve** | Trecho 4, num posto | Esteiras que grudam no gelo, devagar e teimoso |
| **Caminhão militar 6x6** | Trecho 5, num posto | Pesado, blindado e o melhor aríete para o portão |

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
    <td><img src="docs/screenshots/05_ato1_parado.png" alt="O carro de fábrica parado no começo da Estrada Vicinal, com lua, nuvens, picos nevados, floresta e postes"><br><sub><b>Ato I</b> — a largada na Estrada Vicinal</sub></td>
    <td><img src="docs/screenshots/13_salto_girando.png" alt="O carro no ar depois de uma rampa, girando para trás"><br><sub>No ar, ↺ e ↻ giram o carro</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/11_carro_avariado_fogo.png" alt="O carro amassado, sem para-choque, capô e porta, pegando fogo"><br><sub>Carro avariado: amassados, vidro trincado, peças arrancadas e fogo</sub></td>
    <td><img src="docs/screenshots/12_explosao.png" alt="O carro explode e as peças voam, iluminando a estrada"><br><sub>Integridade zero: o carro explode</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/09_toque_com_propulsor.png" alt="No celular: girar para trás e para frente à esquerda; freio, acelerador e propulsor à direita"><br><sub>No celular: ↺ ↻ à esquerda; freio, acelerador e propulsor à direita</sub></td>
    <td><img src="docs/screenshots/07_configuracoes.png" alt="Configurações com volume dos efeitos e da música separados"><br><sub>Configurações, com volume da música separado</sub></td>
  </tr>
</table>

## 🎮 Como se joga

Corra, gaste o combustível, junte sucata e volte mais forte. Cada tentativa termina quando o tanque
seca, o carro capota ou explode, e a sucata vem da distância percorrida, dos infectados atropelados
e das caixas quebradas. Na Garagem, ela vira peça nova, e a próxima corrida vai mais longe.

- **5 comandos, como em Earn to Die**: acelerar, frear/ré, propulsor e dois de girar o carro
  (para trás e para frente). No ar, só os de girar mexem no carro, com força e sem trava de
  ângulo; sem comando, uma ajuda leve nivela para o pouso.
- **O carro apanha e quebra**: batidas, pousos pesados e hordas tiram integridade. Ele amassa,
  trinca o vidro, solta fumaça e pega fogo; para-choques, porta, capô e as peças compradas
  (grade, arma, propulsor) voam longe e param de funcionar. Integridade zero = explosão.
- **Gore exagerado** (desligável): jato de sangue, desmembramento, manchas que ficam no chão e
  no carro, tremor de tela e pausa de impacto. Com o gore desligado, vira poeira cinza.
- **Obstáculos de vários materiais**, cada um com som e partículas próprios: caixa de madeira,
  barril de metal, pneu, bloco de concreto, vidraça, carcaça de carro e cerca.
- **Um carro de verdade**: dois eixos, suspensão com mola e amortecedor, tração nas 4 rodas
  limitada pela aderência e centro de massa baixo. Só capota se o teto bater no chão.
- **7 categorias de upgrade**: motor, transmissão, pneus e suspensão, tanque, grade e blindagem,
  propulsor e arma de teto. Cada peça comprada aparece na hora no carro.
- **Terreno procedural** gerado por semente, com rampas, ladeiras e checkpoints de altitude.
- **Trilha heavy metal procedural**: guitarra distorcida com palm mute, baixo e bateria com bumbo
  duplo em Mi frígio, que fica mais pesada com velocidade, horda e propulsor.
- **Ronco do motor sintetizado em tempo real** conforme o RPM, e todos os efeitos gerados por código.
- **Três idiomas**: Português, English e Español.
- **Console de testes** na tecla `=`: `ajuda`, `god`, `combustivel`, `sucata N`, `ato N` e
  `desbloquear_tudo`.

### Controles

| Ação | Teclado | Controle | Celular |
|---|---|---|---|
| **Acelerar** | **W** ou ↑ | A ou gatilho direito | pedal grande no canto inferior direito |
| **Frear e dar ré** | **S** ou ↓ | B ou gatilho esquerdo | pedal à esquerda do acelerador |
| **Girar para trás** (nariz sobe) | **A** ou ← | analógico esquerdo para a esquerda | ↺ no canto inferior esquerdo |
| **Girar para frente** (nariz desce) | **D** ou → | analógico esquerdo para a direita | ↻ ao lado do ↺ |
| **Propulsor** (depois de comprado) | **Espaço** ou **Shift** | X | botão acima do acelerador |
| Pausa | Esc | Start | ❚❚ ou Voltar |
| Console de testes | **=** | — | — |

Em **Configurações** ficam idioma, controles na tela, sons, volume dos efeitos, volume da música,
vibração, efeitos de tela, gore e resolução. Por que o jogo passou de 3 para 5 comandos está na
[ADR-003](docs/DECISOES.md#adr-003--só-carro-3-controles).

### Visual

Nada de imagem, som ou fonte externa: terreno, veículos, personagens, partículas, interface, luz e
áudio são todos gerados por código. A paleta mistura cinza-ardósia, verde-musgo seco e ocre
enferrujado, cortados pelo ciano e âmbar dos esporos e pelos faróis. A luz 2D é dinâmica (farol,
lanterna de freio, chama do propulsor, faíscas, fogo e explosões iluminam o entorno). O céu tem
lua, estrelas e nuvens; atrás da estrada há 5 camadas (picos nevados, serra, prédios soviéticos,
floresta de pinheiros, postes com fios, carcaças e placas), desenhadas uma vez só e guardadas como
textura. Com **Efeitos de tela** ligado, entram vinheta, gradação de cor, granulação, tremor e
pausa de impacto. A comparação antes/depois está em [ARTE_AUDITORIA.md](docs/ARTE_AUDITORIA.md). Em
**Configurações → Resolução**, *Leve* desenha em 640×360 e amplia; *Nítida* desenha na resolução
da tela.

## 🗺️ Situação do projeto

A campanha está completa de ponta a ponta: 6 trechos com postos, comboio, água que sobe a cada
dia, Mapa da Montanha, 4 veículos, 7 upgrades, 24 Arquivos Soviéticos e o portão do Setor 4. Agora o
trabalho é dar decisão a cada trecho (pontes fracas, viadutos caídos, sobreviventes para resgatar),
porque segurar o acelerador ainda basta para chegar ao fim.

| Marco | Conteúdo | |
|---|---|---|
| **M1 — Vertical slice** | Abertura, carro, dano e explosão, Garagem, trilha metal | ✅ |
| **M2 — Ciclo completo** | 6 trechos, comboio, enchente, postos, 4 veículos, 7 upgrades | ✅ |
| **M3 — Decisão e emoção** | Perigos por trecho, sobreviventes, rotas alta e baixa, chefão no portão | ⏳ |
| **M4 — Polimento e release** | Áudio e luz completos, traduções, builds para desktop, Android e itch.io | ⏳ |

O plano completo está em [`docs/`](docs/): [PRD](docs/PRD.md), [cânone](docs/CANON.md),
[mecânicas](docs/MECHANICS.md), [mapa de telas](docs/MAPA_TELAS.md), [bíblia de arte](docs/ART_BIBLE.md) e
[auditoria de arte](docs/ARTE_AUDITORIA.md); as decisões tomadas ficam em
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
