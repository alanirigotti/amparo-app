// Terms and privacy policy displayed by the native screens.
class DocumentSection {
  const DocumentSection(this.title, this.body);
  final String title;
  final String body;
}

class LegalDocuments {
  static const version = '1.1';
  static const date = '01/11/2026';
  static const responsible = 'Alani Rigoti de Oliveira';
  static const contact = 'alanio@furb.br';

  static const terms = [
    DocumentSection(
      '1. Finalidade',
      'O AMPARO é um aplicativo acadêmico e educativo de apoio à prevenção de phishing, especialmente voltado a pessoas idosas. Ajuda a reconhecer sinais de risco em endereços da internet; não substitui a verificação por canais oficiais.',
    ),
    DocumentSection(
      '2. Funcionalidades',
      'O aplicativo lê QR Codes com a câmera, permite digitar ou colar URLs, apresenta alertas e orientações educativas. As leituras não são salvas: cada resultado existe apenas enquanto aparece na tela. O nome informado serve apenas para personalizar a interface. Não há conta remota nem autenticação por senha.',
    ),
    DocumentSection(
      '3. Condições de utilização',
      'Utilize o AMPARO de forma lícita e para a finalidade descrita. Você pode informar um apelido, sem fornecer nome completo. Não insira senhas, dados bancários ou informações de outras pessoas. A câmera é opcional: a entrada manual continua disponível quando a permissão é negada.',
    ),
    DocumentSection(
      '4. Como a análise funciona',
      'A análise heurística examina características do texto do endereço, como HTTPS, formato do domínio, encurtadores e outros sinais previamente definidos. O processamento da URL ocorre no aparelho. O AMPARO não visita a página, não verifica sua reputação em tempo real e não acompanha redirecionamentos.',
    ),
    DocumentSection(
      '5. Limitações e classificação de risco',
      'Os resultados são estimativas preventivas e podem conter falsos positivos ou deixar de detectar golpes. Uma URL classificada como baixo risco não é necessariamente segura. A ausência de sinais não comprova a legitimidade de um site. Conteúdos não analisados não devem ser interpretados como seguros.',
    ),
    DocumentSection(
      '6. Cuidados ao abrir links',
      'Leia os alertas e confirme a origem do endereço por um canal oficial. Desconfie de urgência, prêmios e solicitações de pagamento. Não forneça senhas ou códigos de confirmação. O aplicativo bloqueia a abertura de links classificados como alto risco e pede confirmação nos demais casos permitidos. A proteção não se estende a links abertos fora do AMPARO.',
    ),
    DocumentSection(
      '7. Armazenamento e privacidade',
      'Somente o nome local fica no armazenamento privado do aplicativo. Os QR Codes lidos, os links digitados e os resultados não são gravados no aparelho. A partir da versão 1.1 destes documentos, o histórico criado por versões anteriores é apagado automaticamente na primeira abertura. Consulte a Política de Privacidade para conhecer retenção, exclusão, backup e diagnósticos do leitor de QR.',
    ),
    DocumentSection(
      '8. Atualizações e disponibilidade',
      'O projeto pode receber correções e alterações de funcionalidades ou documentos. Não há garantia de disponibilidade contínua, de atualizações por prazo determinado ou de detecção de todos os golpes. Mudanças relevantes serão identificadas na versão e na data destes documentos. Estas condições não afastam direitos previstos na legislação aplicável.',
    ),
    DocumentSection(
      '9. Pesquisa acadêmica',
      'Usar o AMPARO não significa participar de pesquisa. Eventual participação é voluntária e depende de um processo separado, com seu próprio Termo de Consentimento Livre e Esclarecido (TCLE). Estes Termos de Uso não substituem o TCLE e não autorizam coleta de respostas de questionários.',
    ),
    DocumentSection(
      '10. Responsável e contato',
      'Responsável: $responsible. Contato para suporte e dúvidas: $contact.',
    ),
    DocumentSection(
      '11. Consulta e versão',
      'Versão $version, de $date. Este documento pode ser consultado sem internet em Sobre o AMPARO. Sua consulta não constitui consentimento para pesquisa ou autorização genérica de tratamento de dados. Não é exigido aceite contratual para acessar as funcionalidades.',
    ),
  ];

  static const analysis = [
    DocumentSection(
      'Sinais no endereço',
      'O AMPARO examina o texto da URL no próprio aparelho. Regras previamente definidas verificam características como ausência de HTTPS, domínios incomuns e encurtadores. Os sinais contribuem para uma pontuação e uma classificação de risco.',
    ),
    DocumentSection(
      'O que não é verificado',
      'A análise não abre a página, não examina seu conteúdo, não confirma quem é seu dono, não consulta listas de reputação e não segue redirecionamentos. O QR Code também pode conter algo que não seja uma URL analisável.',
    ),
    DocumentSection(
      'Baixo risco não garante segurança',
      'Um golpe pode usar um endereço sem os sinais procurados. Um site legítimo também pode apresentar sinais de risco. Leia as explicações e confirme informações por um canal oficial antes de agir.',
    ),
    DocumentSection(
      'Sua decisão',
      'Links de alto risco não podem ser abertos pelo AMPARO. Nos demais casos permitidos, há uma etapa de confirmação antes de abrir o navegador. Nunca informe senhas, códigos ou dados bancários apenas porque um link recebeu classificação de baixo risco.',
    ),
  ];

  static const privacy = [
    DocumentSection(
      '1. Identificação e abrangência',
      'Esta Política de Privacidade descreve o aplicativo AMPARO para Android, projeto acadêmico e educativo de prevenção de phishing. Versão $version, de $date. Responsável: $responsible. Contato: $contact.',
    ),
    DocumentSection(
      '2. Perfil local',
      'O AMPARO armazena somente o nome ou apelido informado para personalizar a interface. Não solicita e-mail, senha, telefone ou cadastro em servidor. O nome não autentica a pessoa. Como as análises não são salvas, trocar de nome não dá acesso a leituras de outra pessoa.',
    ),
    DocumentSection(
      '3. Câmera e QR Codes',
      'A permissão de câmera é usada para reconhecer QR Codes enquanto a tela de leitura está ativa. O aplicativo não grava fotos nem vídeos. O reconhecimento usa mobile_scanner com Google ML Kit e modelo incluído no aplicativo. A leitura ocorre no aparelho, inclusive sem internet. Negar ou revogar a permissão não impede digitar ou colar um endereço.',
    ),
    DocumentSection(
      '4. URLs e resultados locais',
      'O texto lido, digitado ou colado é analisado por regras locais, sem consultar o site ou um serviço de reputação. O conteúdo lido e o resultado ficam apenas na memória enquanto a tela de resultado está aberta e não são gravados no banco local. Ao voltar, são descartados. Versões anteriores mantinham um histórico; ele é apagado automaticamente na primeira abertura desta versão.',
    ),
    DocumentSection(
      '5. Comunicações e bibliotecas',
      'O código do AMPARO não envia o nome ou as URLs a um servidor próprio. sqflite mantém o banco local apenas com o nome, e url_launcher encaminha ao navegador os endereços cuja abertura você solicita. O leitor utiliza Google ML Kit, que informa coleta de dados técnicos do aparelho e aplicativo, identificador de instalação, métricas de desempenho, configuração da API e eventos ou erros para diagnósticos e análise de uso. Esses diagnósticos podem ser transmitidos ao Google por HTTPS quando houver conexão. Processamento local não significa ausência de toda transmissão por SDKs. Consulte a documentação do fornecedor em https://developers.google.com/ml-kit/android-data-disclosure e sua política em https://policies.google.com/privacy.',
    ),
    DocumentSection(
      '6. Navegador e página pública',
      'Ao confirmar a abertura de um link, o navegador acessa o destino e passa a aplicar suas próprias configurações e as políticas do site. A página pública desta política também é aberta no navegador e exige conexão. O provedor de hospedagem pode processar dados de acesso, como endereço IP e informações do navegador. O HTML fornecido pelo AMPARO não contém anúncios, scripts de rastreamento, cookies próprios ou formulários. Uma cópia desta política está disponível no aplicativo sem internet.',
    ),
    DocumentSection(
      '7. Retenção e exclusão',
      'As análises não são retidas: são descartadas ao sair da tela de resultado. O nome permanece até você sair do perfil, o que o remove. Alterar o nome substitui o nome local anterior. Limpar os dados do aplicativo ou desinstalá-lo remove seu banco local. Não há recuperação pelo AMPARO. A exclusão local não apaga dados já processados por serviços externos, diagnósticos do SDK ou histórico do navegador; esses serviços possuem regras próprias de retenção e exclusão.',
    ),
    DocumentSection(
      '8. Armazenamento e backup Android',
      'O banco fica na área privada do aplicativo, protegida pelos controles do Android, sem criptografia adicional implementada pelo AMPARO. Esta versão desativa o backup automático e exclui os dados das regras de backup em nuvem e transferência entre dispositivos. Isso não remove cópias antigas que possam ter sido feitas por versões anteriores nem controla ferramentas externas do fabricante. Proteja o aparelho com bloqueio de tela e mantenha o sistema atualizado.',
    ),
    DocumentSection(
      '9. Permissões e funcionamento offline',
      'A câmera é solicitada para leitura de QR Codes. O acesso à internet permite comunicações das bibliotecas; a consulta ao estado da rede permite orientar a abertura da política pública. Bibliotecas podem declarar permissões normais para tarefas de diagnóstico em segundo plano. O AMPARO não solicita contatos, localização, microfone ou acesso amplo aos arquivos. Análise de URLs, dicas, Termos de Uso e cópia local desta política funcionam sem internet. Abrir sites depende de conexão.',
    ),
    DocumentSection(
      '10. Pesquisa e escolhas',
      'O uso do aplicativo é independente da participação em pesquisa acadêmica. O AMPARO não coleta respostas de Google Forms nem presume consentimento para pesquisa. Eventual participação é voluntária e tem TCLE e informações próprios. A permissão de câmera não é aceite contratual nem consentimento para outros tratamentos.',
    ),
    DocumentSection(
      '11. Contato e alterações',
      'Para dúvidas sobre privacidade e solicitações relativas aos seus dados, contate: $contact. Alterações desta política serão identificadas por data e versão. A cópia instalada corresponde à versão do aplicativo; a página pública pode conter uma versão mais recente.',
    ),
  ];
}
