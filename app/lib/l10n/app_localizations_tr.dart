// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'EvolithVPN';

  @override
  String get navOverview => 'Genel bakış';

  @override
  String get navAccounts => 'Hesaplar';

  @override
  String get navSettings => 'Ayarlar';

  @override
  String get stateConnected => 'Bağlı';

  @override
  String get stateConnecting => 'Bağlanıyor…';

  @override
  String get stateWaiting => 'Beklemede';

  @override
  String get waitingForAccount =>
      'Bağlanmak için Hesaplar sayfasından bir Firefox Account ekleyin.';

  @override
  String get waitingForEnabledAccount =>
      'Tüm hesaplar kapalı. Hesaplar sayfasından birini açın.';

  @override
  String get stateError => 'Hata';

  @override
  String get stateUnknown => 'Bilinmiyor';

  @override
  String get restartProxy => 'Proxy\'yi yeniden başlat';

  @override
  String copied(String value) {
    return '$value kopyalandı';
  }

  @override
  String get activeAccount => 'Etkin hesap';

  @override
  String get noActiveAccount => 'Etkin hesap yok';

  @override
  String get quotaNotRead => 'Kota bilgisi henüz alınmadı';

  @override
  String get unlimited => 'Sınırsız';

  @override
  String usedOf(String used, String limit) {
    return '$used / $limit kullanıldı';
  }

  @override
  String resets(String date) {
    return '$date tarihinde sıfırlanır';
  }

  @override
  String switchAt(int percent) {
    return 'Kota %$percent dolunca hesap değişir';
  }

  @override
  String get publicIp => 'Genel IP';

  @override
  String get testConnection => 'Bağlantıyı test et';

  @override
  String get testing => 'Test ediliyor…';

  @override
  String get testFailed => 'Başarısız';

  @override
  String milliseconds(int value) {
    return '$value ms';
  }

  @override
  String get justNow => 'az önce';

  @override
  String minutesAgo(int n) {
    return '$n dk önce';
  }

  @override
  String hoursAgo(int n) {
    return '$n sa önce';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gün önce',
    );
    return '$_temp0';
  }

  @override
  String atTime(String time) {
    return 'saat $time';
  }

  @override
  String durationDays(int d, int h) {
    return '${d}g ${h}sa';
  }

  @override
  String durationHours(int h, int m) {
    return '${h}sa ${m}dk';
  }

  @override
  String durationMinutes(int m, int s) {
    return '${m}dk ${s}sn';
  }

  @override
  String durationSeconds(int s) {
    return '${s}sn';
  }

  @override
  String accountsGuide(String size) {
    return 'Her Firefox Account\'un ayda $size kotası var. Birden fazla hesap ekleyebilirsiniz: biri bitince uygulama kendiliğinden sıradakine geçer.';
  }

  @override
  String accountsOrderNote(int percent) {
    return 'Bu listedeki sırayla: her biri %$percent oranına kadar, sonuncusu verisi bitene kadar.';
  }

  @override
  String get addAccount => 'Hesap ekle';

  @override
  String lowQuotaNotice(String size) {
    return 'Bu hesabın kotası bitmek üzere. Bir hesap daha ekleyerek $size daha kazanın.';
  }

  @override
  String get noAccounts => 'Henüz hesap yok';

  @override
  String get noAccountsHint => 'Bağlanmak için bir Firefox Account ekleyin.';

  @override
  String get delayTestFailed =>
      'Sunucuların gecikmesi ölçülemedi. İnternetinizi kontrol edin.';

  @override
  String get createAccountTitle => 'Firefox Account\'unuz yok mu?';

  @override
  String get createAccountHint =>
      'accounts.firefox.com adresinden ücretsiz bir hesap oluşturun, ardından buraya dönüp Hesap ekle\'ye basın.';

  @override
  String get moveUp => 'Yukarı taşı';

  @override
  String get moveDown => 'Aşağı taşı';

  @override
  String get statusActive => 'Kullanımda';

  @override
  String get statusReady => 'Hazır';

  @override
  String get statusNeedsSignIn => 'Oturum açılmalı';

  @override
  String get statusReserved => 'Yedekte';

  @override
  String get statusUnavailable => 'Kullanılamıyor';

  @override
  String statusUnavailableUntil(String date) {
    return '$date tarihine kadar kullanılamaz';
  }

  @override
  String get statusDisabled => 'Devre dışı';

  @override
  String get statusEnabled => 'Etkin';

  @override
  String get useNow => 'Şimdi kullan';

  @override
  String get signInAgain => 'Yeniden oturum aç';

  @override
  String reasonQuotaThreshold(int percent) {
    return 'Bu hesap verisinin %$percent kadarını kullandı; sıradaki hesap devreye girdi.';
  }

  @override
  String get reasonQuotaExhausted =>
      'Bu ayın kotası bitti; aylık sıfırlamadan sonra yeniden kullanılır.';

  @override
  String get reasonSignInRequired =>
      'Bu hesabı kullanmak için yeniden giriş yapın.';

  @override
  String get reasonSignInConfirm =>
      'Evolith girişin onaylanmasını istiyor: «Yeniden oturum aç» düğmesine basın (yalnızca kod gerekir).';

  @override
  String reasonSignInFailed(String detail) {
    return 'Otomatik giriş başarısız oldu ($detail). Yeniden giriş yapın.';
  }

  @override
  String reasonSignInWait(String time) {
    return 'Son otomatik giriş kısa süre sonra çalışmayı bıraktı; sonraki deneme $time.';
  }

  @override
  String reasonSignInRetry(String detail, String time) {
    return 'Otomatik giriş tamamlanamadı ($detail); $time saatinde yeniden denenecek.';
  }

  @override
  String get reasonNotEntitled =>
      'Evolith bu hesabı reddetti; daha sonra yeniden denenecek.';

  @override
  String get more => 'Daha fazla';

  @override
  String get refreshQuota => 'Kotayı yenile';

  @override
  String get remove => 'Kaldır';

  @override
  String get removeTitle => 'Hesap kaldırılsın mı?';

  @override
  String removeBody(String name) {
    return '$name ve kayıtlı oturumu bu bilgisayardan kaldırılacak. Daha sonra yeniden ekleyebilirsiniz.';
  }

  @override
  String get unlimitedQuota => 'Sınırsız kota';

  @override
  String get signInTitle => 'Oturum aç';

  @override
  String get signInIntro => 'Bir Firefox Account ile oturum açın.';

  @override
  String get email => 'E-posta';

  @override
  String get emailInvalid => 'Hesabın e-posta adresini girin';

  @override
  String get password => 'Parola';

  @override
  String get passwordEmpty => 'Parolayı girin';

  @override
  String get show => 'Göster';

  @override
  String get hide => 'Gizle';

  @override
  String get signIn => 'Oturum aç';

  @override
  String get continueLabel => 'Devam';

  @override
  String get done => 'Tamam';

  @override
  String get close => 'Kapat';

  @override
  String get noBrowserTitle => 'Bu cihazda tarayıcı yok';

  @override
  String get noBrowserText =>
      'Bu adresi telefonunuzda veya bilgisayarınızda açın:';

  @override
  String get cancel => 'İptal';

  @override
  String get tryAgain => 'Tekrar dene';

  @override
  String get signingIn => 'Oturum açılıyor…';

  @override
  String get accountReady => 'Hesap hazır';

  @override
  String get accountReadyHint => 'Hesap sırasının sonuna eklendi.';

  @override
  String get captchaLabel => 'Resimdeki karakterler';

  @override
  String get codeLabel => 'Kod';

  @override
  String get captchaBroken => 'CAPTCHA resmi gösterilemedi.';

  @override
  String stepEmailCode(String email) {
    return 'Evolith, $email adresine bir kod gönderdi. Kodu buraya girin.';
  }

  @override
  String get stepTotp => 'Kimlik doğrulama uygulamanızdaki kodu girin.';

  @override
  String stepUnblockCode(String email) {
    return 'Evolith bu oturum açma girişimini olağan dışı buldu ve $email adresine bir engel kaldırma kodu gönderdi. Kodu buraya girin.';
  }

  @override
  String get stepCaptcha => 'Resimdeki karakterleri yazın.';

  @override
  String stepEmailLink(String email) {
    return 'Evolith\'nın $email adresine gönderdiği onay bağlantısını açın. İşlem kendiliğinden devam eder.';
  }

  @override
  String get signInFailed => 'Hesap eklenmedi.';

  @override
  String get signInCancelled => 'Oturum açma iptal edildi.';

  @override
  String get signInNoAccount => 'Bu e-postayla bir Firefox Account yok.';

  @override
  String get signInNoAccountHint =>
      'E-postayı kontrol edin ya da bu e-postayla Evolith\'nın sitesinde ücretsiz bir Firefox Account oluşturun, gelen kutunuzdan onaylayın ve buraya ekleyin.';

  @override
  String get createAccountButton => 'Firefox Account oluştur';

  @override
  String get signInWrongPassword => 'Parola yanlış.';

  @override
  String get signInNoPassword =>
      'Bu hesabın parolası yok: Google veya Apple ile oturum açılarak oluşturulmuş. Bir parola belirleyin, ardından onunla burada oturum açın.';

  @override
  String get setPasswordButton => 'Parola belirle';

  @override
  String get signInTooManyAttempts =>
      'Çok fazla deneme yapıldı. Biraz bekleyip yeniden deneyin.';

  @override
  String get signInUnblockRejected =>
      'Engel kaldırma kodu kabul edilmedi. Evolith\'nın son e-postasındaki kodu kullanın.';

  @override
  String get signInWrongCode =>
      'Kod yanlış veya süresi dolmuş. Evolith\'nın son e-postasındaki kodu kullanın; yeni kod gönderilince eskisi çalışmaz.';

  @override
  String get signInWrongTotp =>
      'Kod yanlış. Kimlik doğrulama uygulamasının şu an gösterdiği kodu girin.';

  @override
  String get signInTooManyCodes =>
      'Çok fazla yanlış kod girildi. Oturum açmaya baştan başlayın.';

  @override
  String get signInTimedOut => 'Oturum açma çok uzun sürdü. Yeniden başlayın.';

  @override
  String get signInNetwork =>
      'Evolith\'ya ulaşılamadı. İnternetinizi kontrol edip yeniden deneyin.';

  @override
  String get coreConnecting => 'Çekirdeğe bağlanılıyor…';

  @override
  String get coreLost => 'Çekirdekle bağlantı koptu. Yeniden deneniyor…';

  @override
  String get cantReachCore => 'Çekirdeğe ulaşılamıyor';

  @override
  String get startingCore => 'Çekirdek başlatılıyor…';

  @override
  String get retry => 'Yeniden dene';

  @override
  String errNoCore(String path) {
    return 'Çekirdek programı uygulamanın yanında bulunamadı ($path).';
  }

  @override
  String errCoreExited(String detail) {
    return 'Çekirdek durdu: $detail';
  }

  @override
  String get errNotAnswering => 'Çekirdek yanıt vermiyor.';

  @override
  String get errRefused =>
      'Çekirdek uygulamayı reddetti; başka bir kopyaya ait olabilir.';

  @override
  String get settingsTitle => 'Ayarlar';

  @override
  String get sectionGeneral => 'Genel';

  @override
  String get language => 'Dil';

  @override
  String get languageSystem => 'Sistem varsayılanı';

  @override
  String get theme => 'Tema';

  @override
  String get themeSystem => 'Sistem';

  @override
  String get themeLight => 'Açık';

  @override
  String get themeDark => 'Koyu';

  @override
  String get closeBehavior => 'Pencere kapatılırken';

  @override
  String get closeAsk => 'Her seferinde sor';

  @override
  String get closeTray => 'Sistem tepsisine küçült';

  @override
  String get closeQuit => 'Uygulamadan çık';

  @override
  String get sectionConnection => 'Bağlantı';

  @override
  String get localProxy => 'Yerel proxy';

  @override
  String get systemProxy => 'Sistem proxy\'si';

  @override
  String get sectionRouting => 'Yönlendirme';

  @override
  String get routingDirect => 'Yerel siteler için doğrudan bağlantı';

  @override
  String get routingDirectHint =>
      'Seçilen ülkenin siteleri ve IP\'leri VPN kullanmadan açılır: daha hızlı yüklenir ve kotanızı harcamaz.';

  @override
  String get region => 'Ülke';

  @override
  String get regionIr => 'İran';

  @override
  String get regionCn => 'Çin';

  @override
  String get regionRu => 'Rusya';

  @override
  String get regionAf => 'Afganistan';

  @override
  String get regionTr => 'Türkiye';

  @override
  String get regionId => 'Endonezya';

  @override
  String get regionBr => 'Brezilya';

  @override
  String get regionNone => 'Hiçbiri';

  @override
  String get saved => 'Kaydedildi';

  @override
  String get dataFolder => 'Veri klasörü';

  @override
  String get openFolder => 'Klasörü aç';

  @override
  String get unofficialNote =>
      'Resmî olmayan istemci. Evolith ile bir ilişkisi yoktur.';

  @override
  String get closeTitle => 'Pencere kapatılsın mı?';

  @override
  String get closeBody =>
      'Tepsiye küçültülünce VPN bağlı kalır. Çıkarsanız bağlantı kesilir.';

  @override
  String get rememberChoice => 'Seçimimi hatırla';

  @override
  String get minimizeToTray => 'Tepsiye küçült';

  @override
  String get quit => 'Çık';

  @override
  String get trayOpen => 'Aç';

  @override
  String get trayQuit => 'Çık';

  @override
  String get trayProxyOnly => 'Yalnızca proxy hizmeti';

  @override
  String get traySetSystemProxy => 'Sistem proxy\'sini ayarla';

  @override
  String errPortInUse(String port) {
    return '$port portu başka bir program tarafından kullanılıyor, bu yüzden uygulama çekirdeğine ulaşamıyor.';
  }

  @override
  String proxyPortInUse(String port) {
    return '$port portu başka bir program tarafından kullanılıyor, bu yüzden proxy başlatılamıyor.';
  }

  @override
  String get changePort => 'Portu değiştir';

  @override
  String get portDialogTitle => 'Port seçin';

  @override
  String portDialogBody(String port) {
    return '$port portu kullanımda. Aşağıda boş bir port önerildi; isterseniz başka bir port yazabilirsiniz.';
  }

  @override
  String get portChangeBody =>
      'Uygulamalar bu porta bağlanır. 1024 ile 65535 arasında bir port seçin.';

  @override
  String get portLabel => 'Port';

  @override
  String get portInvalid => '1024 ile 65535 arasında bir port girin';

  @override
  String get portBusy => 'Bu port da kullanımda';

  @override
  String get portInUse => 'Bu portu başka bir program kullanıyor';

  @override
  String get save => 'Kaydet';

  @override
  String get proxyPort => 'Proxy portu';

  @override
  String get appPort => 'Uygulama portu';

  @override
  String get welcomeTitle => 'Hoş geldiniz';

  @override
  String get welcomeBody =>
      'Dilinizi ve ülkenizi seçin. Ülkenizin siteleri VPN olmadan doğrudan açılır; böylece daha hızlı yüklenir ve kotanızı harcamaz.';

  @override
  String get start => 'Başla';

  @override
  String routingSuggestTitle(String country) {
    return '$country siteleri doğrudan açılsın mı?';
  }

  @override
  String routingSuggestBody(String country) {
    return '$country siteleri ve IP\'leri VPN olmadan doğrudan açılır. Bunu Yönlendirme bölümünden değiştirebilirsiniz.';
  }

  @override
  String get yes => 'Evet';

  @override
  String get notNow => 'Şimdi değil';

  @override
  String get navServers => 'Sunucular';

  @override
  String get navLogs => 'Günlükler';

  @override
  String get realDelay => 'Gerçek gecikme';

  @override
  String noticePort(String port) {
    return 'Evolith\'nın proxy\'si $port portuna bağlanmaz. Yalnızca 80, 443, 8080 ve 8443 portları VPN üzerinden geçer.';
  }

  @override
  String get noticeCommand => 'Bu bağlantı türü VPN\'de desteklenmiyor.';

  @override
  String noticeTimes(int count, String time) {
    return '$count kez, son: $time';
  }

  @override
  String get dismiss => 'Kapat';

  @override
  String get modeRecommended => 'Önerilen';

  @override
  String get modeFastest => 'En hızlı';

  @override
  String get modeRecommendedHint => 'Konumu Evolith sizin için seçer.';

  @override
  String get modeFastestHint => 'Her bağlantıda en düşük gecikmeli konum.';

  @override
  String get testDelay => 'Gerçek gecikmeyi test et';

  @override
  String get testingDelay => 'Test ediliyor… bu bir dakika sürebilir';

  @override
  String get search => 'Ara';

  @override
  String get noAnswer => 'Yanıt yok';

  @override
  String testedAgo(String ago) {
    return '$ago test edildi';
  }

  @override
  String delaySummary(int answered, int total) {
    return '$total konumdan $answered tanesi yanıt verdi';
  }

  @override
  String get noServers =>
      'Henüz sunucu yok. Çekirdek Evolith\'ya ulaşınca burada görünür.';

  @override
  String get levelAll => 'Tümü';

  @override
  String get filter => 'Filtre';

  @override
  String get follow => 'Otomatik kaydır';

  @override
  String get clear => 'Temizle';

  @override
  String get copyAll => 'Kopyala';

  @override
  String get logsCopied => 'Günlükler kopyalandı';

  @override
  String get noLogs => 'Henüz günlük satırı yok.';

  @override
  String get sectionAccounts => 'Otomatik hesap değiştirme';

  @override
  String get switchThreshold => 'Hesap değiştirme eşiği';

  @override
  String get switchThresholdHint =>
      'Kotanın bu kadarı dolunca sıradaki hesaba geçilir.';

  @override
  String get signInMethod => 'Giriş yöntemi';

  @override
  String get signInMethodBrowser => 'Tarayıcıyla giriş';

  @override
  String get signInMethodApi => 'Doğrudan giriş';

  @override
  String get browserSignInBroken => 'Giriş sayfası açılamadı.';

  @override
  String get browserSignInBlocked =>
      'Evolith, hesabı eklemenin son adımını tamamlamadı (HTTP 406).';

  @override
  String get browserSignInFallback => 'E-posta ve parola ile giriş';

  @override
  String get backupExport => 'Yedeği kaydet';

  @override
  String get backupImport => 'Yedeği içe aktar';

  @override
  String backupSaved(String name) {
    return 'Kaydedildi: $name';
  }

  @override
  String get backupImportTitle => 'Bu hesaplar eklensin mi?';

  @override
  String get backupAccountExists => 'Zaten ekli; oturumu dosyadan alınacak';

  @override
  String get backupImportAction => 'Ekle';

  @override
  String backupImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hesap eklendi',
    );
    return '$_temp0';
  }

  @override
  String get sectionDns => 'DNS';

  @override
  String get dnsPreset => 'DNS sunucuları';

  @override
  String get dnsSystem => 'Sistem';

  @override
  String get dnsAuto => 'Otomatik (Cloudflare, Google, Quad9)';

  @override
  String get dnsCustom => 'Özel';

  @override
  String get dnsCustomHint =>
      'Her satıra bir tane: https://…/dns-query, tls://… veya bir IP adresi.';

  @override
  String get dnsFallback => 'Gerekirse sistem DNS\'ine geri dön';

  @override
  String get testDns => 'DNS\'i test et';

  @override
  String get transport => 'Protokol';

  @override
  String get transportH3 => 'HTTP/3 (QUIC)';

  @override
  String get ipVersion => 'IP sürümü';

  @override
  String get ipVersionAuto => 'Otomatik (önce IPv4, sonra IPv6)';

  @override
  String get ipVersionDual => 'İkisi birden (dual-stack)';

  @override
  String get ipVersionV6First => 'Önce IPv6, sonra IPv4';

  @override
  String get ipVersionV4 => 'Yalnızca IPv4';

  @override
  String get ipVersionV6 => 'Yalnızca IPv6';

  @override
  String get tunMtu => 'MTU';

  @override
  String get tunMtuHint =>
      'VPN arayüzünün paket boyutu, 1280 ile 9000 arası. Boş: otomatik.';

  @override
  String get tunMtuInvalid => '1280 ile 9000 arası bir sayı ya da boş';

  @override
  String get transportH2 => 'HTTP/2 (TCP)';

  @override
  String get transportH1 => 'HTTP/1.1 (TLS)';

  @override
  String get directRules => 'Doğrudan';

  @override
  String get directRulesHint =>
      'Bu listedeki siteler ve adresler VPN olmadan, doğrudan kendi internetinizle açılır. Seçilen ülkenin kuralları zaten burada: satır ekleyebilir, değiştirebilir veya silebilirsiniz. Başka bir ülke seçmek bunları o ülkenin kurallarıyla değiştirir.';

  @override
  String get restoreRegionRules => 'Ülke kurallarını geri yükle';

  @override
  String get blockRules => 'Engelle';

  @override
  String get blockRulesHint =>
      'Bu listedeki siteler ve adresler hiç açılmaz; ne doğrudan ne de VPN üzerinden: reklamlar veya asla açılmasını istemediğiniz siteler için.';

  @override
  String get rulesTitle => 'Kurallar';

  @override
  String get ruleSyntaxTitle => 'Kural nasıl yazılır';

  @override
  String get resolveDomains => 'IP kurallarını alan adlarına da uygula';

  @override
  String get routingLists => 'Geo dosyaları';

  @override
  String get listSource => 'Liste kaynağı';

  @override
  String get listSourceCustom => 'Elle ayarlandı';

  @override
  String listsUpdatedAgo(String ago) {
    return 'Güncellendi: $ago';
  }

  @override
  String get updateLists => 'Geo dosyalarını güncelle';

  @override
  String get listsUpdated => 'Geo dosyaları güncellendi.';

  @override
  String get testDestination => 'Bir sitenin rotasını test et';

  @override
  String get destinationHint => 'Alan adı, IP adresi veya URL';

  @override
  String get check => 'Kontrol et';

  @override
  String get routeDirect => 'Doğrudan gider';

  @override
  String get routeProxy => 'VPN üzerinden gider';

  @override
  String get routeBlock => 'Engellendi';

  @override
  String ruleMatched(String rule) {
    return 'Kural: $rule';
  }

  @override
  String get portRefusedNote => 'Evolith\'nın proxy\'si bu porta bağlanmaz.';

  @override
  String get sectionAdvanced => 'Gelişmiş';

  @override
  String get tlsFragment => 'TLS parçalama';

  @override
  String get tlsFragmentOff => 'Kapalı';

  @override
  String get tlsFragmentFirstByte => 'İlk bayt';

  @override
  String get tlsFragmentSni => 'Sunucu adı (SNI)';

  @override
  String get tlsFragmentFirstByteHint =>
      'TLS başlığını ilk baytta böler (0x16)';

  @override
  String get tlsFragmentSniHint =>
      'Sunucu adını (SNI) birkaç TCP paketine böler';

  @override
  String get tlsFragmentRecord => 'TLS kaydı';

  @override
  String get tlsFragmentRecordHint =>
      'Sunucu adını (SNI) iki TLS kaydına böler';

  @override
  String get tlsFragmentOffHint => 'Normal TLS bağlantısı';

  @override
  String get sectionBypass => 'Evolith engelliyse';

  @override
  String get sharedRelay => 'Paylaşılan aktarıcı';

  @override
  String get sharedRelayHint =>
      'Evolith bölgenizi engellerse uygulamanın paylaşılan aktarıcılarını kullanın. Etkin kişisel aktarıcı önceliklidir.';

  @override
  String get personalRelay => 'Kişisel aktarıcı';

  @override
  String get apiRelay => 'Aktarma sunucusu';

  @override
  String get apiRelayUse => 'Aktarma sunucusunu kullan';

  @override
  String get apiRelayHint =>
      'Kendi Cloudflare Worker\'ınız veya kendi barındırmanızdaki relay.php.\nYalnızca Evolith doğrudan yanıt vermediğinde kullanılır: ondan giriş, hesaplar ve sunucu listesi geçer, VPN trafiği geçmez.';

  @override
  String get upstreamProxy => 'Üst proxy';

  @override
  String get upstreamProxyOn => 'Üst proxy açık';

  @override
  String get upstreamProxyAddress => 'SOCKS5 proxy adresi';

  @override
  String get upstreamProxyPort => 'Port';

  @override
  String get upstreamProxyHint =>
      'Evolith bağlantısı bu proxy üzerinden geçer; Evolith\'yı engelleyen veya yavaşlatan ağlar için.\nProxy bu cihazda çalışıyorsa onu VPN dışında bırakın.';

  @override
  String get upstreamProxyInvalid => 'Proxy adresini girin, örneğin 127.0.0.1.';

  @override
  String get upstreamProxyInvalidPort => '1 ile 65535 arasında bir port girin.';

  @override
  String get upstreamProxyOwn =>
      'Bu, uygulamanın kendi proxy\'si. Başka bir tane girin.';

  @override
  String get apiRelayInvalid => 'https:// adresi olmalıdır.';

  @override
  String get listenAddress => 'Proxy erişimi';

  @override
  String get listenLocal => '127.0.0.1 · yalnızca bu cihaz';

  @override
  String get listenAll => '0.0.0.0 · tüm ağlar (LAN)';

  @override
  String get proxyUsername => 'Proxy kullanıcı adı';

  @override
  String get proxyPassword => 'Proxy parolası';

  @override
  String get proxyLoginHint =>
      'Uygulamalar bu bilgilerle bağlanmalıdır. Parolasız kullanım için ikisini de boş bırakın.';

  @override
  String get loginBothOrNone =>
      'İkisini de doldurun ya da ikisini de boş bırakın.';

  @override
  String get proxyLogin => 'Proxy kullanıcı adı ve parolası';

  @override
  String get idleSleep => 'Boşta kalınca uykuya geç';

  @override
  String get sleepNever => 'Asla';

  @override
  String sleepMinutes(int count) {
    return '$count dakika';
  }

  @override
  String get sleepHour => '1 saat';

  @override
  String get showPublicIp => 'Genel IP\'yi göster';

  @override
  String get speedInNotification => 'Bildirimde hızı göster';

  @override
  String get liveTraffic => 'Anlık trafik';

  @override
  String get totalTraffic => 'Toplam trafik';

  @override
  String get verboseLogs => 'Ayrıntılı günlükler';

  @override
  String get webDashboard => 'Web paneli';

  @override
  String get webDashboardOpen => 'Aç';

  @override
  String get webDashboardHint => 'Gelişmiş ayarlar ve daha fazla araç';

  @override
  String numberInvalid(int min, int max) {
    return '$min ile $max arasında bir sayı girin';
  }

  @override
  String get notifySwitchedTitle => 'Hesap değiştirildi';

  @override
  String notifySwitchedBody(String name) {
    return 'Şu an $name kullanılıyor.';
  }

  @override
  String get notifySignInTitle => 'Oturum açmanız gerekiyor';

  @override
  String get notifySignInBody =>
      'Hesaplar sayfasından bir hesapta yeniden oturum açın.';

  @override
  String get navAbout => 'Hakkında';

  @override
  String get appVersionLabel => 'Uygulama sürümü';

  @override
  String get coreVersionLabel => 'Çekirdek sürümü';

  @override
  String get checkUpdates => 'Güncellemeleri kontrol et';

  @override
  String get checkingUpdates => 'Kontrol ediliyor…';

  @override
  String get upToDate => 'En son sürümü kullanıyorsunuz.';

  @override
  String updateAvailable(String version) {
    return '$version sürümü mevcut.';
  }

  @override
  String updateRequired(String version) {
    return 'Lütfen $version sürümüne güncelleyin. Bu güncelleme gereklidir.';
  }

  @override
  String get download => 'İndir';

  @override
  String get upload => 'Yükleme';

  @override
  String get connectionTime => 'Bağlantı süresi';

  @override
  String updateCheckFailed(String error) {
    return 'Güncellemeler kontrol edilemedi: $error';
  }

  @override
  String get updateCheckNoNetwork =>
      'GitHub\'a ulaşılamadı. İnternet bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String get updateNow => 'Güncelle';

  @override
  String updateDownloading(String version) {
    return '$version sürümü indiriliyor…';
  }

  @override
  String updateReady(String version) {
    return '$version sürümü kurulmaya hazır.';
  }

  @override
  String updateInstalling(String version) {
    return '$version sürümü kuruluyor. Uygulama kapanıp yeniden açılacak.';
  }

  @override
  String updateFailed(String version) {
    return '$version sürümüne güncellenemedi.';
  }

  @override
  String updateDone(String version) {
    return '$version sürümüne güncellendi.';
  }

  @override
  String updateRolledBack(String version) {
    return '$version sürümüne güncelleme tamamlanmadı, bu yüzden uygulama önceki sürüme döndü.';
  }

  @override
  String get repoNotSet => 'GitHub deposu henüz ayarlanmadı.';

  @override
  String get sourceCode => 'Kaynak kodu';

  @override
  String get tapToConnect => 'Bağlanmak için tıklayın';

  @override
  String get tapToDisconnect => 'Bağlantıyı kesmek için tıklayın';

  @override
  String get startOnBoot => 'Açılışta başlat';

  @override
  String get connectOnStartup => 'Açılışta bağlan';

  @override
  String get proxyServiceActive => 'Proxy hizmeti etkin';

  @override
  String get navHome => 'Ana sayfa';

  @override
  String get groupApp => 'Uygulama';

  @override
  String get groupNetwork => 'Ağ';

  @override
  String get stateOff => 'Bağlı değil';

  @override
  String get tapToConnectPhone => 'Bağlanmak için dokunun';

  @override
  String get tapToDisconnectPhone => 'Bağlantıyı kesmek için dokunun';

  @override
  String get tapToConnectTv => 'Bağlanmak için OK tuşuna basın';

  @override
  String get tapToDisconnectTv => 'Bağlantıyı kesmek için OK tuşuna basın';

  @override
  String lanAddress(String address) {
    return 'LAN $address';
  }

  @override
  String get recommendedLocation => 'Önerilen konum';

  @override
  String dataLeftOf(String limit) {
    return '/ $limit';
  }

  @override
  String get homeLocation => 'Konum';

  @override
  String get connectedTo => 'Bağlı konum';

  @override
  String get vpnNotAllowed =>
      'VPN için izniniz gerekiyor. Düğmeye tekrar dokunun ve izin verin.';

  @override
  String get dataUsedTitle => 'Kullanılan veri';

  @override
  String get bypassApps => 'Uygulama bazlı proxy';

  @override
  String get connectRetrying => 'Bağlanılamadı. İnternetinizi kontrol edin.';

  @override
  String get failUnreachable =>
      'Evolith sunucularına ulaşılamadı. Başka bir internet bağlantısı deneyin.';

  @override
  String get failUpstreamProxy =>
      'Üst proxy üzerinden Evolith\'ya ulaşılamadı. Proxy\'nin çalıştığını kontrol edin.';

  @override
  String get failInsideVpn =>
      'Bu internet zaten bir VPN üzerinden geçiyor. Onu kapatın.';

  @override
  String get failRefused =>
      'Evolith sunucusu bağlantıyı reddetti. Birkaç dakika sonra tekrar deneyin.';

  @override
  String get failLocationRefused =>
      'Bu ülke hesabınıza açık değil. Başka bir ülke seçin.';

  @override
  String get useRecommendedLocation => 'Önerilen konumu kullan';

  @override
  String exitMismatch(String exit, String chosen) {
    return 'Seçtiğiniz ülke: $chosen; IP adresinizin ülkesi: $exit.';
  }

  @override
  String get failSignIn =>
      'Bu hesabın oturumu sona erdi. Hesaplar sayfasından yeniden giriş yapın.';

  @override
  String get failQuota => 'Bu ayın verisi bitti. Başka bir hesap ekleyin.';

  @override
  String get failNotEntitled =>
      'Evolith bu hesabın VPN kullanmasına izin vermiyor. Başka bir hesap ekleyin.';

  @override
  String get failRegion => 'Evolith ülkenizde hizmet vermiyor.';

  @override
  String get failServer =>
      'Evolith hizmetinde geçici bir sorun var. Uygulama kendisi tekrar deneyecek.';

  @override
  String get failNoAccount => 'Hazır hesap yok. Hesaplar sayfasını açın.';

  @override
  String get failTestSite =>
      'Sunucuya bağlandı ama siteler açılmıyor. Başka bir ülke deneyin.';

  @override
  String get failOther => 'Bağlanılamadı. Tekrar deneyin.';

  @override
  String get failNoInternet =>
      'İnternet yok. Wi-Fi\'yi veya mobil veriyi kontrol edin.';

  @override
  String get waitingForNetwork => 'İnternet bağlantısı bekleniyor…';

  @override
  String proxyStartFailed(String port) {
    return 'Proxy $port portunda başlatılamadı. Başka bir port seçin.';
  }

  @override
  String get connectionSettings => 'Bağlantı ayarları';

  @override
  String get appModeExclude => 'Seçili uygulamaları hariç tut';

  @override
  String get appModeInclude => 'Yalnızca seçili uygulamalar';

  @override
  String get appModeExcludeHint =>
      'Seçili uygulamalar VPN yerine doğrudan bağlanır: örneğin yabancı adresleri reddeden bankacılık uygulamaları.';

  @override
  String get appModeIncludeHint =>
      'Yalnızca seçili uygulamalar VPN üzerinden gider; diğerleri doğrudan bağlanır.';

  @override
  String fromRegionList(String region) {
    return 'Önerilen: $region listesinde';
  }

  @override
  String get modeProxy => 'Proxy';

  @override
  String get connectionMode => 'Bağlantı modu';

  @override
  String get modeProxyHint =>
      'Yalnızca proxy ayarı yapılmış uygulamalar proxy\'den geçer.';

  @override
  String get modeSystemProxyHint =>
      'Windows ve çoğu uygulama proxy üzerinden geçer.';

  @override
  String get modeSystemProxyHintOther =>
      'Tarayıcılar ve çoğu uygulama proxy üzerinden geçer.';

  @override
  String get suggestedApps => 'Önerilen uygulamalar';

  @override
  String get showSystemApps => 'Sistem uygulamalarını göster';

  @override
  String suggestedAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count önerilen uygulama seçildi',
      one: '1 önerilen uygulama seçildi',
      zero: 'Önerilen uygulamalar zaten seçili',
    );
    return '$_temp0';
  }

  @override
  String get autoSection => 'Otomatik';

  @override
  String get locationsSection => 'Konumlar';

  @override
  String get dnsSummaryOk => 'Şifreli DNS çalışıyor';

  @override
  String dnsSummaryFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count alan adı çözümlenemedi',
      one: '1 alan adı çözümlenemedi',
    );
    return '$_temp0';
  }

  @override
  String dnsVia(String server) {
    return '$server üzerinden';
  }

  @override
  String dnsSummaryDiffers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Ağınızın DNS\'i $count alan adı için filtreleme adresi döndürdü. Bu uygulama bu yanıtları kullanmaz.',
      one: 'Ağınızın DNS\'i 1 alan adı için filtreleme adresi döndürdü. Bu uygulama o yanıtı kullanmaz.',
    );
    return '$_temp0';
  }

  @override
  String get dnsAnswer => 'Yanıt:';

  @override
  String get dnsNetworkAnswer => 'Ağ DNS\'i:';

  @override
  String get dnsFiltered => 'filtrelendi';

  @override
  String get rulesSyntaxTitle => 'Her satıra bir kural';

  @override
  String get ruleDomain => 'Site ve alt alan adları';

  @override
  String get ruleFull => 'Yalnızca bu alan adı';

  @override
  String get ruleKeyword => 'Bu kelimeyi içeren alan adları';

  @override
  String get ruleGeosite => 'Geo dosyalarında bir etiketteki siteler';

  @override
  String get ruleGeoip => 'Geo dosyalarında bir ülkenin IP adresleri';

  @override
  String get ruleIp => 'Bir IP adresi veya ağ';

  @override
  String get modeVpn => 'VPN';

  @override
  String get modeProxyOnly => 'Yalnızca proxy';

  @override
  String get noNetwork =>
      'İnternet bağlantısı yok. Wi-Fi\'yi veya mobil veriyi açın.';

  @override
  String get blockAds => 'Reklamları engelle';

  @override
  String systemProxyTakenBy(String address) {
    return 'Başka bir program sistem proxy\'sini $address olarak değiştirdi, bu yüzden trafik VPN\'den geçmiyor.';
  }

  @override
  String get systemProxyTakenOff =>
      'Başka bir program sistem proxy\'sini kapattı, bu yüzden trafik VPN\'den geçmiyor.';

  @override
  String get setSystemProxyAgain => 'Yeniden ayarla';

  @override
  String get modeTun => 'TUN';

  @override
  String modeTunHint(String os) {
    return 'Tüm $os trafiği VPN üzerinden geçer.';
  }

  @override
  String get osWindows => 'Windows';

  @override
  String get osLinux => 'Linux';

  @override
  String get osMacos => 'macOS';

  @override
  String get tunInstallWaiting =>
      'TUN hizmetini yüklemek için izin bekleniyor…';

  @override
  String get tunInstallCancelled =>
      'TUN modu bir kez yönetici izni gerektirir. İzin verilmedi, bu yüzden mod değişmedi.';

  @override
  String tunInstallFailed(String error) {
    return 'TUN hizmeti yüklenemedi: $error';
  }

  @override
  String get tunStarting => 'TUN modu açılıyor…';

  @override
  String get tunFailed => 'TUN modu açılamadı. Yeniden deneniyor…';

  @override
  String get tunLost =>
      'TUN modu beklenmedik şekilde kapandı. Yeniden deneniyor…';

  @override
  String get tunNotRunning => 'TUN hizmeti çalışmıyor. Yeniden deneniyor…';

  @override
  String get tunMissing => 'TUN hizmeti yüklü değil.';

  @override
  String get tunOutdated =>
      'TUN hizmeti bu uygulamadan eski. TUN modunu kullanmak için yeniden yükleyin.';

  @override
  String get tunAppOutdated =>
      'TUN hizmeti bu uygulamadan yeni. TUN modunu kullanmak için uygulamayı güncelleyin.';

  @override
  String get tunBusy =>
      'EvolithVPN\'in başka bir kopyası TUN modunu kullanıyor.';

  @override
  String get tunNoDriver =>
      'Sistemin TUN sürücüsü kullanılamıyor. Bilgisayarı yeniden başlatıp tekrar deneyin.';

  @override
  String get tunInstall => 'Yükle';

  @override
  String get tunInstallAgain => 'Yeniden yükle';

  @override
  String get trayTunMode => 'TUN modu (tüm uygulamalar)';

  @override
  String get removeTunService => 'TUN hizmetini kaldır';

  @override
  String get removeTunServiceHint =>
      'TUN modunun kullandığı sistem hizmetini kaldırır. TUN yeniden seçildiğinde yeniden yüklenir.';

  @override
  String get tunServiceRemoved => 'TUN hizmeti kaldırıldı.';

  @override
  String get tunInstallPrompt =>
      'EvolithVPN, TUN modu için hizmeti yüklemek istiyor.';

  @override
  String get tunRemovePrompt =>
      'EvolithVPN, TUN modunun hizmetini kaldırmak istiyor.';

  @override
  String tunRemoveFailed(String error) {
    return 'TUN hizmeti kaldırılamadı: $error';
  }

  @override
  String get sectionTun => 'TUN ayarları';

  @override
  String get tunPrograms => 'VPN\'i atlayan programlar';

  @override
  String get tunProgramsHint =>
      'Evolith üzerinden değil, doğrudan bağlanırlar. Yalnızca VPN olmadan çalışan programlar için.';

  @override
  String get tunProgramsEmpty => 'Henüz program yok.';

  @override
  String get addProgram => 'Program ekle';

  @override
  String get programFiles => 'Programlar';

  @override
  String get tunProgramAll => 'Tüm trafik';

  @override
  String get tunProgramAllHint => 'Programın tamamı doğrudan bağlanır.';

  @override
  String get tunProgramUdp => 'Yalnızca UDP';

  @override
  String get tunProgramUdpHint =>
      'Yalnızca UDP\'si doğrudan bağlanır; geri kalanı VPN\'den geçer.';

  @override
  String get udpNoticeSetting => 'Engellenen UDP bildirimi';

  @override
  String udpNoticeBody(String program) {
    return '$program programının UDP trafiği VPN\'den geçmez.';
  }

  @override
  String get dontShowAgain => 'Bir daha gösterme';

  @override
  String get addRunningProgram => 'Çalışan programlardan';

  @override
  String get addProgramFile => 'Dosya seç…';

  @override
  String get addProgramName => 'Ad yaz…';

  @override
  String get programNameHint =>
      'Programın dosya adı, ör. steam.exe; * herhangi bir metin demektir (steam*, Steam\'in tüm programlarıdır).';

  @override
  String get runningProgramsEmpty => 'Çalışan başka program yok.';

  @override
  String get tabLog => 'Günlük';

  @override
  String get tabConnections => 'Bağlantılar';

  @override
  String get connectionsEmpty => 'Henüz bağlantı yok.';

  @override
  String connectionsOpen(int count) {
    return '$count açık';
  }

  @override
  String get connTime => 'Zaman';

  @override
  String get connRoute => 'Kural';

  @override
  String get connDestination => 'Hedef';

  @override
  String get connInbound => 'Giriş';

  @override
  String get connProtocol => 'Protokol';

  @override
  String get connColumns => 'Sütunlar';

  @override
  String get connTraffic => 'Trafik';

  @override
  String get connDuration => 'Süre';

  @override
  String get connRouteVpn => 'Proxy';

  @override
  String get connRouteDirect => 'Doğrudan';

  @override
  String get connRouteBlocked => 'Engellendi';

  @override
  String get connRoutePort => 'Port reddedildi';

  @override
  String get connRouteFailed => 'Başarısız';

  @override
  String get testRelay => 'Röle sağlığını test et';

  @override
  String get relayTestTitle => 'Röle sağlık testi';

  @override
  String get relayTestHint =>
      'Yalnızca röle kontrol edilir. Evolith isteği veya hesap bilgisi gönderilmez.';

  @override
  String get relayTestPassed => 'Röle hazır';

  @override
  String get relayTestFailed => 'Rölenin sağlığı doğrulanamadı';

  @override
  String get relayTestCopy => 'Raporu kopyala';

  @override
  String get relayTestInterrupted => 'Test, tam sonuç alınmadan sona erdi.';

  @override
  String get accountsGuideUnlimited =>
      'Firefox hesaplarında şu anda sınırsız veri var.';

  @override
  String get delayFromLastTest => 'Önceki testten';

  @override
  String get settingsNoMatch => 'Sonuç yok';

  @override
  String get dataUsage => 'Veri kullanımı';

  @override
  String get usageToday => 'Bugün';

  @override
  String get usageYesterday => 'Dün';

  @override
  String get usageNone => 'Henüz kullanım yok.';

  @override
  String get usageDown => 'İndirme';

  @override
  String get usageUp => 'Yükleme';

  @override
  String get usageVpn => 'VPN trafiği';

  @override
  String get usageDirect => 'Doğrudan trafik';

  @override
  String get usageReset => 'Veri kullanımını sıfırla';

  @override
  String get usageResetTitle => 'Veri kullanımını sıfırla';

  @override
  String get usageResetBody =>
      'Tüm günlerin kullanım istatistikleri silinecek ve bu geri alınamaz.';

  @override
  String get usageResetConfirm => 'Sıfırla';

  @override
  String get usageTotal => 'Toplam';

  @override
  String get usageAll => 'Tümü';

  @override
  String get usageWeek => 'Son 7 gün';

  @override
  String get usageMonth => 'Son 30 gün';

  @override
  String usagePage(int page, int pages) {
    return 'Sayfa $page / $pages';
  }

  @override
  String get usageNewer => 'Daha yeni günler';

  @override
  String get usageOlder => 'Daha eski günler';

  @override
  String delayProgress(int done, int total) {
    return '$total konumdan $done tanesi test edildi';
  }

  @override
  String get stopDelayTest => 'Durdur';

  @override
  String get tlsFragmentAuto => 'Otomatik';

  @override
  String get tlsFragmentAutoHint =>
      'Normal bağlantı kurulamazsa diğer yöntemleri dener.';

  @override
  String get showAppModeSwitch => 'Hızlı VPN modu değiştirme';

  @override
  String get autostartShowsWindow => 'Uygulama penceresini göster';

  @override
  String get monthlyData => 'Veri';

  @override
  String get appClipboardImport => 'Panodan içe aktar';

  @override
  String get appClipboardExport => 'Panoya aktar';

  @override
  String get appClipboardUnavailable => 'Panoya erişilemedi.';

  @override
  String get appClipboardNoMatches =>
      'Panodaki paket adlarıyla eşleşen yüklü uygulama yok.';

  @override
  String get appClipboardMerge => 'Birleştir';

  @override
  String get appClipboardReplace => 'Değiştir';

  @override
  String appClipboardImportPrompt(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count yüklü uygulama eşleşti. Eşleşmeler mevcut seçime eklensin mi, yoksa seçimin yerini mi alsın?',
    );
    return '$_temp0';
  }

  @override
  String appClipboardImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count uygulama içe aktarıldı.',
    );
    return '$_temp0';
  }

  @override
  String appClipboardExported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count paket adı kopyalandı.',
    );
    return '$_temp0';
  }

  @override
  String get modeAllApps => 'Tüm uygulamalar';

  @override
  String get modeAllAppsHint => 'Tüm uygulamalar VPN üzerinden geçer';

  @override
  String get modeSelectedApps => 'Seçili uygulamalar';

  @override
  String get modeSelectedAppsHint => 'Yalnızca seçili uygulamalar';

  @override
  String selectedAppsCount(String count) {
    return 'Seçili uygulamalar  $count';
  }

  @override
  String get allTrafficThroughVpn =>
      'Telefonun tüm trafiği VPN üzerinden geçer.';

  @override
  String get warp => 'WARP';

  @override
  String get warpHint =>
      'Ağınız Evolith\'yı engellediğinde bağlantı Cloudflare\'in WARP\'ı üzerinden geçer.';

  @override
  String get warpUnavailable => 'WARP bu sürümde yok.';

  @override
  String get warpServer => 'WARP sunucusu';

  @override
  String get warpSitesSee => 'Sitelerin gördüğü';

  @override
  String get warpLog => 'WARP günlüğü';

  @override
  String get warpHelped => 'WARP ile bağlandı';

  @override
  String get warpNetwork => 'Ağınız';

  @override
  String get warpTest => 'WARP\'ı test et';

  @override
  String get warpTesting => 'Test ediliyor…';

  @override
  String get warpTestFailed => 'Çalışmadı';

  @override
  String get connRouteWarp => 'WARP';

  @override
  String get warpExit => 'WARP\'ın kendi çıkışı';

  @override
  String get warpLogCopy => 'Günlüğü kopyala';

  @override
  String get warpLogClear => 'Günlüğü temizle';

  @override
  String get warpPath => 'Bağlantı yolu';

  @override
  String get warpOnlyWarnTitle => 'Yalnızca WARP kullanılsın mı?';

  @override
  String get warpOnlyWarn =>
      'Evolith kullanılmayacak ve tüm bağlantılar WARP üzerinden gidecek. Emin misiniz?';

  @override
  String get warpOnlyConfirm => 'Aç';

  @override
  String get failWarp => 'WARP bağlanmak için bir yol arıyor. Lütfen bekleyin.';

  @override
  String get upstreamProxyTest => 'Test et';

  @override
  String get upstreamProxyWorks => 'Proxy çalışıyor';

  @override
  String get upstreamProxyNoAnswer =>
      'Bu proxy üzerinden yanıt gelmedi. Adresi, portu ve giriş bilgilerini kontrol edin.';

  @override
  String get warpMode => 'WARP modu';

  @override
  String get warpModeAuto => 'Otomatik';

  @override
  String get warpModeAutoHint =>
      'Önce Evolith\'ya doğrudan bağlanır, olmazsa WARP üzerinden.';

  @override
  String get warpModeAlways => 'Her zaman WARP üzerinden';

  @override
  String get warpModeAlwaysHint =>
      'Evolith\'ya bağlantı her zaman WARP üzerinden geçer.';

  @override
  String get warpModeOnly => 'Yalnızca WARP';

  @override
  String get warpModeOnlyHint =>
      'Evolith atlanır ve her şey WARP üzerinden gider.';

  @override
  String get warpModeOff => 'Kapalı';

  @override
  String get warpModeOffHint => 'WARP kullanılmaz.';

  @override
  String get failWarpGaveUp => 'WARP bağlanamadı. Tekrar deneyin.';

  @override
  String get engineEvolith => 'Evolith';

  @override
  String get engineElectron => 'Electron';

  @override
  String get switchEngineTitle => 'Bağlantı modu değiştirilsin mi?';

  @override
  String switchEngineBody(String current, String next) {
    return 'Şu anda $current üzerinden bağlısınız. $current bağlantısını kesip $next ile bağlanmak ister misiniz?';
  }

  @override
  String get switchEngineConfirm => 'Değiştir ve Bağlan';

  @override
  String get generalElectronSettings => 'Genel Electron Ayarları';

  @override
  String get electronAccountTitle => 'Hesap';

  @override
  String get electronSettingsGroup => 'Electron (WARP MASQUE)';

  @override
  String get splitTunneling => 'Bölünmüş Tünelleme';

  @override
  String get splitTunnelingHint =>
      'VPN\'i atlayacak uygulama ve web sitelerini seçin';

  @override
  String get splitAppsTab => 'Uygulamalar';

  @override
  String get splitWebsitesTab => 'Web Siteleri';

  @override
  String get addWebsite => 'Web sitesi ekle';

  @override
  String get addWebsiteHint => 'example.com';

  @override
  String get noWebsitesBypassed => 'Henüz hariç tutulan site yok';

  @override
  String get infoChannel => 'Bilgi kanalı';

  @override
  String get joinChannel => 'Kanala katıl';

  @override
  String get navTools => 'Araçlar';

  @override
  String get connectionToolsTitle => 'Bağlantı Araçları';

  @override
  String get connectionToolsSubtitle =>
      'Bağlantınızı yönetmek ve optimize etmek için gelişmiş araçlar';

  @override
  String get hotspotSharingTitle => 'Hotspot Paylaşımı';

  @override
  String get hotspotSharingDesc =>
      'VPN bağlantınızı telefonunuzun hotspot\'una bağlı cihazlarla paylaşın';

  @override
  String get multiLinkTitle => 'NexaNet Mergeing';

  @override
  String get multiLinkDesc =>
      'Trafiği dağıtmak için birden fazla internet bağlantısını akıllıca birleştirin';

  @override
  String get moreSettings => 'Daha fazla ayar';

  @override
  String get toolsStatusInactive => 'Etkin değil';

  @override
  String get toolsStatusChecking => 'Ağlar kontrol ediliyor';

  @override
  String get toolsStatusPreparing => 'Hazırlanıyor';

  @override
  String get toolsStatusActive => 'Etkin';

  @override
  String get toolsStatusRunning => 'Çalışıyor';

  @override
  String get toolsStatusError => 'Hata';

  @override
  String get hotspotOffTitle => 'Önce Hotspot\'u Açın';

  @override
  String get hotspotOffBody =>
      'Hotspot paylaşımını kullanmak için önce sistem ayarlarından cihaz hotspot\'unu açın.';

  @override
  String get hotspotOffGuide => 'Hotspot Ayarları';

  @override
  String get understood => 'Anladım';

  @override
  String get vpnRequiredTitle => 'VPN Bağlı Değil';

  @override
  String get vpnRequiredBody =>
      'VPN bağlantınızı paylaşmak için önce bir Evolith sunucusuna bağlanın.';

  @override
  String get goToHome => 'Ana Sayfaya Git';

  @override
  String get disableMultiLinkTitle => 'Önce NexaNet Mergeing\'i Kapatın';

  @override
  String get disableMultiLinkBody =>
      'NexaNet Mergeing şu anda etkin ve yalnızca Evolith motoru ile çalışır. Electron için önce kapatın.';

  @override
  String get goToMultiLinkSettings => 'NexaNet Mergeing Ayarları';

  @override
  String get multiLinkEvolithOnlyTitle => 'Evolith ile Uyumlu';

  @override
  String get multiLinkEvolithOnlyBody =>
      'NexaNet Mergeing\'i kullanmak için önce bağlantı motorunu Evolith\'e geçirin.';

  @override
  String get multiLinkSecondNetTitle => 'İkinci Ağ Bulunamadı';

  @override
  String get multiLinkSecondNetBody =>
      'NexaNet Mergeing en az iki kullanılabilir internet bağlantısı gerektirir (örn. Wi-Fi + Mobil Veri).';

  @override
  String get hotspotProxySettings => 'Proxy Ayarları';

  @override
  String get hotspotSecuritySettings => 'Güvenlik ve Kimlik Doğrulama';

  @override
  String get hotspotClients => 'Bağlı Cihazlar';

  @override
  String get hotspotNoClients => 'Bağlı aktif proxy istemcisi yok';

  @override
  String get hotspotBehavior => 'Servis Davranışı';

  @override
  String get hotspotAutoStopVpn => 'VPN kesildiğinde otomatik durdur';

  @override
  String get hotspotAutoStopHotspot => 'Hotspot kapandığında otomatik durdur';

  @override
  String get hotspotManualProxyNote =>
      'Root\'suz mod: hedef cihazda aşağıdaki proxy IP ve portunu yapılandırın.';

  @override
  String get hotspotSocksPort => 'SOCKS5 Portu';

  @override
  String get hotspotHttpPort => 'HTTP CONNECT Portu';

  @override
  String get hotspotAuthToggle => 'Kullanıcı adı ve şifre iste';

  @override
  String get hotspotRandomCreds => 'Rastgele oluştur';

  @override
  String get hotspotCopyInfo => 'Bağlantı bilgisini kopyala';

  @override
  String get hotspotCopied => 'Bağlantı bilgisi kopyalandı';

  @override
  String get multiLinkNetworks => 'Kullanılabilir Ağlar';

  @override
  String get multiLinkMode => 'Dağıtım Modu';

  @override
  String get multiLinkModeSmart => 'Akıllı';

  @override
  String get multiLinkModeSmartHint =>
      'Yeni bağlantıları anlık gecikme ve hat sağlığına göre dağıtır';

  @override
  String get multiLinkModeBalanced => 'Dengeli';

  @override
  String get multiLinkModeBalancedHint =>
      'Bağlantıları seçili ağlara eşit şekilde dağıtır';

  @override
  String get multiLinkModePriority => 'Öncelik';

  @override
  String get multiLinkModePriorityHint =>
      'Birincil ağı kullanır ve kesilirse otomatik yedek ağa geçer';

  @override
  String get multiLinkMobileData => 'Mobil Veri Yönetimi';

  @override
  String get multiLinkUseMobileData => 'NexaNet Mergeing\'de Mobil Veri Kullan';

  @override
  String get multiLinkMobileLimit => 'Mobil veri sınırı (MB, 0 = sınırsız)';

  @override
  String get multiLinkPerConnectionNote =>
      'NexaNet Mergeing bağımsız paralel bağlantıları aktif hatlara dağıtır.';

  @override
  String get pressBackAgainToExit => 'Çıkmak için tekrar geri tuşuna basın';

  @override
  String get userAccountSection => 'Kullanıcı Hesabı';

  @override
  String get accountCardTitle => 'Hesap';

  @override
  String get setTokenLabel => 'Token Gir';

  @override
  String get buyTokenLabel => 'Token Satın Al';

  @override
  String get changeTokenLabel => 'Token Değiştir';

  @override
  String get tokenIdLabel => 'Token ID';

  @override
  String get remainingTimeLabel => 'Kalan Süre';

  @override
  String get timeLabel => 'Süre';

  @override
  String get daysUnit => 'Gün';

  @override
  String get unlimitedLabel => 'Sınırsız';

  @override
  String get proUpgradeTitle => 'Pro Abonelik Gerekli';

  @override
  String get proUpgradeBody =>
      'Tüm premium sunucuları, Electron modunu ve NexaNet Mergeing\'i açmak için Ayarlar\'dan Pro token etkinleştirin.';

  @override
  String get goToSettingsLabel => 'Ayarlara Git';

  @override
  String get modeViewOnlyNotice =>
      'Bu bağlantı modu yönetici tarafından yalnızca görüntüleme olarak ayarlandı.';

  @override
  String get setTokenIdTitle => 'Token ID Girin';

  @override
  String get submitLabel => 'Gönder';

  @override
  String get changeTokenConfirmTitle => 'Token Değiştirilsin mi?';

  @override
  String get changeTokenConfirmBody =>
      'Etkin token\'ınızı değiştirmek istediğinizden emin misiniz?';

  @override
  String get confirmLabel => 'Onayla';

  @override
  String get tokenNotFoundError =>
      'İstenen Token Bulunamadı / Token Kodunu Kontrol Edin';

  @override
  String get tokenExpiredError => 'Bu Token\'ın Süresi Doldu';

  @override
  String get tokenDisabledError => 'Bu Token Devre Dışı Bırakıldı';

  @override
  String get tokenNetworkError =>
      'Bağlantı hatası — internetinizi kontrol edip tekrar deneyin';

  @override
  String get chooseLanguageTitle => 'Dil Seçin';

  @override
  String get chooseLanguageSubtitle =>
      'Evolith VPN için tercih ettiğiniz dili seçin';

  @override
  String get hotspotIpLabel => 'Hotspot IP';

  @override
  String get hotspotUsernameLabel => 'Kullanıcı adı';

  @override
  String get hotspotPasswordLabel => 'Şifre';

  @override
  String get blockLabel => 'Engelle';

  @override
  String get unblockLabel => 'Engeli Kaldır';

  @override
  String get multiLinkDualSimTitle => 'Çift SIM Verisi Kullan (SIM 1 & SIM 2)';

  @override
  String get multiLinkDualSimDesc =>
      'Desteklendiğinde hem SIM 1 hem SIM 2\'yi Wi-Fi ile birlikte aktif tut';

  @override
  String get multiLinkAutoFailoverTitle => 'Otomatik Yedekleme (Failover)';

  @override
  String get multiLinkAutoFailoverDesc =>
      'Kesilen veya arızalanan yollardan otomatik olarak yönlendir';

  @override
  String get multiLinkAutoRecoveryTitle => 'Otomatik Ağ Kurtarma';

  @override
  String get multiLinkAutoRecoveryDesc =>
      'Bekleme süresinden sonra kurtarılan ağları yeniden dahil et';

  @override
  String get dualSimDsdaTitle => 'Çift SIM DSDA Etkin';

  @override
  String get dualSimDsdaDesc =>
      'Wi-Fi ile birlikte SIM 1 + SIM 2 üzerinden eşzamanlı mobil veri desteklenir.';

  @override
  String get dualSimDsdsTitle => 'Çift SIM DSDS Donanımı';

  @override
  String get dualSimDsdsDesc =>
      'Cihaz donanımı Wi-Fi yanında aynı anda 1 aktif mobil veri SIM\'i destekler.';

  @override
  String get singleSimMultiPathTitle => 'Tek SIM / Standart Çoklu Yol';

  @override
  String get singleSimMultiPathDesc =>
      'Wi-Fi ve aktif Mobil Veri her ikisi de açıkken eşzamanlı çalışabilir.';
}
