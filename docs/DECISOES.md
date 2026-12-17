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
