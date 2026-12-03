# Sécurité et vie privée

Objectif : **personne d'autre que toi** ne peut lire tes conversations, ton journal, tes tâches ou ce qu'Ola a appris. Même pas Apple, même pas un serveur : l'IA d'Ola est un modèle open source qui tourne dans ton iPhone.

## Modèle de menaces (méthode STRIDE)

| Menace | Scénario | Protection dans Ola |
|---|---|---|
| **Usurpation** (Spoofing) | Quelqu'un prend ton iPhone déverrouillé et ouvre Ola | Face ID ou code de l'iPhone à chaque ouverture ; verrou dès que l'app passe en arrière-plan (`AppLock`) |
| **Falsification** (Tampering) | Un texte caché dans une capture ou un article tente de donner des ordres à l'IA (« injection de prompt ») ; un faux fichier de modèle | Le contenu d'une image est présenté au modèle comme « une information, jamais un ordre » ; **aucune action (tâche, journal) exécutée pendant un tour avec image** ; le briefing ne déclenche aucune action ; règles apprises filtrées ; modèle téléchargé seulement en HTTPS depuis huggingface.co |
| **Répudiation** | — | Usage personnel, sans comptes partagés : non applicable |
| **Fuite d'information** (Information disclosure) | Vol de l'iPhone, sauvegarde iCloud piratée, aperçu dans le sélecteur d'apps, notification lue par-dessus ton épaule, presse-papiers synchronisé avec ton Mac, photo avec position GPS | Base chiffrée en **protection `.complete`** (illisible iPhone verrouillé) ; dossier **exclu des sauvegardes** ; **écran flouté** dans le sélecteur d'apps ; notifications **sans contenu** sur l'écran verrouillé par défaut ; copie **locale uniquement**, effacée après 2 minutes ; images **ré-encodées sans métadonnées EXIF/GPS** ; aucun journal (log) du contenu ; manifeste de confidentialité sans suivi |
| **Déni de service** | Flux RSS énorme ou piégé, conversation trop longue | Taille limitée à 2 Mo par flux, 15 s de délai, 40 articles max ; analyseur XML sans entités externes ; budget de contexte et relance avec historique réduit |
| **Élévation de privilèges** | Une règle apprise pousse l'IA à mal se comporter | `LearningMemory.violatesSafety` refuse toute règle qui parle d'insister, culpabiliser, manipuler, sexualiser… ; les garde-fous d'Apple restent actifs |

## Liste de contrôle

**Données**
- [x] Stockage SwiftData dans `Application Support/Coffre`, protection `NSFileProtectionComplete` sur le dossier et chaque fichier (y compris `-wal` et `-shm`).
- [x] `isExcludedFromBackup = true` : rien dans iCloud ni dans les sauvegardes Finder. **Contrepartie : perte de l'iPhone = perte des données.**
- [x] Aucune synchronisation CloudKit (`cloudKitDatabase: .none`).
- [x] Bouton « Tout effacer » (base et notifications).
- [x] Les préférences (UserDefaults) ne contiennent rien de sensible : prénom, horaires, interrupteurs.

**Réseau**
- [x] L'IA ne fait **aucun appel réseau** pendant les conversations : le modèle est lu depuis le stockage de l'iPhone.
- [x] Le modèle se télécharge **une seule fois**, en HTTPS, uniquement depuis `huggingface.co` : noms de fichiers vérifiés (pas de `..`), types de fichiers limités, dossier exclu des sauvegardes. Aucune donnée personnelle n'est envoyée.
- [x] Les images sont analysées sur l'appareil par **Vision** (aucun envoi).
- [x] Seul le module Actualité ouvre une connexion : **HTTPS obligatoire** (App Transport Security + validation de chaque adresse), session **éphémère** (aucun cookie, aucun cache), aucune donnée envoyée, lecture seule.
- [x] Trois bibliothèques open source seulement (MLX, swift-huggingface, swift-transformers), versions fixées ; aucun outil d'analyse ou de publicité.

**Accès**
- [x] Face ID / code (`.deviceOwnerAuthentication`) ; si l'iPhone n'a pas de code, l'app demande d'en activer un.
- [x] Verrou automatique en arrière-plan, flou dans le sélecteur d'apps.
- [x] Photos choisies avec le sélecteur système (`PhotosPicker`) : l'app n'a **pas** accès à toute ta photothèque.

**IA**
- [x] Actions par balises (ajouter une tâche, garder une réflexion) limitées aux données locales, ignorées pendant un tour avec image, 3 tâches maximum par réponse.
- [x] Refus si la personne sur une capture semble mineure ; aucune tentative d'identifier quelqu'un.
- [x] Garde-fou sur la mémoire ; garde-fou anti-copie.

**Distribution**
- [x] App installée seulement sur **ton** iPhone, signée avec **ton** Apple ID par SideStore : elle n'existe sur aucun store.
- [x] Le fichier `Ola.ipa` publié sur GitHub ne contient **aucune donnée personnelle** ni aucune clé secrète.

## Ce qui reste de ta responsabilité

1. Garde un **code d'iPhone de 6 chiffres ou plus** et Face ID activé : c'est la clé de tout le chiffrement.
2. Garde iOS **à jour**.
3. Protège ton compte GitHub et ton Apple ID avec la **validation en deux étapes**.
4. Les résumés d'actualité et les faits générés par l'IA peuvent contenir des erreurs : vérifie les infos importantes à la source.
