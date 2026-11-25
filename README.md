# Pestilence - Game Design Document

## Visão geral

Pestilence é um hack n slash topdown de sobrevivência em que a protagonista alterna entre a forma humana e uma forma transformada, e cada transformação a aproxima do game over. O tema vem do livro Eu Sou a Lenda, a estética é inspirada em Bloodborne, a jogabilidade em Devil May Cry, e a história se passa na Inglaterra vitoriana.

| Item | Definição |
| --- | --- |
| Gênero | Hack n slash topdown, sobrevivência |
| Câmera | Topdown 2D, seguindo o jogador (Camera2D) |
| Engine | Godot 4 (TileMapLayer, AnimationSprite2D) |
| Plataforma | PC; exportação web |
| Escopo | Demo: tutorial no hospital + 2 níveis |

## Inspirações

Pestilence mistura duas referências, cada uma com um papel diferente. A estética vem de Bloodborne, mas a jogabilidade segue Devil May Cry, e não o ritmo de Bloodborne.

- **Bloodborne (estética):** a Inglaterra vitoriana e gótica, a peste que transforma pessoas em monstros, frascos limitados para se curar, no estilo Soulsborne.
- **Devil May Cry (jogabilidade):** hack n slash com combate encadeado em combos, principalmente na forma transformada.

## Pilares de design

Todo o jogo gira em torno de pegar poder emprestado e pagar por ele. Esses três pilares guiam qualquer decisão de escopo:

1. **Poder emprestado.** A forma transformada é mais rápida e mais resistente, mas cada uso empurra a barra de transformação para 100%.
2. **Risco constante.** O sangue gasta a própria vida, e a cura vem de frascos limitados que os inimigos derrubam.
3. **Combate fluido.** Hack n slash inspirado em Devil May Cry, com ataques encadeados, principalmente na forma transformada.

## Narrativa e tema

O jogo se passa na Inglaterra vitoriana, por volta do século 19, onde a peste bubônica perdurou, agora com uma variante pior que infecta e transforma todos em monstros. A protagonista é A Doutora, que participa da pesquisa no alto do hospital: ela e os outros médicos são expostos à cepa, mas, por um motivo misterioso, só o braço dela foi infectado e ela é imune à peste no ar. A infecção tem um preço, porque dá o poder de se transformar, mas ela corre o risco de se perder na transformação (o game over aos 100% da barra). O braço infectado é a garra. O tema central é a sobrevivência isolada, herdada de Eu Sou a Lenda.

- **Introdução cinemática:** painéis estáticos com texto e fade, feitos dentro do Godot, sem animação.
- **Hospital:** ponto de partida do jogo
- **Saída do hospital:** é o tutorial, onde cada mecânica é apresentada uma vez, e termina com a entrada nos níveis do jogo.

## Mecânicas centrais

O loop é lutar com a garra, usar o sangue quando vale o custo de vida, gerenciar a barra de transformação e usar frascos para se recuperar.

### Movimento e câmera

Movimento em 8 direções por mapa de input, com a Camera2D seguindo o jogador. Colisões com paredes e objetos fazem parte da base do mundo.

### Garra

O ataque básico é a enorme garra no braço da protagonista, com hitbox, cooldown e dano definidos. O combate com a garra não tem relação com o sangue: ele não gasta vida.

### Barra de transformação

A barra vai de 0% a 100%, e chegar a 100% é game over. O jogador pode transformar e desativar a transformação à vontade. Interpretação das regras e valores iniciais (a ajustar no teste):

| Evento | Efeito na barra | Valor inicial |
| --- | --- | --- |
| Ativar a transformação | Sobe um valor maior, uma vez | +15% |
| Cada segundo transformada | Sobe um valor menor | +2% por segundo |
| Voltar à forma humana | Diminui gradualmente | -1% por segundo |

### Forma transformada

Rápida, com combate mais encadeado em combos, e mais resistente a dano. A árvore de transformação adiciona bônus por cima.

### Sangue e frascos

A Doutora pode vomitar sangue quente como lava, que funciona como uma lanterna vermelha em cone e causa dano. O sangue é uma habilidade à parte, com a própria árvore de skills, e cada uso custa vida da protagonista.

Inimigos derrotados dropam sangue, que recupera a vida. O número de frascos é limitado, no estilo Soulsborne (proposta: 3 frascos no início, com valor de cura fixo).

## Árvores de skills

São três árvores simples e lineares, e cada skill só libera depois da anterior. Na demo cada árvore tem 3 skills (9 no total), e as skills abaixo são propostas.

| Skill | Combate (garra) | Sangue | Transformação |
| --- | --- | --- | --- |
| 1 | Golpe mais forte | Cone de sangue maior | Ativar custa menos barra |
| 2 | Combo de 3 golpes | Sangue queima o inimigo por um tempo | Barra sobe mais devagar transformada |
| 3 | Golpe em arco que empurra | Menor custo de vida por uso | Ataque especial na forma transformada |

Os pontos vêm de XP dos inimigos derrotados (a definir).

## Inimigos

A demo tem 3 tipos de inimigo com características diferentes, todos com perseguição, vida, morte e drop de sangue. A arte pode compartilhar a mesma base, mudando cor e tamanho:

| Tipo | Comportamento | Vida | Velocidade | Papel |
| --- | --- | --- | --- | --- |
| Corredor | Persegue direto e ataca de perto | Baixa | Alta | Pressiona e obriga a se mover |
| Bruto | Persegue devagar, ataque forte e lento | Alta | Baixa | Testa a posição e o uso do sangue |
| Atirador | Mantém distância e ataca à distância | Média | Média | Obriga a avançar ou desviar |

O spawner controla quantos aparecem por área. Os nomes definitivos ficam para a fase de polimento.

## Níveis e progressão

A demo tem 3 níveis em sequência e termina numa tela final, como se o jogo completo viesse depois. Os níveis usam as mesmas ferramentas de mapa (TileMapLayer e colisões).

1. **Hospital (tutorial).** Abre com a cinemática e acontece na saída do hospital, ensinando uma mecânica por vez: movimento, garra, transformação, sangue e frascos, e as árvores de skills. Sem inimigos difíceis.
2. **Nível 1.** Primeira área fora do hospital, com Corredor e Bruto.
3. **Nível 2.** Área maior, com os 3 tipos de inimigo juntos.
4. **Tela final da demo.** Texto "continua..." e volta ao menu. Um chefe só entra se sobrar tempo.

## Interface e controles

O HUD mostra só o essencial: barra de vida, barra de transformação (com marca visível perto dos 100%) e contador de frascos. Controles propostos, configuráveis pelo mapa de input do Godot, com suporte a teclado e controle:

| Ação | Teclado | Controle |
| --- | --- | --- |
| Mover (8 direções) | WASD | Analógico esquerdo |
| Atacar com a garra | J | X |
| Ativar ou desativar a transformação | K | Y |
| Vomitar sangue | L | B |
| Usar frasco | E | A |

Menus necessários: início, pausa, árvore de skills, game over e tela final da demo.

## Arte e áudio

Como a arte é toda feita por uma pessoa, a direção visual precisa ser barata de produzir:

- **Visual:** pixel art com tiles e sprites de 32x32, estética gótica inspirada em Bloodborne e paleta escura e dessaturada, com o vermelho do sangue como única cor de destaque. A luz vermelha do sangue funciona como lanterna e reforça o clima.
- **Protagonista:** concept art primeiro, depois uma spritesheet integrada com AnimationSprite2D. A forma transformada pode reaproveitar o mesmo rig com outra aparência.
- **Inimigos:** uma base compartilhada, variando cor e tamanho.
- **Cenário:** tiles de 32x32 do hospital e das ruas da Inglaterra vitoriana no TileMapLayer.
- **Áudio:** mínimo para a demo, com uma música de ambiente, uma de combate e efeitos para garra, transformação, sangue e game over. Use assets de licença livre se não der tempo de produzir.
