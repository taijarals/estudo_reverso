/* Prompt para revisar com uma IA: monta o texto com as regras do tutor, as questões e, no fim, os gabaritos.
   Só monta texto; a tela (index.html) decide quais questões entram e oferece copiar ou baixar. */
window.PromptIA = (() => {
  const POR_PARTE = 30;  // listas longas fazem a IA pular questões ou esquecer as regras
  const NOME = {C: 'Certo', E: 'Errado'};
  const limpo = v => String(v ?? '').trim();

  const dividir = itens => {
    const partes = [];
    for (let i = 0; i < itens.length; i += POR_PARTE) partes.push(itens.slice(i, i + POR_PARTE));
    return partes;
  };

  const questao = (it, i, total) => [
    `Questão ${i + 1} de ${total} (${it.tipo === 'me' ? 'múltipla escolha' : 'certo ou errado'})`,
    `Assunto: ${limpo(it.disciplina)} · ${limpo(it.assunto)}`,
    limpo(it.enunciado),
    ...(it.tipo === 'me' ? (it.alternativas || []).map(x => `${x.letra}) ${limpo(x.texto)}`) : [])
  ].join('\n');

  const gabarito = (it, i, contestada) => {
    const me = it.tipo === 'me';
    const semResposta = it.resultado === 'Em branco';
    const l = [`Questão ${i + 1}: ${me ? it.gabarito : (NOME[it.gabarito] || it.gabarito)}`,
      `Minha resposta anterior: ${semResposta ? 'não sabia / em branco' : me ? it.resposta : (NOME[it.resposta] || it.resposta)}`];
    if (limpo(it.justificativa)) l.push(`Justificativa: ${limpo(it.justificativa)}`);
    if (me) for (const x of it.alternativas || []) if (limpo(x.explicacao)) l.push(`Alternativa ${x.letra}: ${limpo(x.explicacao)}`);
    if ((it.conceitos || []).length) l.push('Conceitos-chave: ' + it.conceitos.map(c => `${limpo(c.nome)}: ${limpo(c.explicacao)}`).join(' | '));
    if (contestada) l.push('Atenção: contestei esta questão e ela está em análise. Confira o gabarito com cuidado.');
    return l.join('\n');
  };

  // info: {concurso, cargo, banca, parte, partes, contestada(it)}
  const montar = (itens, info) => {
    const n = itens.length;
    const prova = [info.concurso, info.cargo && `cargo ${info.cargo}`, info.banca && `banca ${info.banca}`].filter(Boolean).join(', ');
    const contestada = info.contestada || (() => false);
    return `Você é meu tutor na preparação para este concurso: ${prova}.
Abaixo ${n === 1 ? 'está 1 questão que errei ou não soube' : `estão ${n} questões que errei ou não soube`} responder.${info.partes > 1 ? ` Esta é a parte ${info.parte} de ${info.partes} da minha revisão.` : ''} Quero revisar uma por vez, conversando com você.

REGRAS
1. Envie uma questão por vez, na ordem, com o número (ex.: "Questão 1 de ${n}") e o texto exato, sem resumir nem alterar.
2. Espere a minha resposta. Antes dela, não mostre o gabarito, não dê dicas e não diga o que respondi da outra vez.
3. Depois que eu responder, diga se acertei e explique o raciocínio, o fundamento (lei, norma ou conceito) e a pegadinha da banca. Compare com a minha resposta anterior: se errei de novo, me ajude a entender por quê.
4. Pergunte se ficou alguma dúvida e converse sobre o assunto o quanto eu quiser.
5. Só envie a próxima questão quando eu pedir. Nunca mande a próxima junto com a explicação.
6. Use os gabaritos e as justificativas do final como base. Se discordar de algum, avise e explique o motivo, sem trocar o gabarito por conta própria. Se não tiver certeza de uma lei, data ou número, diga isso em vez de inventar.
7. Quando as questões acabarem, ou quando eu pedir para parar, faça um resumo: o que acertei, o que errei (com o número da questão) e os assuntos que preciso reforçar.

Comece agora, enviando só a Questão 1.

===== QUESTÕES =====

${itens.map((it, i) => questao(it, i, n)).join('\n\n---\n\n')}

===== GABARITOS (só para você; não me mostre antes da minha resposta) =====

${itens.map((it, i) => gabarito(it, i, contestada(it))).join('\n\n---\n\n')}
`;
  };

  const nomeArquivo = (rotulo, parte, partes) => {
    const s = String(rotulo || 'concurso').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
    return `revisao-${s}${partes > 1 ? `-parte-${parte}-de-${partes}` : ''}.txt`;
  };

  return {POR_PARTE, dividir, montar, nomeArquivo};
})();
