# -*- coding: utf-8 -*-
"""Generates the 20-language visual-test corpus ("A Quiet Morning")."""
import os

essays = {
"en": """A Quiet Morning

The house is still asleep. I wake before the alarm and lie for a moment, listening to nothing at all.

Outside, the street is empty and the light is thin, the kind of light that has not decided what color it wants to be. A kettle clicks on in the kitchen. The cat crosses the hallway with the seriousness of a small official. I make tea and stand by the window, watching a neighbor walk a dog that does not want to walk. Nothing urgent is happening, and for once nothing urgent is waiting either. The morning feels like a room nobody has entered yet, and I am in no hurry to furnish it.

At 7:30 I open my laptop and check two emails, then close it again. The deadline for the report is Friday, and Friday is still four days away, which is a small luxury I intend to spend slowly. There is a meeting at 10, but until then the hours belong to me, and I mean to waste them properly: a second cup, a page of a novel, the same paragraph read twice because the first reading was only skimming.

By eight the street has found its voice. Buses sigh at the corner, a shutter rolls up, someone laughs two floors down. The quiet is over, but it leaves something behind, a kind of residue, like the smell of rain after rain. I finish the tea. The day can start now; I already had mine.
""",
"zh-Hans": """安静的早晨

屋子还睡着。我在闹钟之前醒来，躺了一会儿，听见的只有安静本身。

窗外街道空着，光很薄，是那种还没决定要成为什么颜色的光。厨房里的水壶轻轻响了一声，猫穿过走廊，神情严肃得像一位小官员。我泡了茶，站在窗边，看邻居遛一只并不想被遛的狗。没有什么紧急的事正在发生，也难得没有什么紧急的事在等着。早晨像一间还没人进去过的房间，我不急着把它布置起来。

七点半我打开电脑，看了两封 email，又合上。报告的 deadline 是周五，而周五还有四天，这是一种我打算慢慢花掉的小奢侈。十点有个 meeting，但在那之前，这几个小时归我，我打算认真地浪费它们：第二杯茶，小说的一页，同一段读两遍，因为第一遍只是掠过。

八点以后，街道找回了它的声音。公交车在路口叹气，卷帘门哗啦升起，楼下两层有人笑。安静结束了，但它留下了一点东西，像雨停之后的雨味。我把茶喝完。白天可以开始了；我的那一份，已经过完了。
""",
"zh-Hant": """安靜的早晨

屋子還睡著。我在鬧鐘之前醒來，躺了一會兒，聽見的只有安靜本身。

窗外街道空著，光很薄，是那種還沒決定要成為什麼顏色的光。廚房裡的水壺輕輕響了一聲，貓穿過走廊，神情嚴肅得像一位小官員。我泡了茶，站在窗邊，看鄰居遛一隻並不想被遛的狗。沒有什麼緊急的事正在發生，也難得沒有什麼緊急的事在等著。早晨像一間還沒人進去過的房間，我不急著把它布置起來。

七點半我打開電腦，看了兩封 email，又合上。報告的 deadline 是週五，而週五還有四天，這是一種我打算慢慢花掉的小奢侈。十點有個 meeting，但在那之前，這幾個小時歸我，我打算認真地浪費它們：第二杯茶，小說的一頁，同一段讀兩遍，因為第一遍只是掠過。

八點以後，街道找回了它的聲音。公車在路口嘆氣，捲簾門嘩啦升起，樓下兩層有人笑。安靜結束了，但它留下了一點東西，像雨停之後的雨味。我把茶喝完。白天可以開始了；我的那一份，已經過完了。
""",
"ja": """静かな朝

家はまだ眠っている。目覚ましより先に目が覚めて、しばらく横になったまま、無音そのものを聞いている。

窓の外の街は空っぽで、光は薄い。まだ何色になるか決めていない種類の光だ。台所でケトルが小さく鳴り、猫が廊下を横切る。小さな役人のような真剣さで。茶を淹れて窓辺に立ち、散歩したくない犬を散歩させる隣人を見る。緊急のことは何も起きていないし、珍しく、緊急のことは何も待ってもいない。朝は、まだ誰も入っていない部屋みたいで、私は急いで家具を運び込む気がない。

七時半にノートパソコンを開き、メールを二通確認して、また閉じる。レポートの deadline は金曜で、金曜はまだ四日先だ。それはゆっくり使い切るつもりの小さな贅沢である。十時に meeting があるが、それまでの時間は私のもので、きちんと無駄にするつもりだ。二杯目の茶、小説の一页、同じ段落を二度読む。一度目はただ眺めていただけだったから。

八時を過ぎると、街は自分の声を取り戻す。バスが角で息を吐き、シャッターがガラガラと上がり、二階下で誰かが笑う。静けさは終わったけれど、何かを残していく。雨のあとの雨の匂いのように。茶を飲み終える。一日は始めていい。私の分は、もう済んだ。
""",
"ko": """고요한 아침

집은 아직 잠들어 있다. 알람보다 먼저 깨어 잠시 누워, 아무 소리도 없는 그 자체를 듣는다.

창밖 거리는 비어 있고 빛은 얇다. 아직 무슨 색이 될지 정하지 못한 종류의 빛이다. 부엌에서 주전자가 작게 울리고, 고양이가 복도를 가로지른다. 작은 공무원 같은 진지함으로. 차를 우려 창가에 서서, 산책하고 싶지 않은 개를 산책시키는 이웃을 본다. 급한 일은 아무것도 일어나지 않고, 모처럼, 급한 일은 아무것도 기다리지도 않는다. 아침은 아직 아무도 들어오지 않은 방 같아서, 나는 서둘러 가구를 들일 마음이 없다.

일곱 시 반에 노트북을 열어 이메일 두 통을 확인하고 다시 닫는다. 보고서 deadline 은 금요일이고, 금요일은 아직 나흘 남았다. 천천히 써 버릴 작정인 작은 사치다. 열 시에 meeting 이 있지만 그때까지 몇 시간은 내 것이고, 제대로 낭비할 작정이다. 두 번째 잔의 차, 소설의 한 페이지, 같은 문단을 두 번 읽는다. 첫 번째 읽기는 그냥 훑어본 것이었으므로.

여덟 시가 지나면 거리는 제 목소리를 되찾는다. 버스가 모퉁이에서 한숨을 쉬고, 셔터가 철컥 올라가고, 두 층 아래에서 누군가 웃는다. 고요는 끝났지만 무언가를 남긴다. 비 갠 뒤의 비 냄새처럼. 차를 다 마신다. 하루는 시작해도 된다. 내 몫은 이미 끝났다.
""",
"es": """Una mañana tranquila

La casa todavía duerme. Me despierto antes del despertador y me quedo un momento acostado, escuchando nada de nada.

Afuera la calle está vacía y la luz es fina, esa luz que aún no decide qué color quiere ser. En la cocina el hervidor hace un clic pequeño. El gato cruza el pasillo con la seriedad de un funcionario pequeño. Preparo té y me quedo junto a la ventana, mirando a un vecino pasear a un perro que no quiere ser paseado. No está pasando nada urgente y, por una vez, tampoco nada urgente está esperando. La mañana parece una habitación en la que nadie ha entrado todavía, y no tengo prisa por amueblarla.

A las 7:30 abro el portátil, miro dos emails y lo cierro otra vez. El deadline del informe es el viernes, y el viernes todavía está a cuatro días, un lujo pequeño que pienso gastar despacio. Hay una meeting a las 10, pero hasta entonces las horas son mías y pienso desperdiciarlas como es debido: una segunda taza, una página de novela, el mismo párrafo leído dos veces porque la primera lectura fue solo un vistazo.

Pasadas las ocho la calle recupera su voz. Los autobuses suspiran en la esquina, una persiana sube con estrépito, alguien ríe dos pisos más abajo. La quietud se acabó, pero deja algo, un residuo, como el olor a lluvia después de la lluvia. Termino el té. El día ya puede empezar; el mío ya lo tuve.
""",
"fr": """Un matin paisible

La maison dort encore. Je me réveille avant le réveil et je reste un instant allongé, à écouter rien du tout.

Dehors la rue est vide et la lumière est mince, cette lumière qui n'a pas encore décidé de sa couleur. Dans la cuisine la bouilloire fait un petit clic. Le chat traverse le couloir avec le sérieux d'un petit fonctionnaire. Je prépare du thé et je reste près de la fenêtre, à regarder un voisin promener un chien qui ne veut pas être promené. Rien d'urgent ne se passe et, pour une fois, rien d'urgent n'attend non plus. Le matin ressemble à une pièce où personne n'est encore entré, et je ne suis pas pressé de la meubler.

À 7 h 30 j'ouvre l'ordinateur, je lis deux emails, puis je le referme. La deadline du rapport est vendredi, et vendredi est encore dans quatre jours, un petit luxe que je compte dépenser lentement. Il y a une meeting à 10 h, mais d'ici là les heures sont à moi et je compte les gaspiller correctement : une deuxième tasse, une page de roman, le même paragraphe lu deux fois parce que la première lecture n'était qu'un survol.

Passé huit heures la rue retrouve sa voix. Les bus soupirent au coin, un rideau de fer remonte en fracas, quelqu'un rit deux étages plus bas. Le calme est fini, mais il laisse quelque chose, un résidu, comme l'odeur de pluie après la pluie. Je finis le thé. La journée peut commencer ; la mienne, je l'ai déjà eue.
""",
"de": """Ein stiller Morgen

Das Haus schläft noch. Ich wache vor dem Wecker auf und bleibe einen Moment liegen, lausche dem Nichts.

Draußen ist die Straße leer und das Licht dünn, jene Lichtart, die noch nicht entschieden hat, welche Farbe sie sein will. In der Küche klickt der Wasserkocher leise. Die Katze überquert den Flur mit der Ernsthaftigkeit eines kleinen Beamten. Ich mache Tee und stehe am Fenster, sehe einem Nachbarn zu, der einen Hund ausführt, der nicht ausgeführt werden will. Nichts Dringendes geschieht, und ausnahmsweise wartet auch nichts Dringendes. Der Morgen wirkt wie ein Raum, den noch niemand betreten hat, und ich habe es nicht eilig, ihn einzurichten.

Um 7:30 öffne ich den Laptop, lese zwei E-Mails und schließe ihn wieder. Die Deadline für den Bericht ist Freitag, und Freitag ist noch vier Tage hin, ein kleiner Luxus, den ich langsam auszugeben gedenke. Um 10 ist ein Meeting, aber bis dahin gehören die Stunden mir, und ich will sie ordentlich verschwenden: eine zweite Tasse, eine Seite Roman, denselben Absatz zweimal lesen, weil der erste Durchgang nur ein Überfliegen war.

Nach acht findet die Straße ihre Stimme zurück. Busse seufzen an der Ecke, ein Rollladen rattert hoch, zwei Stockwerke tiefer lacht jemand. Die Stille ist vorbei, aber sie hinterlässt etwas, einen Rückstand, wie der Geruch von Regen nach dem Regen. Ich trinke den Tee aus. Der Tag kann beginnen; meinen hatte ich schon.
""",
"pt": """Uma manhã tranquila

A casa ainda dorme. Acordo antes do despertador e fico um momento deitado, escutando nada de nada.

Lá fora a rua está vazia e a luz é fina, aquela luz que ainda não decidiu que cor quer ser. Na cozinha a chaleira faz um clique pequeno. O gato atravessa o corredor com a seriedade de um pequeno funcionário. Faço chá e fico junto à janela, vendo um vizinho passear um cão que não quer ser passeado. Nada de urgente está acontecendo e, por uma vez, nada de urgente está esperando também. A manhã parece um quarto em que ninguém entrou ainda, e não tenho pressa de mobiliá-lo.

Às 7:30 abro o notebook, leio dois emails e fecho de novo. O deadline do relatório é sexta, e sexta ainda está a quatro dias, um luxo pequeno que pretendo gastar devagar. Há uma meeting às 10, mas até lá as horas são minhas e pretendo desperdiçá-las como se deve: uma segunda xícara, uma página de romance, o mesmo parágrafo lido duas vezes porque a primeira leitura foi só uma passada de olhos.

Depois das oito a rua recupera a voz. Os ônibus suspiram na esquina, uma persiana sobe com estrépito, alguém ri dois andares abaixo. A quietude acabou, mas deixa algo, um resíduo, como o cheiro de chuva depois da chuva. Termino o chá. O dia já pode começar; o meu eu já tive.
""",
"ru": """Тихое утро

Дом ещё спит. Я просыпаюсь раньше будильника и лежу немного, слушая ничего.

За окном улица пуста, и свет тонок — тот свет, который ещё не решил, какого цвета хочет быть. На кухне тихо щёлкает чайник. Кот пересекает коридор с серьёзностью маленького чиновника. Я завариваю чай и стою у окна, глядя, как сосед выгуливает собаку, которая не хочет, чтобы её выгуливали. Ничего срочного не происходит, и, впервые за долгое время, ничего срочного не ждёт. Утро похоже на комнату, в которую ещё никто не вошёл, и мне не хочется спешить её обставлять.

В 7:30 я открываю ноутбук, читаю два письма и закрываю снова. Deadline отчёта — пятница, а пятница ещё через четыре дня, маленькая роскошь, которую я намерен потратить медленно. В 10 meeting, но до него часы мои, и я намерен потратить их как следует: вторая чашка, страница романа, один и тот же абзац дважды, потому что первое чтение было только скольжением.

После восьми улица возвращает свой голос. Автобусы вздыхают на углу, ставня с грохотом ползёт вверх, двумя этажами ниже кто-то смеётся. Тишина кончилась, но оставляет что-то, остаток, как запах дождя после дождя. Я допиваю чай. День может начинаться; свой я уже получил.
""",
"it": """Una mattina tranquilla

La casa dorme ancora. Mi sveglio prima della sveglia e resto un momento sdraiato, ad ascoltare niente di niente.

Fuori la strada è vuota e la luce è sottile, quella luce che non ha ancora deciso che colore vuole essere. In cucina il bollitore fa un clic piccolo. Il gatto attraversa il corridoio con la serietà di un piccolo funzionario. Preparo il tè e resto vicino alla finestra, a guardare un vicino che porta a spasso un cane che non vuole essere portato a spasso. Non sta succedendo niente di urgente e, per una volta, niente di urgente sta aspettando. La mattina sembra una stanza in cui nessuno è ancora entrato, e non ho fretta di arredarla.

Alle 7:30 apro il portatile, leggo due email e lo richiudo. La deadline del rapporto è venerdì, e venerdì è ancora tra quattro giorni, un lusso piccolo che intendo spendere lentamente. C'è una meeting alle 10, ma fino ad allora le ore sono mie e intendo sprecarle come si deve: una seconda tazza, una pagina di romanzo, lo stesso paragrafo letto due volte perché la prima lettura era solo uno scorrere.

Dopo le otto la strada ritrova la sua voce. Gli autobus sospirano all'angolo, una serranda sale con fracasso, qualcuno ride due piani più sotto. La quiete è finita, ma lascia qualcosa, un residuo, come l'odore di pioggia dopo la pioggia. Finisco il tè. La giornata può cominciare; la mia l'ho già avuta.
""",
"el": """Ένα ήσυχο πρωινό

Το σπίτι κοιμάται ακόμα. Ξυπνώ πριν από το ξυπνητήρι και μένω λίγο ξαπλωμένος, ακούγοντας το τίποτα.

Έξω ο δρόμος είναι άδειος και το φως λεπτό, εκείνο το φως που δεν έχει αποφασίσει ακόμα τι χρώμα θέλει να γίνει. Στην κουζίνα ο βραστήρας κάνει ένα μικρό κλικ. Η γάτα διασχίζει τον διάδρομο με τη σοβαρότητα ενός μικρού υπαλλήλου. Φτιάχνω τσάι και στέκομαι στο παράθυρο, βλέποντας έναν γείτονα να βγάζει βόλτα έναν σκύλο που δεν θέλει να βγει βόλτα. Τίποτα επείγον δεν συμβαίνει και, για μία φορά, τίποτα επείγον δεν περιμένει. Το πρωινό μοιάζει με δωμάτιο που δεν έχει μπει ακόμα κανείς, και δεν βιάζομαι να το επιπλώσω.

Στις 7:30 ανοίγω το laptop, διαβάζω δύο emails και το κλείνω ξανά. Το deadline της αναφοράς είναι Παρασκευή, και η Παρασκευή απέχει ακόμα τέσσερις μέρες, μια μικρή πολυτέλεια που σκοπεύω να ξοδέψω αργά. Υπάρχει ένα meeting στις 10, αλλά ως τότε οι ώρες είναι δικές μου και σκοπεύω να τις σπαταλήσω όπως πρέπει: ένα δεύτερο φλιτζάνι, μια σελίδα μυθιστορήματος, την ίδια παράγραφο δύο φορές, γιατί η πρώτη ανάγνωση ήταν μόνο ένα πέρασμα.

Μετά τις οχτώ ο δρόμος βρίσκει τη φωνή του. Τα λεωφορεία αναστενάζουν στη γωνία, ένα ρολό ανεβαίνει με θόρυβο, κάποιος γελά δύο ορόφους πιο κάτω. Η ησυχία τελείωσε, αλλά αφήνει κάτι, ένα υπόλειμμα, σαν τη μυρωδιά της βροχής μετά τη βροχή. Τελειώνω το τσάι. Η μέρα μπορεί να αρχίσει· τη δική μου την πήρα ήδη.
""",
"ar": """صباح هادئ

البيت ما زال نائمًا. أستيقظ قبل المنبّه وأبقى لحظةً مستلقيًا، أسمع لا شيء على الإطلاق.

في الخارج الشارع فارغ والضوء رقيق، ذلك الضوء الذي لم يقرر بعد أي لون يريد أن يكون. في المطبخ تغلي الغلاية بنقرة صغيرة. تعبر القطة الممر بجدية موظف صغير. أُعدّ الشاي وأقف عند النافذة، أشاهد جارًا يمشي كلبًا لا يريد أن يُمشى. لا شيء عاجل يحدث، ولمرة واحدة لا شيء عاجل ينتظر أيضًا. الصباح يشبه غرفة لم يدخلها أحد بعد، ولستُ في عجلة لأؤثثها.

في السابعة والنصف أفتح الحاسوب، أقرأ بريدين، ثم أغلقه مرة أخرى. الـ deadline للتقرير هو الجمعة، والجمعة ما زالت بعد أربعة أيام، رفاهية صغيرة أنفقها ببطء. هناك meeting في العاشرة، لكن حتى ذلك الحين الساعات لي، وأنوي أن أضيعها كما يجب: فنجان ثانٍ، صفحة من رواية، الفقرة نفسها مرتين لأن القراءة الأولى كانت مجرد مرور.

بعد الثامنة يستعيد الشارع صوته. تتنهد الحافلات عند الزاوية، يرتفع باب معدني بصخب، يضحك أحد ما طابقين أسفل. الهدوء انتهى، لكنه يترك شيئًا، بقايا، مثل رائحة المطر بعد المطر. أنهي الشاي. يمكن للنهار أن يبدأ؛ أما نهاري فقد حصلت عليه.
""",
"he": """בוקר שקט

הבית עדיין ישן. אני מתעורר לפני השעון המעורר ונשאר רגע שוכב, מקשיב לשום דבר.

בחוץ הרחוב ריק והאור דק, אותו אור שעדיין לא החליט איזה צבע הוא רוצה להיות. במטבח הקומקום עושה קליק קטן. החתול חוצה את המסדרון ברצינות של פקיד קטן. אני מכין תה ועומד ליד החלון, צופה בשכן שמטייל כלב שלא רוצה שיטיילו אותו. שום דבר דחוף לא קורה, ולפעם אחת שום דבר דחוף גם לא מחכה. הבוקר דומה לחדר שאיש עוד לא נכנס אליו, ואני לא ממהר לרהט אותו.

ב־7:30 אני פותח את המחשב, קורא שני emails וסוגר שוב. ה־deadline של הדוח הוא יום שישי, ויום שישי עוד ארבעה ימים משם, מותר קטן שאני מתכוון לבזבז לאט. יש meeting ב־10, אבל עד אז השעות שלי, ואני מתכוון לבזבז אותן כמו שצריך: כוס שנייה, עמוד של רומן, אותה פסקה פעמיים כי הקריאה הראשונה הייתה רק רפרוף.

אחרי שמונה הרחוב מוצא את קולו. אוטובוסים נאנחים בפינה, תריס עולה ברעש, מישהו צוחק שתי קומות למטה. השקט נגמר, אבל הוא משאיר משהו, שארית, כמו ריח של גשם אחרי גשם. אני מסיים את התה. היום יכול להתחיל; את שלי כבר קיבלתי.
""",
"hi": """एक शांत सुबह

घर अभी सो रहा है। मैं अलार्म से पहले जाग जाता हूँ और एक पल लेटा रहता हूँ, कुछ भी नहीं सुनते हुए।

बाहर सड़क खाली है और रोशनी पतली है, वह रोशनी जिसने अभी तय नहीं किया कि वह किस रंग की होना चाहती है। रसोई में केतली एक छोटी क्लिक करती है। बिल्ली गलियारे को एक छोटे अफ़सर की गंभीरता से पार करती है। मैं चाय बनाता हूँ और खिड़की के पास खड़ा होकर एक पड़ोसी को उस कुत्ते को टहलाते देखता हूँ जो टहलना नहीं चाहता। कुछ भी ज़रूरी नहीं हो रहा, और एक बार के लिए कुछ भी ज़रूरी इंतज़ार भी नहीं कर रहा। सुबह एक ऐसे कमरे जैसी है जिसमें अभी कोई नहीं घुसा, और मुझे उसे सजाने की जल्दी नहीं है।

साढ़े सात बजे मैं laptop खोलता हूँ, दो email पढ़ता हूँ, फिर बंद कर देता हूँ। report की deadline शुक्रवार है, और शुक्रवार अभी चार दिन दूर है, एक छोटी विलासिता जिसे मैं धीरे-धीरे ख़र्च करने वाला हूँ। दस बजे meeting है, लेकिन तब तक ये घंटे मेरे हैं, और मैं इन्हें ठीक से बर्बाद करने वाला हूँ: दूसरा कप, उपन्यास का एक पन्ना, वही paragraph दो बार, क्योंकि पहली बार पढ़ना सिर्फ़ सरसरी नज़र था।

आठ के बाद सड़क अपनी आवाज़ पा लेती है। बसें कोने पर आह भरती हैं, एक शटर खड़खड़ाहट के साथ ऊपर चढ़ता है, दो मंज़िल नीचे कोई हँसता है। शांति ख़त्म हो गई, लेकिन कुछ छोड़ जाती है, एक अवशेष, बारिश के बाद बारिश की गंध जैसा। मैं चाय ख़त्म करता हूँ। दिन शुरू हो सकता है; अपना मैं पहले ही पा चुका।
""",
"th": """เช้าที่เงียบสงบ

บ้านยังหลับอยู่ ฉันตื่นก่อนนาฬิกาปลุกและนอนต่ออีกครู่ ฟังความไม่มีอะไรเลย

ข้างนอกถนนว่างเปล่าและแสงบางเบา แสงที่ยังไม่ตัดสินใจว่าอยากเป็นสีอะไร ในครัวกาต้มน้ำดังคลิกเบา ๆ แมวเดินข้ามทางเดินด้วยความจริงจังของข้าราชการตัวเล็ก ฉันชงชาและยืนริมหน้าต่าง มองเพื่อนบ้านจูงสุนัขที่ไม่อยากถูกจูง ไม่มีอะไรเร่งด่วนเกิดขึ้น และนาน ๆ ครั้ง ไม่มีอะไรเร่งด่วนรออยู่เช่นกัน เช้าเหมือนห้องที่ยังไม่มีใครเข้าไป และฉันไม่รีบจัดเฟอร์นิเจอร์ใส่

เจ็ดโมงครึ่งฉันเปิด laptop อ่าน email สองฉบับแล้วปิดอีกครั้ง deadline ของรายงานคือวันศุกร์ และวันศุกร์ยังอีกสี่วัน เป็นความหรูหราเล็ก ๆ ที่ฉันตั้งใจจะใช้ช้า ๆ มี meeting ตอนสิบโมง แต่ก่อนนั้นชั่วโมงเหล่านี้เป็นของฉัน และฉันตั้งใจจะผลาญมันอย่างถูกวิธี: ชาถ้วยที่สอง นิยายหนึ่งหน้า paragraph เดิมอ่านสองรอบ เพราะรอบแรกเป็นแค่การกวาดตา

หลังแปดโมงถนนได้เสียงของมันคืน รถบัสถอนหายใจที่หัวมุม ประตูม้วนเลื่อนขึ้นดังครืดคราด ใครบางคนหัวเราะต่ำกว่าลงสองชั้น ความเงียบจบลง แต่ทิ้งบางอย่างไว้ เป็นตะกอน เหมือนกลิ่นฝนหลังฝนจบ ฉันดื่มชาหมด วันเริ่มได้แล้ว; ของฉันฉันได้มาแล้ว
""",
"bn": """একটি শান্ত সকাল

বাড়ি এখনও ঘুমিয়ে। আমি অ্যালার্মের আগে জেগে উঠি এবং এক মুহূর্ত শুয়ে থাকি, কিছুই না শুনে।

বাইরে রাস্তা ফাঁকা আর আলো পাতলা, সেই আলো যা এখনও ঠিক করেনি সে কোন রং হতে চায়। রান্নাঘরে কেটলি একটি ছোট ক্লিক করে। বিড়াল করিডোর পেরোয় এক ছোট কর্মচারীর গাম্ভীর্য নিয়ে। আমি চা বানাই আর জানালার পাশে দাঁড়িয়ে দেখি এক প্রতিবেশী এমন কুকুরকে হাঁটাচ্ছে যে হাঁটতে চায় না। কিছুই জরুরি ঘটছে না, এবং একবারের জন্য কিছুই জরুরি অপেক্ষাও করছে না। সকালটা এমন এক ঘরের মতো যেখানে এখনও কেউ ঢোকেনি, আর সেটাকে সাজাতে আমার তাড়া নেই।

সাড়ে সাতটায় আমি laptop খুলি, দুটো email পড়ি, আবার বন্ধ করি। report-এর deadline শুক্রবার, আর শুক্রবার এখনও চার দিন দূরে, এক ছোট বিলাসিতা যা আমি ধীরে ধীরে খরচ করব। দশটায় meeting আছে, কিন্তু ততক্ষণ এই ঘণ্টাগুলো আমার, আর আমি সেগুলো ঠিকমতো নষ্ট করব: দ্বিতীয় কাপ, উপন্যাসের এক পাতা, একই paragraph দুবার, কারণ প্রথম পড়া ছিল শুধু চোখ বুলানো।

আটটার পরে রাস্তা তার গলা ফিরে পায়। বাস কোণায় দীর্ঘশ্বাস ফেলে, এক শাটার খড়খড় করে ওঠে, দুতলা নিচে কেউ হাসে। শান্তি শেষ, কিন্তু কিছু রেখে যায়, এক অবশেষ, বৃষ্টির পরে বৃষ্টির গন্ধের মতো। আমি চা শেষ করি। দিন শুরু হতে পারে; আমারটা আমি আগেই পেয়েছি।
""",
"ta": """அமைதியான காலை

வீடு இன்னும் தூங்குகிறது. அலாரத்திற்கு முன்பே விழித்து, ஒரு கணம் படுத்தபடி, ஒன்றுமில்லாததைக் கேட்கிறேன்.

வெளியே தெரு காலியாக இருக்கிறது, ஒளி மெல்லியதாக இருக்கிறது — எந்த நிறமாக வேண்டுமென்று இன்னும் முடிவு செய்யாத ஒளி. சமையலறையில் கெட்டில் ஒரு சிறிய கிளிக் ஒலி. பூனை ஒரு சிறிய அதிகாரியின் தீவிரத்துடன் நடையைக் கடக்கிறது. தேநீர் காய்ச்சி ஜன்னலோரம் நின்று, நடக்க விரும்பாத நாயை நடக்க அழைத்துச் செல்லும் அண்டை வீட்டுக்காரரைப் பார்க்கிறேன். அவசரமாக எதுவும் நடக்கவில்லை; ஒரு முறையாக, அவசரமாக எதுவும் காத்திருக்கவும் இல்லை. காலை என்பது இன்னும் யாரும் நுழையாத அறை போன்றது; அதை அலங்கரிக்க எனக்கு அவசரமில்லை.

ஏழரை மணிக்கு laptop திறந்து இரண்டு email படித்து மீண்டும் மூடுகிறேன். report-இன் deadline வெள்ளிக்கிழமை; வெள்ளி இன்னும் நான்கு நாட்கள் தூரத்தில் — மெதுவாகச் செலவிட நினைக்கும் ஒரு சிறிய ஆடம்பரம். பத்து மணிக்கு meeting உண்டு; ஆனால் அதுவரை இந்த மணிநேரங்கள் என்னுடையவை, அவற்றை முறையாக வீணாக்க நினைக்கிறேன்: இரண்டாவது கோப்பை, நாவலின் ஒரு பக்கம், அதே paragraph இருமுறை — முதல் வாசிப்பு மேலோட்டமாகவே இருந்ததால்.

எட்டு மணிக்கு மேல் தெரு அதன் குரலை மீட்கிறது. பேருந்துகள் மூலையில் பெருமூச்சு விடுகின்றன, ஒரு ஷட்டர் இரைச்சலுடன் ஏறுகிறது, இரண்டு தளங்கள் கீழே யாரோ சிரிக்கிறார்கள். அமைதி முடிந்தது, ஆனால் ஏதோ ஒன்றை விட்டுச் செல்கிறது — மழைக்குப் பின் மழை வாசனை போல. தேநீரை முடிக்கிறேன். நாள் தொடங்கலாம்; என்னுடையது எனக்கு ஏற்கனவே கிடைத்துவிட்டது.
""",
"id": """Pagi yang Tenang

Rumah masih tidur. Aku bangun sebelum alarm dan berbaring sebentar, mendengarkan tidak ada apa-apa.

Di luar jalan kosong dan cahaya tipis, cahaya yang belum memutuskan ingin menjadi warna apa. Di dapur ketel berbunyi klik kecil. Kucing menyeberangi lorong dengan keseriusan seorang pegawai kecil. Aku menyeduh teh dan berdiri di dekat jendela, menonton tetangga mengajak anjing yang tidak ingin diajak jalan-jalan. Tidak ada yang mendesak sedang terjadi, dan untuk sekali ini tidak ada yang mendesak sedang menunggu juga. Pagi terasa seperti ruangan yang belum dimasuki siapa pun, dan aku tidak buru-buru mengisinya dengan perabot.

Pukul 7:30 aku membuka laptop, membaca dua email, lalu menutupnya lagi. Deadline laporan hari Jumat, dan Jumat masih empat hari lagi, kemewahan kecil yang akan kuhabiskan pelan-pelan. Ada meeting pukul 10, tetapi sampai saat itu jam-jam ini milikku, dan akan kubuang dengan semestinya: cangkir kedua, satu halaman novel, paragraf yang sama dibaca dua kali karena bacaan pertama hanya sekadar lewat.

Lewat pukul delapan jalan menemukan suaranya kembali. Bus mengeluh di tikungan, rolling door naik berderak, seseorang tertawa dua lantai di bawah. Ketenangan selesai, tetapi meninggalkan sesuatu, semacam sisa, seperti bau hujan setelah hujan. Aku menghabiskan teh. Hari boleh mulai; hariku sudah kudapatkan.
""",
"vi": """Một buổi sáng yên tĩnh

Căn nhà vẫn ngủ. Tôi thức trước báo thức và nằm thêm một lát, nghe không gì cả.

Ngoài kia phố trống và ánh sáng mỏng, thứ ánh sáng chưa quyết định mình muốn thành màu gì. Trong bếp ấm nước kêu một tiếng tách nhỏ. Con mèo băng qua hành lang với vẻ nghiêm túc của một viên chức nhỏ. Tôi pha trà và đứng bên cửa sổ, nhìn người hàng xóm dắt con chó không muốn được dắt đi dạo. Không có gì gấp đang xảy ra, và hiếm khi, không có gì gấp đang chờ đợi. Buổi sáng giống một căn phòng chưa ai bước vào, và tôi không vội bày biện nó.

Bảy giờ rưỡi tôi mở laptop, đọc hai email, rồi gập lại. Deadline của báo cáo là thứ Sáu, mà thứ Sáu còn bốn ngày nữa, một xa xỉ nhỏ tôi định tiêu thật chậm. Có meeting lúc mười giờ, nhưng đến lúc đó những giờ này là của tôi, và tôi định lãng phí chúng cho đúng cách: tách trà thứ hai, một trang tiểu thuyết, cùng một đoạn đọc hai lần vì lần đầu chỉ là lướt qua.

Sau tám giờ phố tìm lại giọng của mình. Xe buýt thở dài ở góc đường, một cửa cuốn kéo lên ồn ào, ai đó cười dưới hai tầng. Yên tĩnh hết, nhưng để lại một thứ gì, như dư vị, như mùi mưa sau mưa. Tôi uống hết trà. Ngày có thể bắt đầu; phần của tôi tôi đã có rồi.
""",
}

out = os.path.join(os.path.dirname(__file__), "..", "Tests", "VisualCorpus")
os.makedirs(out, exist_ok=True)
for lang, text in essays.items():
    with open(os.path.join(out, lang + ".md"), "w", encoding="utf-8") as f:
        f.write(text.strip() + "\n")
print("wrote", len(essays), "essays to", out)