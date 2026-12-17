# MECHANICS.md — Sistemas de Gameplay

## 1. Controles (só 3, estilo Earn to Die — ADR-003)
- **Frente (acelerar):** `D` ou `Seta Direita` · gamepad `A`, alavanca esquerda para a direita ou gatilho direito
- **Trás (frear e, parado, dar ré):** `A` ou `Seta Esquerda` · gamepad `B`, alavanca esquerda para a esquerda ou gatilho esquerdo
- **Especial (propulsor):** `Espaço` ou `Shift` · gamepad `X` (só faz efeito com o propulsor comprado)
- **No ar:** segurar Frente gira o carro para trás (nariz sobe); segurar Trás gira para frente (nariz desce). Sem comando, a assistência de pouso nivela o carro. Perto de ~50° o comando perde força, para segurar o acelerador num salto não virar cambalhota.
- **No chão:** a tração vai no centro de massa; o carro não empina por tecla.
- **Toque (celular):** exatamente 3 botões — ◀ Trás no canto inferior esquerdo, ▶ Frente no canto inferior direito e Propulsor logo acima do ▶ (apagado enquanto o carro não tem propulsor ou está sem carga).
- **Pausa:** `Esc` · gamepad `Start` · Voltar do Android
- **Console de Debug:** `=` (`god`, `combustivel`, `sucata N`, `ato N`, `desbloquear_tudo`, `ajuda`)

## 2. Física do Carro
- **Carro da oficina (Ato I):** hatch soviético de dois eixos, entre-eixos de 46 px, rodas de 9 px, centro de massa baixo e tração nas 4 rodas. Suspensão por raios (mola + amortecedor por roda), tração limitada pela aderência e combustível consumido conforme o acelerador.
- **Queda:** só quando o teto (a cabine) toca o chão, ou quando o carro fica de cabeça para baixo apoiado por 0,6 s.
- **Campanha Principal (Atos I a III):** consumo contínuo de combustível e, nos próximos marcos, rotas em múltiplas alturas (viadutos superiores com menos zumbis vs. túneis inferiores com mais sucata).

## 3. Desmonte Dinâmico
- Peças acopladas (grade frontal, arma de teto, propulsor traseiro) sofrem desgaste por colisão e podem se desprender durante a corrida, sendo restauradas automaticamente ao retornar à Garagem.

## 4. Garagem e 7 Categorias de Upgrade
1. **Motor:** Aumenta velocidade máxima e torque em subidas íngremes.
2. **Transmissão:** Melhora aceleração e retomada após atropelar hordas.
3. **Pneus / Suspensão:** Pneus maiores: mais tração em terra/rocha, mais vão livre e estabilidade em aterrissagens.
4. **Tanque de Combustível:** Estende a autonomia de cada tentativa.
5. **Grade Frontal / Blindagem:** Reduz a perda de velocidade ao atingir infectados e protege o chassi.
6. **Propulsor (Boost):** Foguete traseiro para cruzar abismos e romper bloqueios.
7. **Arma de Teto:** Disparo automático contra infectados e fauna mutante à frente.

## 5. Recompensas por Tentativa
Ao fim de cada corrida (combustível zerado ou carro capotado), o jogador ganha **Sucata ($)** proporcional à distância percorrida, infectados eliminados e caixas destruídas.
