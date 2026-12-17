# ARTE_AUDITORIA.md — Auditoria visual e sonora (17/12/2026)

Feita depois do retorno do Rodrigo: *"o grafismo está muito simplório… partículas exageradas/gore
e destruição do carro não vi ou percebi… reanalise os gráficos, luzes e tudo mais"*. Capturas do
"antes" em [`screenshots/antes/`](screenshots/antes/), do "depois" em [`screenshots/`](screenshots/).
As decisões estão na [ADR-004](DECISOES.md#adr-004--arte-gore-destruição-do-carro-sons-por-material-e-trilha-metal).

## Antes

| Início | Rampa | Horda |
|---|---|---|
| ![antes, início](screenshots/antes/antes_inicio.png) | ![antes, rampa](screenshots/antes/antes_rampa.png) | ![antes, horda](screenshots/antes/antes_horda.png) |

| Área | O que estava errado |
|---|---|
| Fundo | As camadas de pinheiros e ruínas ficavam **atrás do terreno**: na prática só se via a serra. Céu de uma cor só, sem lua, estrelas ou nuvens. |
| Terreno | Faixa de cor chapada com uma linha de grama; rampas eram duas linhas. |
| Carro | Silhueta simples, sem sombreado, sem motorista, sem lanterna; nenhum sinal de dano. |
| Luz | Só o cone do farol, fraco; nada iluminava faíscas, propulsor ou explosões. Sem sombra no chão. |
| Infectados | Todos iguais (mesma roupa, postura e velocidade). |
| Gore | 18 partículas vermelhas pequenas que **atravessavam o chão**; 5 tracinhos como pedaços. Nada ficava no chão nem no carro. |
| Destruição | Não existia: o carro só "capotava". |
| Obstáculos | Caixa de sucata e destroços sem som próprio (um "crate" e um "thud" genéricos). |
| Música | Nenhuma. |
| Interface | Faixa da mensagem inicial cobrindo o meio da tela. |

## Depois

| Largada | Horda | Salto |
|---|---|---|
| ![largada](screenshots/05_ato1_parado.png) | ![horda com sangue](screenshots/10_horda_sangue.png) | ![salto girando](screenshots/13_salto_girando.png) |

| Carro avariado | Explosão | Celular, 5 botões |
|---|---|---|
| ![avariado pegando fogo](screenshots/11_carro_avariado_fogo.png) | ![explosão](screenshots/12_explosao.png) | ![toque](screenshots/09_toque_com_propulsor.png) |

| Área | O que mudou |
|---|---|
| Fundo | Céu em gradiente com lua (halo e crateras), estrelas piscando e nuvens macias; 5 camadas de parallax reposicionadas para aparecer acima do horizonte: picos nevados, serra com neblina, prédios soviéticos com janelas acesas e torre de rádio, floresta de pinheiros, postes com fios, carcaças e placas. |
| Terreno | Gradiente de solo, estratos, pedras, cascalho, grama em tufos, geada e esporos; rampas de tábua com cavalete e faixas de alerta. |
| Carro | Sombreado em 3 tons, portas, motorista, reflexos, ferrugem, lanterna, retrovisor, antena; upgrades mais detalhados; dano visível (amassados, trincas, peças faltando, fumaça, fogo, paleta queimada). |
| Luz | Farol mais forte, lanterna de freio, luz do propulsor, fogo, faíscas e explosão iluminando o entorno; sombra do carro no chão; pós-processamento com vinheta, gradação e granulação (opção "Efeitos de tela"). |
| Infectados | Comum manco, gordo, corredor e rastejante, com 5 tons de pele e roupas variadas. |
| Gore | Jato de sangue em 3 camadas, desmembramento com rastro, manchas no chão e no carro, tremor e pausa de impacto. Sem gore: poeira cinza e corpo inteiro. |
| Destruição | Integridade com barra no HUD, peças que voam e quicam, peças compradas que param de funcionar, explosão que encerra a corrida. |
| Obstáculos | Madeira, barril, pneu, concreto, vidro, carcaça e cerca, cada um com som e partícula próprios; volume e tom pela força. |
| Música | Heavy metal procedural em camadas que reage à corrida; riff lento no menu e na garagem; volume próprio. |
| Interface | Faixa da mensagem mais alta e mais transparente. |

## Custo no celular

- Fundo e terreno são desenhados uma vez só (SubViewport `UPDATE_ONCE` e `_draw` em cache por pedaço).
- Obstáculos leves num único nó; infectados sem corpo físico; partículas `CPUParticles2D` one-shot que se apagam sozinhas; limite de 90 manchas e 60 lascas soltas.
- Um único shader de tela a 640×360, só com "Efeitos de tela" ligado.
- A trilha é sintetizada uma vez numa thread e toca como `AudioStreamWAV` em loop (sem síntese por quadro).

## Ainda a fazer

- Testar no Infinix (FPS com horda grande e explosão) e ajustar a quantidade de partículas se precisar.
- Mais variedade de céu por Ato (amanhecer, neblina de esporos) quando os Atos II e III entrarem.
