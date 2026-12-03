# Installer Ola sur ton iPhone — 100 % gratuit, sans Mac

Ce qu'il te faut :

- ton **iPhone** sous **iOS 17 ou plus** (iPhone XS / XR et plus récents) ;
- un **ordinateur** Windows, Mac ou Linux (seulement pour la première installation) ;
- un **câble** pour brancher l'iPhone ;
- un **compte GitHub** et un **Apple ID** (gratuits tous les deux).

Le principe : un Mac gratuit de **GitHub** compile l'app et fabrique le fichier `Ola.ipa`. Ensuite **SideStore**, une app gratuite et open source, l'installe sur ton iPhone en la signant avec ton Apple ID.

---

## Étape 1 — Fabriquer `Ola.ipa` avec GitHub (≈ 30 min, dont 20 d'attente)

1. Crée un compte sur **github.com**, puis **New repository** : nom `ola`.
   - **Public** : compilations gratuites et illimitées. Le code ne contient aucune donnée personnelle (tes données restent dans l'iPhone).
   - **Privé** : gratuit aussi, mais limité à environ 8 compilations par mois (quota gratuit des Mac de GitHub).
2. Envoie le contenu du dossier `Ola` dans le dépôt. Le plus simple : **GitHub Desktop** (gratuit) → *Add existing repository* → *Publish*.
   ⚠️ Le dossier caché `.github` doit bien être envoyé. Si tu passes par le site web et qu'il manque, crée-le à la main : **Add file → Create new file**, nom `.github/workflows/build-ipa.yml`, et colle le contenu du fichier.
3. Onglet **Actions** → **Construire Ola.ipa** → **Run workflow**.
4. Quand la pastille devient verte ✅ (≈ 20 min), ouvre l'exécution et télécharge **Ola-ipa** en bas de la page (c'est un zip qui contient `Ola.ipa`).
   - Astuce : crée une version (**Releases → Create a new release**, tag `v1.0`). Le fichier `Ola.ipa` est alors téléchargeable directement depuis Safari sur l'iPhone.
5. Si la pastille est rouge ❌, ouvre l'étape en erreur et copie-moi les lignes qui contiennent `error:`. On corrige ensemble : le code n'a encore jamais été compilé.

## Étape 2 — Installer SideStore (une seule fois, ≈ 15 min)

Sur l'**ordinateur** :
1. Windows seulement : installe **iTunes** depuis le site d'Apple (pas la version du Microsoft Store).
2. Télécharge **iloader** (gratuit, open source) : https://github.com/nab138/iloader/releases
3. Branche l'iPhone, déverrouille-le, touche **Se fier à cet ordinateur**.
4. Dans iloader : connecte ton **Apple ID** → choisis ton iPhone → **SideStore** → installer.

Sur l'**iPhone** :
5. **Réglages → Confidentialité et sécurité → Mode développeur** → activer, puis redémarrer.
6. **Réglages → Général → VPN et gestion de l'appareil** → touche ton Apple ID → **Faire confiance**.
7. Installe **LocalDevVPN** depuis l'App Store (gratuit), ouvre-le et touche **Connect**. SideStore en a besoin pour installer et renouveler les apps sans ordinateur.
8. Ouvre **SideStore** → **Settings** → connecte-toi avec le **même Apple ID**.

## Étape 3 — Installer Ola (2 min)

1. Mets `Ola.ipa` sur l'iPhone : téléchargement depuis Safari (Release GitHub), AirDrop, ou dans l'app Fichiers.
2. LocalDevVPN connecté → **SideStore → My Apps → +** → choisis `Ola.ipa`.
3. Ouvre **Ola** → Face ID → touche **Télécharger le cerveau d'Ola**, en Wi-Fi (≈ 300 Mo ou 900 Mo selon ton iPhone, une seule fois).

C'est fini : Ola marche maintenant **hors ligne**.

## Au quotidien

- **Tous les 7 jours**, l'app doit être renouvelée (règle d'Apple pour les comptes gratuits). SideStore le fait tout seul en arrière-plan. Ouvre SideStore de temps en temps, avec LocalDevVPN connecté : le compteur de jours repart à 7.
- Un Apple ID gratuit autorise **3 apps** installées ainsi en même temps : SideStore + Ola = 2.
- **Mettre à jour Ola** : relance le workflow sur GitHub, puis réinstalle le nouveau `Ola.ipa` avec SideStore. Tes données sont conservées.
- **Ne supprime jamais l'app Ola de l'iPhone** : ses données partent avec elle (elles ne sont dans aucun cloud, volontairement).

## Option avec un Mac

Si tu as un jour accès à un Mac : `brew install xcodegen`, `xcodegen generate`, puis ouvre `Ola.xcodeproj` dans Xcode, choisis ton Apple ID dans *Signing & Capabilities*, et lance avec ⌘R. L'app dure aussi 7 jours avec un compte gratuit.
