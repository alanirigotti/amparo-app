# AMPARO

Aplicativo Flutter para conferir URLs de QR Codes antes de abri-las, com explicações simples e recursos de acessibilidade voltados a pessoas idosas.

[Instalar pela Play Store](https://play.google.com/store/apps/details?id=com.projetoamparo.app) · [Política de privacidade](https://amparo-privacidade.vercel.app/)

## Funcionalidades

- Leitura de QR Code pela câmera ou entrada manual de links.
- Análise local de URLs HTTP/HTTPS, com classificação em baixo risco, atenção ou alto risco.
- Explicação dos sinais identificados e dos limites da análise.
- Bloqueio da abertura pelo aplicativo para alto risco; confirmação antes de abrir os demais links elegíveis no navegador.
- Reconhecimento de conteúdo não suportado, incluindo envelopes Pix, sem validar pagamentos.
- Dicas de segurança, textos e alvos de toque ampliados, semântica para leitores de tela e feedback visual, tátil e sonoro.
- Perfil local por nome, termos de uso e política de privacidade no aplicativo.

Não há histórico persistente de leituras. O SQLite mantém apenas o nome local; URLs e resultados ficam em memória durante o fluxo. Sair do perfil remove o nome. A migração do banco remove o histórico das versões anteriores.

## Instalação e execução

Use Flutter com Dart compatível com `^3.11.3`; o projeto utiliza Flutter 3.41.5/Dart 3.11.3. Android requer SDK 36 e ferramentas Java compatíveis com Gradle/AGP, com bytecode Java 17 e suporte a partir da API 24. iOS requer macOS e Xcode.

Extraia o código-fonte ou, quando disponibilizado, clone `https://github.com/alanirigotti/amparo-app.git`. Na raiz:

```bash
flutter pub get
flutter devices
flutter run
```

Preserve `pubspec.lock` para reproduzir as versões das dependências. Android e iOS são os alvos móveis; as configurações das demais plataformas Flutter estão presentes, mas câmera e SQLite dependem de suporte específico e não foram homologados em todas elas.

Para gerar um APK de desenvolvimento:

```bash
flutter build apk --debug
```

Um release exige `android/key.properties` local, com `storeFile`, `storePassword`, `keyAlias` e `keyPassword`. O caminho relativo de `storeFile` parte de `android/app`. Nunca versione esse arquivo ou a chave. A atualização do aplicativo existente na loja deve usar sua chave de upload; uma distribuição independente precisa de sua própria identidade e assinatura.

## Arquitetura

Organização feature-first, Clean Architecture leve, Cubit e contratos Repository:

```text
lib/core/       configuração, banco local, serviços de plataforma e tema
lib/features/   perfil, início, leitura, dicas e informações do aplicativo
lib/shared/     componentes visuais compartilhados
test/           testes unitários, de widget, regressão e migração
```

Fluxo: câmera/entrada manual → `ScanCubit` → `AnalyzeQrCodeUseCase` → `ScanRepository` → `PhishingHeuristicService` → evidências e explicação → confirmação ou bloqueio.

Flutter/Dart compõem a interface; `flutter_bloc` controla estados, `mobile_scanner` lê QR Codes, `sqflite` mantém o perfil e `url_launcher` abre o navegador. O aplicativo usa regras determinísticas, sem LLM ou análise remota de URLs.

## Heurísticas e limitações

O conjunto `amparo-url-heuristics/1` examina somente o texto de URLs HTTP/HTTPS elegíveis. Considera ausência de HTTPS (2 pontos), IP (3), punycode (3), encurtador conhecido (2), `@`/informação de usuário (3), mais de quatro partes no host (2), porta incomum (2), termos sensíveis (1), mais de 120 caracteres (1) e quatro ou mais trechos percent-encoded (1).

De 0 a 1 ponto: baixo risco; de 2 a 3: atenção; a partir de 4: alto risco. Conteúdo não elegível recebe estado não suportado ou inconclusivo, sem pontuação. Regras e testes estão em `lib/features/scan/data/rules/` e `test/`.

**Baixo risco não garante segurança.** O motor não consulta reputação, conteúdo da página, redirecionamentos, idade do domínio, identidade da instituição ou certificado. Há falsos positivos e falsos negativos; a pontuação não é uma probabilidade de fraude. Identificar um envelope Pix não valida destinatário, valor, chave ou pagamento.

## Privacidade

A análise Dart não envia nome, URLs ou resultados para um servidor próprio. A abertura confirmada encaminha o endereço ao navegador. No Android, o ML Kit pode transmitir diagnósticos técnicos; processamento local do QR Code não significa ausência de comunicação por SDKs. Consulte a [política do AMPARO](https://amparo-privacidade.vercel.app/) e a [documentação do fornecedor](https://developers.google.com/ml-kit/android-data-disclosure).

A câmera é opcional, pois existe entrada manual. O manifesto Android declara câmera, internet e estado da rede, e desabilita backup do aplicativo.

A cópia disponível em Sobre corresponde à versão compilada. Confira a versão do documento ao consultar a página hospedada, que acompanha a distribuição na loja.

## Testes

```bash
flutter pub get
flutter analyze
flutter test
dart format --output=none --set-exit-if-changed lib test tool
```

Os testes cobrem heurísticas, regressão, classificação de conteúdo, evidências, mediação, bloqueio/confirmação, acessibilidade de widgets, ciclo do scanner e migração SQLite. A validação em aparelhos reais e com TalkBack/VoiceOver complementa os testes automatizados.

Os três arquivos Dart em `tool/` e as duas fixtures em `evaluation/` são usados por `test/url_evaluation_test.dart`. Os dados são sintéticos e seus rótulos não indicam legitimidade ou fraude real. Para exercitar o avaliador offline:

```bash
dart run tool/evaluate_urls.dart evaluation/synthetic_example.csv evaluation/synthetic_metadata.json
```

O CSV usa as colunas `id,url,label,source,collection_date,split,group_id`; o JSON descreve origem, rotulagem e separação dos dados. As fixtures apresentam o formato aceito. O relatório é emitido em stdout e não faz parte do repositório.

## Licença e contexto acadêmico

Desenvolvido por Alani Rigotti de Oliveira no TCC de Sistemas de Informação da FURB, sob orientação do Prof. Dr. Marcos Antônio Mattedi, com apoio de ferramentas de IA no desenvolvimento e na documentação.

Código sob [MIT](LICENSE), com avisos de terceiros em [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Para citar o software, consulte [CITATION.cff](CITATION.cff).

A revisão bibliográfica e as evidências científicas têm como destino previsto [tcc-evidencias](https://github.com/alanirigotti/tcc-evidencias), cuja disponibilidade pública ainda não está confirmada. Os experimentos e documentos acadêmicos são mantidos separadamente do aplicativo.
