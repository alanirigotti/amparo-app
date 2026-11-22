import 'package:amparo/features/scan/data/rules/at_character_rule.dart';
import 'package:amparo/features/scan/data/rules/encoded_parts_rule.dart';
import 'package:amparo/features/scan/data/rules/heuristic_rule.dart';
import 'package:amparo/features/scan/data/rules/ip_address_rule.dart';
import 'package:amparo/features/scan/data/rules/long_url_rule.dart';
import 'package:amparo/features/scan/data/rules/many_subdomains_rule.dart';
import 'package:amparo/features/scan/data/rules/no_https_rule.dart';
import 'package:amparo/features/scan/data/rules/punycode_rule.dart';
import 'package:amparo/features/scan/data/rules/sensitive_terms_rule.dart';
import 'package:amparo/features/scan/data/rules/shortener_rule.dart';
import 'package:amparo/features/scan/data/rules/unusual_port_rule.dart';
import 'package:amparo/features/scan/domain/entities/http_url.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/legacy_phishing_heuristic_service.dart';

UrlContext context(String url) =>
    UrlContext(uri: parseHttpUrl(url)!, rawValue: url);

void main() {
  const legacy = LegacyPhishingHeuristicService();
  final cases = <(HeuristicRule, String, int, String, String)>[
    (
      const NoHttpsRule(),
      'no_https',
      2,
      'http://example.com',
      'https://example.com',
    ),
    (
      const IpAddressRule(),
      'ip_address',
      3,
      'https://192.168.0.1',
      'https://example.com',
    ),
    (
      const PunycodeRule(),
      'punycode',
      3,
      'https://xn--exemplo-9ta.com',
      'https://example.com/xn--',
    ),
    (
      const ShortenerRule(),
      'shortener',
      2,
      'https://bit.ly/x',
      'https://sub.bit.ly/x',
    ),
    (
      const AtCharacterRule(),
      'at_character',
      3,
      'https://user@example.com',
      'https://example.com/%40',
    ),
    (
      const ManySubdomainsRule(),
      'many_subdomains',
      2,
      'https://a.b.c.example.com',
      'https://a.b.example.com',
    ),
    (
      const UnusualPortRule(),
      'unusual_port',
      2,
      'https://example.com:8443',
      'https://example.com:443',
    ),
    (
      const SensitiveTermsRule(),
      'sensitive_terms',
      1,
      'https://example.com/login',
      'https://example.com/produto',
    ),
    (
      const LongUrlRule(),
      'long_url',
      1,
      'https://example.com/${'a' * 101}',
      'https://example.com/${'a' * 100}',
    ),
    (
      const EncodedPartsRule(),
      'encoded_parts',
      1,
      'https://example.com/%20%20%20%20',
      'https://example.com/%20%20%20',
    ),
  ];
  for (final (rule, code, points, positive, negative) in cases) {
    group(code, () {
      test('activation, exact weight, identifier and original explanation', () {
        final signal = rule.evaluate(context(positive))!;
        expect(rule.code, code);
        expect(signal.code, code);
        expect(signal.points, points);
        // Full JSON comparison also protects the original title and wording.
        expect(
          signal.toJson(),
          legacy.analyze(positive).signals.single.toJson(),
        );
      });
      test('negative condition emits no signal', () {
        expect(rule.evaluate(context(negative)), isNull);
      });
    });
  }

  test('all eight shorteners require an exact case-insensitive host', () {
    const rule = ShortenerRule();
    for (final host in [
      'bit.ly',
      'cutt.ly',
      'is.gd',
      'rebrand.ly',
      'shorturl.at',
      't.co',
      'tiny.cc',
      'tinyurl.com',
    ]) {
      expect(
        rule.evaluate(context('https://${host.toUpperCase()}/x'))?.points,
        2,
      );
      expect(rule.evaluate(context('https://$host.example.com')), isNull);
    }
  });

  test(
    'sensitive terms preserve substring matching, order and three-term limit',
    () {
      const rule = SensitiveTermsRule();
      for (final term in [
        'account',
        'atualizar',
        'bank',
        'banco',
        'confirm',
        'conta',
        'login',
        'password',
        'pix',
        'secure',
        'senha',
        'verify',
        'verificar',
      ]) {
        expect(
          rule
              .evaluate(
                context('https://example.com/pre${term.toUpperCase()}post'),
              )
              ?.points,
          1,
        );
      }
      final signal = rule.evaluate(
        context('https://example.com/LOGIN/banco/bank/account'),
      )!;
      expect(signal.points, 1);
      expect(
        signal.explanation,
        'O endereço contém termos como “account”, “bank”, “banco”, comuns em tentativas de urgência ou coleta de dados.',
      );
    },
  );

  test('ports retain their scheme-specific criteria', () {
    const rule = UnusualPortRule();
    for (final url in [
      'http://example.com',
      'https://example.com',
      'http://example.com:80',
      'https://example.com:443',
    ]) {
      expect(rule.evaluate(context(url)), isNull);
    }
    for (final url in ['http://example.com:443', 'https://example.com:80']) {
      expect(rule.evaluate(context(url))?.points, 2);
    }
  });

  test('raw text is trimmed but not normalized for length and encoding', () {
    expect(
      const LongUrlRule().evaluate(
        context('  https://example.com/${'a' * 100}  '),
      ),
      isNull,
    );
    expect(
      const EncodedPartsRule()
          .evaluate(context('https://example.com/%61%62%63%64'))
          ?.points,
      1,
    );
    expect(
      const AtCharacterRule()
          .evaluate(context('https://example.com/path@value'))
          ?.points,
      3,
    );
  });
}
