# PRD — DEAD PEAK: First Hope

## 1. Visão Geral
**DEAD PEAK: First Hope** é o primeiro capítulo de uma trilogia 2D side-scroller de ação, física veicular e sobrevivência pós-apocalíptica inspirada em *Earn to Die 2*.

- **Premissa:** Um fungo mutante transforma humanos e animais sem resistência genética em criaturas canibais. O jogador foge do colapso urbano num carro velho tirado da oficina e o melhora com sucata para escalar uma montanha isolada, onde um antigo centro de pesquisa soviético guarda estudos secretos sobre a imunidade.
- **Escopo da Trilogia:**
  1. *DEAD PEAK: First Hope* (Jogo 1): Fuga urbana e escalada da montanha até o bunker soviético.
  2. *DEAD PEAK: Rising Tide* (Jogo 2): Veículos militares off-road e travessia do dilúvio global.
  3. *DEAD PEAK: Zero Hour* (Jogo 3): Aviação, helicópteros e lançamento orbital para dispersar a cura globalmente.

## 2. Estrutura do Jogo 1
- **Abertura — Dia 0:** Uma cartela curta: os esporos chegam à cidade e Kaelen Vance foge num carro velho tirado da oficina; o rádio chia 4625 kHz, Monte Kholodny, Setor 4. Dali o jogador vai direto à Garagem. *(O prólogo a pé, de skate, patinete e bicicleta foi abandonado — ver ADR-003 em `DECISOES.md`.)*
- **Campanha Principal — A Escalada (sem atos, ADR-005):** uma estrada só, da saída da cidade ao topo do Monte Kholodny, cortada em 6 trechos no estilo das áreas do *Earn to Die 2*. O mesmo carro da oficina sobe tudo, melhorado na Garagem.
  1. *Estrada Vicinal* (1,5 km) · 2. *Vale dos Esporos* (1,7 km) · 3. *Serra Kholodny* (1,9 km) · 4. *Floresta Congelada* (2,1 km, neve) · 5. *Perímetro Soviético* (2,3 km) · 6. *Portão do Setor 4* (2 km, termina no portão do bunker, que precisa ser arrombado).
  - Cada tentativa começa no início do trecho escolhido; vencer libera o próximo e paga um prêmio de chegada.

## 3. Modos de Jogo e Colecionáveis
- **Modo História:** A Escalada, trecho por trecho.
- **Modo Missões:** Desafios específicos por veículo e trecho (ex.: eliminar certo número de infectados ou atingir distância mínima).
- **Modo Livre:** Depois do final, todos os trechos ficam liberados na garagem para buscar os arquivos que faltam.
- **24 Arquivos Soviéticos:** Fitas, fichas médicas e relatórios, 4 por trecho, quase sempre no alto de um salto (o último de cada trecho só com propulsor).

## 4. Marcos de Entrega (Milestones)
1. **M1 (Vertical Slice):** Cartela de abertura, o carro da oficina com 3 controles (frente, trás, propulsor), Garagem com os 7 upgrades e o primeiro trecho de 1,5 km.
2. **M2 (Core Loop Completo):** Física completa dos 3 veículos principais, 7 categorias de upgrade, desmonte dinâmico e combustível.
3. **M3 (Conteúdo e Lore):** Os 6 trechos da Escalada, o portão do Setor 4, 24 Arquivos Soviéticos e os finais (feito em 19/12/2026); ainda faltam rotas em múltiplas camadas e fauna infectada.
4. **M4 (Polimento e Release):** Áudio procedural completo, iluminação 2D, traduções `.po`, testes headless e builds automatizados para desktop, Android e itch.io.

## 5. Referências do Estúdio e Ferramentas
- Repositórios Base IGNF LAB: [HollowVeil](https://github.com) · [IRONVEIL](https://github.com) · [OverFlow](https://github.com)
- Skills e Governança: [Awesome GameDev Skills](https://github.com) · [Matt Pocock Skills](https://github.com) · [VibeDev](https://github.com)
- Recursos Godot e Design: [Awesome Godot](https://github.com) · [Guia do Game Designer](https://github.com) · [SpriteKiln](https://github.com)
