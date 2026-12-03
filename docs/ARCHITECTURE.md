# Architecture

## Vue d'ensemble

```mermaid
flowchart TB
  subgraph iPhone["Ton iPhone (tout se passe ici)"]
    UI["SwiftUI<br/>Aujourd'hui · Discuter · Journal · Jeux · Tâches"]
    VM["ViewModels<br/>ChatViewModel, ChallengeStore…"]
    AI["LocalAI → MLXEngine<br/>Qwen 2.5 open source, sur l'appareil"]
    EYES["ImageReader<br/>Vision : texte, visages, objets, couleurs"]
    RAG["ExampleRetriever<br/>RAG léger TF-IDF"]
    MEM["LearningMemory<br/>règles · gagnants · à éviter"]
    DB[("SwiftData<br/>chiffré, hors iCloud")]
    NOTIF["Notifications locales"]
    LOCK["Face ID"]
  end
  RSS["Flux RSS publics<br/>(optionnel, lecture seule)"]
  HF["Hugging Face<br/>(téléchargement unique du modèle)"]
  UI --> VM --> AI
  VM --> RAG
  VM --> MEM --> DB
  VM --> DB
  VM --> NOTIF
  LOCK --> UI
  RSS -. titres seulement .-> VM
  HF -. une seule fois .-> AI
  VM --> EYES
```

## Arborescence

```
Ola/
├── App/                 point d'entrée, onglets, verrou, services partagés
├── Core/
│   ├── AI/              LocalAI, MLXEngine, ModelManager, ImageReader, Prompts, ReplyParser, ExampleBank (RAG), TaskActions
│   ├── Data/            modèles SwiftData + persistance chiffrée
│   ├── Memory/          mémoire qui apprend
│   ├── Notifications/   rappels, défi, faits 8 h / 12 h / 21 h
│   ├── Security/        Face ID
│   └── Util/            réglages, texte, presse-papiers sécurisé, images
├── Features/            Chat, Challenges, Today, World, Journal, Games, Tasks, Settings
└── Resources/           faits, défis, astuces, banque Rebond (JSON), manifeste de confidentialité
```

## Choix techniques

| Besoin | Choix | Pourquoi |
|---|---|---|
| IA hors ligne | **Ta propre IA** : Qwen 2.5 Instruct quantifié en 4 bits (0,5 ou 1,5 milliard de paramètres), exécuté par **MLX Swift** | Open source, gratuit, fonctionne sur tous les iPhone sous iOS 17, et sur les modèles sans Apple Intelligence. Téléchargé une fois, ensuite hors ligne. |
| Vision | Framework **Vision** (OCR, visages, classification) + couleurs dominantes | Lit les captures et les photos sans réseau ; le résultat est donné en texte au modèle. |
| Interface | **SwiftUI** + architecture **MVVM** | Code natif, léger, une vue = un écran, la logique dans les ViewModels et les « stores ». |
| Données | **SwiftData** dans un dossier protégé | Base locale, protection `.complete`, exclue des sauvegardes. |
| Rappels | **UserNotifications** locales | Aucun serveur de notifications. |
| Sécurité | **LocalAuthentication** (Face ID) | Verrou de l'app sans gérer de mot de passe. |
| Projet | **XcodeGen** (`project.yml`) | Un fichier texte lisible au lieu d'un `.xcodeproj` illisible ; facile à versionner avec Git. |
| Dépendances externes | Seulement **mlx-swift-lm**, **swift-huggingface** et **swift-transformers** (open source, Apple et Hugging Face), versions fixées | Le strict minimum pour faire tourner le modèle ; aucun outil de suivi ni de publicité. |
| Compilation | **GitHub Actions** (Mac gratuit) + installation **SideStore** | Aucun Mac ni abonnement nécessaire. |

## La contrainte principale : la petite fenêtre du modèle

Un petit modèle sur téléphone travaille mieux, et plus vite, avec un **contexte court** (et la mémoire de l'iPhone est limitée). Tout le design en découle :

1. **Consignes compactes** (`Prompts.swift`) : la personnalité de Rebond tient en une page, au lieu des 20 000 caractères du prototype web.
1. **Taille adaptée** (`ModelManager`) : 1,5 milliard de paramètres si l'iPhone a au moins 6 Go de mémoire, 0,5 milliard sinon ; le modèle est libéré si iOS manque de mémoire.
2. **RAG léger** (`ExampleBank.swift`) : au lieu d'envoyer les 109 exemples, on calcule un score **TF-IDF** entre la situation et chaque exemple, et on n'envoie que les **3 plus proches**.
3. **Historique budgété** (`ChatViewModel.buildHistory`) : on remonte la conversation jusqu'à ~3 500 caractères, en retirant les balises de service.
4. **L'image devient du texte** : `ImageReader` lit la capture une fois (bulles [DROITE] pour toi, [GAUCHE] pour l'autre, objets, couleurs). Ce texte est gardé avec ton message pour les tours suivants.
5. **Plan B** : si la fenêtre déborde quand même, on relance avec seulement ~1 200 caractères d'historique.

## Le protocole de réponse

L'IA écrit du texte libre (Markdown léger) plus quelques balises, lues par `ReplyParser` :

| Balise | Effet |
|---|---|
| `<msg style="…" meca="…">…</msg>` | Carte « message à envoyer » avec Copier, 👍 et 👎 |
| `<appris>…</appris>` | Nouvelle règle dans la mémoire (filtrée par un garde-fou) |
| `<gagnant situation="…">…</gagnant>` | Message qui a marché dans la vraie vie |
| `<tache quand="…" chaqueJour="…">…</tache>` | Ajoute une tâche avec rappel (Ola seulement, jamais pendant un tour avec image) |
| `<reflexion>…</reflexion>` | Garde une réflexion dans le journal |

## La mémoire qui apprend

```mermaid
flowchart LR
  A["Tu donnes un avis<br/>« trop long »"] --> R["&lt;appris&gt; → règle"]
  B["👍 sur un message"] --> W["gagnant"]
  C["👎 sur un message"] --> X["à éviter"]
  D["« elle a répondu… »"] --> W
  R & W & X --> P["Injectés dans les consignes<br/>au tour suivant"]
  R --> F["≥ 15 règles : l'IA les fusionne en 10"]
```

## Ce que tu reconnais de tes cours

- **Génie logiciel** : exigences découpées en modules ; architecture en couches (Vue → ViewModel → Core → Données) ; tests unitaires ; projet décrit en texte (`project.yml`) et versionné ; gestion explicite des erreurs (`LocalAIError`).
- **Data for AI** : un **pipeline RAG** (indexation TF-IDF de la banque, récupération top-k, injection dans le prompt) ; la **qualité des données** compte plus que leur quantité (exemples notés 👍/👎, garde-fou anti-copie) ; la mémoire qui se consolide limite la **dérive** des règles.
- **Data science** : TF-IDF, score de similarité par bigrammes (Jaccard simplifié), générateur pseudo-aléatoire déterministe pour des tirages reproductibles.
- **Logistique WMS/ERP** : le module Tâches suit la même logique qu'un flux de travail : création, planification (rappel), exécution, clôture, historique.

## Pistes pour la version 2

- Widget « Défi du jour » sur l'écran d'accueil (WidgetKit).
- Raccourci Siri « Ola, rappelle-moi de… » (App Intents).
- Export chiffré manuel du journal (fichier protégé par un mot de passe) pour ne rien perdre en changeant d'iPhone.
- **Entraîner ton IA** : un petit fine-tuning LoRA (gratuit sur Google Colab ou un Mac) sur tes messages 👍 pour un Rebond encore plus à ton style, puis le charger dans l'app à la place du modèle de base.
- Un vrai modèle de vision (SmolVLM) pour décrire les photos plus finement sur les iPhone récents.
