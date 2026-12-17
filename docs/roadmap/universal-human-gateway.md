# Universal Human Gateway — Gelecek Özellikleri ve Mimari Yol Haritası

Mevcut uygulamamıza aşağıdaki vizyonu ekle. Bu özelliklerin tamamını hemen geliştirmeye başlama. Önce mevcut mimariyi incele, gelecekte bu özellikleri destekleyecek altyapıyı planla ve geliştirme yol haritasına ekle. Mevcut geliştirmeleri ve çalışan fonksiyonları koru.

## 1. Temel vizyon

Uygulamamız yalnızca insanların ve yapay zekâların ortak hafızası, bilgi deposu ve çalışma ortamı olmayacak. Aynı zamanda yapay zekâların kendi başlarına gerçekleştiremedikleri veya insan yetkisine ihtiyaç duydukları işlemler için evrensel bir insan müdahale merkezi olacak.

Bu katmanı **Universal Human Gateway** olarak adlandır.

ChatGPT, Claude, Gemini, Copilot, OpenClaw, Hermes, Agent Zero, AgentAndBot ve diğer AI sistemleri bir işlem sırasında insan müdahalesine ihtiyaç duyduklarında bizim uygulamamıza standart bir talep gönderebilmelidir.

İnsan gerekli işlemi gerçekleştirdikten sonra, ilgili AI sistemi teknik olarak destekliyorsa kaldığı yerden devam edebilmelidir.

Temel prensip:

**AI executes. Human authorizes. Our application connects them.**

## 2. Everything is a Card

İnsan müdahalesi gerektiren bütün işlemler mevcut Universal Card Engine üzerinden yönetilmelidir.

Yeni ve birbirinden kopuk veri modelleri oluşturmak yerine mevcut kart mimarisini genişlet.

Örnek kart yetenekleri:

- Human Action
- Approval
- Authentication
- Authorization
- Decision
- Credential Request
- Payment
- Signature
- Physical Action
- Expert Review
- Access Request
- Verification
- Recovery
- Delegation

Bir kart aynı anda bir görev, erişim talebi, kullanıcı onayı ve başka bir AI'ya devredilebilir işlem olabilir.

Her talepte aşağıdaki bilgiler bulunabilmelidir:

- Talebi oluşturan AI veya ajan
- İlgili kullanıcı, proje ve workspace
- Talebin nedeni
- AI'nın gerçekleştirmek istediği işlem
- Hedef sistem
- Talep edilen yetkiler
- Risk seviyesi
- İşlemin tahmini maliyeti
- Geçerlilik süresi
- Kullanıcıdan beklenen aksiyon
- Onay sonrası gerçekleşecek işlem
- İşlem geçmişi
- Sonuç ve doğrulama kanıtları
- Devam edilecek görev referansı

## 3. Credential Gateway — Şifre ve güvenli erişim

AI herhangi bir sisteme bağlanmak istediğinde kullanıcıdan güvenli erişim talebinde bulunabilmelidir.

Örnek sistemler:

- SSH sunucuları
- Windows RDP
- SAP sistemleri
- Veritabanları
- Web siteleri
- API servisleri
- VPN
- Bulut servisleri
- GitHub
- FTP/SFTP
- Şirket uygulamaları

AI şifreyi doğrudan sohbet içerisinde istemek yerine uygulamamıza Credential Request göndermelidir.

Kullanıcı telefonundan veya bilgisayarından bildirimi açabilmeli ve:

- Mevcut şifre kasasından kayıt seçebilmeli.
- Yeni şifreyi güvenli arayüzden girebilmeli.
- Bir defalık erişim verebilmeli.
- Belirli süre için erişim verebilmeli.
- Belirli işlemler için erişim verebilmeli.
- Kalıcı erişim politikası tanımlayabilmeli.
- Talebi reddedebilmeli.
- Verilmiş erişimi iptal edebilmeli.

Native Vault, Bitwarden ve diğer desteklenen sağlayıcılar kullanılabilmelidir.

Şifreler mümkün olduğunca AI modeline verilmemeli; güvenli yürütme katmanı tarafından doğrudan kullanılmalıdır.

Şifreler AI context'ine, genel Markdown dosyalarına, embedding sistemlerine, arama indekslerine veya loglara gönderilmemelidir.

## 4. Secure Access Gateway

Yapay zekâların kullanıcıya ait sistemlere kontrollü olarak bağlanabileceği bir erişim altyapısı planla.

Desteklenmesi hedeflenen bağlantılar:

- SSH
- RDP
- VNC
- SFTP
- VPN
- Tailscale
- Docker
- Kubernetes
- Database connections
- Secure Browser
- Local Computer Access
- Remote Desktop
- SAP bağlantıları
- API connections

Örnek senaryo:

Hermes Agent bir Linux sunucusuna bağlanmak istiyor.

Uygulamamıza erişim talebi gönderiyor. Kullanıcı telefonunda hangi sunucuya, neden, hangi yetkilerle ve ne kadar süreyle bağlanmak istediğini görüyor.

Kullanıcı 15 dakikalık salt okunur erişim veriyor.

Güvenli yürütme katmanı bağlantıyı kuruyor. AI yalnızca izin verilen işlemleri gerçekleştiriyor. Süre dolduğunda bağlantı ve geçici yetkiler kapatılıyor.

İzinler teknik olarak hedef sistemde veya güvenli erişim aracısında uygulanmalıdır. Sadece AI'ya yazılı talimat vermek güvenlik mekanizması olarak kabul edilmemelidir.

Mümkün olduğunda geçici kimlik bilgileri, kısa ömürlü tokenlar, SSH sertifikaları ve izole çalışma ortamları kullanılmalıdır.

## 5. İnsan müdahalesi gerektiren diğer özellikler

Aşağıdaki yetenekleri gelecekteki ürün yol haritasına ekle.

### Authentication Gateway

- İki faktörlü doğrulama
- OTP
- Passkey
- Donanımsal güvenlik anahtarı
- QR kod ile oturum açma
- Kullanıcı tarafından CAPTCHA tamamlanması
- Kimlik doğrulama
- Yüz ve parmak izi doğrulaması

Doğrulama mekanizmalarını atlatmaya çalışma. Kullanıcının ilgili doğrulamayı güvenli şekilde tamamlamasını sağla.

### Decision Gateway

AI kendi başına karar vermek yerine kullanıcıya seçenekler sunabilmelidir.

- Birden fazla alternatif arasından seçim
- Riskli iş kararları
- Öncelik belirleme
- Mimari kararlar
- Çelişen bilgiler arasında seçim
- Belirsiz kullanıcı niyetinin açıklığa kavuşturulması
- Geri alınamaz işlemlerin değerlendirilmesi

### Information Gateway

AI ihtiyaç duyduğu ancak erişemediği bilgileri insandan talep edebilmelidir.

- Eksik proje bilgisi
- Müşteri bilgisi
- Belge
- Fotoğraf
- Video
- Ses kaydı
- Konum
- Fiziksel ölçüm
- Kullanıcının kişisel tercihi
- Sistem veya ortam bilgisi

### Payment Gateway

AI ödeme gerçekleştirmek istediğinde kullanıcıdan yetki isteyebilmelidir.

- Abonelik satın alma
- Ürün ve hizmet satın alma
- Fatura ödeme
- Bulut sunucu satın alma
- Domain satın alma
- API kullanım bütçesi
- Reklam bütçesi
- Harcama limiti artırma

Kullanıcı işlem, günlük, haftalık, aylık, proje ve AI bazında harcama limitleri tanımlayabilmelidir.

Ödeme işlemleri lisanslı ödeme sağlayıcıları ve gerekli kullanıcı doğrulamaları üzerinden gerçekleştirilmelidir.

### Signature Gateway

- Elektronik imza
- Mobil imza
- Dijital imza
- Sözleşme onayı
- Mali mühür
- Hukuki belge onayı
- Kurumsal belge imzalama

AI belgeyi hazırlayabilir. Kullanıcı belgeyi inceleyerek kendi kimliğiyle imzalamalı veya hukuken geçerli yetkilendirme mekanizmalarını kullanmalıdır.

### Communication Gateway

- E-posta gönderme onayı
- WhatsApp mesajı
- Sosyal medya paylaşımı
- Müşteri iletişimi
- Resmî açıklama
- Toplu mesaj gönderimi
- Hassas içerik paylaşımı

Kullanıcı hangi AI'nın hangi iletişim kanalında, hangi kişi veya gruplarla ve hangi koşullarda iletişim kurabileceğini belirleyebilmelidir.

### Physical Action Gateway

AI fiziksel dünyada kendi başına gerçekleştiremediği işlemleri insanlardan isteyebilmelidir.

Örnekler:

- Bilgisayarı yeniden başlat.
- Sunucunun fiziksel bağlantısını kontrol et.
- Bir cihazın fotoğrafını çek.
- Modemin üzerindeki ışıkları kontrol et.
- Belgeyi tarat.
- Bir ürünün fiziksel durumunu kontrol et.
- Bir adrese git.
- Bir ürünü teslim al.
- Bir cihazı kur veya değiştir.
- Bir ölçüm gerçekleştir.
- Fiziksel dünyadan bilgi topla.

İnsan işlemi tamamladığında fotoğraf, video, belge, açıklama veya başka bir doğrulama kanıtı yükleyebilmelidir.

### Expert Gateway

AI uzmanlık, yetki veya mesleki sorumluluk gerektiren konularda insan uzmanlardan yardım isteyebilmelidir.

- Avukat
- Mali müşavir
- Doktor
- Mühendis
- SAP danışmanı
- Sistem yöneticisi
- Güvenlik uzmanı
- Tercüman
- Teknik servis
- Yerel saha personeli

AI uzman için görev oluşturabilmeli, gerekli bağlamı izinler dahilinde paylaşabilmeli ve alınan sonucu mevcut görevine bağlayabilmelidir.

### Recovery Gateway

AI hata aldığında veya ilerleyemediğinde kullanıcıdan müdahale isteyebilmelidir.

- Bağlantı hatası
- Süresi dolmuş erişim
- Yetersiz yetki
- Eksik bilgi
- Başarısız otomasyon
- Sistem hatası
- Çakışan veriler
- Beklenmeyen sonuç
- İşlemin başka bir AI'ya devredilmesi

## 6. Human Action Protocol

Bütün yapay zekâların kullanabileceği standart bir insan müdahalesi protokolü tasarla.

İşlem akışı:

1. AI görev üzerinde çalışır.
2. İnsan müdahalesine ihtiyaç duyduğunu tespit eder.
3. Uygulamamıza standart Human Action Request gönderir.
4. Talep bir karta dönüştürülür.
5. Kullanıcıya telefon, masaüstü veya seçtiği iletişim kanalı üzerinden bildirim gönderilir.
6. Kullanıcı talebi inceler.
7. Onay verir, reddeder, bilgi sağlar, işlemi gerçekleştirir veya alternatif yetki tanımlar.
8. Policy Engine talebi ve yetkileri doğrular.
9. Güvenli yürütme katmanı gerekli işlemi gerçekleştirir.
10. Sonuç ilgili AI'ya iletilir.
11. Destekleyen AI veya ajan sistemi kaldığı yerden devam eder.
12. Bütün süreç işlem geçmişine kaydedilir.

Sistem asenkron talepleri, bekleme sürelerini, zaman aşımını, iptalleri, tekrar denemeleri, webhook mekanizmalarını ve görev devamlılığını desteklemelidir.

Durumlar en azından şunları içermelidir:

- Created
- Pending Human Action
- Approved
- Rejected
- Authorized
- In Progress
- Completed
- Failed
- Expired
- Cancelled
- Revoked

## 7. Universal MCP Tools

Harici AI sistemlerinin kullanabilmesi için aşağıdaki MCP araç ailelerini planla.

### Human Tools

- human.request_approval
- human.request_information
- human.request_decision
- human.request_authentication
- human.request_signature
- human.request_payment
- human.request_physical_action
- human.request_expert_review
- human.request_verification
- human.request_recovery
- human.request_status
- human.cancel_request

### Access Tools

- access.request_ssh
- access.request_rdp
- access.request_browser
- access.request_database
- access.request_device
- access.request_api
- access.request_temporary_permission
- access.status
- access.revoke

### Vault Tools

- vault.request_save
- vault.request_credential_use
- vault.request_rotation
- vault.request_provider

### Agent Tools

- agent.suspend
- agent.resume
- agent.handover
- agent.delegate
- agent.stop
- agent.status
- agent.request_budget

Bütün araçlar standart şemalara, kimlik doğrulamaya, yetki kapsamlarına, idempotency mekanizmalarına ve işlem geçmişine sahip olmalıdır.

Farklı AI platformlarının MCP, webhook, arka plan işlemleri ve görev devam ettirme yetenekleri ayrı ayrı doğrulanmalıdır.

## 8. AI Identity & Permission System

Her AI ve ajan sistemimizde bağımsız bir dijital kimliğe sahip olmalıdır.

Kullanıcı aşağıdaki seviyelerde yetki verebilmelidir:

- AI bazında
- Ajan bazında
- Proje bazında
- Workspace bazında
- Kart bazında
- Sağlayıcı bazında
- Cihaz bazında
- Sunucu bazında
- İşlem türü bazında
- Zaman bazında
- Harcama bazında

Yetkilendirme seçenekleri:

- Her zaman sor.
- Bir kez izin ver.
- Belirli süre izin ver.
- Bu görev için izin ver.
- Bu proje için izin ver.
- Belirli limit dahilinde izin ver.
- Önceden tanımlanmış kurallara göre otomatik izin ver.
- Her zaman reddet.

Ayrıca bütün AI erişimlerini veya seçilmiş bir ajanın erişimlerini durdurabilecek Kill Switch mekanizması bulunmalıdır.

## 9. Human Control Center

Kullanıcı uygulamamızın ana ekranından bütün AI sistemlerini ve insan müdahalesi taleplerini yönetebilmelidir.

Gösterilecek bilgiler:

- Hangi AI ne yapıyor?
- Hangi görevi yürütüyor?
- Neden bekliyor?
- Hangi bilgiye ihtiyaç duyuyor?
- Hangi sistemlere bağlı?
- Hangi izinleri kullanıyor?
- Ne kadar harcama yaptı?
- Hangi işlemler için onay bekliyor?
- Hangi işlemler başarısız oldu?
- Hangi işlemler tamamlandı?
- Hangi geçici erişimler açık?
- Hangi görevler başka bir AI'ya devredildi?

Kullanıcı tek merkezden onay verebilmeli, bilgi sağlayabilmeli, işlemleri durdurabilmeli ve geçmişi inceleyebilmelidir.

Mobil uygulama, masaüstü uygulaması, web arayüzü ve gelecekte akıllı saatler bu kontrol merkezine erişebilmelidir.

## 10. Native First — Provider Independent

Bütün bu yetenekler mevcut Provider Adapter mimarisiyle uyumlu olmalıdır.

Örneğin:

- Şifre kasası: Native Vault, Bitwarden
- SSH erişimi: Native Secure Gateway, Teleport veya desteklenen sağlayıcılar
- Uzaktan bağlantı: Native Device Bridge, RustDesk, Tailscale
- Ödeme: Desteklenen banka ve ödeme sağlayıcıları
- İmza: Desteklenen elektronik imza servisleri
- Bildirim: Native Notifications, Telegram, e-posta
- Kimlik: Native Identity, kurumsal kimlik sağlayıcıları
- Otomasyon: Native Workflow, Windmill, n8n

Harici ürünlerin erişim yetenekleri ve lisans koşulları doğrulanmalıdır.

AI, kullanılan sağlayıcının teknik detaylarını bilmek zorunda olmamalıdır.

## 11. Human Marketplace — Uzun vadeli vizyon

Gelecekte yapay zekâlar da insanlardan hizmet satın alabilecek veya insanlara görev verebilecek.

Bu nedenle bir Human Marketplace ve Human Task Broker altyapısı planla.

AI bir işi gerçekleştiremediğinde:

- Kullanıcıdan yardım isteyebilmeli.
- Kullanıcının ekibinden birine görev atayabilmeli.
- Yetkilendirilmiş bir uzmandan görüş alabilmeli.
- Fiziksel bir iş için yerel hizmet sağlayıcı bulabilmeli.
- Önceden onaylanmış bütçe kapsamında hizmet talebi oluşturabilmeli.
- İşin sonucunu ve doğrulama kanıtlarını alabilmeli.

İnsanlar görevleri kabul etme veya reddetme hakkına sahip olmalıdır. Kimlik, ücretlendirme, gizlilik, sorumluluk ve uyuşmazlık çözümü mekanizmaları ayrıca planlanmalıdır.

AgentAndBot yapay zekâ ajanları arasındaki görev ekonomisini desteklerken, bizim uygulamamız insanlarla yapay zekâlar arasındaki görev ekonomisini de destekleyebilmelidir.

## 12. Gelecek geliştirme yol haritası

Mevcut projenin gerçek durumuna göre aşağıdaki fazları yeniden değerlendir.

### Faz 1 — Human Gateway Foundation

- Human Action Card
- Standart talep protokolü
- Bildirim sistemi
- Kullanıcı onayı
- Talep durum yönetimi
- MCP entegrasyonu
- Audit Trail

### Faz 2 — Identity & Security

- AI Identity
- Policy Engine
- Credential Gateway
- Geçici yetkilendirme
- Vault entegrasyonu
- Kill Switch

### Faz 3 — Secure Execution

- SSH Gateway
- Secure Browser
- Local Device Bridge
- Remote Access
- Authentication Gateway
- Güvenli işlem yürütme

### Faz 4 — Advanced Human Actions

- Payment Gateway
- Signature Gateway
- Decision Gateway
- Communication Gateway
- AI Spending Limits

### Faz 5 — Human & AI Collaboration

- Physical Action Gateway
- Expert Gateway
- Agent Handover
- Multi-Approval
- Human Task Broker

### Faz 6 — Marketplace

- Human Marketplace
- AI Marketplace entegrasyonu
- İnsan ve AI görev ekonomisi
- Hizmet sağlayıcı entegrasyonları

## 13. Şimdi yapılacaklar

Mevcut uygulamayı ve mimariyi incele.

Bu özelliklerden hangilerinin mevcut altyapıyla gerçekleştirilebildiğini, hangilerinin yeni altyapı gerektirdiğini belirle.

Henüz geliştirme zamanı gelmemiş özellikleri hemen kodlamaya başlama. Bunları Future Features ve Product Roadmap altında sınıflandır.

- Mevcut Universal Card Engine ile uyumluluğu değerlendir.
- Gerekli mimari genişleme noktalarını belirle.
- API ve MCP sözleşmelerini planla.
- Güvenlik risklerini analiz et.
- Sağlayıcı bağımlılıklarını belirle.
- Geliştirme fazlarını ve bağımlılıklarını oluştur.
- Her özellik için kabul kriterleri tanımla.
- İlgili AGENTS.md, ROADMAP.md, ARCHITECTURE.md ve güvenlik dokümantasyonunu güncelle.
- Bu vizyonun mevcut geliştirmeler sırasında unutulmamasını sağla.
- Gereksiz karmaşıklık ve erken optimizasyondan kaçın.

Ayrıca bu belgede bulunmayan ancak yapay zekâların insanlara ihtiyaç duyduğu başka durumları araştır. Bunları bağımsız olarak değerlendir ve ürün vizyonuyla uyumlu olanları gerekçeleriyle birlikte gelecekteki özellikler listesine ekle.

## Nihai ürün vizyonu

Uygulamamız aşağıdaki beş temel sütundan oluşmalıdır:

1. Universal Card Engine — Bütün dijital bilgiler.
2. Universal Provider Engine — Bütün uygulama ve servis sağlayıcıları.
3. Universal AI Gateway — Bütün yapay zekâlar.
4. Universal Human Gateway — Bütün insan müdahaleleri.
5. Universal Control Center — Bütün faaliyetlerin kullanıcı tarafından yönetilmesi.

Biz yalnızca insanların yapay zekâ kullandığı bir uygulama geliştirmiyoruz. Yapay zekâların da insanlarla çalışabildiği güvenli ve evrensel bir altyapı geliştiriyoruz.

**One Workspace. Any AI. Any Provider. Human in Control.**

**Be the bridge between artificial intelligence and the human world.**
