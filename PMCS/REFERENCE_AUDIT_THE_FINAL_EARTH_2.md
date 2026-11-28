# The Final Earth 2 — audit de referință pentru Dream Engine

**Data auditului:** 2026-11-28  
**Rol:** analiză de design pentru faza oraș/colonie Dream Engine.  
**Autoritate:** PMCS Dream Engine rămâne sursa de adevăr. Acest document explică o referință, nu înlocuiește cerințele aprobate.  
**Regula D-014:** adaptăm principii de gameplay, nu copiem cod, asset-uri, nume, poveste, liste exacte de clădiri, valori de balans sau interfața distinctivă.

## 0. Ce versiune a jocului a fost analizată și cât de sigure sunt sursele

Analiza vizează ediția extinsă The Final Earth 2 de pe Steam/iOS/Android, nu numai demo-ul HTML. Dezvoltatorul precizează că edițiile comerciale au mult mai mult conținut. Descrierea oficială prezintă un joc de administrare a unei colonii SF: strângerea resurselor, construirea și cercetarea, dezvoltarea de la o navă de explorare la o metropolă, apoi călătoria spre alte lumi. Pagina dezvoltatorului promovează mii de locuitori simulați și peste 40 de clădiri. Acestea sunt afirmații oficiale de prezentare, nu rezultate de benchmark independente.  
Surse: [pagina dezvoltatorului](https://flori9.itch.io/the-final-earth-2), [pagina Steam](https://store.steampowered.com/app/1180130/The_Final_Earth_2/).

Cea mai recentă actualizare oficială detaliată identificată în timpul auditului este Update 6, din **13 octombrie 2025**. Aceasta documentează îmbunătățiri pentru deplasarea cetățenilor între structuri de acoperiș, poduri, personalizarea clădirilor, grafice de educație, totaluri de producție, inspectoare mai clare și valori exacte la trecerea cursorului peste grafice. Update 5, din 19 octombrie 2024, documentează un scenariu nou, funcții noi pentru modding, traduceri și clădiri care se pot uni prin moduri, istoric complet de producție și personalizare prin selectarea unei culori din oraș. Aceste actualizări sunt utile deoarece arată ce instrumente de management au rămas importante după ce bucla principală era deja stabilită.  
Surse: [arhiva oficială Steam](https://store.steampowered.com/oldnews/?appgroupname=The+Final+Earth+2&appids=1180130&feed=steam_community_announcements&headlines=0), [oglinda SteamDB pentru Update 6](https://steamdb.info/patchnotes/20371535/).

**Etichete de încredere**
- **Oficial:** pagină a dezvoltatorului, magazin sau anunț oficial. Este cea mai bună dovadă pentru funcțiile promovate și modificările publicate.
- **Wiki comunitar:** inventar de mecanici întreținut de jucători. Este util pentru a descoperi relații și categorii, dar poate fi incomplet, învechit sau greșit. Nicio valoare numerică de pe wiki nu devine regulă Dream Engine.
- **Deducție de design:** concluzie inginerească derivată din mecanicile documentate, nu afirmație despre implementarea internă a jocului de referință.

Wiki-ul Fandom consultat avertizează explicit că este învechit și că nu mai trebuie întreținut. Îl folosim doar ca inventar secundar, cu încredere redusă. Când există contradicții, actualizările oficiale au prioritate.  
Sursă: [avertismentul wiki-ului](https://tfe2.fandom.com/wiki/The_Final_Earth_2_Wiki).

## 1. Bucla principală și progresia

The Final Earth 2 nu este doar un constructor de zgârie-nori decorativi. Experiența sa este un joc de management al unei așezări, învelit într-un cadru de explorare SF:

1. Începi cu o așezare mică și trebuie să-i asiguri supraviețuirea.
2. Colectezi materiale și construiești primele locuințe, servicii și clădiri de producție.
3. Oferi oamenilor locuințe și locuri de muncă și le satisfaci nevoile pentru a menține forța de muncă funcțională.
4. Extinzi orașul pe verticală și prin structuri conectate, păstrând traseele de deplasare.
5. Transformi materii prime în materiale și componente avansate; produci și cunoștințe pentru cercetare.
6. Deblochezi clădiri, îmbunătățiri și capabilități.
7. Ridici calitatea vieții și specializezi diferite părți ale orașului.
8. Rezolvi obiective de scenariu, misiuni opționale și obiective de facțiune sau continui liber în Free Play.
9. În etapa avansată folosești rachete și transport inter-lumi pentru a găsi alte lumi, muta oameni/resurse și extinde rețeaua de colonii.

Dezvoltatorul confirmă progresia de la nava inițială la metropolă, colectarea resurselor, cercetarea, navele și teleporterele. Wiki-urile adaugă detalii despre locuitori, producție, servicii, divertisment, transport și cercetare.  
Surse: [descrierea dezvoltatorului](https://flori9.itch.io/the-final-earth-2), [categorii de clădiri](https://tfe2.fandom.com/wiki/Buildings), [resurse](https://tfe2.fandom.com/wiki/Resources).

**Lecția centrală:** progresia este creată de interacțiunea sistemelor. Capacitatea de locuire nu înseamnă automat populație; un loc de muncă nu înseamnă automat producție; o fabrică nu garantează output; multe clădiri nu garantează un oraș sănătos. Locuințele, cetățenii, accesul, nevoile, munca, intrările, ieșirile, depozitarea, cercetarea și transportul trebuie să se susțină reciproc.

Pentru Dream Engine, orașul trebuie să fie jocul principal, nu un tutorial înaintea editorului de rachete. Această prioritate este deja stabilită de D-024 și CITY_PHASE.md.

## 2. Geometria orașului, construcția și conectivitatea

### Ce face referința

Jocul folosește o prezentare laterală, lizibilă, cu dezvoltare verticală și clădiri conectate. Structurile pot fi așezate în relații de vecinătate, pe acoperișuri sau pe platforme. Conectivitatea nu este doar decorativă: Update 6 a adăugat deplasarea cetățenilor între unele clădiri de acoperiș și structurile din stânga/dreapta, inclusiv conexiuni prin poduri. Au fost îmbunătățite și colorarea/variantele clădirilor vecine.  
Surse: [Update 6 oficial](https://store.steampowered.com/oldnews/?appgroupname=The+Final+Earth+2&appids=1180130&feed=steam_community_announcements&headlines=0), [detaliile Update 6](https://steamdb.info/patchnotes/20371535/).

### Ce contează mecanic

- Fiecare clădire ocupă un footprint.
- Amplasarea poate influența vecinătatea, accesul, extinderea ulterioară și traseele cetățenilor.
- Construcția pe mai multe niveluri creează decizii de planificare, nu doar umplerea terenului liber.
- Podurile și conexiunile speciale permit extinderea fără ca toate clădirile să se atingă direct.
- Două clădiri aparent apropiate nu sunt neapărat conectate. Remedierea bugului din commute explorer demonstrează importanța unui graf real de conexiuni.
- Personalizarea vizuală trebuie separată de funcția clădirii și de starea autoritară a simulării.

### Adaptarea Dream Engine

Păstrăm D-017–D-019: coordonate radiale/sferice, prezentare locală laterală D-025 și topologie subterană persistentă când acel sistem va fi implementat. Nu copiem geometria verticală a orașului de referință drept model de lume. Camera laterală este o proiecție a suprafeței proprii Dream Engine, nu înlocuiește coordonatele planetei.

Contractul de amplasare trebuie să ajungă să acopere:
- ID stabil pentru definiție și instanță;
- footprint, orientare, teren/sector valid, suprapunere și reguli de acces;
- cost, durată, stare de construcție și anulare cu refund;
- capacitate de locuire și posturi de lucru;
- stare de funcționare, întreținere și reparație;
- rețete, cerere de energie/apă, depozitare și raza serviciilor;
- ramuri de upgrade, moduri de operare, calitate și variante vizuale;
- reguli de vecinătate/conectare doar când au efect real;
- demolare și relocare;
- schemă de salvare și migrare.

Nu implementăm toate câmpurile ca placeholder gol. Adăugăm fiecare proprietate odată cu primul vertical slice care are nevoie de ea, conform D-022.

## 3. Tipuri de clădiri și roluri

Wiki-ul comunității grupează clădirile în locuințe, producție, servicii, divertisment, transport, clădiri unice și decorațiuni/natură. Categoriile sunt utile ca model de roluri, nu ca listă de copiat.  
Surse: [indexul de clădiri](https://tfe2.fandom.com/wiki/Buildings), [indexul de clădiri de pe pagina de research](https://tfe2.fandom.com/wiki/Research).

### 3.1 Locuințe

Locuințele nu sunt doar un contor de populație. Ele oferă capacitate și contribuie la calitatea vieții. Wiki-ul descrie cetățeni care se întorc acasă sau merg la divertisment în anumite momente ale zilei. Lecția este că locuința are capacitate, potrivire, calitate, ocupare și relație explicită cu cetățeanul.

În Dream Engine, capacitatea locuinței trebuie separată de ocuparea reală și de fericirea cetățeanului. Nu atribuim un cetățean unei case fără loc/capacitate validă. Calitatea locuinței trebuie explicabilă, îmbunătățibilă și capabilă de compromisuri. Nu adoptăm numele, lista sau punctajele caselor din referință.  
Surse: [Buildings](https://tfe2.fandom.com/wiki/Buildings), [Happiness](https://tfe2.fandom.com/wiki/Happiness).

### 3.2 Producție

Wiki-ul descrie clădiri care creează locuri de muncă și colectează sau rafinează resurse. Exemplele includ tăierea lemnului, extragerea pietrei, ferme, explorare, componente mecanice, laboratoare, plantații și fabricarea metalelor rafinate/cipurilor. Menționează influența condiției cetățenilor asupra productivității și tendința de a lucra aproape de locuință; nu tratăm aceste observații ca formule verificate.  
Sursă: [Production](https://tfe2.fandom.com/wiki/Production).

Idei de adaptat:
- posturile sunt finite;
- clădirile transformă intrări în ieșiri sau extrag dintr-o sursă reală;
- lucrătorii și starea lor afectează output-ul efectiv;
- o clădire poate fi inactivă, subdimensionată ca personal, fără intrări, limitată de energie, blocată de depozitare sau operațională;
- rata teoretică și cantitatea efectiv produsă sunt metrici diferite;
- upgrade-urile/modurile pot crește viteza cu un cost suplimentar ori cu efecte secundare;
- apropierea și naveta pot influența repartizarea dacă sunt implementate ca reguli explicite.

Exemplul fabricii de componente mecanice din wiki descrie o rețetă de conversie, capacitate limitată de muncă, cercetare, upgrade care reduce consumul și moduri de operare cu compromisuri. Este un exemplu util de upgrade care schimbă o ecuație reală, nu doar un nivel abstract.  
Sursă: [Machine Parts Factory](https://tfe2.fandom.com/wiki/Machine_Parts_Factory).

Nu copiem clădirea, rețeta sau bonusul de vecinătate. Rețetele, limitele de personal, efectele upgrade-urilor și modurile de operare trebuie să fie configurabile și inspectabile.

### 3.3 Servicii

Inventarul comunitar include educație, biblioteci, îmbunătățirea calității hranei și servicii medicale. Descrierile conectează aceste servicii la starea oamenilor, la productivitatea viitoare și la longevitate.  
Sursă: [Services](https://tfe2.fandom.com/wiki/Services).

Modelul Dream Engine trebuie să distingă:
- acoperire nominală de acces efectiv;
- capacitate de cerere;
- existența clădirii de funcționarea ei cu personal și intrări;
- calitatea serviciului de simpla prezență;
- satisfacerea directă a nevoii de efectele pe termen lung, cum ar fi educația sau sănătatea.

Nu declarăm sistemul de servicii complet după adăugarea unei singure pompe de apă. CITY_PHASE.md cere locuințe, mâncare, apă, salubritate, siguranță, sănătate, educație, recreere/socializare, cu reguli reale de capacitate și acces. Orice amânare trebuie justificată la City Completion Gate.

### 3.4 Divertisment, socializare și natură

Indexul comunitar enumeră localuri sociale, parcuri, grădini, muzee, săli de jocuri și structuri specializate. Pagina comunitară pentru fericire separă contribuțiile de locuință, scop, divertisment, educație și sănătate, iar divertismentul are mai multe categorii. Aceste categorii sunt întreținute de comunitate și nu sunt o formulă oficială de simulare.  
Surse: [Entertainment](https://tfe2.fandom.com/wiki/Entertainment), [Happiness](https://tfe2.fandom.com/wiki/Happiness), [Botanical Gardens](https://tfe2.fandom.com/wiki/Botanical_Gardens).

Lecția este varietatea și substituția: oameni sau situații diferite pot beneficia de forme diferite de recreere, iar mai multe clădiri pot contribui la același rezultat. Dream Engine ar trebui să înceapă cu un set restrâns și coerent, extins prin date, nu prin zeci de clădiri hard-coded asemănătoare referinței.

### 3.5 Transport și structuri speciale

Wiki-ul transportului descrie legături orizontale/verticale, poduri, teleportere, trenuri, platforme, rampe de aterizare și structuri prin care navele trec prin oraș. Lista include și transport de etapă spațială.  
Sursă: [Transportation](https://tfe2.fandom.com/wiki/Transportation).

Mecanici abstracte utile:
- graf de rute, nu presupunere vizuală de conectivitate;
- timp/capacitate de deplasare când contează;
- noduri de transfer și călătorii cu segmente multiple;
- verificarea accesului între case, joburi, servicii și destinații;
- diagnostic care explică de ce un cetățean nu poate ajunge;
- tehnologii diferite de transport deblocate progresiv.

În faza actuală Dream Engine implementăm doar accesul și traseele relevante pentru oraș. Teleporterele, docurile orbitale, tunelurile pentru rachete și transportul interplanetar rămân ascunse și neimplementate ca funcții jucabile sub D-024.

### 3.6 Clădiri unice/specializate

Referința folosește structuri speciale pentru capabilități și progresie: administrație, centre de cercetare, observatoare, ateliere și sedii de facțiuni. Asta demonstrează că o clădire poate debloca un sistem de management, nu doar produce o resursă.  
Sursă: [indexul comunitar de clădiri și research](https://tfe2.fandom.com/wiki/Research).

Dream Engine ar trebui să ofere astfel de capabilități prin module și evenimente, nu prin excepții într-un manager global. Exemple originale posibile: centru civic, institut de cercetare specializat, bursă logistică, adunare publică. Sunt doar exemple, nu conținut aprobat.

## 4. Cetățeni, joburi și viața de zi cu zi

Dezvoltatorul promovează mii de locuitori simulați. Wiki-ul descrie joburi în clădiri productive, locuitori cu case, mers la lucru, servicii/divertisment și trasee. Update-ul oficial din 2025 a continuat să îmbunătățească deplasarea pe acoperișuri și commute explorer.  
Surse: [pagina dezvoltatorului](https://flori9.itch.io/the-final-earth-2), [Production](https://tfe2.fandom.com/wiki/Production), [Update 6](https://steamdb.info/patchnotes/20371535/).

### 4.1 Cetățeanul ca entitate

Cetățeanul trebuie să fie individ persistent, nu doar unitate dintr-un total. Pentru Dream Engine, în acord cu GAMEPLAY.md și City Completion Gate:
- ID stabil și stare de viață;
- vârstă/etapă de viață unde regulile alese o susțin;
- locuință și potrivire a locuinței;
- job/loc de muncă și stare de angajare;
- aptitudini, educație, experiență și istoric de lucru;
- nevoi, sănătate, fericire și trăsături relevante;
- activitate curentă și rutină;
- rută/acces sau motivul pentru care ruta nu există;
- istoric suficient de modificări pentru a explica situația curentă.

Animația grafică nu este autoritatea cetățeanului. Un sprite care merge trebuie să reprezinte starea domeniului, nu să o înlocuiască.

### 4.2 Repartizarea forței de muncă

Modelul de producție conectează capacitatea de job cu cetățeni reali. Dream Engine trebuie să ofere:
- repartizare manuală;
- priorități pe joburi;
- repartizare automată opțională;
- potrivire după aptitudini/educație;
- număr limitat de posturi;
- stări: nealocat, șomer, bolnav, absent, suprasolicitat;
- acces/navetă casă–serviciu dacă există pathfinding;
- inspector care explică de ce cineva a primit/pierdut un job;
- posibilitate de override pentru ca automatizarea să nu elimine controlul jucătorului.

Repartizarea automată este o facilitate, nu o sursă magică de productivitate. Nu poate inventa angajați și nu poate depăși capacitatea posturilor.

### 4.3 Rutine și viață vizibilă

Orașul este ușor de înțeles când oamenii folosesc spațiile construite. Direcția D-025 cere cetățeni vizibili care merg, lucrează și se întorc acasă. Rutinele vizuale trebuie să corespundă stărilor reale de program și job. Un cetățean animat mergând la o clădire care nu îl angajează ar distruge încrederea.

Model minim recomandat:
1. determină activitatea din program/starea autoritară;
2. alege destinația validă: casă, job, serviciu, recreere sau altă activitate;
3. verifică dacă există rută;
4. simulează deplasarea la nivelul de detaliu potrivit;
5. afișează un motiv inteligibil pentru blocaj, boală, șomaj sau inactivitate.

Orarul exact zilnic este încă o decizie Dream Engine; nu copiem ceasul sau vârstele jocului de referință.

## 5. Nevoi, fericire, sănătate și productivitate

Pagina comunitară despre fericire descrie un rezultat compozit legat de locuință, scop, divertisment, educație și sănătate. Ea spune și că fericirea influențează viteza muncii în referință. Categoriile sunt utile pentru relații cauzale, nu ca formulă sau multiplicatori Dream Engine.  
Sursă: [Happiness](https://tfe2.fandom.com/wiki/Happiness).

### 5.1 Sistemul de nevoi

O nevoie ar trebui să aibă:
- valoare/stare curentă;
- cerere sau rată de degradare;
- aprovizionare efectivă;
- calitate/acoperire;
- accesibilitate;
- capacitate;
- durata lipsei;
- consecințe și recuperare;
- explicație în limbaj simplu.

Nevoia nu este satisfăcută doar pentru că există o clădire undeva. Fără personal, input, capacitate, energie sau rută, serviciul efectiv poate fi zero sau redus.

### 5.2 Fericirea trebuie explicată

Categoriile referinței sugerează cinci direcții mari: condiții de locuire, rol cu sens, recreere/social, educație și sănătate. PMCS Dream Engine include deja factori explicabili precum nevoi, sănătate, muncă, navetă, siguranță, politici și oportunități sociale/recreative.

Model recomandat:
- calculează contribuții separate;
- arată factorii pozitivi/negativi în inspector;
- agregă la nivel de cartier/oraș fără să ascundă cazurile individuale;
- conectează fericirea la efecte prin formule explicite și testabile;
- arată ce acțiune poate îmbunătăți o valoare slabă.

Nu copiem scala 0–125 sau multiplicatorii vitezei de lucru din wiki. Ei nu sunt acceptați în PMCS și nu sunt necesari pentru a prelua lecția de design.

### 5.3 Sănătate și efecte pe termen lung

Medicina necesită personal, provizii, costuri de operare, capacitate și acces. Modificările sănătății trebuie să aibă cauze identificabile: boală, accident, pericole, nutriție, salubritate sau tratament. Nu introducem moarte aleatorie ori pierdere arbitrară de sănătate doar pentru a crea dificultate.

### 5.4 Bucla pozitivă și negativă

Bucla utilă:

**locuințe și servicii → stare bună a cetățenilor → prezență și muncă fiabile → producție → resurse pentru extindere/upgrade → servicii și locuințe mai bune → stare mai bună a cetățenilor.**

Și invers:

**lipsuri sau acces slab → nevoi/sănătate/fericire mai slabe → absențe și output redus → stocuri mai mici → lipsuri suplimentare.**

Jucătorul are nevoie de avertismente timpurii și instrumente pentru oprirea spiralei. Simularea nu trebuie să ascundă cauza eșecului orașului.

## 6. Economia resurselor și lanțurile de producție

Wiki-ul comunitar listează hrană, lemn, piatră, cunoaștere, componente mecanice, metale rafinate și cipuri. Conținutul mai nou menționează și resurse suplimentare, inclusiv grafen. Lista depinde de versiune/conținut și nu este un catalog obligatoriu Dream Engine.  
Surse: [Resources](https://tfe2.fandom.com/wiki/Resources), [Update 6](https://steamdb.info/patchnotes/20371535/).

### 6.1 Clase de resurse

Categoriile funcționale utile sunt:
- resurse de supraviețuire/consum;
- materii prime de construcție;
- resurse naturale extrase;
- materiale rafinate;
- componente fabricate;
- cercetare/cunoaștere;
- resurse speciale/de etapă avansată.

Dream Engine își definește propriile resurse și unități. Nu copiem numele sau rețetele referinței.

### 6.2 Rețete și constrângeri

O operație productivă trebuie să definească, când este relevant:
- intrări și cantități;
- ieșiri și cantități;
- timp/rata de lucru;
- necesar de personal;
- energie/apă/utilități;
- capacitate de depozitare și blocaj la ieșire;
- sursa validă pentru extracție;
- efectele calității, upgrade-urilor și modurilor;
- întreținere/uzură dacă este acceptată;
- cerințe de locație, acces și transport.

Rezultatul real este limitat de cea mai restrictivă constrângere activă: muncă, intrări, energie, apă, sursa disponibilă, transport sau depozitare. Este mai informativ decât un bonus generic de productivitate.

### 6.3 Inventare și transport

Adaptăm principiul lanțurilor multiple, dar CITY_PHASE.md cere stocare și logistică locală. Nu folosim un singur stoc global prin care orice clădire consumă resursele oricărei alte clădiri, indiferent de conectivitate. Urmărim transferul, sursa, destinația, cantitatea și timpul, iar blocajele trebuie explicate.

### 6.4 Analitice

Update 5 a introdus istoric de producție pe toată durata jocului; Update 6 a adăugat valori exacte la hover în grafice și totaluri de producție mai clare pentru fabrici. Rezultă două nevoi diferite:
- tendință: cum se schimbă stocul și producția/consumul în timp;
- explicație: ce clădiri/lucrători/rețete au produs cantitatea respectivă.

Dream Engine trebuie să planifice istoric de stoc, producție/consum, cauze de blocaj și estimări ale lipsurilor. Afișăm întâi rezumatul, iar graficele detaliate sunt la cerere.  
Surse: [arhiva oficială](https://store.steampowered.com/oldnews/?appgroupname=The+Final+Earth+2&appids=1180130&feed=steam_community_announcements&headlines=0), [Update 6](https://steamdb.info/patchnotes/20371535/).

## 7. Cercetare, upgrade-uri și specializare

Wiki-ul comunitar descrie folosirea cunoașterii și a altor resurse pentru deblocarea clădirilor și upgrade-urilor și prezintă exemple de cercetare specifică clădirilor. Economia exactă a achizițiilor este specifică referinței și nu trebuie copiată.  
Sursă: [Research](https://tfe2.fandom.com/wiki/Research).

### 7.1 Cercetarea ca graf de capabilități

Sistemul Dream Engine ar trebui să aibă:
- ID-uri stabile;
- prerechizite explicite și rute alternative unde au sens;
- costuri de timp, personal și resurse;
- efecte care numesc precis capabilitatea deblocată;
- progres și blocaje vizibile;
- preview clar al schimbării;
- stare persistentă/versionată;
- puncte data-driven de extensie pentru moduri.

Un graf ramificat oferă jucătorului strategii diferite de specializare, în loc de o singură listă liniară.

### 7.2 Upgrade-uri și moduri de operare

Separăm:
- upgrade permanent al clădirii: capacitate, eficiență, rețetă sau calitate;
- mod de operare: alegere temporară cu costuri și compromisuri;
- personalizare vizuală: aspect fără efect mecanic;
- tehnologie globală: regulă sau deblocare la nivel de oraș.

Înainte de activare, un mod trebuie să explice avantajele și efectele secundare. O creștere a vitezei care consumă mai multe intrări poate agrava un alt deficit.

### 7.3 Cercetare și libertatea jucătorului

Tutorialul arată un lanț scurt înainte de a expune tot graful. Sandbox-ul de după tutorial rămâne nerestricționat conform D-015. Cercetarea deschide opțiuni, nu blochează arbitrar acțiuni obișnuite prin niveluri artificiale.

## 8. Politici, administrație, facțiuni și evenimente

Wiki-ul include o clădire de tip City Hall și politici descrise ca toggle-uri cu avantaje și dezavantaje, cum ar fi raționalizarea hranei sau ore suplimentare. Este o sursă comunitară cu încredere redusă, dar ilustrează tiparul general: politica poate îmbunătăți un sistem în timp ce îl înrăutățește pe altul.  
Sursă: [City Hall](https://tfe2.fandom.com/wiki/City_Hall).

Pentru Dream Engine, sistemul primarului din D-011 este diferit și rămâne autoritar. Primarul începe ca sfătuitor și câștigă autonomie limitată prin delegare; acțiunile sale trebuie înregistrate, inspectabile, supravegheabile, suprascrise sau oprite unde este sigur.

Un cadru de politici/evenimente trebuie să modeleze:
- domeniul și cetățenii/clădirile afectate;
- beneficii și costuri;
- durată, trigger și condiții de încheiere;
- resurse, forță de muncă sau aprobare necesară;
- grupuri afectate și efecte inegale;
- alegeri și consecințe cauzale;
- istoric/audit;
- înregistrare și validare prin API-ul de modding.

Facțiunile pot crea obiective opționale și interese diferite, dar nu trebuie să fie complexitate obligatorie în primul tutorial. Nu copiem grupurile, personajele, povestea sau misiunile numite ale referinței.

## 9. Scenarii, obiective și sandbox

Dezvoltatorul promovează scenarii narative și Free Play. Update-urile oficiale documentează adăugarea scenariului Hippie Commune, misiuni secundare care deblochează clădiri/tehnologii/variante și scenariul de Free Play Nano World. Asta confirmă diferența dintre o secvență ghidată de obiective și un sandbox persistent.  
Surse: [descrierea dezvoltatorului](https://flori9.itch.io/the-final-earth-2), [arhiva Update 4/5/6](https://store.steampowered.com/oldnews/?appgroupname=The+Final+Earth+2&appids=1180130&feed=steam_community_announcements&headlines=0).

Decizia D-015 Dream Engine rămâne: tutorial ghidat și apoi sandbox deschis; nu o înlocuim cu o campanie obligatorie. Putem adapta misiuni opționale:
- învață o operație;
- încurajează experimentarea;
- deblochează un unlock sau cosmetic original dacă se potrivește;
- nu invalidează sandbox-ul și nu restrânge libertatea după tutorial.

Scenariile trebuie să fie data-driven și separate de simularea autoritară. Aceeași simulare suportă tutorialul și jocul liber.

## 10. Spațiu și progresie între lumi — doar etapa ulterioară

Descrierea dezvoltatorului include nave, alte lumi și teleportere. Wiki-ul descrie roluri de echipaj, compromisuri între timp și resurse, descoperire de lumi/resurse/schițe și transportul resurselor și oamenilor. Acestea sunt materiale de referință pentru jocul avansat, nu mandat de implementare în faza curentă.  
Surse: [descrierea dezvoltatorului](https://flori9.itch.io/the-final-earth-2), [Rocket Launch Platform — wiki comunitar](https://tfe2.fandom.com/wiki/Rocket_Launch_Platform).

**Limita Dream Engine:** D-024 interzice spațiul jucabil în actuala fază de oraș. Păstrăm doar contractele deja cerute explicit în PMCS; nu construim module goale speculative, destinații false, butoane false de rachetă sau recompense inventate acum. D-020 păstrează destinația v1 după City Completion Gate. Spațiul este amânat, nu eliminat.

Când începe faza spațială, orașul va schimba resurse, cercetare, oameni și date despre colonii prin contracte explicite între module. Fizica rachetelor și coordonatele corpurilor cerești nu intră în modulul colony.

## 11. Audit UI și arhitectura informației

Actualizările oficiale din 2024–2025 oferă semnale clare despre instrumentele de management:
- editor care expune simultan opțiunile de personalizare;
- istoric de resurse pe toată durata jocului;
- valori exacte la hover în grafice;
- inspectoare care arată dacă boost-urile influențează clădirea;
- totaluri de producție mai clare;
- grafic de educație;
- commute explorer corect privind conectivitatea;
- variante vizuale și eșantionare de culoare;
- scurtături de selecție/construcție pentru acțiuni repetate.

Surse: [arhiva oficială](https://store.steampowered.com/oldnews/?appgroupname=The+Final+Earth+2&appids=1180130&feed=steam_community_announcements&headlines=0), [Update 6](https://steamdb.info/patchnotes/20371535/), [Update 5](https://steamdb.info/patchnotes/20371535/).

### 11.1 Straturi de informație utile

1. **Status persistent sus:** doar resurse esențiale, populație, zi/fază și alerte urgente; nu toate resursele simultan.
2. **Bară de construcție/acțiuni:** categorii clare, preview, cost și disponibilitate; ghost de plasare cu motiv valid/invalid.
3. **Selecție în lume:** atingerea unei clădiri/cetățean selectează entitatea reală și deschide un panou contextual compact.
4. **Inspector de clădire:** stare, capacitate/ocupare, lucrători, intrări/ieșiri, operare, upgrade-uri, servicii și probleme acționabile.
5. **Inspector de cetățean:** casă, job, nevoi, sănătate, factori de fericire, activitate curentă și motivul inactivității/absenței.
6. **Analitice:** grafice la cerere, istoric stocuri, producție/consum, diagnostic navetă/rute, acoperire servicii și prognoze.
7. **Cercetare/politici:** prerechizite, cost, durată, efecte estimate, riscuri și deblocări ulterioare.
8. **Personalizare:** separă aspectul de upgrade-ul mecanic; prezintă opțiunile fără a ascunde consecințele.
9. **Alerte:** cauză → impact → acțiune recomandată; agregă notificările pentru a evita spamul.
10. **Accesibilitate/setări:** text scalabil, mișcare redusă, contrast, status independent de culoare, safe areas, sensibilitate input, română/engleză.

### 11.2 Ce nu trebuie copiat

Nu reproducem layout-ul exact, iconografia, paleta, fonturile, sprite-urile, butoanele, cardurile, compoziția inspectorului, textele, animațiile sau limbajul vizual distinctiv al referinței. D-025 acceptă doar convenții largi de gen: oraș lateral, resurse vizibile sus, acțiuni de construcție jos, tap pentru selecție/plasare și panouri compacte. Interfața Dream Engine trebuie desenată independent.

### 11.3 UI contextual original Dream Engine — D-027

Interfața orașului este un **strat contextual**, nu identitatea întregului joc:
- În faza orașului arată resurse/alerte, construcție și plasare, inspectoare cetățean/clădire și analitice.
- Implementarea și starea UI sunt separate de simularea coloniei și de randarea lumii. UI trimite comenzi prin contracte; nu deține cetățeni, resurse, amplasare sau camera.
- D-024 păstrează acum camera în oraș/regiunea locală și ascunde toate controalele spațiale. Nu arătăm HUD orbital înainte să existe faza spațială.
- În faza spațială viitoare, când contextul lumii persistente trece la zbor/orbită, **HUD-ul de oraș și instrumentele de construcție se ascund automat prin fade**. Poate apărea separat interfața contextuală pentru zbor/orbită. Indicatorii globali comuni pot rămâne doar dacă mai sunt utili.
- Aceasta este o schimbare de context UI în aceeași sesiune/lume persistentă. Nu schimbă scena într-o simulare spațială duplicată, nu reîncarcă colonia, nu modifică starea jocului și nu avansează timpul doar pentru că s-a mișcat camera.
- Vizibilitatea este comandată de o stare explicită a contextului de prezentare, nu de verificări ad-hoc ale coordonatelor pixelilor sau de verificări disparate ale zoomului. Numele exacte ale stărilor și pragurile se definesc când implementăm integrarea spațială reală.
- UI-ul ascuns nu trebuie să mai primească input. La revenirea în oraș, HUD-ul se restaurează previzibil, fără resetarea sau duplicarea coloniei.

Layout-ul exact, identitatea vizuală, gesturile, safe areas, breakpoints și animațiile sunt încă **design propus**, nu funcționalități implementate.

## 12. Performanță și simulare la scară

Dezvoltatorul promovează mii de locuitori simulați. Actualizările oficiale arată muncă continuă asupra deplasării, conectivității rutelor, afișării producției și graficelor. Lecția este să păstrăm simularea și interfața lizibile la scară, nu să presupunem că actualizarea completă a fiecărui cetățean la fiecare cadru este ieftină.  
Surse: [pagina dezvoltatorului](https://flori9.itch.io/the-final-earth-2), [Update 6](https://steamdb.info/patchnotes/20371535/).

Dream Engine trebuie să urmeze PERFORMANCE_AND_SIMULATION.md și D-016:
- starea autoritară a cetățenilor, inventarelor, producției și așezării persistă independent de sprite-uri;
- entitățile apropiate pot primi mișcare/randare detaliată;
- populația și clădirile îndepărtate pot folosi agregare sau update-uri mai rare, păstrând rezultatele economice și populația;
- listele, graficele și inspectoarele UI se încarcă la cerere;
- LOD de randare nu șterge entități din joc;
- testele deterministe agregate verifică simularea lungă și salvarea/încărcarea;
- profilăm CPU, memoria, GPU, draw calls, frame time, bateria și temperatura pe Android ARM64;
- nu afirmăm o țintă de populație ori buget de performanță fără măsurători pe dispozitiv.

Comentariile jucătorilor despre scăderi FPS în orașe mari sunt anecdotice, nu benchmark. Pot motiva teste de stres, nu pot fi citate drept măsurătoare.

## 13. Puncte forte și riscuri

### Puncte forte de învățat
- **Sisteme conectate:** cetățeni, clădiri, nevoi, joburi, producție, cercetare și deplasare produc efecte în tot orașul.
- **Activitate vizibilă:** oamenii folosesc spațiile construite; orașul pare locuit.
- **Progresie cu scop:** materiale noi și cercetare justifică extinderea și specializarea.
- **Feedback de management:** graficele, inspectoarele, rutele și valorile exacte explică ce se întâmplă.
- **Exprimare personală:** variantele și personalizarea fac orașele diferite fără a schimba simularea de bază.
- **Ritmuri multiple:** scenariile dau structură, iar free play susține creșterea liberă.
- **Extensibilitate:** update-urile oficiale arată extinderea prin scenarii/moduri; DMod Dream Engine rămâne contractul nostru propriu.

### Riscuri și contramăsuri
- Fericire/productivitate opacă → contribuții explicabile per cetățean.
- Blocaje de producție care par bug-uri → arătăm separat lipsa intrărilor, lucrătorilor, energiei, depozitării, rutelor și sursei.
- Transport aparent conectat dar în realitate rupt → un graf autoritar și teste/diagnostic.
- Prea multe resurse prea devreme → dezvăluire progresivă și unlock-uri dependente de progresie.
- HUD supraîncărcat → status principal mic, detalii în inspectoare/analitice.
- Cost de simulare în endgame → simulation tiers măsurate și LOD.
- Decor confundat cu gameplay → decorul nu se prezintă drept resursă/clădire autoritară.
- Copiere accidentală de balans → fiecare parametru numeric primește justificare Dream Engine și teste.
- Derivă între moduri UI → o singură sesiune de lume, o singură stare autoritară și interfețe contextuale.

## 14. Mapare la PMCS și prioritate

Acest audit nu schimbă ordinea acceptată. Tabelul arată cum citim PMCS, nu permite pornirea tuturor sistemelor simultan.

| Sistem de referință | Modul Dream Engine | Faza actuală? | Adaptare |
|---|---|---|---|
| Aspect și plasare oraș | colony, world, rendering | Da | coordonate radiale + proiecție D-025 |
| Locuințe și populație | colony | Da | identitate persistentă și capacitate |
| Joburi/rutine cetățeni | colony + mișcare/prezentare la nevoie | Da | posturi reale, rutare și program |
| Nevoi/fericire/sănătate | colony | Da | factori explicați, servicii reale |
| Producție/lanțuri | colony/economie | Da | rețete, lucrători, intrări/ieșiri, logistică |
| Servicii/recreere | colony/servicii | Da | capacitate, acces, calitate, personal |
| Transport/trasee urbane | world/transport când e justificat | Da | graf real, diagnostic; fără module goale |
| Research/upgrade | progresie colony | Da | ramificat, persistent, data-driven |
| Politici/evenimente/facțiuni/primar | guvernanță | Da | D-011, autonomie explicabilă |
| Grafice/inspectoare/căutare | UI/analitice | Da | la cerere, mobil, cauzal |
| Tutorial/free sandbox | UI tutorial/scenario | Da | D-015 |
| Salvări/migrare | save + module proprietare | Da | ID-uri stabile și versiuni |
| Extensii DMod | modding + domenii | Da | GDScript/JSON/scenes/assets |
| Rachete/lansare/orbite | vehicles/physics/world | **Nu — după City Gate** | D-020, D-024 |
| Alte lumi/stații/logistică inter-lumi | world/space infrastructure | **Nu — după City Gate** | D-020 |
| Tranziție oraș–planetă–spațiu | world view + UI contextual | **Nu — după City Gate** | D-023 și D-027 în aceeași sesiune |

### Ordine sugerată pentru vertical slices în oraș

1. Reconstituim fundația Godot minimă, oficială și reproductibilă și prezentarea orașului, după acest audit și contractele modulelor.
2. Stabilim cetățeanul persistent, legăturile casă/job, nevoile și inspectarea.
3. Construim catalogul de clădiri data-driven cu amplasare, costuri, construcție, capacități și stări.
4. Adăugăm inventare locale, rețete, producție în lanț, utilități și explicații de blocaj.
5. Adăugăm rute/navetă, acoperirea serviciilor și serviciile principale rămase.
6. Adăugăm schimbări sustenabile de populație, sănătate/fericire și rutine.
7. Adăugăm ramuri de cercetare, upgrade-uri și compromisuri de politici.
8. Adăugăm evenimente, facțiuni și delegarea limitată a primarului.
9. Adăugăm suprafață/subteran în acord cu D-017–D-019.
10. Adăugăm analitice, tutorial/sandbox, salvări solide, DMod, profilare și validare Android.
11. Revizuim City Completion Gate cu utilizatorul. Abia apoi pornim roadmap-ul spațial.

Fiecare slice trebuie să fie mic, modular, testat și documentat în modulul său. Un buton sau o animație nu înseamnă că funcția este completă.

## 15. Concluzie

Lecția transferabilă din The Final Earth 2 este **bucla sistemică a orașului**: jocul devine interesant când oamenii, locuințele, joburile, nevoile, serviciile, producția, transportul, cercetarea și deciziile jucătorului se influențează reciproc, iar UI-ul face relațiile ușor de înțeles.

Dream Engine trebuie să urmărească o profunzime comparabilă a sistemelor, dar să rămână distinct:
- lume radială/sferică, nu geometria de oraș copiată;
- prezentare laterală D-025 ca vedere a aceleiași suprafețe;
- clădiri, resurse, reguli de cetățeni, progresie, limbaj vizual, poveste și UI originale;
- arhitectură modulară Godot și DMod conform PMCS;
- design mobile-first și interacțiuni tactile;
- completarea orașului înainte de spațiul jucabil;
- o singură lume persistentă, cu UI-ul de oraș ascuns automat când intrăm în viitorul context spațial.

**Auditul nu adoptă niciun balans exact, număr de conținut, catalog de clădiri, cod, grafică, nume sau UI distinctiv din The Final Earth 2.**

## Surse și nivel de încredere

### Surse oficiale/dezvoltator
1. [The Final Earth 2 — pagina dezvoltatorului pe itch.io](https://flori9.itch.io/the-final-earth-2) — diferența dintre ediții, descriere, mii de locuitori, 40+ clădiri, scenarii și free play.
2. [The Final Earth 2 — pagina Steam](https://store.steampowered.com/app/1180130/The_Final_Earth_2/) — ediția comercială și informațiile magazinului.
3. [Arhiva oficială de anunțuri Steam](https://store.steampowered.com/oldnews/?appgroupname=The+Final+Earth+2&appids=1180130&feed=steam_community_announcements&headlines=0) — Update 6 (13 octombrie 2025), Update 5 (19 octombrie 2024), Update 4 (8 august 2024), Update 3 (3 iulie 2023) și note mai vechi.
4. [Oglinda SteamDB a Update 6](https://steamdb.info/patchnotes/20371535/) — note detaliate din 13 octombrie 2025; oglindă secundară a anunțului dezvoltatorului.

### Surse comunitare — încredere mai redusă
5. [Buildings](https://tfe2.fandom.com/wiki/Buildings) — categorii funcționale.
6. [Production](https://tfe2.fandom.com/wiki/Production) — joburi, colectare și rafinare.
7. [Resources](https://tfe2.fandom.com/wiki/Resources) — roluri de resurse.
8. [Services](https://tfe2.fandom.com/wiki/Services) — educație, calitatea hranei și medicină.
9. [Entertainment](https://tfe2.fandom.com/wiki/Entertainment) — categorii de recreere.
10. [Happiness](https://tfe2.fandom.com/wiki/Happiness) — factori comunitar-descriși și relația cu munca; valorile exacte sunt excluse.
11. [Transportation](https://tfe2.fandom.com/wiki/Transportation) — categorii comunitar-descrise de transport.
12. [Research](https://tfe2.fandom.com/wiki/Research) — exemple de upgrade și progresie.
13. [City Hall](https://tfe2.fandom.com/wiki/City_Hall) — exemple comunitare de compromisuri de politici.
14. [Rocket Launch Platform](https://tfe2.fandom.com/wiki/Rocket_Launch_Platform) — echipaj/misiuni/transport resurse; referință doar pentru faza ulterioară.
15. [Avertismentul wiki-ului](https://tfe2.fandom.com/wiki/The_Final_Earth_2_Wiki) — declară wiki-ul învechit, motiv pentru care rămâne sursă secundară.
