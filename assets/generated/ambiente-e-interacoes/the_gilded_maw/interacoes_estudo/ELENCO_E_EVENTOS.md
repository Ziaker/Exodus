# Boca Dourada · elenco e eventos

Estudo dos §§21–22 do prompt mestre. As famílias descritas ali são papéis. O levantamento abaixo usa as fichas e artes existentes no Survival. Gatilhos, diálogos, atribuições fixas, recompensas e consequências dos conceitos continuam pendentes.

## Elenco que o terceiro estrato carrega

O Godot retornou Lich, Barong, Orobas, Ganesha, Matador, Vritra e Lakshmi. Lakshmi ocupa a vaga de guardião hoje. Ophaniel permanece previsto pelo roteiro. Os dez arquétipos do grupo humano do estrato têm arte no projeto. O mímico usa sua imagem já registrada e entra sozinho no encontro.

Os papéis `thief` e `hoarder` atuais são atribuídos pela seed, instância e posição dentro da formação. O código exclui duelos, Guardiões, Floater Eyes, ghouls, o demônio tesouro, mímicos disfarçados e a dupla de anjos. A definição de um papel fixo por espécie mudaria esse sistema.

[Prancha com nove artes existentes](../../../../../captures/gilded_economy_audit/elenco_referencia.png) · [Dados extraídos do Godot](../../../../../captures/gilded_economy_audit/gilded_cast_snapshot.json)

## Famílias do prompt

| Papel | Precedente no jogo e leitura possível | Ponto pendente |
|---|---|---|
| **Tax Collector** | Lich já recebeu `thief` na seed 1 da auditoria. A cobrança pode ser legível pelo saque destacado no log, com seu conjunto normal de magias. Inquisitor é um humano candidato à leitura de cobrança, com as próprias regras de preces preservadas. | Fixar o papel em um battler ou reservá-lo à distribuição atual. Definir o tratamento do saque na interrupção e na fuga do grupo. |
| **Hoarder** | Ganesha e Barong já pertencem ao estrato. Ganesha tem `Mend` e Barong tem `Rock Body`. São exemplos de pressão prolongada com o mesmo Greed Scaling que já existe. | Quando e onde revelar o reforço. A regra atual escala ATK, MAK, DEF e MEF. |
| **Golden Mimic** | O baú comum disfarçado, sua arte e o encontro solo estão em uso. O mímico já tem o ciclo abertura, emboscada, vitória e marcação persistente do baú. | A variação visual dourada do disfarce e qualquer pista nova de identificação ainda são propostas. O teste de baú comum é distinto do cofre raro. |
| **Living Lock** | Vritra tem `Shesasa`, o precedente para retenção. Gaean Monk tem `Rock Body`, o precedente para defesa. Ambos já têm sprites no terceiro estrato. | Escolher se a leitura vem da posição junto à fechadura, da defesa ou da retenção. Prender um circuito por condição de combate seria uma regra nova. |
| **Gilded Parasite** | Matador já oferece suporte coletivo com `Primal Roar`. A prévia de Midas já mostra assimilação sobre figuras e cartões. Floater Eyes são referência de suporte em outra dungeon e a D-181 os reserva ao segundo estrato. | Nenhum battler combina suporte e assimilação mineral hoje. Definir a relação com Midas antes de transferir buffs, alterar cor de sprite ou expandir a aparição dos olhos. |
| **Gold Maw** | Vritra usa `Dark Breath` e Matador tem `Mazz Bite`. A estrutura da Boca Dourada tem a mandíbula mineral para comunicar o tema no ambiente. | A figura reptiliana de Vritra lê mais pela serpente do que pela boca. A figura de Matador é humanoide. Uma mudança da silhueta ou dos golpes exigiria decisão própria. |
| **Counterfeit** | Orobas tem temperamento Trickster. O mímico fornece o precedente de disfarce, e o mercador errante, de uma interface de compra. | A tática de Orobas ainda não produz fraude econômica. Preço enganoso, compra desfeita e mercador hostil são comportamentos diferentes, cada um dependente de aprovação. |
| **Debtor** | O peregrino já aceita um item e registra a dívida para o reencontro em outro estrato. A resposta envolve os NPCs `pilgrim` e `pilgrim_return`. | Falta definir se o conceito da Boca Dourada é só um encontro de mapa ou inclui combate. A dívida sistêmica existente admite um peregrino por vez. |

## NPCs e eventos

### Papéis de NPC

| Proposta do prompt | Referência existente | Decisão pendente |
|---|---|---|
| Cambista | Inventário e validação de fundos do mercador errante. | Recurso oferecido, recurso recebido e possibilidade de recusar. |
| Cobrador | Papel `thief` no combate e grupo humano do estrato no mapa. | Se o encontro é conversa, combate ou passagem entre ambos. |
| Devedor | O mesmo registro liga `pilgrim` ao `pilgrim_return`. | Se a dívida segue o formato do peregrino ou constitui outro tipo de obrigação. |
| Colecionador | `merchant` gera uma oferta de relíquia. | Qual objeto exige e se compra, vende ou troca. |
| Escultor transmutado | Evento `statue` e estágios visuais da ponte, fonte e porta. | Proporção de assimilação na figura, sua identidade e possibilidade de interação. |
| Guardião das chaves | Cofre, chave encontrada no estrato e validação no acesso. | Quem possui a chave temática, como o jogador a encontra e se a personagem participa da troca. |
| Falso mercador | `wanderer` e o disfarce do mímico são precedentes separados. | Como a falsidade é percebida e como o evento termina. |
| Dono incapaz de abrir o cofre | Batente, folha e amostras de gravação das fechaduras. NPCs de pistas já existem na exploração. | Motivo do bloqueio, pista que o NPC conhece e condições de abertura. |

### Situações de exploração

| Situação | O que já existe para demonstrar a ideia | O que precisa de aprovação |
|---|---|---|
| Fonte suspeita | A fonte de Midas tem boca aberta, deformação e obstrução mineral nos modelos. | Interação disponível, condições de alteração e reversão. |
| Oferta de riqueza por recurso | `altar` e `statue` apresentam a oferta antes do aceite. `pilgrim` já verifica o inventário. | Recurso entregue, recompensa e persistência da oferta. |
| Cofre sem proprietário | `vault` valida chave e persiste a abertura. `sarcophagus` separa inspeção de resolução do risco. | Tipo de trava, risco e vínculo com a rota lateral. |
| Estátua parcialmente transmutada | `statue` tem interação própria. O material de Midas mostra a fronteira entre rocha e metal. | Se a metamorfose comunica apenas estado visual ou interfere na interação. |
| Inscrição fragmentada | O sistema de pistas de paredes falsas tem um NPC de pista. As placas Blender têm campos esculpidos. | Texto real, lógica da pista, condições de erro e dados a salvar. |
| Mercador oferecendo acesso | A janela de compra verifica Macca. A abertura de `vault` tem verificação e persistência próprias. | Se acesso é vendido, como é registrado e como o jogador recebe a informação. |
| Objeto inutilizado pelo ouro | A folha funde ao batente e a fonte deixa de escoar no estudo geométrico. | Qual objeto tem função, em que estados ela muda e como o jogador ainda sai do circuito. |

A D-212 mantém o eixo principal aberto. As variantes de senha, pagamento e chave do prompt pertencem às rotas laterais. Os casos de saldo insuficiente, item ausente e recusa precisam preservar a volta ao eixo.

## Verificação e limites

- O levantamento rodou na main `5af701c0dba3156f256c31fac130f436d631d8e0`. `git rev-list --left-right --count HEAD...origin/main` retornou `0 0` após o fetch.
- `Godot_v4.7.2-stable_win64_console.exe --headless --path . -s res://captures/gilded_economy_audit/gilded_cast_snapshot.gd` retornou código 0, `roster=17`, `events=10`, `warden=lakshmi`, `missing=[]` e sete battlers processados pelo recorte do HUD.
- A prancha reúne as cores das artes base de sete battlers e dois NPCs. No HUD da batalha, o jogo desenha as silhuetas.
- A auditoria de Macca reproduziu a perda do saldo recuperável após recarga. Enquanto a regra de persistência do roubo estiver aberta, ampliar o papel do cobrador aumenta a exposição à mesma falha.
- O `git status --short` registra o material em `interacoes_estudo/` como local. O levantamento usa as fichas, sprites, aparições e kits da árvore atual.
