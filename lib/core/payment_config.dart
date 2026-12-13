/// Card payments through Stripe's test mode, via the SmartShop payment
/// server (see server/README.md). While these are empty the app uses its
/// own test mode instead, so it runs without any setup.
class PaymentConfig {
  PaymentConfig._();

  /// Stripe Dashboard > Developers > API keys > "Publishable key"
  /// (pk_test_…). Safe inside the app: it can start payments but never
  /// take money out. The SECRET key (sk_test_…) goes only to the server.
  static const stripePublishableKey = '';

  /// The payment server's address, printed by `npx wrangler deploy`
  /// (`https://smartshop-pay.<your-name>.workers.dev`).
  static const paymentServerUrl = '';

  /// Only Stripe TEST keys: this student app never takes real money.
  static bool get stripeOn =>
      stripePublishableKey.startsWith('pk_test_') &&
      paymentServerUrl.startsWith('https://');
}
