# Brave-Richtlinien nach der Notion-Seite "OpSec → Browsers"
# (Linux-Gegenstück zum PowerShell-Script, das dort die Registry setzt).
#
# Brave liest /etc/brave/policies/managed/*.json. Prüfen: brave://policy
# Hinweis: Brave zeigt dann "Von deiner Organisation verwaltet" an.
#
# Nicht per Richtlinie setzbar – einmalig von Hand (siehe README):
#   • Shields → Tracker & Werbung blockieren: "Aggressiv"
#   • "Do Not Track"-Anfrage senden: an
{ ... }:
let
  # Erweiterungen werden erzwungen installiert (aus dem Chrome Web Store)
  extensions = [
    "ddkjiahejlhfcafbddmgiahcphecmpfh" # uBlock Origin Lite
    "mdjildafknihdffpkfmmpnpoiajfjnjd" # Consent-O-Matic
    "nngceckbapebfimnlniiiahkandclblb" # Bitwarden
    "jinjaccalgkegednnccohejagnlnfdag" # Violentmonkey
  ];
  webstore = "https://clients2.google.com/service/update2/crx";
in
{
  environment.etc."brave/policies/managed/policies.json".text = builtins.toJSON {
    ExtensionInstallForcelist = map (id: "${id};${webstore}") extensions;
    # Nur diese Erweiterungen, keine weiteren (auch nicht per Klick auf einer Webseite).
    # Weitere: ID oben in `extensions` eintragen.
    ExtensionInstallBlocklist = [ "*" ];
    ExtensionInstallAllowlist = extensions;

    # Nur HTTPS: Unverschlüsselte Seiten erst nach einer Warnung ("Trotzdem fortfahren")
    HttpsOnlyMode = "force_enabled";

    # ── Brave-Funktionen aus ──────────────────────────────────────────
    BraveRewardsDisabled = true;
    BraveWalletDisabled = true;
    BraveVPNDisabled = true;
    BraveAIChatEnabled = false; # Leo AI
    BraveNewsDisabled = true;
    BraveTalkDisabled = true;
    IPFSEnabled = false;
    TorDisabled = false; # true = Tor-Fenster sperren

    # ── Telemetrie / Datenabfluss ─────────────────────────────────────
    BraveP3AEnabled = false;
    BraveStatsPingEnabled = false;
    BraveWebDiscoveryEnabled = false;
    MetricsReportingEnabled = false;
    UrlKeyedAnonymizedDataCollectionEnabled = false;
    FeedbackSurveysEnabled = false;
    SafeBrowsingExtendedReportingEnabled = false;
    SearchSuggestEnabled = false;
    AlternateErrorPagesEnabled = false;
    SpellCheckServiceEnabled = false;
    BackgroundModeEnabled = false;

    # ── Privacy / Komfort ─────────────────────────────────────────────
    PasswordManagerEnabled = false; # Brave-eigener Manager aus – Passwörter in KeePassXC/Bitwarden
    AutofillCreditCardEnabled = false;
    AutofillAddressEnabled = false;
    SyncDisabled = true;
    PaymentMethodQueryEnabled = false;
    PromotionsEnabled = false;
    ShoppingListEnabled = false;
    TranslateEnabled = false;
    SafeBrowsingProtectionLevel = 1; # 0 = aus, 1 = Standard, 2 = Enhanced

    # ── WebRTC-Leaks ──────────────────────────────────────────────────
    WebRtcIPHandling = "disable_non_proxied_udp";

    # ── Secure DNS: Cloudflare (DNS-over-HTTPS) ───────────────────────
    DnsOverHttpsMode = "secure";
    DnsOverHttpsTemplates = "https://chrome.cloudflare-dns.com/dns-query";

    # ── Shields ───────────────────────────────────────────────────────
    DefaultBraveAdblockSetting = 2; # Werbung & Tracker blocken
    DefaultBraveFingerprintingV2Setting = 3; # Fingerprinting-Schutz
    DefaultBraveRemember1PStorageSetting = 2; # "Forget me when I close this site"

    # ── Restart Wipes: beim Beenden alles löschen (außer Passwörtern) ─
    ClearBrowsingDataOnExitList = [
      "browsing_history"
      "download_history"
      "cookies_and_other_site_data"
      "cached_images_and_files"
      "autofill"
      "site_settings"
      "hosted_app_data"
    ];
  };
}
