# Magia, religião e existência

Lore das formas de conjurar e suas implicações na campanha; fichas, fórmulas e implementação permanecem nos documentos técnicos.

**Rastreabilidade:** organização da lore vigente a partir de [`../GDD.md`](../GDD.md) e [`../DECISIONS.md`](../DECISIONS.md), árvore `97245ee7a3d0a1f0ce10bdf8c556c565611e60cd`. Os trechos consolidados mantêm o texto-fonte e as ressalvas; atualizações autorais posteriores prevalecem. Estado narrativo não é evidência de implementação.

## Reza versus magia própria (D-146, D-249)

**D-259 — Magia Holy e Kotodama.** Kotodama existe em Maesto. **Magia Holy é Kotodama**, a magia das preces, dos pedidos e das implorações. Conjurar por meio de uma prece consiste unicamente em pedir ajuda a uma entidade superior para recorrer às capacidades dela. Quanto mais o fiel sabe sobre o que essa entidade é capaz de fazer, mais consegue conjurar ao rezar a ela.

**D-259 — Culto e poder em Maesto.** Quanto mais os **Sudê-misês** e os **Daemas** são cultuados, mais poderosos se tornam.

**D-146 (distinção narrativa entre Reza e magia própria):** **Reza** é um pedido intermediado entre fiel e efeito: a energia para realizá-lo provém do **Daema detentor da prece**, não do humano que pede. **Magia verdadeira** provém da energia do próprio ser, de seu corpo, espírito e mente em harmonia. Assim, quando **Deviron absorve um anjo** e anula sua existência (D-128), **as preces daquele anjo deixam de produzir efeito nas mãos dos humanos que dependiam dele**; nada acontece na conjuração. **Yoch é exceção:** já usa, inconscientemente, sua **própria EN**, mesmo ao executar preces que os demais humanos obtêm dos anjos. Isso é **cânone narrativo**, não uma ordem para mudar o custo em PP, o menu de PRAY, a ausência atual de barra de EN de Yoch, os tipos de recurso ou a implementação das magias: seu **acesso explícito a EN em etapa posterior** está narrativamente confirmado pela D-249 após a morte de Yako pelas mãos de Yoch; forma de transição e regra mecânica permanecem pendentes. Ver §13.2.

- Rezas são ensinadas pelos anjos nos templos; todas as magias de fogo por Gabriel (D-128).
- Quando um anjo é assimilado por Deviron, quem dependia de sua energia para suas preces não consegue mais conjurá-las. Yoch continua a fazê-lo por energia própria. O sistema inicial de PP e posterior uso de EN após a morte de Yako são distintos (D-146/D-249); ver [PERSONAGENS](PERSONAGENS.md).
- Yako conjura preces com EN; Anpu aprende Heka Ra'am condicionalmente; Yoch aprende ZAHAV com Anpu e Barak com Yako, depois Barak Ha'ra'am. Nenhuma das duas formas Barak tem VFX tipográfico de reza (D-226/D-234).

### 9.2 D-147 — Pontos de conjuração e Escudo Mágico (ES) — **DESIGN CONFIRMADO; IMPLEMENTAÇÃO PENDENTE**

**Pontos de conjuração (cosmologia de Maesto):**
- São **aberturas microscópicas** em regiões do corpo por onde a energia mágica própria é liberada para o exterior. **Abrem-se quando o ser aprende magia controlando a própria energia**. Não pressupor furos visíveis ou órgãos adicionais além da descrição autoral.
- Um ser normalmente possui **dois pontos**, principalmente **nas mãos**. Existem casos raros de **mais de dois** pontos e casos raros de pontos fora das mãos, como **costelas, bochechas, pés e costas**. A existência de um ponto nessas regiões não estabelece automaticamente uma habilidade de combate.
- Em épocas mais recentes de Maesto, normalmente se aprende magia ao liberar o **Escudo Mágico**. **Na época de EXODUS essa via não existe entre os seres comuns**, que ficam mais vulneráveis à magia; **os Daemas são exceção**, incluindo anjos e entidades egípcias, que **possuem acesso a ES**. **Anúbis tem ES**.

**Escudo Mágico — `ES` (novo sistema de combate determinado pelo criador, ainda não verificado como implementado):**
- `ES` é uma **reserva defensiva adicional ao HP**, uma espécie de **vida extra**, e **se regenera**, analogamente à EN. O valor inicial/máximo de ES e a **quantidade/frequência de sua regeneração** não foram especificados.
- Enquanto `ES` estiver protegendo o portador, o dano recebido é consumido pelo escudo. **Ao quebrar, o ES dissipa todo o dano do golpe que o quebrou, inclusive seu excedente; o HP não recebe o restante.** Exemplo confirmado: **30 de dano** contra **20 ES** causa a quebra dos **20 ES**, sem dano remanescente de **10 HP**.
- A **quebra do ES** também faz o portador **perder metade de sua EN**. O diretor não especificou se a base é EN atual ou máxima, nem arredondamento, prioridade em relação a outros efeitos simultâneos ou evento exato da perda.
- **Regeneração de ES somente quando resta mais de 70% da EN** do portador; `70%` exatos **não bastam**. A referência operacional (EN atual em relação ao máximo) e a regra de arredondamento/instante da verificação ainda precisam ser formalizadas antes da implementação.
- O sistema **deve existir no jogo** para os portadores definidos, mas a documentação/código consultados **não comprovam que esteja implementado**: a ficha de combate atual enumera HP/EN sem ES. Não adicionar valores, barras, fórmulas, escudos a humanos, importação de ES para Yoch ou condições de dano ausentes do enunciado. **Não confundir** ES com o escudo temporário `Haganah`, que protege contra condições de status (D-048).
- Permanecem pendentes o momento do dano absorvido/da regeneração, aplicação a danos contínuos e estados de status, a representação de ES no HUD, a base da penalidade de EN, valores iniciais e os efeitos de outras proteções ou reações. A regra narrativa não altera automaticamente `scripts/core/battle_unit.gd` ou `docs/COMBAT_SPEC.md`.

**Rastreabilidade:** `docs/MAESTO_UNIVERSE_AUDIT.md` §4.1 já registrava os pontos de conjuração e o escudo mágico em outras épocas como referências; **D-147** define sua aplicação e limites na era de EXODUS, substituindo apenas os aspectos explicitamente esclarecidos. A regra D-141 de `VENO` é mantida separada de ES.

---


### 9.3 D-149 / D-150 — ZAHAV, Golden, quatro níveis de magia e Ritual separado — **CÂNONE DE MAESTO POSTERIOR**

**Na época de EXODUS:**
- A técnica existente **ZAHAV** mantém a especificação de **amplificação e evolução de magias** aprovada na D-118, descrita em `docs/ANGEL_PRAYERS_AND_ZAHAV.md` §5. A ativação mecânica pelo botão `A` permanece pendente de implementação conforme o registro existente.
- **Não existe, nessa época, a ciência capaz de distinguir níveis de magia.** Portanto, nenhuma magia de EXODUS recebe classificação formal Inferior/Intermediário/Superior/Absoluto, nem é classificada como Ritual por uma ciência posterior. Não aplicar a escala futura retroativamente, nem reinterpretar diferenças entre skills ou evoluções ZAHAV como progressão formal entre esses níveis.

**Em época posterior de Maesto:**
- A técnica **ZAHAV** passa a ser conhecida como **Golden** e tem como finalidade **melhorar o nível de uma magia**.
- **D-150 (correção autoral):** com o desenvolvimento posterior da ciência mágica, as magias são classificadas em **quatro níveis**, na seguinte ordem:

| Nível | Classificação |
|---|---|
| **1** | **Inferior** |
| **2** | **Intermediário** |
| **3** | **Superior** |
| **4** | **Absoluto** |

**Absoluto é o último nível de magia. Ritual não é nível 5 nem evolução de Absoluto:** é uma **categoria separada**, específica para **invocações e outras operações ritualísticas**. **Golden** corresponde à melhoria do nível de uma magia nas eras posteriores, não a uma promoção de Absoluto para Ritual. A antiga lista de cinco níveis da D-149 permanece somente como registro histórico, **superado pela D-150**.

**Limites de definição:** não foi especificado como Golden melhora os quatro níveis de magia (quantos degraus, requisitos, custos, limites ou consequências), nem em qual época se consolida a nomenclatura e a classificação. A extensão exata da categoria Ritual além de invocações e outras práticas ritualísticas também não foi formalizada. Os **intervalos numéricos antigos** apresentados em `docs/MAESTO_UNIVERSE_AUDIT.md` §4.2 pertencem a referências históricas de outra era e **não foram homologados por esta decisão**. Não alterar as fórmulas, evoluções de skills, nomes internos, VFX ou custos de ZAHAV em EXODUS em razão desse esclarecimento.

---

## Complementos

- Tzaraat, Archangel, Daemonita, transmissão e Tahorah: [PERSONAGENS](PERSONAGENS.md), D-146/D-147/D-148/D-249.
- Hineni, transferência de Moisés ao cajado, Sudê-misês: [MUNDO](MUNDO.md), D-144/D-145/D-251. A cosmologia dos Sudês não é subtrama obrigatória de EXODUS.
- Oito e quatro, nomes e duplas elementais: [MUNDO](MUNDO.md), D-151. Não impor ciência elemental futura ao jogo (D-138).
- Judas humano sem EN/PP, arremessáveis físicos e passivas: [PERSONAGENS](PERSONAGENS.md), D-252; D-253 é sistema universal, não define obtenção na campanha.
- Regras técnicas e nomes: [ANGEL_PRAYERS_AND_ZAHAV](../ANGEL_PRAYERS_AND_ZAHAV.md), [COMBAT_SPEC](../COMBAT_SPEC.md), [PRAYER_VFX_RULE](../PRAYER_VFX_RULE.md), [MAGIC_VOCABULARY_BACKLOG](../MAGIC_VOCABULARY_BACKLOG.md). O backlog tem candidatos e promoções específicas; não canonizar ideias automaticamente.
