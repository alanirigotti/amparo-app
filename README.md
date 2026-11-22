# AMPARO — MVP Flutter

Aplicativo mobile para análise preventiva de links em QR Codes, com foco em acessibilidade, mediação cognitiva e mitigação de phishing.

> A heurística oferece orientação preventiva. Ela não substitui reputação de URL, threat intelligence, análise de conteúdo ou avaliação humana.

## Funcionalidades

- perfil local por nome, sem envio de dados;
- scanner de QR Code com alternativa para colar um link;
- análise heurística totalmente local;
- classificação em baixo risco, atenção e alto risco;
- explicações em linguagem simples para cada sinal;
- bloqueio de links classificados como alto risco;
- confirmação explícita antes de abrir links de baixo e médio risco;
- histórico persistente em SQLite;
- feedback visual, tátil e sonoro conforme o risco;
- dicas pedagógicas de segurança;
- textos, contraste e alvos de toque ampliados, com semântica para leitores de tela.

## Arquitetura

O projeto usa **feature-first**, Clean Architecture leve, Cubit, Repository e SQLite.

```text
lib/
├── core/
│   ├── database/
│   ├── services/
│   └── theme/
├── features/
│   ├── auth/{data,domain,presentation}/
│   ├── dashboard/presentation/
│   ├── history/presentation/
│   ├── scan/{data,domain,presentation}/
│   └── tips/presentation/
└── shared/widgets/
```

Fluxo de uma análise:

```text
Scanner/entrada manual
  → ScanCubit
  → AnalyzeQrCodeUseCase
  → ScanRepository
  → PhishingHeuristicService + SQLite
  → explicação e decisão de abertura
```

A interface depende do contrato `ScanRepository`, não da implementação SQLite. Uma versão futura pode usar uma API remota mantendo os casos de uso e a maior parte da apresentação.

## Heurísticas locais

A pontuação considera:

- ausência de HTTPS;
- esquema diferente de HTTP/HTTPS;
- endereço por IP;
- domínio punycode (`xn--`);
- encurtadores conhecidos;
- caractere `@`;
- excesso de subdomínios;
- porta incomum;
- termos sensíveis, como `login`, `senha`, `pix`, `verify` e `account`;
- URL muito longa;
- excesso de trechos percent-encoded.

Classificação atual:

- 0–1 ponto: baixo risco;
- 2–3 pontos: atenção;
- 4 ou mais pontos: alto risco e bloqueio.

Os pesos são um baseline de MVP e devem ser calibrados com dados e testes empíricos antes de qualquer uso em produção.

## Executar

Pré-requisitos: Flutter 3.41 ou superior e um dispositivo/emulador Android ou iOS.

```bash
flutter pub get
flutter run
```

As permissões de câmera já estão configuradas em `AndroidManifest.xml` e `Info.plist`.

## Qualidade

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

Os testes cobrem a classificação heurística e o fluxo inicial de perfil/dashboard. A dependência `sqflite 2.4.2+1` é usada porque é a versão compatível com o Dart 3.11 incluído no Flutter deste projeto.
