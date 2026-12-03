# Ola — ton petit ange de droite

Application iPhone **personnelle et privée**, avec **sa propre IA** : un modèle open source qui tourne **dans ton iPhone**. Pas de serveur, pas d'abonnement, pas de publicité, pas l'IA d'Apple.

| Onglet | Ce qu'il fait |
|---|---|
| **Aujourd'hui** | Défi du jour, fait du jour, astuce d'homme, hobby à tester, idée photo aesthetic, tâches du jour, accès à « Le monde » |
| **Discuter** | Conversations façon ChatGPT/Claude avec **Ola** (ami du quotidien) ou **Rebond** (coach drague : captures, photos, conseils, messages) |
| **Journal** | Réflexions, humeur, question du jour ; « En parler » ouvre une discussion |
| **Jeux** | Vrai ou faux, pendu, 20 questions, histoire interactive, quiz, devinettes, duel de disquettes |
| **Tâches** | Tâches et rappels ; Ola peut en ajouter quand tu lui demandes |
| **Le monde** | Un fait à 8 h, 12 h et 21 h + résumé de l'actualité (optionnel) |

## L'IA d'Ola

- **Cerveau** : Qwen 2.5 (open source, licence Apache 2.0), en version 1,5 milliard de paramètres (≈ 900 Mo) ou 0,5 milliard (≈ 300 Mo) selon la mémoire de ton iPhone. Il tourne avec **MLX**, le framework open source d'Apple pour la puce de l'iPhone.
- **Yeux** : le framework **Vision**, dans l'iPhone, lit le texte des captures (en distinguant les bulles de droite et de gauche), compte les visages, reconnaît le décor et les objets, et relève les couleurs dominantes.
- **Mémoire** : ce qu'il apprend avec toi est gardé dans la base chiffrée du téléphone.
- Le cerveau se télécharge **une seule fois** depuis Hugging Face. Ensuite, tout marche en **mode avion**.

## Compatibilité et coût

- iPhone sous **iOS 17 ou plus** (iPhone XS / XR et plus récents).
- **Tout est gratuit** : compilation sur GitHub Actions, installation avec SideStore et ton Apple ID gratuit, modèle open source.

## Documentation

- [docs/DEPLOIEMENT.md](docs/DEPLOIEMENT.md) — **comment l'installer sur ton iPhone**
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — comment l'app est construite, et le lien avec tes cours
- [docs/SECURITE.md](docs/SECURITE.md) — modèle de menaces et protections
- [docs/TESTS.md](docs/TESTS.md) — tests automatiques et vérifications manuelles

## Limites honnêtes

- Le code n'a **jamais été compilé** (écrit sans Mac). La première compilation sur GitHub signalera sans doute quelques erreurs à corriger.
- Un modèle qui tient dans un téléphone est **moins fort que ChatGPT ou Claude**. Il est bon pour discuter, conseiller et proposer des messages, mais il peut se tromper sur des faits. Les faits du jour intégrés à l'app, eux, sont vérifiés.
- Avec un Apple ID gratuit, l'app doit être **renouvelée tous les 7 jours**. SideStore le fait automatiquement.
