/// Application environment configuration
class AppConfig {
  AppConfig._();

  static const String appName = 'SKAVIA';
  static const String appVersion = '1.0.11';

  // Official SKAVIA Web & Release Distribution API Origin (e.g. your Vercel deployment)
  // Override via --dart-define=SKAVIA_WEB_ORIGIN=https://your-project.vercel.app (never trailing slash).
  // Never hardcode APK download URLs directly inside the app.
  static const String releaseApiBaseUrl = String.fromEnvironment(
    'SKAVIA_WEB_ORIGIN',
    defaultValue: 'https://skavia-bd.vercel.app',
  );
  static const String releaseChannel = String.fromEnvironment(
    'SKAVIA_RELEASE_CHANNEL',
    defaultValue: 'stable',
  );

  // Supabase Configuration (Injected via compile-time --dart-define or .env)
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://mfsrvtvgjrwrwapkmlxg.supabase.co',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_pdNZXWOsIM757lVSYOjwdw_LTk6aCDN',
  );

  // Firebase Third-Party Auth JWT Bridge for Supabase PostgREST & RLS.
  // Can be overridden via --dart-define=ENABLE_FIREBASE_SUPABASE_JWT=false if needed.
  static const bool enableFirebaseSupabaseJwtBridge = bool.fromEnvironment(
    'ENABLE_FIREBASE_SUPABASE_JWT',
    defaultValue: true,
  );

  // Network timeouts
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 15);

  // SSLCommerz Payment Gateway Configuration
  // Merchant credentials (SSLCOMMERZ_STORE_ID / SSLCOMMERZ_STORE_PASSWD) reside
  // strictly on Supabase Edge Functions & Next.js server routes — never on the client.
  static const bool sslCommerzIsSandbox = bool.fromEnvironment(
    'SSLCOMMERZ_IS_SANDBOX',
    defaultValue: true,
  );
  static const String sslCommerzIpnUrlOverride = String.fromEnvironment(
    'SSLCOMMERZ_IPN_URL',
    defaultValue: '',
  );
  static String get sslCommerzSessionUrl =>
      '$supabaseUrl/functions/v1/create-sslcommerz-session';
  static String get sslCommerzIpnUrl => sslCommerzIpnUrlOverride.isNotEmpty
      ? sslCommerzIpnUrlOverride
      : '$supabaseUrl/functions/v1/verify-sslcommerz-ipn';
  static String get firebaseSyncUrl =>
      '$supabaseUrl/functions/v1/sync-firebase-auth';

  // Platform Business Model Configuration (SRS Section 3.1.O: Transparent SKAVIA Fee)
  static const double skaviaPlatformFeePercent =
      0.15; // 15% platform management fee

  // SKAVIA AI Engine Configuration (Groq & OpenRouter)
  // Injected strictly via compile-time --dart-define or managed securely via Supabase Edge Functions.
  // Never hardcode active production secret tokens into client application binaries.
  static const String groqApiKey = String.fromEnvironment(
    'GROQ_API_KEY',
    defaultValue: '',
  );
  static const String openRouterApiKey = String.fromEnvironment(
    'OPENROUTER_API_KEY',
    defaultValue: '',
  );
  static const String huggingFaceToken = String.fromEnvironment(
    'HUGGINGFACE_TOKEN',
    defaultValue: '',
  );
}
