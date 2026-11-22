# AMPARO

Aplicativo mobile para análise preventiva de links em QR Codes, com foco em acessibilidade, mediação cognitiva e mitigação de phishing.

Código desenvolvido no Trabalho de Conclusão de Curso:

> **AGENTES INTELIGENTES PARA MITIGAÇÃO DE PHISHING EM POPULAÇÃO IDOSA:** arquitetura de inclusão e segurança digital diante de desafios demográficos, econômicos e tecnológicos

| | |
|---|---|
| **Autora** | Alani Rigotti de Oliveira |
| **Orientador** | Prof. Dr. Marcos Antônio Mattedi |
| **Curso** | Bacharelado em Sistemas de Informação — Centro de Ciências Exatas e Naturais |
| **Instituição** | Universidade Regional de Blumenau (FURB) |
| **Ano** | 2026 |
| **Licença** | [MIT](LICENSE) |
| **Revisão bibliográfica** | [`alanirigotti/TCC-FINAL`](https://github.com/alanirigotti/TCC-FINAL), branch `auditoria-final` |

Esta branch (`publicacao-tcc`) reúne a versão do aplicativo descrita no TCC (versão 2.0.0, a mesma da `main`) e o experimento de avaliação exploratória com o MiroFish (seções 3.4.5 e 3.4.6 do TCC), em `experiments/mirofish_amparo/`.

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

## Próximos passos

1. separar cada heurística em uma regra independente;
2. ampliar os casos de falso positivo e regressão;
3. combinar a análise local com reputação remota e consentimento explícito;
4. validar textos, contraste e navegação com pessoas idosas e leitores de tela;
5. adicionar telemetria somente com consentimento e minimização de dados.

## Avaliação exploratória com o MiroFish

O diretório `experiments/mirofish_amparo/` contém a simulação multiagente usada no TCC para avaliar a compreensão dos alertas: configuração, personas sintéticas, cenários, scripts de execução e análise, resultados preservados da execução `20261117T000128Z_6d6ab232` e relatório (`reports/relatorio_mirofish_tcc.md`). As instruções de instalação e execução estão em [`experiments/mirofish_amparo/README.md`](experiments/mirofish_amparo/README.md).

- Os participantes da simulação são personas sintéticas; o diretório não contém dados de pessoas reais.
- As credenciais (`LLM_API_KEY`, `ZEP_API_KEY`) são lidas de um `.env` local, ignorado pelo Git. O arquivo `.env.example` traz apenas os nomes das variáveis.
- O modelo de linguagem usado da IA Codex foi o gpt-4o-mini (OpenAI).

## Branches e versões

| Branch | Conteúdo |
|---|---|
| `publicacao-tcc` | Versão do TCC: aplicativo + experimento MiroFish |
| `main` | Aplicativo (versão 2.0.0), sem o experimento |
| `experiment/mirofish-amparo` | Desenvolvimento do experimento; o conteúdo está integralmente na `publicacao-tcc` |
| `master`, `devin/1770295915-rag-implementation` | Protótipos anteriores, sem histórico comum com a `main`; mantidos como registro |
| `backup/main-before-brand-restoration-20261025` | Backup; o conteúdo está integralmente na `main` |

A auditoria de branches, identidade e release está em [`docs/RELEASE_AUDIT_2026-10-25.md`](docs/RELEASE_AUDIT_2026-10-25.md).

- Restaurar os tamanhos da marca: `flutter test tool/render_brand_assets.dart`.
- Exportar os materiais para Downloads: `tool/export_store_materials.ps1`.
- Gerar e verificar o AAB com a chave do projeto: `tool/build_release.ps1`. A chave de assinatura não faz parte do repositório.

## Licença

Código distribuído sob a [licença MIT](LICENSE). As dependências de terceiros mantêm suas próprias licenças; o MiroFish é obtido pelo script de instalação do experimento e não é redistribuído neste repositório.

## Como citar

OLIVEIRA, Alani Rigotti de. **AMPARO**: aplicativo para análise preventiva de links em QR Codes. Blumenau: Universidade Regional de Blumenau, 2026. Código-fonte. Orientador: Marcos Antônio Mattedi.

Os metadados de citação estão em [`CITATION.cff`](CITATION.cff).
