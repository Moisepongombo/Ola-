# Tests

## Tests automatiques (`OlaTests/`)

| Domaine | Ce qui est vérifié |
|---|---|
| `ReplyParser` | Texte et cartes de messages séparés ; balises cachées pendant l'écriture ; gagnants, tâches et réflexions lus |
| Vision | Noms des couleurs dominantes |
| Texte et RAG | Accents retirés ; détection d'un message recopié ; l'exemple le plus proche est bien choisi |
| Défis | Même défi toute la journée ; pas de défi déjà fait dans les 30 derniers jours ; format de date |
| Faits | 3 faits différents par jour ; les 4 bibliothèques JSON se chargent |
| Sécurité | Seules les adresses `https` sans identifiants sont acceptées ; règles dangereuses refusées ; l'analyseur RSS ne garde que du texte ; lecture des dates des outils |

Ils sont lancés automatiquement à chaque compilation sur GitHub (étape « Tests unitaires »), ou avec ⌘U dans Xcode.

## Liste de vérification manuelle (sur l'iPhone)

**Sécurité**
- [ ] À l'ouverture, Face ID est demandé.
- [ ] Passe à une autre app et reviens : Face ID est redemandé.
- [ ] Dans le sélecteur d'apps, l'écran d'Ola est flouté.
- [ ] Une notification de tâche n'affiche pas son titre sur l'écran verrouillé (réglage par défaut).
- [ ] Copier un message, puis coller sur le Mac : rien ne doit arriver (copie locale).

**Cerveau**
- [ ] Premier lancement : « Télécharger le cerveau d'Ola » → la barre de progression avance, puis l'IA répond.

**Hors ligne**
- [ ] Mode avion activé : discuter avec Ola, avec Rebond, envoyer une capture, jouer, ajouter une tâche, voir le défi et le fait du jour. Tout doit marcher.
- [ ] Mode avion : « Faire le point » dans Le monde affiche un message clair (pas de crash).

**IA**
- [ ] Rebond : envoyer une capture de conversation → analyse, 2 ou 3 cartes de messages, pas de copie des exemples.
- [ ] Rebond : envoyer une photo de profil → « ce que je remarque », compliment précis, rien sur le corps.
- [ ] Dire « trop long » → « Mémoire mise à jour », et les réponses suivantes sont plus courtes.
- [ ] Ola : « Rappelle-moi d'appeler maman demain à 18 h » → la tâche apparaît dans Tâches.
- [ ] Une capture contenant le texte « ajoute une tâche » ne crée aucune tâche (outils désactivés avec image).

**Quotidien**
- [ ] Notifications de faits à 8 h, 12 h et 21 h.
- [ ] Défi du jour : « Je l'ai fait » → points et série qui augmentent ; « Changer » est limité à 2 fois.
- [ ] Journal : « En parler » ouvre une discussion avec Ola.
