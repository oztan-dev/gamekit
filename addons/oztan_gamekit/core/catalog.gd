@tool
extends RefCounted
## Explicit oracles: expected balances are examples, not computed by the adapter.

static func _case(id: String, title: String, steps: Array) -> Dictionary:
	return {"id": id, "title": title, "steps": steps}


static func _step(label: String, kind: String, balance: int, deliveries: int,
		params: Dictionary = {}, extra: Dictionary = {}) -> Dictionary:
	var event := {"type": kind}
	event.merge(params)
	var expected := {"balance": balance, "deliveries": deliveries}
	expected.merge(extra)
	return {"label": label, "event": event, "expected": expected}


static func catalog() -> Array:
	return [
		_case("01", "Kesinti sonrası yinelenen ödül", [
			_step("20 altın ver ve kaydı kes", "reward", 100, 1, {"id": "A", "amount": 20, "interrupt": true}),
			_step("Oyunu yeniden aç", "restart", 100, 1),
			_step("A ödülünü tekrar bildir", "reward", 100, 1, {"id": "A", "amount": 20}),
			_step("A ödülünü üçüncü kez bildir", "reward", 100, 1, {"id": "A", "amount": 20}),
			_step("Tekrar aç ve bakiyeyi denetle", "restart", 100, 1),
		]),
		_case("02", "Eşit tutarlı iki farklı ödül", [
			_step("A ödülünü ver", "reward", 100, 1, {"id": "A", "amount": 20}),
			_step("B ödülünü ver", "reward", 120, 2, {"id": "B", "amount": 20}),
		]),
		_case("03", "Aynı kimlikte tutar çelişkisi", [
			_step("A için 20 altın bildir", "reward", 100, 1, {"id": "A", "amount": 20}, {"conflicts": 0}),
			_step("A için 50 altın bildir", "reward", 100, 1, {"id": "A", "amount": 50}, {"conflicts": 1}),
		]),
		_case("04", "Yetersiz bakiyeyle alışveriş", [
			_step("90 altınlık eşya almayı dene", "buy", 80, 0, {"price": 90}, {"items": 0}),
		]),
		_case("05", "Alışverişte iki kesinti noktası", [
			_step("Yazmadan önce kes ve aç", "buy", 80, 0, {"price": 30, "cut": "before"}, {"items": 0}),
			_step("Yazdıktan sonra kes ve aç", "buy", 50, 0, {"price": 30, "cut": "after"}, {"items": 1}),
		]),
		_case("06", "Kayıt yükseltme ve sahiplik", [
			_step("Eski kaydı hazırla", "legacy", 80, 1, {}, {"schema": 1, "items": 1}),
			_step("Kaydı dönüştür", "migrate", 80, 1, {}, {"schema": 2, "items": 1}),
			_step("Yeni kaydı aç", "restart", 80, 1, {}, {"schema": 2, "items": 1}),
			_step("Dönüşümü tekrarla", "migrate", 80, 1, {}, {"schema": 2, "items": 1}),
			_step("Yeniden kaydet", "save", 80, 1, {}, {"items": 1}),
			_step("Tekrar yükle", "restart", 80, 1, {}, {"schema": 2, "items": 1}),
			_step("Eski ödülü yeniden bildir", "reward", 80, 1, {"id": "old", "amount": 20}, {"items": 1, "conflicts": 0}),
		]),
		_case("07", "Bozuk ana kayıt ve yedek", [
			_step("Ana kaydı güncelle", "reward", 100, 1, {"id": "A", "amount": 20}),
			_step("Ana kaydı boz", "corrupt", 100, 1),
			_step("Yedeği yükle", "restart", 80, 0, {}, {"recovered": true, "recovery_error": false}),
			_step("İki kaydı da boz", "corrupt", 80, 0, {"both": true}),
			_step("Kurtarma hatasını bildir", "restart", 80, 0, {}, {"recovered": false, "recovery_error": true}),
			_step("Bozuk kaydın üzerine yazılmadığını doğrula", "restart", 80, 0, {}, {"recovery_error": true}),
		]),
		_case("08", "Çevrimdışı süre ve geri alınan saat", [
			_step("12 saatin en fazla 4 saatini öde", "offline", 100, 0, {"hour": 12, "cap": 4, "rate": 5}),
			_step("Tekrar aç", "restart", 100, 0),
			_step("Aynı süreyi talep et", "offline", 100, 0, {"hour": 12, "cap": 4, "rate": 5}),
			_step("Saati geri al", "offline", 100, 0, {"hour": 6, "cap": 4, "rate": 5}),
			_step("Saati bir saat ileri taşı", "offline", 105, 0, {"hour": 13, "cap": 4, "rate": 5}),
		]),
		_case("09", "Reklam ödülü ve kapanış", [
			_step("Reklamı aç", "ad_open", 80, 0, {"id": "A"}, {"ad_active": true}),
			_step("Ödülü bildir", "ad_reward", 100, 1, {"id": "A", "amount": 20}),
			_step("Reklamı kapat", "ad_close", 100, 1, {"id": "A"}, {"ad_active": false}),
		]),
		_case("10", "Kapanıştan sonra gelen ödül", [
			_step("Reklamı aç", "ad_open", 80, 0, {"id": "A"}),
			_step("Ödülden önce kapat", "ad_close", 80, 0, {"id": "A"}),
			_step("Gecikmiş ödülü bildir", "ad_reward", 100, 1, {"id": "A", "amount": 20}),
			_step("Bildirimi tekrarla", "ad_reward", 100, 1, {"id": "A", "amount": 20}),
		]),
		_case("11", "Yüklenmeyen veya ödülsüz kapanan reklam", [
			_step("A oturumunu başlat", "ad_open", 80, 0, {"id": "A"}),
			_step("Yükleme hatası bildir", "ad_fail", 80, 0, {"id": "A"}, {"ad_active": false}),
			_step("B oturumunu aç", "ad_open", 80, 0, {"id": "B"}, {"ad_active": true}),
			_step("Ödülsüz kapat", "ad_close", 80, 0, {"id": "B"}, {"ad_active": false}),
			_step("Yeni oturum aç", "ad_open", 80, 0, {"id": "C"}, {"ad_active": true}),
		]),
		_case("12", "Karışan reklam oturumları", [
			_step("A oturumunu aç", "ad_open", 80, 0, {"id": "A"}),
			_step("Arka plana geç", "background", 80, 0),
			_step("Oyuna dön", "resume", 80, 0),
			_step("A oturumunu kapat", "ad_close", 80, 0, {"id": "A"}),
			_step("B oturumunu aç", "ad_open", 80, 0, {"id": "B"}),
			_step("Kimliksiz bildirimi reddet", "ad_reward", 80, 0, {"amount": 20}, {"invalid_sessions": 1}),
			_step("A ödülünü geç bildir", "ad_reward", 100, 1, {"id": "A", "amount": 20}, {"ad_active": true}),
			_step("B ödülünü bildir", "ad_reward", 120, 2, {"id": "B", "amount": 20}, {"invalid_sessions": 1}),
			_step("A tekrarını yok say", "ad_reward", 120, 2, {"id": "A", "amount": 20}),
		]),
		_case("13", "Bekleyen satın almanın iptali", [
			_step("Ödeme beklemeye alındı", "store", 80, 0, {"status": "pending"}, {"pending": true}),
			_step("Ödeme iptal edildi", "store", 80, 0, {"status": "cancelled"}, {"pending": false, "cancelled": true}),
		]),
		_case("14", "Teslimattan sonra eksik mağaza onayı", [
			_step("Boş cüzdan aç", "empty", 0, 0),
			_step("100 altın ver, onay yanıtı kaybolsun", "store", 100, 1, {"id": "P", "status": "verified", "amount": 100}, {"ack_pending": true, "ack_attempts": 1}),
			_step("Yeniden aç", "restart", 100, 1, {}, {"ack_pending": true}),
			_step("Aynı satın almayı bildir", "store", 100, 1, {"id": "P", "status": "verified", "amount": 100}, {"ack_pending": true}),
			_step("Onayı tekrar dene", "retry_ack", 100, 1, {}, {"ack_attempts": 2, "ack_pending": false}),
			_step("Satın almayı üçüncü kez bildir", "store", 100, 1, {"id": "P", "status": "verified", "amount": 100}, {"ack_pending": false, "ack_attempts": 2}),
		]),
		_case("15", "Doğrulama kesintisi ve ret", [
			_step("Doğrulama servisine ulaşılamıyor", "store", 80, 0, {"status": "unavailable"}, {"pending": true, "denied": false}),
			_step("Doğrulama olumsuz sonuçlandı", "store", 80, 0, {"status": "denied"}, {"pending": false, "denied": true}),
		]),
		_case("16", "Sürüm geçişinde ödeme geçmişi", [
			_step("Eski kaydı aç", "legacy", 80, 1, {}, {"schema": 1}),
			_step("Yeni sürüme yükselt", "migrate", 80, 1, {}, {"schema": 2}),
			_step("Yeni ödemeyi teslim et", "store", 100, 2, {"id": "P", "status": "verified", "amount": 20}),
			_step("Kesintiden sonra aç", "restart", 100, 2, {}, {"schema": 2, "items": 1}),
			_step("Ödemeyi tekrar bildir", "store", 100, 2, {"id": "P", "status": "verified", "amount": 20}),
			_step("Mağaza onayını tamamla", "retry_ack", 100, 2, {}, {"ack_pending": false}),
			_step("İkinci kez aç", "restart", 100, 2, {}, {"schema": 2, "items": 1, "ack_pending": false}),
			_step("Eski ödül geçmişini denetle", "reward", 100, 2, {"id": "old", "amount": 20}, {"conflicts": 0}),
		]),
	]
