# Plan: Hesabı olmayan ev arkadaşı

**Durum:** Onay bekliyor, kod yazılmadı (30 Aralık 2026).

## Sorun
Gider yalnızca eve katılmış kişiler arasında bölünür. İlk kuran kişi, arkadaşları katılana kadar "kim kime borçlu"yu göremez.

## Kullanıcı ne görecek
1. Ev kurulunca ve Ev ayarları'nda "Kişi ekle": yalnızca ad yazılır, örneğin "Mehmet".
2. Mehmet giderlerde, borç listesinde ve ödeme kaydında herkes gibi görünür; adının yanında "henüz katılmadı" yazar.
3. Mehmet kodla katılınca "Sen hangisisin?" sorusu çıkar: "Mehmet" ya da "Listede yokum".
4. "Mehmet"i seçerse eski giderleri ve borcu kendi hesabına geçer.

Hesapsız kişiye "Hatırlat" gösterilmez, bildirim gitmez.

## Veri
- `households/{hid}` belgesine yeni alan: `guestIds`.
- Kişinin adı `members/{guestId}` belgesinde, `guest: true` ile durur.
- `memberIds` listesine **eklenmez**. O liste erişim yetkisi, yöneticinin devri, evin boşaldığında silinmesi ve Pro hesabı için kullanılıyor; hesapsız kişi orada olursa ev hiç silinmez ya da yönetici hesapsız biri olabilir.

## Yapılacaklar (sırayla)
1. **Sunucu:** `addGuest`, `renameGuest`, `removeGuest` (yalnızca bakiyesi sıfırsa) işlevleri. 12 kişi sınırı üye + hesapsız kişi toplamına bakar.
2. **Güvenlik kuralları:** Gider, tekrarlayan gider ve ödemede `memberIds` yerine `memberIds + guestIds` kabul edilir. Okuma yetkisi değişmez.
3. **Hesaba bağlama:** `claimGuest` işlevi. Giderlerde, ödemelerde ve tekrarlayan giderlerde eski kimliği yenisiyle değiştirir. Yarıda kalırsa tekrar çalıştırılabilir olmalı; bakiye toplamı öncesi ve sonrası aynı kalmalı.
4. **Tekrarlayan giderler:** `recurring.ts` evde olmayanları bölüşmeden çıkarıyor; hesapsız kişileri saymalı.
5. **Uygulama:** Kişi ekleme, "henüz katılmadı" etiketi, "Sen hangisisin?" ekranı, üç dilde metin.
6. **Testler:** Bağlama öncesi ve sonrası bakiye eşitliği, kurallar, aynı anda iki kişinin aynı kaydı seçmesi.

Ev işi sırası ilk sürümde yalnızca üyelere açık kalır; hesapsız kişi "Tamamlandı" diyemez.

## Yayın sırası
Önce sunucu ve kurallar, sonra uygulama. Eski sürümler `guestIds` alanını bilmez: hesapsız kişinin adı ve borcu görünür, ama yeni giderde seçilemez.

## Karar bekleyenler
1. Hesapsız kişiyi herkes mi ekleyebilsin, yalnızca yönetici mi? (Öneri: herkes. Gideri de herkes ekliyor.)
2. Ev kurulurken mi sorulsun, sonradan mı? (Öneri: ev kurulduktan sonraki davet ekranında, atlanabilir şekilde.)
3. Yanlış kişiyi seçen olursa yönetici geri alabilsin mi? (Öneri: ilk sürümde hayır; seçimden önce açık bir onay istenir.)
