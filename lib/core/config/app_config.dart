class AppConfig {
  // Hosted privacy policy; a build define can override its address.
  static const privacyPolicyUrl = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
    defaultValue: 'https://amparo-privacidade.vercel.app/',
  );
}
