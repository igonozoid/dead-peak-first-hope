# DECISOES.md — Registro de decisões

## ADR-001 — Builds do CI só viram artefato em tags `v*`

- **Data:** 15/12/2026
- **Status:** Aceita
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
