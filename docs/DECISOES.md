# DECISOES.md — Registro de decisões

## ADR-001 — Builds do CI só viram artefato em tags `v*`

- **Data:** 15/12/2026
- **Status:** Substituída pela ADR-002 (16/12/2026)
- **Decidido por:** Rodrigo (IGNF LAB)

### Contexto

Os dois primeiros builds do repositório (`build.yml`) passaram nos testes e na exportação, mas
falharam no último passo, `actions/upload-artifact`, com o erro *"Artifact storage quota has been
hit"*.

No plano gratuito do GitHub, os repositórios privados da conta dividem uma cota de armazenamento
de **500 MB** para artefatos do Actions e GitHub Packages. O uso é acumulado ao longo do mês, e o
GitHub só recalcula a cada 6 a 12 horas, então builds que já expiraram ou foram apagados continuam
pesando até lá. Repositórios públicos não contam.

Cada build do DEAD PEAK gera quatro pacotes (Linux, Windows, macOS e Android). Guardar esse conjunto
a cada push na `main` esgota a cota rápido e ainda tira espaço dos outros projetos privados da
conta. Quando verificamos, nenhum repositório da conta tinha artefatos guardados, ou seja, não havia
o que apagar para liberar espaço.

### Decisão

- Em todo push e pull request, o CI **continua rodando os testes e exportando** para as quatro
  plataformas, para pegar erros de build cedo, mas **não guarda artefato**.
- Só numa tag `v*` (ex.: `v0.2.0`) o CI guarda os builds como artefato, com **`retention-days: 7`**,
  publica o Release e, se configurado, envia ao itch.io.

### Consequências

- O build da `main` volta a ficar verde e para de gastar cota.
- Os arquivos que ficam disponíveis por mais tempo são os anexados ao Release, que não contam na
  cota de artefatos.
- Para testar um build fora de uma versão, rode a exportação localmente (`godot --headless
  --path app --export-release ...`) ou crie uma tag de pré-lançamento (ex.: `v0.1.1-teste`).
- Se o repositório virar público, ou a conta passar para um plano pago, dá para voltar a guardar
  artefatos em todo push.

## ADR-002 — Versões são geradas e publicadas localmente; o CI só roda à mão

- **Data:** 16/12/2026
- **Status:** Aceita (substitui a ADR-001)
- **Decidido por:** Rodrigo (IGNF LAB)

### Contexto

A ADR-001 resolveu a falha do build, mas o workflow continuava rodando a cada push, gastando
minutos do Actions e exportando quatro plataformas que ninguém baixava. No OverFlow, o outro jogo
do estúdio, o fluxo é diferente e não tem dado problema: o workflow só roda quando acionado à mão,
e as versões são exportadas e publicadas na própria máquina (`tools/publicar_itch.sh` e Releases
criados localmente), sem passar pelo Actions.

### Decisão

- O fluxo de versão passa a ser **local**: `tools/publicar.sh [versão]` roda a suíte headless,
  exporta Linux, Windows, macOS e Android, cria a tag `v<versão>` e um **Release de
  pré-lançamento** no GitHub com os pacotes e, se `ITCH_GAME` estiver definido, envia ao itch.io
  com o butler.
- O workflow `.github/workflows/build.yml` fica **só manual** (`workflow_dispatch`). Serve para
  conferir o build numa máquina limpa quando for útil. Rodado numa tag `v*`, ainda publica o
  Release e o itch.io.
- Quando roda, o workflow guarda os builds por 5 dias com `continue-on-error`: se a cota de
  artefatos estiver cheia, o build não falha por isso.
- O repositório passa a ser **público**, com o README deixando claro que o jogo é um protótipo.
  Repositórios públicos não entram na cota de 500 MB de artefatos e Packages do plano gratuito.

### Consequências

- Nenhum push gasta minutos nem cota do Actions.
- Publicar uma versão depende desta máquina ter Godot 4.7 com os templates de exportação, o
  Android SDK configurado no editor, o `gh` logado e, para o itch.io, o butler logado.
- Os testes não rodam mais sozinhos a cada push: rode
  `godot --headless --path app -s tests/test_runner.gd` antes de commitar mudanças grandes.
- Para voltar ao CI automático, basta devolver `push` ao bloco `on:` do workflow.

## ADR-003 — Só carro, 3 controles

> **Adendo (17/12/2026, mais tarde):** depois de jogar, Rodrigo trocou os 3 comandos por **5**
> (acelerar, frear/ré, propulsor, girar para trás e girar para frente). Com 3, o carro não dava
> para controlar nos saltos: acelerar e frear também giravam o carro no ar, com trava de ~50°.
> Veja a seção "Adendo: 5 comandos" no fim desta ADR.

- **Data:** 17/12/2026
- **Status:** Aceita
- **Decidido por:** Rodrigo (IGNF LAB)

### Contexto

Testando o APK no celular, a fase a pé ficou ruim de jogar e, de skate, não deu para passar da
segunda rampa. O prólogo tinha quatro micro-fases (a pé, skate, patinete e bicicleta), cada uma com
regras e botões próprios (pular, inclinar, empinar, golpe, fôlego), e só depois chegava à moto do
Ato I. No toque isso virava cinco ou seis botões na tela, e cada fase ensinava controles que a
seguinte já mudava.

### Decisão

- **Sai o prólogo jogável.** O jogo abre com uma cartela curta ("Dia 0": Kaelen Vance foge da cidade
  num carro velho da oficina; o rádio chia 4625 kHz, Monte Kholodny, Setor 4) e vai direto à
  Garagem e ao Ato I.
- **A moto vira carro.** Um hatch soviético velho, de dois eixos, entre-eixos longo, centro de
  massa baixo e tração nas 4 rodas, bem estável. Ele só cai quando o teto toca o chão ou fica de
  cabeça para baixo apoiado. As 7 categorias de upgrade, a economia e o Ato I continuam; as peças
  (grade/aríete, propulsor, arma de teto, galões, pneus maiores) aparecem no carro.
- **Só 3 controles, como em Earn to Die:** Frente (acelerar), Trás (frear e depois dar ré) e
  Especial (propulsor), mais a pausa. No ar, Frente gira o nariz para cima e Trás para baixo; sem
  comando, uma assistência de pouso forte nivela o carro. No chão o carro não empina por tecla.
  No celular são exatamente 3 botões: ◀ Trás no canto inferior esquerdo, ▶ Frente no canto
  inferior direito e Propulsor logo acima do ▶ (apagado enquanto não houver propulsor).
- Saves antigos continuam carregando: quem já tinha começado o prólogo pula a cartela, e os
  upgrades comprados para a moto passam para o carro.

### Consequências

- O primeiro contato com o jogo já é o ciclo principal (corrida → sucata → upgrade), com os mesmos
  3 comandos do começo ao fim.
- Saem do código o Kaelen a pé (`walker.gd`), os perfis de skate, patinete e bicicleta, fôlego,
  pulo e impulso, as ações `cima`/`baixo` e o comando de console `fase`. A física de duas rodas
  (`two_wheeler.gd`) virou `vehicle.gd`.
- O PRD, a mecânica, o mapa de telas e o escopo foram atualizados. Os Atos II (sedã) e III (picape
  4x4) seguem previstos, agora como evolução natural do carro.
- Balanceamento inicial (piloto automático da suíte de testes, sem modo god): o carro de fábrica
  passa as 2 primeiras rampas e chega a ~590 m dos 1.500 m do trecho; com motor, transmissão, pneus
  e tanque no nível 2 chega a ~1.370 m; com tudo no máximo termina o Ato I.

### Adendo: 5 comandos (17/12/2026)

Rodrigo jogou a versão de 3 comandos no PC e achou estranho: a física agradou, menos nos saltos,
onde não dava para controlar o carro no ar. Na escolha entre ajustar os 3 comandos ou seguir o
Earn to Die com comandos de giro, escolheu **"Como no Earn to Die (5 comandos)"**.

- **Mapa:** `acelerar` = W/↑ (gatilho direito, A); `frear` = S/↓, freia e depois dá ré (gatilho
  esquerdo, B); `girar_tras` = A/←, nariz sobe (analógico esquerdo para a esquerda);
  `girar_frente` = D/→, nariz desce (analógico para a direita); `propulsor` = Espaço/Shift (X);
  `pausa` = Esc (Start).
- **No ar** só os comandos de girar mexem no carro: giro forte e responsivo, sem trava de ângulo,
  com velocidade angular máxima de 6,5 rad/s (dá para fazer mortal de propósito). A assistência de
  nivelamento só age sem tecla de giro apertada, e é mais fraca que antes. Acelerar e frear não
  giram mais o carro no ar.
- **No chão**, girar aplica um torque pequeno (dá para aliviar a frente numa lombada).
- **Toque:** dois botões de girar à esquerda (↺ trás, ↻ frente); à direita os pedais Freio e
  Acelerador (o acelerador mais à direita e maior), com o Propulsor acima do acelerador (apagado
  sem o upgrade).
- O carro de fábrica continua passando as 2 primeiras rampas no piloto automático da suíte, agora
  usando os comandos de giro no ar.

## ADR-004 — Arte, gore, destruição do carro, sons por material e trilha metal

- **Data:** 17/12/2026
- **Status:** Aceita
- **Decidido por:** Rodrigo (IGNF LAB)

### Contexto

No mesmo teste, Rodrigo achou o grafismo simplório, não percebeu gore nem destruição do carro,
pediu sons coerentes com o material de cada obstáculo e sugeriu heavy metal como trilha. A
auditoria visual ([ARTE_AUDITORIA.md](ARTE_AUDITORIA.md)) achou camadas de fundo escondidas atrás
do terreno, céu chapado, sangue atravessando o chão e nenhum retorno de dano.

### Decisão

Tudo continua 100% procedural e leve para o celular (renderizador Compatibility,
`CPUParticles2D`, `_draw` em cache, um único shader de tela):

- **Carro com integridade** (barra CARRO no HUD). Batidas acima de um limiar de impacto, pousos
  pesados, obstáculos e hordas tiram integridade; a grade reduz o dano. Conforme cai: amassados,
  vidro trincado, fumaça (45%) e fogo (25%). Para-choques, capô e porta saem voando como corpos
  físicos; as peças compradas (grade, arma, propulsor) também podem cair e param de funcionar.
  Zero = explosão e fim da corrida ("Carro destruído").
- **Gore exagerado** respeitando a opção Gore: jato de sangue, desmembramento (cabeça, tronco,
  braços e pernas quicando), manchas que ficam no chão e no carro, tremor de tela e pausa de
  impacto. Gore desligado: o corpo cai inteiro, cinza, com poeira.
- **Obstáculos por material**, cada um com som sintetizado e partículas próprios.
- **Trilha heavy metal procedural** (`audio/music.gd`), pré-renderizada numa thread em loops,
  com camadas que entram com a intensidade da corrida; volume da música separado e salvo.
- **Cenário e luz:** céu em gradiente com lua, estrelas e nuvens, 5 camadas de fundo, terreno com
  estratos, pedras e grama, luzes de freio, propulsor, faíscas, fogo e explosão, sombra do carro
  e pós-processamento (vinheta, gradação, granulação) ligado a "Efeitos de tela".

### Consequências

- A suíte ganhou checagens de integridade/explosão, peças soltas, som por material, gore
  desligado e trilha (299 no total, `RESULT: ALL PASS`).
- Balanceamento no piloto automático: o carro de fábrica chega a ~585 m com ~80% de integridade
  (não explode nas primeiras rampas); nível 2 em motor, transmissão, pneus e tanque chega a
  ~1.330 m; tudo no máximo termina o Ato I com ~87%.
- A pausa de impacto mexe em `Engine.time_scale` por alguns centésimos de segundo em tempo real; por
  isso o piloto automático da suíte roda com efeitos de tela desligados, para dar o mesmo
  resultado sempre.

## ADR-005 — Sem atos: uma subida só, em trechos; motor com giro de verdade

- **Data:** 19/12/2026
- **Status:** Aceita (substitui a divisão em 3 Atos do PRD e da ADR-003)
- **Decidido por:** Rodrigo (IGNF LAB)

### Contexto

Rodrigo não gosta de separar o jogo por atos. No Earn to Die 2, cada nível troca de veículo à
força, e as análises reclamam disso. Ele também achou estranha a física do carro e disse que o som
do motor "muda com o rodar das rodas". Medindo no piloto automático, o carro saía do chão cerca de
34 vezes em 40 s em lombadas pequenas: com gravidade de 0,4× o tempo todo, qualquer ondulação
virava um pulinho, e o giro do motor (calculado pela velocidade) subia e descia junto.

### Decisão

- **A Escalada é uma estrada só**, da saída da cidade ao portão do Setor 4, cortada em 6 trechos
  (Estrada Vicinal, Vale dos Esporos, Serra Kholodny, Floresta Congelada, Perímetro Soviético e
  Portão do Setor 4), de 1,5 a 2,3 km cada. Cada tentativa começa no início do trecho escolhido na
  garagem. Vencer um trecho libera o próximo, paga um prêmio de chegada (250 × número do trecho, só
  na primeira vez) e mostra uma cartela curta do caminho. Nada no jogo fala em "Ato".
- **O mesmo carro a subida inteira**, com os 7 upgrades. A paisagem e a dificuldade mudam aos
  poucos: mais subida, mais rampas, mais horda, neve e soldados infectados perto do bunker.
- **24 Arquivos Soviéticos**, 4 por trecho: um no chão, os outros no alto dos saltos (o último só
  com propulsor). 20 ou mais dão o final verdadeiro.
- **O último trecho termina no portão do Setor 4**, que precisa ser arrombado (pancadas fortes, o
  propulsor ajuda). Depois vem o final e todos os trechos ficam liberados (Modo Livre).
- **Motor e câmbio simulados:** 4 marchas automáticas, conversor de torque, troca que derruba o giro
  e corta a força por 0,16 s, roda patinando, corte de giro. O som segue esse giro.
- **Gravidade inteira no chão** e nos pulinhos de lombada; a leve (0,4×) só em salto de rampa, com
  propulsor no ar ou depois de 0,35 s no ar.
- **Earn to Die 2 só como referência pública.** Não abrimos o código nem os arquivos do jogo
  instalado no celular do Rodrigo.

### Consequências

- Saves antigos com `act` carregam no trecho 1 (versão de save 3).
- O comando de console `ato N` virou `trecho N`, e entrou `arquivos`.
- Piloto automático: o carro de fábrica faz ~550 m no trecho 1; nível 2 em motor, transmissão,
  pneus e tanque faz ~1.400 m; tudo no máximo vence os 6 trechos, no limite do combustível no 5º.
- O Modo Missões continua fora (botão desabilitado).
