# MECHANICS.md — Sistemas de Gameplay

## 1. Controles (5, estilo Earn to Die — ADR-003, adendo de 17/12)
- **Acelerar:** `W` ou `Seta Cima` · gamepad gatilho direito ou `A`
- **Frear e dar ré:** `S` ou `Seta Baixo` · gamepad gatilho esquerdo ou `B` (freia; parado, dá ré)
- **Girar para trás (nariz sobe):** `A` ou `Seta Esquerda` · alavanca esquerda para a esquerda
- **Girar para frente (nariz desce):** `D` ou `Seta Direita` · alavanca esquerda para a direita
- **Propulsor:** `Espaço` ou `Shift` · gamepad `X` (só faz efeito com o propulsor comprado e inteiro)
- **No ar:** só os comandos de girar mexem no carro — giro de até 3,2 rad/s, sem trava de ângulo. Soltar o botão (ou inverter) freia o giro na hora, então um toque curto mexe pouco o carro e ele não continua rodando sozinho. Sem tecla de giro, o carro acompanha a trajetória do voo (a traseira não fica pendurada na descida), sem passar de ±0,35 rad da inclinação do chão onde vai pousar. No chão e nos pulinhos de lombada a gravidade é a inteira (o carro gruda na estrada); só em salto de rampa, com propulsor no ar ou depois de 0,35 s no ar ela cai para 0,4×: voa mais tempo e mais longe, estilo Earn to Die. Acelerar e frear não giram o carro no ar.
- **No chão:** a tração vai no centro de massa (o acelerador não empina); girar aplica um torque pequeno.
- **Saindo de rampa ou beira:** quando a dianteira passa do lábio e só a traseira ainda toca o chão, o bico é segurado (não tomba sozinho) e os botões de giro já funcionam como no ar.
- **Toque (celular):** 5 botões — ↺ e ↻ no canto inferior esquerdo; à direita o pedal de Freio e o Acelerador (mais à direita e maior), com o Propulsor acima do acelerador (apagado sem propulsor ou sem carga).
- **Pausa:** `Esc` · gamepad `Start` · Voltar do Android
- **Console de Debug:** `=` (`god`, `combustivel`, `sucata N`, `trecho N`, `arquivos`, `desbloquear_tudo`, `ajuda`)

## 2. Física do Carro
- **Carro da oficina:** hatch soviético de dois eixos, entre-eixos de 46 px, rodas de 9 px, centro de massa baixo e tração nas 4 rodas. Suspensão por raios (mola + amortecedor por roda), tração limitada pela aderência e combustível consumido conforme o acelerador.
- **Queda:** quando o teto (a cabine) toca o chão, ou quando o carro fica de cabeça para baixo apoiado por 0,6 s.
- **Motor e câmbio:** 4 marchas automáticas (cada uma até 42/68/100/130% da velocidade máxima no corte de 6.400 rpm: na estrada o motor fica em ~4.500 rpm e sobra giro para o propulsor), conversor de torque (pé no fundo sobe o giro até ~2.700 mesmo parado), troca que derruba o giro e corta a força por 0,16 s, histerese para não ficar trocando, roda patinando faz o giro escapar, corte de giro só no ar (pé no fundo, depois de 0,25 s); no chão o giro só encosta no teto. Saindo do lábio da rampa com só a traseira na tábua, a gravidade é 0,7× e o bico pode descer até 0,45 rad/s.
- **A Escalada (sem atos, ADR-005):** 6 trechos com consumo contínuo de combustível; o último termina no portão do Setor 4 (resistência 420; cada pancada tira a variação de velocidade acima de 90 px/s, ×1,6 com propulsor).

## 3. Integridade, Dano e Desmonte
- **Integridade:** 100 no carro de fábrica, +15 por nível de grade. Barra **CARRO** no HUD (verde, âmbar abaixo de 50%, vermelha piscando abaixo de 25%).
- **O que tira integridade:** pancadas cuja variação de velocidade num passo passa de 190 px/s (pousos pesados, bater de frente), 0,07 por px/s acima do limite; atropelar infectados (0,7 × peso: o gordo pesa 1,7); infectado agarrado no carro parado (2,5/s); barril (3) e vidraça (1,5) × força; passar por bloco de concreto (3) ou carcaça (2) × força. A grade reduz o dano em até 70% × blindagem.
- **Visual do dano:** amassados crescentes, vidro trincado (30% e 60% de dano), janela estourada (85%), fumaça abaixo de 45%, fogo abaixo de 25%, farol piscando abaixo de 15%.
- **Peças que caem:** para-choque dianteiro (80%), capô (60%), porta (45%) e para-choque traseiro (30%) saem voando como corpos físicos que quicam e somem. Pancadas de 6+ têm 30% de chance de arrancar uma peça comprada (grade, arma, propulsor ou galões); peça perdida **para de funcionar** até voltar à Garagem.
- **Explosão:** integridade zero explode o carro (todas as peças voam, clarão, fumaça, estrondo, infectados por perto são arremessados) e encerra a corrida com "Carro destruído".

## 4. Obstáculos por Material
| Material | Comportamento | Som | Partículas |
|---|---|---|---|
| Caixa de madeira (sucata) | quebra | estalo seco | farpas e tábuas |
| Barril de metal | sai rolando amassado | clang oco | faíscas |
| Pneu | quica alto | baque de borracha | — |
| Vidraça (ponto de ônibus) | estilhaça | estilhaço agudo | cacos |
| Cerca de tábuas | quebra | estalo curto | tábuas voando |
| Bloco de concreto | sólido, segura o carro | esmagamento grave | poeira |
| Carcaça de carro | sólida, amassa | metal pesado | faíscas e poeira |
| Infectado | desmembra | carne + osso | sangue (ou poeira cinza sem gore) |
| Pouso / chassi raspando | — | chassi metálico / raspar | poeira, faíscas |

O volume e o tom variam com a força do impacto (mais forte = mais alto e mais grave). Nenhum obstáculo fica a menos de ~170 px antes ou ~270 px depois de uma rampa.

## 5. Infectados
Quatro tipos: **comum** (manco, arrasta um pé), **gordo** (lento, pesado: segura mais o carro e espirra mais sangue), **corredor** (rápido, inclinado para a frente, vem de mais longe) e **rastejante** (de bruços, puxando o corpo). Pele, roupa e calça variam por semente.

## 6. Garagem e 7 Categorias de Upgrade
1. **Motor:** Aumenta velocidade máxima e torque em subidas íngremes.
2. **Transmissão:** Melhora aceleração e retomada após atropelar hordas.
3. **Pneus / Suspensão:** Pneus maiores: mais tração em terra/rocha, mais vão livre e estabilidade em aterrissagens.
4. **Tanque de Combustível:** Estende a autonomia de cada tentativa.
5. **Grade Frontal / Blindagem:** Reduz a perda de velocidade e o dano ao atingir infectados e obstáculos; aumenta a integridade.
6. **Propulsor (Boost):** Foguete traseiro para cruzar abismos e romper bloqueios.
7. **Arma de Teto:** Disparo automático contra infectados e fauna mutante à frente.

## 7. Recompensas por Tentativa
Ao fim de cada corrida (combustível zerado, carro capotado ou destruído), o jogador ganha **Sucata ($)** proporcional à distância percorrida, infectados eliminados e caixas destruídas.

## 8. Trilha e Efeitos de Tela

- **Vozes e variações:** infectados gemem ao ver o carro (e de vez em quando andando) e gritam ao ser atingidos; no máximo uma voz a cada 0,35 s. Respingo, osso e baque têm várias versões sorteadas. O Master tem compressor e limitador.
- **Motor:** V8 sintetizado por explosão de cilindro, com um desenho fixo de força por cilindro (o galope do V8, sempre no mesmo compasso), filtro ressonante que abre com o giro e estalos de escapamento ao tirar o pé em giro alto. O giro acompanha marcha e acelerador; no ar ele fica parado e só dispara depois de 0,35 s com o pé no fundo, para não subir e descer a cada pulinho. O som usa meia ordem de ignição (uma oitava abaixo) e fica só 0,07 s à frente do jogo (antes 0,2 s de atraso). O propulsor tem o próprio ronco (sopro grave com estalos de chama) e não mexe no giro.
- **Mixagem:** a trilha passa por um passa-altas de 140 Hz (não briga com o motor) e por um compressor ligado aos efeitos (abaixa quando o motor e as pancadas sobem); o Master só segura os picos.
- **Vento:** loop de 8 s sem rajada periódica, com a emenda cruzada para não estalar.
- **Trilha heavy metal procedural:** menu e garagem tocam um riff lento (92 BPM, 8 compassos, com trecho de breakdown); a corrida toca um thrash em Ré frígio (afinação baixa) a 184 BPM, ~37 s em loop com galope, estrofe, blast beat, refrão em meio tempo, breakdown e solo rápido, em 4 camadas (bateria, baixo, guitarra, "pesado" com bumbo duplo e solo). A intensidade sobe com a velocidade, com infectados por perto e com o propulsor.
- **Efeitos de tela** (opção): tremor, pausa de impacto, vinheta, gradação de cor, granulação e borda vermelha ao apanhar. Desligado, nada disso roda.
